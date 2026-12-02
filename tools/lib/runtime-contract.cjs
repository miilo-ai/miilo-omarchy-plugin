const fs=require('node:fs'),path=require('node:path'),cp=require('node:child_process');
function requirements(root){
 const value=JSON.parse(fs.readFileSync(path.join(root,'runtime-dependencies.json'),'utf8'));
 if(value.schemaVersion!==1||!Array.isArray(value.dependencies)||value.dependencies.length!==3)throw Error('Invalid runtime dependency contract');
 const repositories={cli:'miilo-ai/miilo-cli',helper:'miilo-ai/miilo-owl-widgets',sdk:'miilo-ai/miilo-sdk'};
 for(const id of ['cli','helper','sdk']){
  const matches=value.dependencies.filter(d=>d.id===id),dep=matches[0];
  if(matches.length!==1||!/^\d+\.\d+\.\d+$/.test(dep.version)||dep.repository!==repositories[id])throw Error('Invalid required runtime: '+id);
  const expected=id==='cli'?[
   {file:'miilo-cli-x86_64-unknown-linux-gnu.tar.xz',checksum:'sha256.sum',probe:'cli'},
   {file:'miilo-cli-aarch64-unknown-linux-gnu.tar.xz',checksum:'sha256.sum'}
  ]:id==='helper'?[
   {file:`miilo-owl-widgets-${dep.version}-linux-x86_64.tar.gz`,checksum:'SHA256SUMS',probe:'helper'},
   {file:`miilo-owl-widgets-${dep.version}-linux-aarch64.tar.gz`,checksum:'SHA256SUMS'}
  ]:[{file:`miilo-adapter-sdk-${dep.version}.crate`,checksum:'SHA256SUMS'}];
  if(JSON.stringify(dep.artifacts)!==JSON.stringify(expected))throw Error('Missing or altered runtime artifact/probe contract: '+id);
 }
 return value.dependencies;
}
function checksum(text,name){
 const entries=text.split(/\r?\n/).map(line=>line.match(/^([a-f0-9]{64})\s+\*?(.+)$/i)).filter(Boolean).filter(m=>m[2].replace(/^\.\//,'')===name);
 if(entries.length!==1)throw Error('Missing or ambiguous published checksum: '+name);
 return entries[0][1].toLowerCase();
}
function cliContract(binary,local,version,folder){
 const env={...process.env,MIILO_HOME:path.join(folder,'home'),XDG_CONFIG_HOME:path.join(folder,'config'),XDG_STATE_HOME:path.join(folder,'state')};
 delete env.GH_TOKEN;delete env.GITHUB_TOKEN;
 const run=(args)=>cp.execFileSync(binary,args,{encoding:'utf8',timeout:15000,env,stdio:['ignore','pipe','pipe']}).trim();
 if(run(['--version'])!=='miilo '+version)throw Error('Published CLI version mismatch');
 if(cp.execFileSync(local,['--version'],{encoding:'utf8',timeout:10000,env}).trim()!=='miilo-local '+version)throw Error('Published local CLI version mismatch');
 const help=run(['inbox','--help']);
 for(const command of ['import','list','decide','serve'])if(!help.includes(command))throw Error('Published CLI lacks Inbox '+command);
 const state=path.join(folder,'inbox'),file=path.join(folder,'task.json');
 fs.writeFileSync(file,JSON.stringify({id:'release-probe',title:'Synthetic release probe',summary:'No accounts or executor',revision:'one',workflowId:'probe'}));
 run(['--json','inbox','--state',state,'import',file]);
 const list=JSON.parse(run(['--json','inbox','--state',state,'list']));
 if(!Array.isArray(list.items)||list.items.length!==1)throw Error('Published CLI failed manual Inbox import/list');
 const item=list.items[0],target=item.providerId+'/'+item.id;
 const result=JSON.parse(run(['--json','inbox','--state',state,'decide',target,'--action','accept','--revision',item.revision,'--request-id','release-artifact-probe','--confirmed-at',new Date().toISOString()]));
 if(!['accepted','completed'].includes(result.status))throw Error('Published CLI failed synthetic Inbox acceptance');
 const after=JSON.parse(run(['--json','inbox','--state',state,'list']));
 if(after.items[0]?.extensions?.['io.miilo.intake']?.decision!=='accepted')throw Error('Published CLI did not persist Inbox decision');
}


function helperContract(binary,version,folder){
 const crypto=require('node:crypto');
 const root=path.join(folder,'helper-consent');fs.mkdirSync(root,{mode:0o700});
 const env={...process.env,MIILO_OWL_CONFIG_DIR:path.join(root,'config')};
 delete env.GH_TOKEN;delete env.GITHUB_TOKEN;
 const run=args=>cp.execFileSync(binary,args,{encoding:'utf8',timeout:15000,env,stdio:['ignore','pipe','pipe']}).trim();
 if(run(['--version'])!=='miilo-owl '+version||!Array.isArray(JSON.parse(run(['workers'])).workers))throw Error('Published helper workers contract failed');
 const kinds=['codex','antigravity'];
 const provider=kind=>kind+'-'+crypto.createHash('sha256').update('release-probe').digest('hex').slice(0,16);
 const snapshot=path.join(root,'snapshot.json');
 fs.writeFileSync(snapshot,JSON.stringify({protocolVersion:'0.1',snapshotId:'probe',cursor:'probe:1',observedAt:new Date().toISOString(),providers:kinds.map(kind=>({id:provider(kind),name:kind+' sandbox',kind:'coding_agent',health:'healthy',capabilities:{observe:['sessions'],control:[],features:{}}})),workItems:[],actors:[],attempts:[],artifacts:[],evidence:[],attention:[]}),{mode:0o600});
 const local=path.join(root,'local.json');
 fs.writeFileSync(local,JSON.stringify({version:2,mode:'local',snapshotFile:snapshot,sessions:kinds.map(kind=>({kind,id:'release-probe'}))}),{mode:0o600});
 const result=JSON.parse(run(['connect-local',local]));
 if(result.status!=='connected'||result.sessions!==2)throw Error('Published helper cannot register Codex + Antigravity');
 const config=JSON.parse(fs.readFileSync(path.join(root,'config/config.json'),'utf8'));
 if(config.endpoints.length!==1||config.endpoints[0].allowActions!==false||config.endpoints[0].token||config.endpoints[0].tokenFile)throw Error('Local observation registration changed authority');
}
module.exports={requirements,checksum,cliContract,helperContract};
