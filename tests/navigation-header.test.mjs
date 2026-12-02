import test from 'node:test';
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
const {checkNavigationHeader}=createRequire(import.meta.url)('../tools/lib/navigation.cjs');
test('navigation source gate rejects ad hoc back rows outside the shared component',()=>{
 for(const source of ['ToolbarButton {kind:"back"}',"ToolbarButton { kind : 'back' }"])
  assert.throws(()=>checkNavigationHeader('ui/components/OtherPage.qml',source),/must use NavigationHeader/);
 assert.doesNotThrow(()=>checkNavigationHeader('ui/components/NavigationHeader.qml','ToolbarButton {kind:"back"}'));
 assert.doesNotThrow(()=>checkNavigationHeader('ui/components/OtherPage.qml','NavigationHeader { title: "Settings" }'));
});
