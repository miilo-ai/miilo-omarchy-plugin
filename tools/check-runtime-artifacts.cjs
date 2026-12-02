// Executes only self-owned published binaries, with isolated state and no accounts.
const fs=require('node:fs'),path=require('node:path'),os=require('node:os'),crypto=require('node:crypto'),cp=require('node:child_process');
const {requirements,checksum,cliContract}=require('./lib/runtime-contract.cjs');
async function download(url){
 const reply=await fetch(url,{signal:AbortSignal.timeout(60000)});
 if(!reply.ok)throw Error('Published asset unavailable: '+url+' ('+reply.status+')');
 if(Number(reply.headers.get('content-length'))>67108864)throw Error('Artifact exceeds size bound');
 const bytes=Buffer.from(await reply.arrayBuffer());if(bytes.length>67108864)throw Error('Artifact exceeds size bound');return bytes;
}
function extract(file,folder){
 const names=cp.execFileSync('tar',['-tf',file],{encoding:'utf8'}).trim().split('\n');
 if(names.some(n=>path.isAbsolute(n)||n.split('/').includes('..')))throw Error('Unsafe archive path');
 const types=cp.execFileSync('tar',['-tvf',file],{encoding:'utf8'}).split('\n');
 if(types.some(line=>/^[lh]/.test(line)))throw Error('Runtime archive must not contain links');
 fs.mkdirSync(folder);cp.execFileSync('tar',['-xf',file,'-C',folder,'--no-same-owner','--no-same-permissions']);return names;
}
async function check(){
 if(process.platform!=='linux'||process.arch!=='x64')throw Error('Runtime qualification requires Linux x86-64; cannot report a skipped probe as success');
 const scratch=fs.mkdtempSync(path.join(os.tmpdir(),'miilo-published-runtime-'));fs.chmodSync(scratch,0o700);
 try{
  for(const dep of requirements(path.resolve(__dirname,'..'))){
   const endpoint=`https://api.github.com/repos/${dep.repository}/releases/tags/v${dep.version}`;
   const headers={Accept:'application/vnd.github+json'};if(process.env.GH_TOKEN)headers.Authorization='Bearer '+process.env.GH_TOKEN;
   const response=await fetch(endpoint,{headers,signal:AbortSignal.timeout(30000)});
   if(!response.ok)throw Error('Required published release unavailable: '+dep.repository+' v'+dep.version+' ('+response.status+')');
   const release=await response.json();if(release.draft||release.prerelease||release.tag_name!=='v'+dep.version)throw Error('Runtime release is not stable and published');
   for(const spec of dep.artifacts){
    const asset=release.assets.find(a=>a.name===spec.file),sum=release.assets.find(a=>a.name===spec.checksum);
    if(!asset||!sum||asset.state!=='uploaded'||sum.state!=='uploaded')throw Error('Required release asset/checksum missing: '+spec.file);
    const prefix=`https://github.com/${dep.repository}/releases/download/v${dep.version}/`;
    if(!asset.browser_download_url.startsWith(prefix)||!sum.browser_download_url.startsWith(prefix))throw Error('Unexpected release asset source');
    const bytes=await download(asset.browser_download_url),expected=checksum((await download(sum.browser_download_url)).toString('utf8'),spec.file);
    if(crypto.createHash('sha256').update(bytes).digest('hex')!==expected)throw Error('Published checksum mismatch: '+spec.file);
    console.log('Verified published artifact: '+dep.id+' '+dep.version+' '+spec.file);
    if(!spec.probe)continue;
    const archive=path.join(scratch,spec.file);fs.writeFileSync(archive,bytes);
    const folder=path.join(scratch,dep.id),names=extract(archive,folder);
    const binary=name=>{const matches=names.filter(n=>path.posix.basename(n)===name);if(matches.length!==1)throw Error('Missing or ambiguous runtime executable: '+name);return path.join(folder,matches[0]);};
    if(spec.probe==='cli')cliContract(binary('miilo'),binary('miilo-local'),dep.version,scratch);
    else{
     const env={...process.env,MIILO_HOME:path.join(scratch,'helper-home'),XDG_CONFIG_HOME:path.join(scratch,'helper-config'),XDG_STATE_HOME:path.join(scratch,'helper-state')};delete env.GH_TOKEN;delete env.GITHUB_TOKEN;
     const run=args=>cp.execFileSync(binary('miilo-owl'),args,{encoding:'utf8',env,timeout:10000}).trim();
     if(run(['--version'])!=='miilo-owl '+dep.version||!Array.isArray(JSON.parse(run(['workers'])).workers))throw Error('Published helper contract failed');
    }
   }
  }
  console.log('Published dependency artifacts and real manual Inbox roundtrip passed.');
 }finally{fs.rmSync(scratch,{recursive:true,force:true});}
}
if(require.main===module)check().catch(error=>{console.error(error.message);process.exitCode=1;});
module.exports={check};
