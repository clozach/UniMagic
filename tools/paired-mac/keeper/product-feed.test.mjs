import test from 'node:test';
import assert from 'node:assert/strict';
import {existsSync,mkdirSync,mkdtempSync,readFileSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {dirname,join} from 'node:path';
import {checkProductUpdates} from './product-feed.mjs';
import {UNIMAGIC_PRODUCT} from './products.mjs';
import {readMaintenance,saveMaintenance} from './state.mjs';
const uuid='00000000-0000-4000-8000-000000000001';
function fixture(on=false,request=null){
 const product={...UNIMAGIC_PRODUCT,home:mkdtempSync(join(tmpdir(),'um-feed-'))},effects=[],policy={schemaVersion:1,product:UNIMAGIC_PRODUCT.bundle,revision:uuid,automaticUpdates:on,manualCheckRequest:request};
 const io={lock:()=>({onChild(){},release(){effects.push('unlock');}}),readConsent:async()=>({kind:'read',policy}),githubRelease:async()=>{effects.push('feed');return{version:'1.0.0'};},installedApp:async()=>({bundleVersion:'1',version:'1.0.0'}),downloadRelease:async()=>{effects.push('download');return 'candidate';},payload:async()=>{effects.push('verify');return {manifest:{version:'1.0.0',build:'2'},app:'unsigned'};},sign:async()=>{effects.push('sign');return{app:'signed'};},capture:async()=>({app:'captured',build:'2'}),install:async(a,b,c,options)=>{await options.beforeInstall();effects.push('install');return{installedURL:'installed'};},writeStatus:async(a,b,status)=>effects.push(status.state)};
 return {product,io,effects,policy};
}
test('off and no fresh request makes zero GitHub/download/sign/install/status writes',async()=>{
 const f=fixture();assert.equal((await checkProductUpdates(f.product,{trustedMacApp:'trusted',io:f.io})).kind,'off');assert.deepEqual(f.effects,['unlock']);
});
test('fresh manual request discovers and verifies but cannot install while off; repeating it does no network',async()=>{
 const f=fixture(false,uuid);assert.equal((await checkProductUpdates(f.product,{trustedMacApp:'trusted',io:f.io})).kind,'available');assert.deepEqual(f.effects,['feed','download','verify','available','unlock']);f.effects.length=0;
 assert.equal((await checkProductUpdates(f.product,{trustedMacApp:'trusted',io:f.io})).kind,'off');assert.deepEqual(f.effects,['unlock']);
});
test('automatic on performs exact authenticated signing/install chain then reports status',async()=>{
 const f=fixture(true);assert.equal((await checkProductUpdates(f.product,{trustedMacApp:'trusted',io:f.io})).kind,'installed');assert.deepEqual(f.effects,['feed','download','verify','sign','install','installed','unlock']);
});
test('fresh off before install blocks feature mutation and writes error status',async()=>{
 const f=fixture(true);let reads=0;f.io.readConsent=async()=>({kind:'read',policy:{...f.policy,automaticUpdates:++reads<3}});
 const initial={kind:'healthy',release:{hash:'verified'},receipt:'retained'};
 saveMaintenance(initial,f.product.home);
 const state=join(f.product.home,'state.json'),before=readFileSync(state);
 assert.equal((await checkProductUpdates(f.product,{trustedMacApp:'trusted',io:f.io})).kind,'error');assert.ok(!f.effects.includes('install'));assert.ok(f.effects.includes('error'));
 assert.deepEqual(readFileSync(state),before);
});

test('scheduled and manual feature checks stop at a preservation hold before any device or network work',async t=>{
 for(const kind of ['needs_review','installing']){
  for(const manual of [false,true]){
   const f=fixture(true,uuid);
   t.after(()=>rmSync(f.product.home,{recursive:true,force:true}));
   saveMaintenance({kind,release:{hash:'last-verified'},receipt:'retained'},f.product.home);
   const state=join(f.product.home,'state.json'),before=readFileSync(state);
   f.io.readConsent=async()=>{f.effects.push('read consent');return {kind:'read',policy:f.policy};};
   f.io.installedApp=async()=>{f.effects.push('read device');return null;};
   await assert.rejects(checkProductUpdates(f.product,{trustedMacApp:'trusted',manual,io:f.io}),/Review the retained/);
   assert.deepEqual(f.effects,['unlock']);
   assert.deepEqual(readFileSync(state),before);
   assert.equal(existsSync(join(f.product.home,'feed-state.json')),false);
  }
 }
});

test('feature install readback failure and receipt-write failure both retain the last verified release',async t=>{
 for(const expected of ['needs_review','installing']){
  const f=fixture(true);
  t.after(()=>rmSync(f.product.home,{recursive:true,force:true}));
  const release={hash:'last-verified'};
  saveMaintenance({kind:'healthy',release,receipt:'retained'},f.product.home);
  f.io.install=async(_app,_release,attempt,io)=>{
   await io.beforeInstall();
   assert.equal(readMaintenance(f.product.home).kind,'installing');
   if(expected==='needs_review')throw Error('Installed app readback differs');
   mkdirSync(join(dirname(attempt),'receipt.json'));
   return {installedURL:'verified-new-url'};
  };
  assert.equal((await checkProductUpdates(f.product,{io:f.io})).kind,'error');
  const saved=readMaintenance(f.product.home);
  assert.equal(saved.kind,expected);assert.deepEqual(saved.release,release);assert.equal(saved.receipt,'retained');
  await assert.rejects(checkProductUpdates(f.product,{io:f.io}),/Review the retained/);
 }
});

test('the paired Mac reads stable releases independently of the legacy Latest tag', async()=>{
 const {githubRelease,officialStableRelease}=await import('./product-feed.mjs');
 function row(version){
  const name=`UniMagic-${version}-macOS-arm64.zip`,url=`https://github.com/clozach/UniMagic/releases/download/v${version}/${name}`;
  return {tag_name:'v'+version,draft:false,prerelease:false,assets:[{name,state:'uploaded',size:123,browser_download_url:url}]};
 }
 const fixture=[row('1.0.3'), {...row('1.5.0'),draft:true},row('1.0.10'), {...row('2.0.0'),prerelease:true},row('1.0.9'),{...row('3.0.0'),assets:[]}];
 const result=await githubRelease({fetch:async url=>{assert.equal(url,'https://api.github.com/repos/clozach/UniMagic/releases?per_page=12');return Response.json(fixture)}});
 assert.equal(result.version,'1.0.10');
 const corrupt=row('1.1.0');corrupt.assets[0].browser_download_url='https://untrusted.invalid/a.zip';
 assert.throws(()=>officialStableRelease([corrupt]),/Invalid/);
 assert.throws(()=>officialStableRelease(Array(13).fill(row('1.0.1'))),/oversized/);
 assert.throws(()=>officialStableRelease([{...row('1.0.4'),prerelease:true}]),/No stable/);
 await assert.rejects(githubRelease({fetch:async()=>new Response(' '.repeat(1024*1024+1))}),/size limit/);
});
