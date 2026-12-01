const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {spawnSync}=require('node:child_process');
const root=path.resolve(__dirname,'..'),folder=fs.mkdtempSync(path.join(os.tmpdir(),'miilo-surface-lifecycle-'));
try{
 fs.mkdirSync(path.join(folder,'runtime'),{mode:0o700});
 fs.writeFileSync(path.join(folder,'host.owl'),'widget "Lifecycle" { meta { owl: 5 } size: 2x2 state nativeControls = false state feed = null Text { text: "Fixture" } screen { Text { text: "Fixture screen" } } }');
 fs.writeFileSync(path.join(folder,'shell.qml'),`import Quickshell\nimport "file:${root}/tests/typography" as Tests\nShellRoot { FloatingWindow { implicitWidth:600; implicitHeight:400; Tests.TestSurfaceLifecycle { scratchPath:"${folder}" } } }`);
 const env={...process.env,XDG_RUNTIME_DIR:path.join(folder,'runtime'),XDG_CONFIG_HOME:path.join(folder,'config'),XDG_STATE_HOME:path.join(folder,'state'),MIILO_HOME:path.join(folder,'miilo'),QT_QPA_PLATFORM:'offscreen',QT_QUICK_BACKEND:'software',QT_QUICK_CONTROLS_STYLE:'Basic',QT_QPA_PLATFORMTHEME:'basic'};delete env.WAYLAND_DISPLAY;
 const result=spawnSync('quickshell',['-p',path.join(folder,'shell.qml'),'--no-color'],{env,encoding:'utf8',timeout:30000});
 const log=(result.stdout||'')+(result.stderr||'');console.log(log);
 if(result.status!==0||!log.includes('MIILO_SURFACE_LIFECYCLE_OK')||/TypeError|ReferenceError|invalid context|Binding loop|recursive rearrange|MIILO_SURFACE_LIFECYCLE_FAILED/.test(log))process.exitCode=1;
}finally{fs.rmSync(folder,{recursive:true,force:true});}
