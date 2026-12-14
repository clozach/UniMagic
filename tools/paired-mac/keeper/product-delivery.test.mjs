import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtempSync,mkdirSync,writeFileSync,readFileSync,rmSync,existsSync,copyFileSync,readdirSync} from 'node:fs';
import {spawnSync} from 'node:child_process';
import {join,dirname} from 'node:path';
import {tmpdir} from 'node:os';
import {fileURLToPath} from 'node:url';
import {DatabaseSync} from 'node:sqlite';
import {UNIMAGIC_PRODUCT} from './products.mjs';
import {parseUpdateConsent,requireUpdateAuthority} from './update-consent.mjs';
import {adoptProduct,deliverPublishedProduct,installProduct,renewProduct,resumeProductAuth} from './product-delivery.mjs';
import {productMaintenanceStatus} from './product-maintenance.mjs';
import {readMaintenance,saveMaintenance} from './state.mjs';
import {treeHash} from './artifact.mjs';
import {installAndVerify} from './device.mjs';
import {exportMigration,inspectMigration,importMigration} from './migration.mjs';
const temp=()=>mkdtempSync(join(tmpdir(),'unimagic-delivery-test-'));
const uuid='00000000-0000-4000-8000-000000000001';
const policy=automaticUpdates=>({schemaVersion:1,product:UNIMAGIC_PRODUCT.bundle,automaticUpdates,revision:uuid});
const lock=()=>({onChild(){},release(){}});

test('strict phone consent rejects malformed, future, string boolean, wrong product and unknown fields',()=>{
 assert.equal(parseUpdateConsent(JSON.stringify(policy(false)),UNIMAGIC_PRODUCT).automaticUpdates,false);
 for(const value of [{...policy(true),schemaVersion:2},{...policy(true),automaticUpdates:'true'},{...policy(true),product:'other'},{...policy(true),revision:'yes'},{...policy(true),future:true}])assert.throws(()=>parseUpdateConsent(JSON.stringify(value),UNIMAGIC_PRODUCT));
 assert.throws(()=>requireUpdateAuthority({kind:'read',policy:policy(false)}));
 assert.throws(()=>requireUpdateAuthority({kind:'defer'}));
 assert.throws(()=>requireUpdateAuthority({kind:'read',policy:policy(false)},{manualRequest:uuid}),'manual Check is discovery only');
});

test('off consent never authenticates, signs or installs a candidate',async()=>{
 let effects=0;
 await assert.rejects(deliverPublishedProduct({...UNIMAGIC_PRODUCT,home:temp()},{},{lock,readConsent:async()=>({kind:'read',policy:policy(false)}),payload:async()=>{effects++;}}),/off/);
 assert.equal(effects,0);
});

test('consent is re-read at the install boundary and changed/off choices stop installation',async()=>{
 const home=temp();let reads=0,installed=0;
 const io={lock,readConsent:async()=>({kind:'read',policy:policy(++reads===1)}),payload:async()=>({manifest:{build:'2',version:'1.0.0'},app:'unsigned'}),installedApp:async()=>({bundleIdentifier:'com.clozach.amaanah.alerts',bundleVersion:'1',version:'1.0.0'}),sign:async()=>({app:'signed'}),capture:async()=>({app:'frozen',build:'2',version:'1.0.0'}),install:async(a,b,c,options)=>{await options.beforeInstall();installed++;return {};}};
 const initial={kind:'healthy',release:{hash:'verified'},receipt:'retained'};
 saveMaintenance(initial,home);
 const state=join(home,'state.json'),before=readFileSync(state);
 await assert.rejects(deliverPublishedProduct({...UNIMAGIC_PRODUCT,home},{},io),/off/);assert.equal(reads,2);assert.equal(installed,0);
 assert.deepEqual(readFileSync(state),before);
});

test('bootstrap requires explicit flag; performs installed version readback without pretending to preserve nonexistent files',async()=>{
 let installed=false,snapshots=0;
 const io={bootstrap:true,installedApp:async()=>installed?{bundleIdentifier:'com.clozach.amaanah.alerts',bundleVersion:'1',version:'1.0.0',url:'new'}:null,device:async()=>{installed=true;return {ok:true};},snapshotSaved:async()=>{snapshots++;}};
 const result=await installAndVerify('app',{build:'1',version:'1.0.0'},temp(),io);assert.equal(result.bootstrap,true);assert.equal(snapshots,0);
 await assert.rejects(installAndVerify('app',{build:'0',version:'1.0.0'},temp(),{...io,bootstrap:false}),/identity/);
});

function fixture(){
 const root=temp(),containers={};
 for(const bundle of ['com.clozach.amaanah.alerts','com.clozach.amaanah.alerts.keyboard','com.clozach.unimagic','com.clozach.unimagic.keyboard']){containers[bundle]=join(root,bundle);mkdirSync(join(containers[bundle],'Library/Application Support'),{recursive:true});}
 for(const [index,bundle]of ['com.clozach.amaanah.alerts','com.clozach.amaanah.alerts.keyboard'].entries()){
  const support=join(containers[bundle],'Library/Application Support'),dbfile=join(support,'UniMagic/LocalPersonalization/personalization-v1.sqlite');mkdirSync(dirname(dbfile),{recursive:true});
  writeFileSync(join(support,'learning-v1.json'),JSON.stringify({version:1,usage:[{symbol:index?'β':'α',count:index+2}],aliases:{word:index?'β':'α'}}));
  const db=new DatabaseSync(dbfile);db.exec('PRAGMA user_version=1; CREATE TABLE history(event_id TEXT); CREATE TABLE preferences(payload TEXT); CREATE TABLE history_imports(import_id TEXT);');db.prepare('INSERT INTO history VALUES(?)').run(index?'keyboard-only':'app-only');db.prepare('INSERT INTO preferences VALUES(?)').run(JSON.stringify({categoryVisibility:{one:!!index},exemplarOverrides:{one:index?'β':'α'}}));db.close();
 }
 const writes=[];
 const device=async args=>{
  if(args[0]==='info'&&args[1]==='processes')return {result:{runningProcesses:[]}};
  const value=key=>args[args.indexOf(key)+1],bundle=value('--domain-identifier');
  if(args[0]==='info'){const path=join(containers[bundle],args.includes('--subdirectory')?value('--subdirectory'):'');return {result:{files:readdirSync(path,{withFileTypes:true}).map(e=>({name:e.name,resources:{isDirectory:e.isDirectory()}}))}};}
  if(args[1]==='from'){const destination=value('--destination');mkdirSync(dirname(destination),{recursive:true});copyFileSync(join(containers[bundle],value('--source')),destination);return {};}
  const destination=join(containers[bundle],value('--destination'));mkdirSync(dirname(destination),{recursive:true});copyFileSync(value('--source'),destination);writes.push(destination);return {};
 };
 return {root,containers,writes,io:{device,lock}};
}

test('migration preserves separate app and keyboard history/learning/preferences byte-for-byte and retries idempotently',async()=>{
 const f=fixture(),snapshot=join(f.root,'export');await exportMigration(snapshot,{io:f.io});
 const receipt=await importMigration(snapshot,{workspace:join(f.root,'import1'),io:f.io});assert.equal(Object.keys(receipt.after).length,4);assert.equal(f.writes.length,4);
 const app=join(f.containers['com.clozach.unimagic'],'Library/Application Support/UniMagic/LocalPersonalization/personalization-v1.sqlite');const db=new DatabaseSync(app,{readOnly:true});assert.equal(db.prepare('SELECT event_id FROM history').get().event_id,'app-only');db.close();
 await importMigration(snapshot,{workspace:join(f.root,'import2'),io:f.io});assert.equal(f.writes.length,4);
});

test('migration refuses newer destination; separately captured baseline permits exact compare-and-set',async()=>{
 const f=fixture(),snapshot=join(f.root,'export');await exportMigration(snapshot,{io:f.io});const path=join(f.containers['com.clozach.unimagic'],'Library/Application Support/learning-v1.json');writeFileSync(path,'newer');
 await assert.rejects(importMigration(snapshot,{workspace:join(f.root,'refused'),io:f.io}),/newer/);assert.equal(f.writes.length,0);assert.equal(readFileSync(path,'utf8'),'newer');
 const expected=await inspectMigration(join(f.root,'baseline'),{side:'destination',io:f.io});await importMigration(snapshot,{workspace:join(f.root,'cas'),expected,io:f.io});assert.equal(f.writes.length,4);
});

test('migration refuses running destinations and corrupt export before any phone write',async()=>{
 const f=fixture(),snapshot=join(f.root,'export');await exportMigration(snapshot,{io:f.io});
 await assert.rejects(importMigration(snapshot,{workspace:join(f.root,'busy'),io:{...f.io,device:async args=>args[1]==='processes'?{result:{runningProcesses:[{executable:'/private/Unimagic.app/Unimagic'}]}}:f.io.device(args)}}),/Close/);assert.equal(f.writes.length,0);
 writeFileSync(join(snapshot,'data/app/learning-v1.json'),'tampered');await assert.rejects(importMigration(snapshot,{workspace:join(f.root,'corrupt'),io:f.io}),/changed/);assert.equal(f.writes.length,0);
});

test('migration detects only exact source app/keyboard paths, including keyboard without running PowWorm',async()=>{
 const {migrationProcesses}=await import('./migration.mjs');
 const sourceKeyboard={executable:'file:///private/var/containers/Bundle/Application/ID/AgentAlerts.app/PlugIns/UnimagicKeyboard.appex/UnimagicKeyboard'};
 const destinationKeyboard={executable:'file:///private/var/containers/Bundle/Application/ID/Unimagic.app/PlugIns/UnimagicKeyboard.appex/UnimagicKeyboard'};
 assert.deepEqual(migrationProcesses([sourceKeyboard,destinationKeyboard,{executable:'/Other.app/UnimagicKeyboard'}],'source'),[sourceKeyboard]);
 assert.deepEqual(migrationProcesses([sourceKeyboard,destinationKeyboard],'destination'),[destinationKeyboard]);
});

function renewalFixture(t,{expiresIn=-1000}={}){
 const home=temp(),product={...UNIMAGIC_PRODUCT,home,lockPath:join(home,'renew.lock')};
 t.after(()=>rmSync(home,{recursive:true,force:true}));
 let now=Date.now();
 const makeRelease=(name,expiresAt)=>{
  const app=join(home,name);
  mkdirSync(app);writeFileSync(join(app,'payload'),name);
  return {bundle:product.bundle,version:'1.0.2',build:'2',app,hash:treeHash(app),expiresAt,installedURL:'old-url'};
 };
 const release=makeRelease('frozen',now+expiresIn),renewed=makeRelease('renewed',now+7*86400000);
 const initial={kind:'healthy',release,receipt:'verified-earlier',verification:{savedFiles:5},summary:'Installed and verified.'};
 saveMaintenance(initial,home);
 const calls=[];
 const io={
  lock,now:()=>now,
  installedApp:async()=>{calls.push('identify');return {bundleIdentifier:product.bundle,bundleVersion:release.build,version:release.version,url:'old-url'};},
  renewSigning:async()=>{calls.push('sign');return {app:renewed.app};},
  capture:async()=>{calls.push('capture');return {...renewed};},
  install:async(app,preserved,_,options)=>{
   assert.equal(app,renewed.app);assert.deepEqual(preserved,release);
   await options.beforeInstall();calls.push('install');
   return {savedFiles:5,installedURL:'new-url',verifiedAt:now};
  },
 };
 return {product,release,renewed,initial,calls,io,now:()=>now,advance:ms=>now+=ms,
  run:(options={})=>renewProduct(product,{io,...options}),state:()=>readMaintenance(home)};
}

test('expired legacy status is current and read-only; healthy renew needs no device or account',async t=>{
 const expired=renewalFixture(t);
 const status=productMaintenanceStatus(expired.product,expired.now());
 assert.equal(status.kind,'expired');assert.equal(status.expiryStatus,'expired');
 assert.equal(status.release.expiresAt,expired.release.expiresAt);
 assert.equal(expired.state().kind,'healthy');
 const healthy=renewalFixture(t,{expiresIn:3*86400000});
 assert.deepEqual(await healthy.run(),{kind:'healthy',expiresAt:healthy.release.expiresAt});
 assert.deepEqual(healthy.calls,[]);
});

test('Apple authentication hold persists the previous verified release and stops even forced retries',async t=>{
 const f=renewalFixture(t);
 f.io.renewSigning=async()=>{f.calls.push('sign');throw Object.assign(Error('xcodebuild failed'),{stderr:'No Accounts for development team'});};
 const first=await f.run();
 assert.equal(first.kind,'needs_auth');assert.equal(first.expiryStatus,'expired');
 assert.match(first.error,/Xcode.*resume-auth/);
 assert.deepEqual(f.state().release,f.release);assert.equal(f.state().receipt,f.initial.receipt);
 assert.equal(f.state().verification.savedFiles,5);assert.equal(f.state().error,'xcodebuild failed');
 f.advance(7*86400000);
 for(const force of [false,true])assert.equal((await f.run({force})).kind,'needs_auth');
 assert.deepEqual(f.calls,['identify','sign']);
 assert.equal(productMaintenanceStatus(f.product,f.now()).kind,'needs_auth');
 const config=join(f.product.home,'config.json');writeFileSync(config,JSON.stringify(f.product));
 const script=fileURLToPath(new URL('./product-cli.mjs',import.meta.url));
 const cli=spawnSync(process.execPath,[script,'renew','--force','--config',config],{
  encoding:'utf8',env:{...process.env,HOME:f.product.home},
 });
 assert.equal(cli.status,1);assert.equal(cli.stdout,'');
 assert.match(JSON.parse(cli.stderr).error,/resume-auth/);
});

test('explicit auth resumption leaves expiry honest and the next verified renewal clears failure',async t=>{
 const f=renewalFixture(t);
 saveMaintenance({...f.initial,kind:'needs_auth',error:'No Accounts'},f.product.home);
 assert.deepEqual(await resumeProductAuth(f.product,f.io),{kind:'resumed',resumed:true});
 assert.equal(productMaintenanceStatus(f.product,f.now()).expiryStatus,'expired');
 assert.deepEqual(f.calls,[]);
 const result=await f.run();
 assert.equal(result.kind,'renewed');assert.equal(result.release.hash,f.renewed.hash);
 assert.equal(result.verification.savedFiles,5);assert.equal(result.release.installedURL,'new-url');
 assert.equal(JSON.parse(readFileSync(result.receipt,'utf8')).previousHash,f.release.hash);
 assert.equal(productMaintenanceStatus(f.product,f.now()).kind,'healthy');assert.equal(f.state().error,undefined);
 assert.deepEqual(f.calls,['identify','sign','capture','install']);
});

test('a transient failure retries after backoff and never replaces last verified release on failure',async t=>{
 const f=renewalFixture(t),identify=f.io.installedApp;
 f.io.installedApp=async()=>{throw Error('iPhone unreachable');};
 const failed=await f.run();
 assert.equal(failed.kind,'failed');assert.equal(failed.expiryStatus,'expired');assert.deepEqual(f.state().release,f.release);
 f.io.installedApp=identify;
 assert.equal((await f.run()).kind,'backoff');assert.deepEqual(f.calls,[]);
 f.advance(failed.retryAt-f.now());
 assert.equal((await f.run()).kind,'renewed');
});

test('unverified install readback holds the release for review and prevents repeated install',async t=>{
 const f=renewalFixture(t);
 f.io.install=async(app,release,attempt,options)=>{
  await options.beforeInstall();
  assert.equal(f.state().kind,'installing');
  f.calls.push('install');
  throw Error('Installed app readback differs');
 };
 assert.equal((await f.run()).kind,'needs_review');
 assert.deepEqual(f.state().release,f.release);
 assert.equal((await f.run({force:true})).kind,'needs_review');
 assert.deepEqual(f.calls,['identify','sign','capture','install']);
 await assert.rejects(resumeProductAuth(f.product,f.io),/No authentication hold/);
});

test('an installation interrupted before the final receipt cannot trigger another install',async t=>{
 const f=renewalFixture(t);
 saveMaintenance({...f.initial,kind:'installing'},f.product.home);
 assert.equal((await f.run({force:true})).kind,'needs_review');
 assert.deepEqual(f.calls,[]);
});

test('renewal rejects mismatched capture identity or expiry before installation',async t=>{
 for(const [changes,message]of [[{build:'3'},/identity/],[{expiresAt:0},/extend/]]){
  const f=renewalFixture(t);f.io.capture=async()=>({...f.renewed,...changes});
  assert.match((await f.run()).error,message);
  assert.deepEqual(f.calls,['identify','sign']);
  assert.deepEqual(f.state().release,f.release);
 }
});

test('direct published delivery and operator install preserve an unresolved installation hold',async t=>{
 for(const kind of ['needs_review','installing']){
  const f=renewalFixture(t);
  saveMaintenance({...f.initial,kind},f.product.home);
  const state=f.state(),io={...f.io,
   readConsent:async()=>{f.calls.push('read consent');return {kind:'read',policy:policy(true)};},
   payload:async()=>{f.calls.push('download');return {app:'unsigned'};},
   sign:async()=>f.calls.push('sign'),
  };
  await assert.rejects(deliverPublishedProduct(f.product,{},io),/Review the retained/);
  await assert.rejects(installProduct(f.product,'app',{operator:true,io}),/Review the retained/);
  assert.deepEqual(f.calls,[]);
  assert.deepEqual(f.state(),state);
 }
});

function adoptFixture(t,{after}={}){
 const f=renewalFixture(t,{expiresIn:7*86400000});
 const heldAttempt=join(f.product.home,'attempts','held'),before=join(heldAttempt,'install','saved-before');
 mkdirSync(join(before,'support'),{recursive:true});writeFileSync(join(before,'support','learning-v1.json'),'{"a":1}');
 const candidate={...f.renewed,version:'1.0.3',build:'3',installedURL:undefined};
 saveMaintenance({...f.initial,kind:'needs_review',attempt:heldAttempt,error:'install reply lost'},f.product.home);
 const io={...f.io,
  capture:async()=>{f.calls.push('capture');return {...candidate};},
  installedApp:async()=>{f.calls.push('identify');return {bundleIdentifier:f.product.bundle,bundleVersion:'3',version:'1.0.3',url:'new-url'};},
  reviewSnapshot:async base=>{
   f.calls.push('snapshot');const folder=join(base,'saved-after-review');
   mkdirSync(join(folder,'support'),{recursive:true});writeFileSync(join(folder,'support','learning-v1.json'),after??'{"a":1}');
   return {folder,hashes:{'support/learning-v1.json':treeHash(join(folder,'support'))===treeHash(join(before,'support'))?'same':'changed'},source:'fresh'};
  },
  savedHashes:()=>({'support/learning-v1.json':'same'}),
 };
 return {...f,io,candidate,heldAttempt};
}

test('adopt registers a held installation only after identity and saved-data checks',async t=>{
 const f=adoptFixture(t);
 const result=await adoptProduct(f.product,'signed',{io:f.io});
 assert.deepEqual(f.calls,['capture','identify','snapshot']);
 assert.equal(f.state().kind,'healthy');
 assert.equal(f.state().release.build,'3');assert.equal(f.state().release.installedURL,'new-url');
 assert.equal(result.verification.adopted,true);assert.equal(result.verification.heldAttempt,f.heldAttempt);
 assert.equal(result.verification.savedFiles,1);
 assert.equal((await renewProduct(f.product,{io:f.io})).kind,'healthy');
});

test('adopt refuses a healthy state, an older or unmatched release and changed saved data',async t=>{
 const healthy=renewalFixture(t);
 await assert.rejects(adoptProduct(healthy.product,'signed',{io:healthy.io}),/only to an installation held/);
 const older=adoptFixture(t);older.io.capture=async()=>({...older.candidate,version:'1.0.2',build:'2'});
 await assert.rejects(adoptProduct(older.product,'signed',{io:older.io}),/newer signed release/);
 const other=adoptFixture(t);other.io.installedApp=async()=>({bundleIdentifier:other.product.bundle,bundleVersion:'2',version:'1.0.2',url:'old-url'});
 await assert.rejects(adoptProduct(other.product,'signed',{io:other.io}),/Installed identity differs/);
 const changed=adoptFixture(t,{after:'{"a":2}'});
 await assert.rejects(adoptProduct(changed.product,'signed',{io:changed.io}),/Saved data changed/);
 for(const f of [older,other,changed])assert.equal(f.state().kind,'needs_review');
});

test('direct delivery and operator install save a preservation hold when OS readback fails',async t=>{
 for(const install of [
  (product,io)=>deliverPublishedProduct(product,{},io),
  (product,io)=>installProduct(product,'signed',{operator:true,io}),
 ]){
  const f=renewalFixture(t);
  const io={...f.io,
   readConsent:async()=>({kind:'read',policy:policy(true)}),
   payload:async()=>({manifest:{version:'1.0.3',build:'3'},app:'unsigned'}),
   sign:async()=>({app:'signed'}),
   install:async(_app,_release,_attempt,options)=>{
    await options.beforeInstall();
    assert.equal(f.state().kind,'installing');
    throw Error('Installed app readback differs');
   },
  };
  await assert.rejects(install(f.product,io),/readback differs/);
  const saved=f.state();
  assert.equal(saved.kind,'needs_review');assert.deepEqual(saved.release,f.release);
  assert.equal(saved.receipt,f.initial.receipt);assert.equal(saved.verification.savedFiles,5);
  await assert.rejects(install(f.product,io),/Review the retained/);
 }
});
