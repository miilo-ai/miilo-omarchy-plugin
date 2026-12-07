import test from 'node:test';
import assert from 'node:assert/strict';
import path from 'node:path';
import fixture from '../tools/lib/qml-controller-fixture.cjs';
const root=path.resolve(import.meta.dirname,'..');
const task=()=>({providerId:'synthetic',id:'task',title:'Synthetic task',revision:'one',health:'healthy',extensions:{'io.miilo.intake':{version:1,source:{connectionId:'test',externalId:'TASK-1',revision:'one'},workflowId:'test',synchronization:'not_required',decision:'pending',execution:'not_started'}},actions:[{id:'intake.accept',available:true,risk:'bounded',confirmation:'explicit'},{id:'intake.handoff',available:true,risk:'bounded',confirmation:'explicit'}]});
function create(mode='click'){
 const result=fixture.controller(root);result.context.actionConfirmation=mode;result.context.items=[task()];return result;
}
test('authored controller applies confirmation to Accept and Handoff in every mode',()=>{
 for(const [action,confirmation]of [['accept','acceptance'],['handoff','handoff']])for(const mode of ['click','spoken','direct']){
  const {context:c,calls}=create(mode);
  c.receiveText(action+' TASK-1','voice');
  if(mode==='direct')assert.equal(calls.length,1);
  else{
   assert.equal(calls.length,0,action+' bypassed '+mode);
   assert.equal(c.pendingDecision.action,action);
   c.receiveText('confirm '+(action==='accept'?'handoff':'acceptance')+' TASK-1','voice');assert.equal(calls.length,0);
   c.receiveText('confirm '+confirmation+' TASK-1','voice');
   if(mode==='click'){assert.equal(calls.length,0);c.confirmDecision('manual');}
   assert.equal(calls.length,1);
  }
 }
});
test('authored controller blocks HTTP before all read, confirmation and retry launches',()=>{
 for(const mode of ['click','spoken','direct']){
  const {context:c,calls}=create(mode);c.transport='http';c.endpoint='http://factory.example:3710';
  c.refresh();assert.equal(calls.length,0);
  c.stale=false;c.receiveText('accept TASK-1','voice');
  if(mode==='click')c.confirmDecision('manual');
  else if(mode==='spoken')c.receiveText('confirm acceptance TASK-1','voice');
  assert.equal(calls.length,0);c.retry();assert.equal(calls.length,0);
  assert.match(c.error,/unencrypted HTTP/);
 }
});
test('authored controller supports explicit HTTP consent without extending it to other endpoints',()=>{
 const {context:c,calls}=create('direct');c.transport='http';c.endpoint='http://factory.example:3710';
 c.setAllowUnencryptedHttp(true);assert.equal(c.allowUnencryptedHttp,true);
 c.receiveText('accept TASK-1','voice');assert.equal(calls.length,1);
 c.process.running=false;c.endpoint='http://factory.example:3711';assert.equal(c.allowUnencryptedHttp,false);
 c.retry();assert.equal(calls.length,1);
});
test('saved handoff-only preference never opts into broader direct actions',()=>{
 const {context:c,calls}=fixture.controller(root);
 c.handoffConfirmation='direct';c.items=[task()];
 assert.equal(c.confirmationMode,'click');
 c.receiveText('accept TASK-1','voice');
 assert.equal(calls.length,0);assert.equal(c.pendingDecision.action,'accept');
});
