import test from 'node:test';
import assert from 'node:assert/strict';
import vm from 'node:vm';
import {readFileSync} from 'node:fs';
const policy=vm.createContext({});
vm.runInContext(readFileSync(new URL('../ui/components/intake/EndpointPolicy.js',import.meta.url),'utf8'),policy);
test('HTTPS and literal loopback development require no insecure opt-in',()=>{
 for(const endpoint of ['https://factory.example/v1','http://localhost:3710','http://127.0.0.1:3710','http://127.0.0.2:3710','http://[::1]:3710']) assert.equal(policy.problem(endpoint,false),'');
});
test('remote HTTP requires explicit endpoint consent, including LAN and VPN addresses',()=>{
 for(const endpoint of ['http://192.168.1.40:3710','http://100.64.0.2:3710','http://factory.example:3710','http://localhost.example:3710','http://127.0.0.1.example']){
  assert.match(policy.problem(endpoint,false),/unencrypted HTTP/);
  assert.equal(policy.problem(endpoint,true),'');
 }
});
test('opt-in never permits malformed or credential-bearing URLs',()=>{
 for(const endpoint of ['ftp://factory.example','http://user:password@factory.example','http://127.0.0.1@factory.example','http://127.0.0.1\\@factory.example','http://factory.example?key=secret','http://factory.example#fragment','http://factory.example:99999','http://127%2e0%2e0%2e1','http://factory.example\n/evil']) assert.notEqual(policy.problem(endpoint,true),'',endpoint);
});
