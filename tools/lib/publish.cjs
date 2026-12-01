// Build a complete tree outside the shell's watched plugin directory. Publish
// it with directory renames; an interrupted publication restores the old tree.
const fs=require('node:fs'),path=require('node:path');
const {exists,noLinks,atomicCopy,digest}=require('./files.cjs');
function stage(root,target,managed) {
  const parent=path.dirname(target),stagingParent=path.dirname(parent);
  noLinks(stagingParent);fs.mkdirSync(parent,{recursive:true});
  const folder=fs.mkdtempSync(path.join(stagingParent,'.miilo-native-'));
  fs.chmodSync(folder,0o700);
  const next=path.join(folder,'next'),previous=path.join(folder,'previous');
  let retain=false;
  try {
    if(exists(target))fs.cpSync(target,next,{recursive:true,dereference:false});
    else fs.mkdirSync(next);
    for(const name of managed)atomicCopy(path.join(root,name),path.join(next,name));
    for(const name of managed)if(digest(path.join(next,name))!==digest(path.join(root,name)))throw Error('Staged file mismatch: '+name);
  }catch(error){fs.rmSync(folder,{recursive:true,force:true});throw error;}
  return {
    publish() {
      const hadTarget=exists(target);
      if(hadTarget)fs.renameSync(target,previous);
      try{fs.renameSync(next,target);}catch(error){
        if(hadTarget)try{fs.renameSync(previous,target);}catch(rollbackError){
          retain=true;
          throw new AggregateError([error,rollbackError],'Publication and rollback failed; previous installation retained at '+previous);
        }
        throw error;
      }
    },
    cleanup(){if(!retain)fs.rmSync(folder,{recursive:true,force:true});}
  };
}
module.exports={stage};
