const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {spawnSync}=require('node:child_process');
const root=path.resolve(__dirname,'..'),folder=fs.mkdtempSync(path.join(os.tmpdir(),'miilo-access-recovery-'));
try{
 fs.mkdirSync(path.join(folder,'runtime'),{mode:0o700});
 fs.writeFileSync(path.join(folder,'helper'),`#!/bin/sh
set -eu
cd "$(dirname "$0")"
case "$1" in
 status) cat status.json;;
 unlock) if [ "$(cat canceled)" = true ]; then exit 1; fi; printf '%s' '{"schemaVersion":1,"state":"ready"}' > status.json;;
 snapshot|refresh) if [ -f delay ]; then sleep "$(cat delay)"; fi; cat feed.json;;
 set-config) printf '%s' "$2" > access.json;;
 delete-config) rm -f access.json;;
 set-status) printf '%s' "$2" > status.json;;
 set-feed) printf '%s' "$2" > feed.json;;
 delay) printf '%s' "$2" > delay;;
 cancel) printf '%s' "$2" > canceled;;
 *) exit 64;;
esac
`,{mode:0o700});
 fs.writeFileSync(path.join(folder,'shell.qml'),`import Quickshell\nimport "file:${root}/tests/typography" as Tests\nShellRoot { FloatingWindow { visible:true; implicitWidth:600; implicitHeight:400; Tests.TestAccessRecovery { scratchPath:"${folder}" } } }`);
 const env={...process.env,XDG_RUNTIME_DIR:path.join(folder,'runtime'),XDG_CONFIG_HOME:path.join(folder,'config'),XDG_STATE_HOME:path.join(folder,'state'),QT_QPA_PLATFORM:'offscreen',QT_QUICK_BACKEND:'software',QT_QUICK_CONTROLS_STYLE:'Basic',QT_QPA_PLATFORMTHEME:'basic'};delete env.WAYLAND_DISPLAY;
 const result=spawnSync('quickshell',['-p',path.join(folder,'shell.qml'),'--no-color'],{env,encoding:'utf8',timeout:30000});
 const log=(result.stdout||'')+(result.stderr||'');console.log(log);
 if(result.status!==0||!log.includes('MIILO_ACCESS_RECOVERY_OK')||/TypeError|ReferenceError|invalid context|Binding loop|MIILO_ACCESS_RECOVERY_FAILED/.test(log))process.exitCode=1;
}finally{fs.rmSync(folder,{recursive:true,force:true});}
