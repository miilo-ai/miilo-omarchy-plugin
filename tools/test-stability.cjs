// Synthetic native Qt retention test. No live desktop, accounts or agent actions.
const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {spawn}=require('node:child_process');
const root=path.resolve(__dirname,'..');
const cycles=Number(process.env.MIILO_STABILITY_CYCLES||600);
const delay=Number(process.env.MIILO_STABILITY_DELAY_MS||50);
if(!Number.isInteger(cycles)||cycles<600||cycles>20000||cycles%200!==0||!Number.isInteger(delay)||delay<10||delay>1000)throw Error('Invalid bounded stability duration');
if(process.platform!=='linux')throw Error('Native retention qualification requires Linux /proc and Quickshell');
const folder=fs.mkdtempSync(path.join(os.tmpdir(),'miilo-stability-'));
fs.mkdirSync(path.join(folder,'runtime'),{mode:0o700});
fs.writeFileSync(path.join(folder,'scene.owl'),fs.readFileSync(path.join(root,'assets/70-miilo-fleet.owl'),'utf8').replace(/source feed = cmd\([^\n]+/,'state feed = null'));
fs.writeFileSync(path.join(folder,'shell.qml'),`import Quickshell\nimport "file:${root}/tests/typography" as Tests\nShellRoot { FloatingWindow { implicitWidth:960; implicitHeight:720; Tests.TestStability { scratchPath:"${folder}" } } }`);
const env={...process.env,XDG_RUNTIME_DIR:path.join(folder,'runtime'),XDG_CONFIG_HOME:path.join(folder,'config'),XDG_STATE_HOME:path.join(folder,'state'),MIILO_HOME:path.join(folder,'miilo'),QT_QPA_PLATFORM:'offscreen',QT_QUICK_BACKEND:'software',QT_QUICK_CONTROLS_STYLE:'Basic',QT_QPA_PLATFORMTHEME:'basic'};
delete env.WAYLAND_DISPLAY;
const child=spawn('quickshell',['-p',path.join(folder,'shell.qml'),'--no-color'],{env,stdio:['ignore','pipe','pipe']});
const started=Date.now();
let output='',pending='',lastRSS=0,hadError=false;const checkpoints=[],samples=[];
function memory(){try{const s=fs.readFileSync(`/proc/${child.pid}/status`,'utf8');return Number(/^VmRSS:\s+(\d+)/m.exec(s)?.[1]||0)/1024;}catch{return 0;}}
const sampler=setInterval(()=>{const rss=memory();if(rss){lastRSS=rss;samples.push({elapsedMs:Date.now()-started,rssMiB:rss});}},500);
function consume(chunk){const value=chunk.toString();output=(output+value).slice(-262144);pending+=value;let at;
 while((at=pending.indexOf('\n'))>=0){const line=pending.slice(0,at);pending=pending.slice(at+1);const match=/MIILO_STABILITY_CHECKPOINT (\{.*\})/.exec(line);
  if(/MIILO_STABILITY_FAILED|TypeError|ReferenceError|invalid context|Binding loop|recursive rearrange|Failed to load configuration/.test(line))hadError=true;
  if(match){const point={...JSON.parse(match[1]),rssMiB:memory()||lastRSS};checkpoints.push(point);console.log('Checkpoint',JSON.stringify(point));}}
}
child.stdout.on('data',consume);child.stderr.on('data',consume);
let killTimer;
const timeout=setTimeout(()=>{child.kill('SIGTERM');killTimer=setTimeout(()=>child.kill('SIGKILL'),5000);},cycles*(delay+300)+60000);
child.on('error',error=>{console.error(error.message);process.exitCode=1;});
child.on('close',code=>{
 clearTimeout(timeout);clearTimeout(killTimer);clearInterval(sampler);
 try {
 const afterWarmup=checkpoints.slice(1),first=checkpoints[0],last=checkpoints.at(-1);
 const growth=first&&last?last.rssMiB-first.rssMiB:Infinity;
 const objectCounts=new Set(afterWarmup.map(p=>p.visualItems));
 const okay=code===0&&output.includes('MIILO_STABILITY_OK')&&!hadError&&afterWarmup.length>=2&&objectCounts.size===1&&checkpoints.every(p=>p.rssMiB>0)&&growth<=32;
 console.log(JSON.stringify({cycles,checkpoints,retainedGrowthMiB:growth,peakRSSMiB:Math.max(0,...samples.map(s=>s.rssMiB),...checkpoints.map(s=>s.rssMiB)),stableVisualObjectCount:objectCounts.size===1,passed:okay}));
 if(process.env.MIILO_STABILITY_REPORT)fs.writeFileSync(process.env.MIILO_STABILITY_REPORT,JSON.stringify({cycles,checkpoints,samples,retainedGrowthMiB:growth,passed:okay},null,2)+'\n',{mode:0o600});
 if(!okay){console.error(output);process.exitCode=1;}
 }finally{fs.rmSync(folder,{recursive:true,force:true});}
});
