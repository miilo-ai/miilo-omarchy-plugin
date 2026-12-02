import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import assert from 'node:assert/strict';
import installer from '../tools/lib/install.cjs';
const source=path.resolve(import.meta.dirname,'..');
function fixture(t){const base=fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(),'miilo-install-')));t.after(()=>fs.rmSync(base,{recursive:true,force:true}));
  const root=path.join(base,'miilo-omarchy-plugin');fs.mkdirSync(root);
  for(const name of ['manifest.json','runtime-dependencies.json','sources.lock.json','LICENSE','uninstall.sh','ui','vendor','assets'])fs.cpSync(path.join(source,name),path.join(root,name),{recursive:true});
  for(const [name,section,version]of [['miilo-owl-widgets/helper','package','1.7.3'],['miilo-cli','workspace.package','0.6.0']]){const folder=path.join(base,name);fs.mkdirSync(folder,{recursive:true});fs.writeFileSync(path.join(folder,'Cargo.toml'),'['+section+']\nversion = "'+version+'"\n');}
  const args={pluginDir:path.join(base,'plugins/io.miilo.bar'),binDir:path.join(base,'bin'),stateDir:path.join(base,'state'),installBinaries:true,gitMetadata:()=>''};
  const binary=(name,version)=>{const file=path.join(base,name);fs.writeFileSync(file,'#!/bin/sh\n[ "$1" = "--version" ] || exit 99\nprintf "%s\\n" "'+name+' '+version+'"\n',{mode:0o755});return file;};
  args.helper=binary('miilo-owl','1.7.3');args.local=binary('miilo-local','0.6.0');args.cli=binary('miilo','0.6.0');
  fs.mkdirSync(args.pluginDir,{recursive:true});fs.writeFileSync(path.join(args.pluginDir,'manifest.json'),'{"id":"io.miilo.bar"}');fs.writeFileSync(path.join(args.pluginDir,'LocalImport.qml'),'legacy UI retained');fs.writeFileSync(path.join(base,'connections.json'),'untouched');
  return {base,root,args,binary};
}
test('real install preserves data, backs up old UI and verifies bytes',t=>{const {base,root,args}=fixture(t),backup=installer.install(root,args);
  assert.equal(JSON.parse(fs.readFileSync(path.join(args.pluginDir,'manifest.json'))).entryPoints.barWidget,'ui/shell/BarWidget.qml');
  assert.deepEqual(fs.readFileSync(path.join(args.pluginDir,'assets/70-miilo-fleet.owl')),fs.readFileSync(path.join(root,'assets/70-miilo-fleet.owl')));
  assert.equal(fs.readFileSync(path.join(base,'connections.json'),'utf8'),'untouched');assert.match(fs.readFileSync(path.join(backup,'io.miilo.bar/LocalImport.qml'),'utf8'),/legacy UI/);
  assert.ok(Object.keys(JSON.parse(fs.readFileSync(path.join(backup,'installed.json'))).files).length>0);
  for(const name of ['miilo','miilo-local','miilo-owl'])assert.deepEqual(fs.readFileSync(path.join(args.binDir,name)),fs.readFileSync(path.join(base,name)));
});
test('stale binary stops before writes',t=>{const {root,args,binary}=fixture(t);args.helper=binary('miilo-owl','1.3.0');assert.throws(()=>installer.install(root,args),/rebuild/);assert.equal(fs.existsSync(args.stateDir),false);});
test('Git checkout is never overwritten',t=>{const {root,args}=fixture(t);fs.mkdirSync(path.join(args.pluginDir,'.git'));assert.throws(()=>installer.install(root,args),/Git checkout/);assert.equal(fs.existsSync(args.stateDir),false);});
test('managed symlink is never followed',t=>{const {base,root,args}=fixture(t),outside=path.join(base,'unrelated');fs.mkdirSync(outside);fs.symlinkSync(outside,path.join(args.pluginDir,'assets'));assert.throws(()=>installer.install(root,args),/Symlink/);assert.deepEqual(fs.readdirSync(outside),[]);});
test('binary destination symlink stops before backup or writes',t=>{const {base,root,args}=fixture(t);fs.mkdirSync(args.binDir);fs.symlinkSync(path.join(base,'connections.json'),path.join(args.binDir,'miilo'));assert.throws(()=>installer.install(root,args),/Symlink/);assert.equal(fs.existsSync(args.stateDir),false);});

test('updating the live directory never exposes a mixed source revision',t=>{
  const {root,args}=fixture(t);installer.install(root,args);
  const names=['ui/components/Dashboard.qml','assets/70-miilo-fleet.owl'];
  const old=names.map(n=>fs.readFileSync(path.join(args.pluginDir,n),'utf8'));
  names.forEach(n=>fs.appendFileSync(path.join(root,n),'\n// synthetic update\n'));
  const next=names.map(n=>fs.readFileSync(path.join(root,n),'utf8'));
  const rename=fs.renameSync;let mixed=0;
  fs.renameSync=function(from,to){rename(from,to);
    if(names.every(n=>fs.existsSync(path.join(args.pluginDir,n)))){
      const actual=names.map(n=>fs.readFileSync(path.join(args.pluginDir,n),'utf8'));
      if(!actual.every((v,i)=>v===old[i])&&!actual.every((v,i)=>v===next[i]))mixed++;
    }
  };
  try{installer.install(root,args);}finally{fs.renameSync=rename;}
  assert.equal(mixed,0,'live watcher could observe files from different source revisions');
  names.forEach((n,i)=>assert.equal(fs.readFileSync(path.join(args.pluginDir,n),'utf8'),next[i]));
  assert.match(fs.readFileSync(path.join(args.pluginDir,'LocalImport.qml'),'utf8'),/legacy UI/);
});
test('failed publication restores the previously installed directory',t=>{
  const {root,args}=fixture(t);installer.install(root,args);
  const file='ui/components/Dashboard.qml',old=fs.readFileSync(path.join(args.pluginDir,file),'utf8');
  fs.appendFileSync(path.join(root,file),'\n// synthetic update\n');
  const rename=fs.renameSync;let failed=false;
  fs.renameSync=function(from,to){if(to===args.pluginDir&&!failed){failed=true;throw Error('synthetic publication failure');}return rename(from,to);};
  try{assert.throws(()=>installer.install(root,args),/synthetic publication failure/);}finally{fs.renameSync=rename;}
  assert.equal(failed,true);assert.equal(fs.readFileSync(path.join(args.pluginDir,file),'utf8'),old);
  assert.match(fs.readFileSync(path.join(args.pluginDir,'LocalImport.qml'),'utf8'),/legacy UI/);
});
test('rollback failure retains the old tree for recovery',t=>{
  const {root,args}=fixture(t);installer.install(root,args);
  const file='ui/components/Dashboard.qml',old=fs.readFileSync(path.join(args.pluginDir,file),'utf8');
  const rename=fs.renameSync;
  fs.renameSync=function(from,to){if(to===args.pluginDir)throw Error('synthetic rename unavailable');return rename(from,to);};
  try{assert.throws(()=>installer.install(root,args),/previous installation retained/);}finally{fs.renameSync=rename;}
  const parent=path.dirname(path.dirname(args.pluginDir));
  const recovery=fs.readdirSync(parent).find(n=>n.startsWith('.miilo-native-'));
  assert.ok(recovery);assert.equal(fs.readFileSync(path.join(parent,recovery,'previous',file),'utf8'),old);
});
test('unreadable source provenance stops before installation writes',t=>{
 const {root,args}=fixture(t);args.gitMetadata=()=>{throw Error('synthetic Git failure');};
 assert.throws(()=>installer.install(root,args),/synthetic Git failure/);assert.equal(fs.existsSync(args.stateDir),false);
});

test('outdated sibling manifests cannot authorize an obsolete installed CLI',t=>{
 const {base,root,args,binary}=fixture(t);
 fs.writeFileSync(path.join(base,'miilo-cli/Cargo.toml'),'[workspace.package]\nversion = "0.2.0"\n');
 args.local=binary('miilo-local','0.2.0');args.cli=binary('miilo','0.2.0');
 assert.throws(()=>installer.install(root,args),/miilo-local 0.6.0/);
 assert.equal(fs.existsSync(args.stateDir),false);
});
