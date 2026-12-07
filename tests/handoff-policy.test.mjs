import test from 'node:test';
import assert from 'node:assert/strict';
import vm from 'node:vm';
import { readFileSync } from 'node:fs';
const policy = vm.createContext({});
vm.runInContext(readFileSync(new URL('../ui/components/intake/DecisionPolicy.js', import.meta.url), 'utf8'), policy);
const item = { providerId:'custom', id:'task', revision:'r1', extensions:{'io.miilo.intake':{workflowId:'project', source:{connectionId:'source', externalId:'TASK-1', revision:'source-r1'}}} };
test('missing and invalid configuration uses click confirmation without enabling direct handoff', () => {
  for (const value of [undefined, null, '', 'Direct', 'unknown', true, 1]) assert.equal(policy.mode(value), 'click');
  for (const value of ['click', 'spoken', 'direct']) assert.equal(policy.mode(value), value);
});
test('pending confirmations bind the exact provider, task and source revisions', () => {
  const pending = {item:structuredClone(item), mode:'spoken', expiresAt:61000};
  assert.equal(policy.current(pending, [item], 'spoken', 1000), item);
  for (const mutate of [x=>x.providerId='other', x=>x.id='other', x=>x.revision='r2', x=>x.extensions['io.miilo.intake'].workflowId='other', x=>x.extensions['io.miilo.intake'].source.connectionId='other', x=>x.extensions['io.miilo.intake'].source.revision='r2']) {
    const changed = structuredClone(item); mutate(changed);
    assert.equal(policy.current(pending, [changed], 'spoken', 1000), null);
  }
});
test('expiry, disappearance and settings changes invalidate pending confirmations', () => {
  const pending = {item, mode:'spoken', expiresAt:61000};
  assert.equal(policy.current(pending, [item], 'spoken', 61000), null);
  assert.equal(policy.current(pending, [], 'spoken', 1000), null);
  assert.equal(policy.current(pending, [item], 'direct', 1000), null);
  assert.equal(policy.current({...pending,expiresAt:Infinity}, [item], 'spoken', 1000), null);
  assert.equal(policy.sameItem(null, null), false);
});
test('only a separate explicit confirmation or cancellation phrase is recognized', () => {
  assert.equal(policy.reply('Confirm handoff TASK-1.').target, 'TASK-1');
  assert.equal(policy.reply('please cancel handoff!').action, 'cancel');
  assert.equal(policy.reply('confirm handoff').action, 'confirm');
  for (const value of ['', 'yes', 'do not confirm handoff', 'handoff TASK-1 and confirm handoff', 'confirm handoff\nthen delete everything', null]) assert.equal(policy.reply(value), null);
});
