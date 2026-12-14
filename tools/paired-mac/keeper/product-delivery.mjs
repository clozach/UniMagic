import {compareRelease} from './release-version.mjs';
import {existsSync,mkdirSync,readdirSync} from 'node:fs';
import {join} from 'node:path';
import {randomUUID} from 'node:crypto';
import {requireProduct} from './products.mjs';
import {takeLock,readMaintenance,saveMaintenance,atomicJSON} from './state.mjs';
import {captureRelease,verifyRelease} from './artifact.mjs';
import {installedApp,savedHashes,snapshotSaved} from './device.mjs';
import {compareSavedData} from './saved-data.mjs';
import {signProduct,renewProductSigning} from './product-signing.mjs';
import {authenticatedPayload} from './authenticated-payload.mjs';
import {readUpdateConsent,requireUpdateAuthority} from './update-consent.mjs';
import {productRenewalDecision,saveProductRenewalFailure,clearProductAuthHold,requireNoPreservationHold,installProductWithPreservation} from './product-maintenance.mjs';

export async function withProductLock(product,operation,io={}){
 requireProduct(product);const lock=(io.lock??takeLock)(product.lockPath);if(!lock)throw Error('Another build, renewal or installation is active');
 try{
  const attempt=join(product.home,'attempts',randomUUID());mkdirSync(attempt,{recursive:true,mode:0o700});
  return await operation(attempt,{...io,product,onChild:lock.onChild});
 }finally{lock.release();}
}

export async function installProduct(product,app,{bootstrap=false,operator=false,io={}}={}){
 if(!bootstrap&&!operator)throw Error('Use the consent-gated published release delivery for automatic updates');
 return withProductLock(product,async(attempt,commandIO)=>{
  requireNoPreservationHold(readMaintenance(product.home));
  const current=await(io.installedApp??installedApp)(commandIO);
  if(bootstrap&&current)throw Error('Bootstrap requires an absent destination app');
  if(!bootstrap&&!current)throw Error('First installation requires explicit bootstrap');
  const release=await(io.capture??captureRelease)(app,{home:product.home,...commandIO});
  return installCaptured(product,release,attempt,{...commandIO,bootstrap,allowUpgrade:true});
 },io);
}

async function installCaptured(product,release,attempt,io){
 const previousRelease=readMaintenance(product.home).release;
 const verification=await installProductWithPreservation(product,release.app,release,attempt,{...io,previousRelease});
 release.installedAt=Date.now();release.installedURL=verification.installedURL;
 const receipt=join(attempt,'receipt.json');atomicJSON(receipt,{release,verification,finishedAt:Date.now()});
 saveMaintenance({kind:'healthy',release,verification,receipt,summary:product.name+' installed; preservation verified.'},product.home);
 return {release,verification,receipt};
}

async function reviewSnapshot(base,held,io){
 const retained=existsSync(base)?readdirSync(base).filter(name=>name.startsWith('saved-after')).sort()[0]:null;
 if(retained)return {folder:join(base,retained),hashes:savedHashes(join(base,retained)),source:'retained'};
 const folder=join(base,'saved-after-review-'+randomUUID());
 return {folder,hashes:await snapshotSaved(folder,{...io,snapshotRelease:held.release}),source:'fresh'};
}

export async function adoptProduct(product,app,{io={}}={}){
 return withProductLock(product,async(attempt,commandIO)=>{
  const held=readMaintenance(product.home);
  if(!['needs_review','installing'].includes(held.kind)||!held.attempt||!held.release)throw Error('Adopt applies only to an installation held for review');
  const release=await(io.capture??captureRelease)(app,{home:product.home,...commandIO});
  if(release.bundle!==held.release.bundle||compareRelease(release,held.release)<=0)throw Error('Adopt needs the newer signed release whose installation was held');
  const current=await(io.installedApp??installedApp)(commandIO);
  if(!current||current.bundleIdentifier!==release.bundle||current.bundleVersion!==release.build||current.version!==release.version||typeof current.url!=='string'||!current.url.trim())throw Error('Installed identity differs from the release to adopt');
  const base=join(held.attempt,'install'),beforeFolder=join(base,'saved-before');
  const before=(io.savedHashes??savedHashes)(beforeFolder);
  if(!Object.keys(before).length)throw Error('The held attempt has no pre-install snapshot to compare');
  const after=await(io.reviewSnapshot??reviewSnapshot)(base,held,commandIO);
  const savedData=compareSavedData(before,after.hashes,beforeFolder,after.folder);
  const verification={adopted:true,heldAttempt:held.attempt,heldError:held.error??null,reviewSnapshot:after.folder,reviewSnapshotSource:after.source,
   savedFiles:Object.keys(before).length,savedData,installedURL:current.url,verifiedAt:Date.now()};
  release.installedAt=Date.now();release.installedURL=current.url;
  const receipt=join(attempt,'receipt.json');atomicJSON(receipt,{release,verification,previousHash:held.release.hash,finishedAt:Date.now()});
  saveMaintenance({kind:'healthy',release,verification,receipt,summary:product.name+' installation adopted after review; preservation verified.'},product.home);
  return {release,verification,receipt};
 },io);
}

export async function deliverPublishedProduct(product,options,io={}){
 return withProductLock(product,async(attempt,commandIO)=>{
  requireNoPreservationHold(readMaintenance(product.home));
  const read=()=> (io.readConsent??readUpdateConsent)(product,join(attempt,'consent-'+randomUUID()),commandIO);
  const first=await read();requireUpdateAuthority(first);
  const payload=await(io.payload??authenticatedPayload)(product,{...options,workspace:join(attempt,'payload')},commandIO);
  const current=await(io.installedApp??installedApp)(commandIO);
  if(!current)throw Error('Automatic updates cannot bootstrap an uninstalled app');
  if(compareRelease(payload.manifest,current)<=0)return {kind:'current',build:current.bundleVersion};
  const signed=await(io.sign??signProduct)(product,payload.app,join(attempt,'signed'),commandIO);
  const release=await(io.capture??captureRelease)(signed.app,{home:product.home,...commandIO});
  const beforeInstall=async()=>{const fresh=await read();requireUpdateAuthority(fresh);if(fresh.policy.revision!==first.policy.revision)throw Error('Phone update choice changed during preparation; retry with fresh consent');};
  return installCaptured(product,release,attempt,{...commandIO,allowUpgrade:true,beforeInstall});
 },io);
}

export async function renewProduct(product,{force=false,io={}}={}){
 return withProductLock(product,async(attempt,commandIO)=>{
  const now=io.now??Date.now,saved=readMaintenance(product.home);
  const decision=productRenewalDecision(saved,now(),force);
  if(decision&&decision.kind!=='healthy')return decision;
  let phase='verify';
  try{
   const release=verifyRelease(saved.release);
   if(decision)return decision;
   phase='identify';
   const current=await(io.installedApp??installedApp)(commandIO);
   if(!current||current.bundleIdentifier!==release.bundle||current.bundleVersion!==release.build||current.version!==release.version||!release.installedURL||current.url!==release.installedURL)throw Error('Installed identity changed; renew only the registered frozen release');
   phase='signing';
   const signed=await(io.renewSigning??renewProductSigning)(product,release,join(attempt,'renewed'),commandIO);
   phase='capture';
   const captured=await(io.capture??captureRelease)(signed.app,{home:product.home,...commandIO});
   if(captured.bundle!==release.bundle||captured.build!==release.build||captured.version!==release.version)throw Error('Renewal changed frozen release identity');
   if(!Number.isFinite(captured.expiresAt)||captured.expiresAt<=Math.max(release.expiresAt,now()))throw Error('Renewal did not extend the registered signing expiry');
   const verification=await installProductWithPreservation(product,captured.app,release,attempt,commandIO);
   captured.installedAt=now();captured.installedURL=verification.installedURL;
   const receipt=join(attempt,'receipt.json');atomicJSON(receipt,{release:captured,verification,previousHash:release.hash,finishedAt:now()});
   saveMaintenance({kind:'healthy',release:captured,verification,receipt,summary:product.name+' frozen release renewed.'},product.home);
   return {kind:'renewed',release:captured,verification,receipt};
  }catch(error){
   const current=readMaintenance(product.home);
   if(current.kind==='installing'||current.kind==='needs_review')return productRenewalDecision(current,now(),force);
   return saveProductRenewalFailure(product,saved,error,{phase,attempt,now:now()});
  }
 },io);
}

export async function resumeProductAuth(product,io={}){
 return withProductLock(product,()=>clearProductAuthHold(product),io);
}
