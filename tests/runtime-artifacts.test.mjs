import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {createRequire} from 'node:module';
const {requirements,checksum,cliContract}=createRequire(import.meta.url)('../tools/lib/runtime-contract.cjs');
test('artifact checks require an exact, unambiguous published checksum',()=>{
 const hash='a'.repeat(64);assert.equal(checksum(hash+'  runtime.tar.xz\n','runtime.tar.xz'),hash);
 assert.throws(()=>checksum(hash+'  other.tar.xz\n','runtime.tar.xz'),/Missing/);
 assert.throws(()=>checksum((hash+'  runtime.tar.xz\n').repeat(2),'runtime.tar.xz'),/ambiguous/);
});
test('matching version output cannot hide a published binary without Inbox support',t=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'miilo-artifact-regression-'));t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
 const cli=path.join(root,'miilo'),local=path.join(root,'miilo-local');
 fs.writeFileSync(cli,'#!/bin/sh\nif [ "$1" = --version ];then echo "miilo 0.6.0";else echo "error: unrecognized subcommand inbox" >&2;exit 2;fi\n',{mode:0o700});
 fs.writeFileSync(local,'#!/bin/sh\necho "miilo-local 0.6.0"\n',{mode:0o700});
 assert.throws(()=>cliContract(cli,local,'0.6.0',root),/unrecognized subcommand/);
 assert(!fs.existsSync(path.join(root,'inbox')),'No fabricated successful runtime result');
});

test('release requirements cannot omit the executable probe or an architecture',t=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'miilo-runtime-contract-'));t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
 const contract=JSON.parse(fs.readFileSync(new URL('../runtime-dependencies.json',import.meta.url),'utf8'));
 const file=path.join(root,'runtime-dependencies.json');
 fs.writeFileSync(file,JSON.stringify(contract));assert.equal(requirements(root).length,3);
 delete contract.dependencies[0].artifacts[0].probe;
 fs.writeFileSync(file,JSON.stringify(contract));assert.throws(()=>requirements(root),/probe contract/);
});
