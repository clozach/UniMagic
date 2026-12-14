import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {adoptInstalled, maintain, installRelease} from './maintenance.mjs';
import {readMaintenance, saveMaintenance} from './state.mjs';
import {BUNDLE} from './artifact.mjs';

function fixture(t) {
 const home=mkdtempSync(join(tmpdir(),'powworm-bootstrap-'));
 t.after(()=>rmSync(home,{recursive:true,force:true}));
 const oldSnapshot=join(home,'old-snapshot.json');
 writeFileSync(oldSnapshot,'previously verified data');
 const oldRelease={bundle:BUNDLE,build:'16',version:'1.1.0',hash:'old',app:'/frozen/old.app'};
 const oldState={kind:'needs_auth',release:oldRelease,error:'No Accounts',verification:{savedFiles:16}};
 saveMaintenance(oldState,home);
 const release={...oldRelease,build:'17',hash:'new',app:'/frozen/new.app',expiresAt:Date.now()+86400000};
 const target={bundleIdentifier:BUNDLE,bundleVersion:'17',version:'1.1.0',url:'file:///new.app'};
 const calls=[];
 let installed=null;
 const commandIO={
  phone:'test-phone',
  installedApp:async()=>installed,
  device:async args=>{
   calls.push(args[0]);
   assert.match(readMaintenance(home).summary,/awaits verified phone readback/);
   installed=target;
   return {result:{installedApplications:[{bundleID:BUNDLE,installationURL:target.url}]}};
  },
  snapshotSaved:async()=>assert.fail('bootstrap must not read an absent container'),
 };
 const io={commandIO,lock:()=>({onChild:()=>{},release:()=>calls.push('release lock')}),capture:async()=>({...release})};
 const run=(bootstrap=true)=>installRelease('/candidate.app',{home,bootstrap,io});
 return {home,oldSnapshot,oldState,release,target,calls,commandIO,io,run};
}

test('explicit absent-app bootstrap verifies the new build before registering it',async t=>{
 const f=fixture(t);
 const release=await f.run();
 const state=readMaintenance(f.home);
 assert.deepEqual(f.calls,['install','release lock']);
 assert.equal(release.installedURL,f.target.url);
 assert.equal(state.kind,'healthy');
 assert.equal(state.release.hash,f.release.hash);
 assert.equal(state.verification.bootstrap,true);
 assert.equal(state.verification.savedFiles,0);
 assert.equal(state.bootstrapAttempt,undefined);
 const receipt=JSON.parse(readFileSync(state.receipt,'utf8'));
 assert.equal(receipt.previousHash,f.oldState.release.hash);
 assert.equal(readFileSync(f.oldSnapshot,'utf8'),'previously verified data');
});

test('bootstrap refuses an existing installation and preserves its registered release',async t=>{
 const f=fixture(t);
 f.commandIO.installedApp=async()=>f.target;
 await assert.rejects(f.run(),/Bootstrap requires an absent destination app/);
 assert.deepEqual(f.calls,['release lock']);
 const state=readMaintenance(f.home);
 assert.equal(state.bootstrapAttempt,undefined);
 assert.deepEqual(state.release,f.oldState.release);
 assert.equal(state.kind,'needs_auth');
});

test('an unavailable installed-app inventory cannot establish absence',async t=>{
 const f=fixture(t);
 delete f.commandIO.installedApp;
 f.commandIO.run=async(_command,args)=>{
  assert.ok(args.includes('--include-all-apps'));
  assert.ok(args.includes(BUNDLE));
  return {stdout:JSON.stringify({result:{}})};
 };
 await assert.rejects(f.run(),/Installed app inventory is unavailable/);
 assert.deepEqual(f.calls,['release lock']);
 assert.equal(readMaintenance(f.home).bootstrapAttempt,undefined);
});

test('uncertain bootstrap keeps the previous release and fences retries',async t=>{
 const f=fixture(t);
 f.commandIO.device=async()=>{
  f.calls.push('install');
  throw Error('CoreDevice lost the installation response');
 };
 await assert.rejects(f.run(),/lost the installation response/);
 const held=readMaintenance(f.home);
 assert.deepEqual(held.release,f.oldState.release);
 assert.equal(held.kind,f.oldState.kind);
 assert.equal(held.error,f.oldState.error);
 assert.equal(readFileSync(f.oldSnapshot,'utf8'),'previously verified data');
 await assert.rejects(f.run(),/Review the saved Amaanah bootstrap attempt/);
 await assert.rejects(f.run(false),/Review the saved Amaanah bootstrap attempt/);
 const hold=await maintain({home:f.home,force:true,io:{probe:()=>assert.fail('held attempt must not access the phone')}});
 assert.equal(hold.kind,'needs-input');
 assert.match(hold.summary,/bootstrap attempt/);
 assert.deepEqual(f.calls.filter(call=>call==='install'),['install']);
 assert.match(readFileSync(join(held.bootstrapAttempt,'bootstrap-error.json'),'utf8'),/lost the installation response/);
});

test('bootstrap does not register a successful install without matching readback',async t=>{
 const f=fixture(t);
 f.commandIO.readbackTimeoutMs=8;
 f.commandIO.readbackPollMs=1;
 f.commandIO.installedApp=async()=>null;
 await assert.rejects(f.run(),/metadata refresh timed out/);
 const held=readMaintenance(f.home);
 assert.ok(held.bootstrapAttempt);
 assert.deepEqual(held.release,f.oldState.release);
 assert.deepEqual(f.calls,['install','release lock']);
});

test('reviewed adoption after an uncertain write needs the exact held artifact and device readback',async t=>{
 const f=fixture(t);
 f.commandIO.device=async()=>{throw Error('CoreDevice lost the installation response');};
 await assert.rejects(f.run(),/lost the installation response/);
 const adopt=(hash,current)=>adoptInstalled('/candidate.app',{home:f.home,io:{
  ...f.io,capture:async()=>({...f.release,hash}),installed:async()=>current,
 }});
 await assert.rejects(adopt('different',f.target),/exact frozen release/);
 await assert.rejects(adopt(f.release.hash,null),/does not match the installed version/);
 assert.ok(readMaintenance(f.home).bootstrapAttempt);
 await adopt(f.release.hash,f.target);
 const state=readMaintenance(f.home);
 assert.equal(state.bootstrapAttempt,undefined);
 assert.equal(state.kind,'healthy');
 assert.equal(state.release.installedURL,f.target.url);
});

test('expired signing prevents bootstrap before accessing the phone',async t=>{
 const f=fixture(t);
 f.io.capture=async()=>({...f.release,expiresAt:Date.now()-1000});
 f.commandIO.installedApp=async()=>assert.fail('expired signing must stop before device access');
 await assert.rejects(f.run(),/needs fresh Amaanah signing profiles/);
 assert.equal(readMaintenance(f.home).bootstrapAttempt,undefined);
});

test('ordinary install retains its registered-identity check for absent apps',async t=>{
 const f=fixture(t);
 await assert.rejects(f.run(false),/Installed identity differs/);
 assert.deepEqual(f.calls,['release lock']);
 assert.equal(readMaintenance(f.home).bootstrapAttempt,undefined);
});

test('in-place installation keeps an outstanding Xcode sign-in hold for renewal', async t => {
 const f = fixture(t);
 f.io.install = async () => ({installedURL:f.target.url, savedFiles:16});
 await f.run(false);
 const state = readMaintenance(f.home);
 assert.equal(state.release.hash, f.release.hash);
 assert.equal(state.kind, 'needs_auth');
 assert.equal(state.error, f.oldState.error);
 assert.equal(state.verification.savedFiles, 16);
});
