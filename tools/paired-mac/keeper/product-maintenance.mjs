import {plan,describeExpiry,RETRY_RENEW_AFTER} from './decide.mjs';
import {readMaintenance,saveMaintenance} from './state.mjs';
import {installAndVerify} from './device.mjs';
import {join} from 'node:path';

const reviewHeld = kind => kind === 'needs_review' || kind === 'installing';
const reviewMessage = 'Review the retained frozen release and installation evidence before trying another installation.';
const authFailure = /No Accounts|authentication|sign[ -]in|session.*expir|account.*(?:missing|expired|invalid|unavailable)|credentials/i;

export function requireNoPreservationHold(state){
 if(reviewHeld(state.kind))throw Error(reviewMessage);
}

export async function installProductWithPreservation(product,app,release,attempt,io){
 const previous=readMaintenance(product.home);
 const intent={...previous,kind:'installing',attempt,retryAt:0,error:null,summary:'Installing the standalone release in place.'};
 let started=false;
 try{
  return await(io.install??installAndVerify)(app,release,join(attempt,'install'),{...io,beforeInstall:async()=>{
   await io.beforeInstall?.();
   saveMaintenance(intent,product.home);
   started=true;
  }});
 }catch(error){
  if(started)saveMaintenance({...intent,kind:'needs_review',error:String(error.message??error).slice(0,1200),
   summary:'Review the retained renewal and installation evidence.'},product.home);
  throw error;
 }
}

function expiry(state,now){
 const expiresAt=state.release?.expiresAt;
 if(!Number.isFinite(expiresAt))return {expiryStatus:'unknown'};
 return {expiresAt,expiryStatus:expiresAt<=now?'expired':'valid'};
}

export function productMaintenanceStatus(product,now=Date.now()){
 const state=readMaintenance(product.home),signing=expiry(state,now);
 const expired=state.kind==='healthy'&&signing.expiryStatus==='expired';
 const invalid=state.kind==='healthy'&&signing.expiryStatus==='unknown';
 if(expired)return {...state,...signing,kind:'expired',summary:product.name+' signing expiry was '+describeExpiry(signing.expiresAt,now)+'.'};
 if(invalid)return {...state,...signing,kind:'needs_review',summary:'The registered signing expiry is missing or invalid.'};
 return {...state,...signing};
}

function failure(kind,error,state,now){
 const signing=expiry(state,now);
 const expired=signing.expiryStatus==='expired';
 const prefix=expired?'Signing expiry was '+describeExpiry(signing.expiresAt,now)+'. ':'';
 return {kind,error:prefix+error,...signing,...(state.retryAt>now?{retryAt:state.retryAt}:{})};
}

export function productRenewalDecision(state,now,force){
 if(state.kind==='needs_auth')return failure('needs_auth','Sign in to the existing Apple Account in Xcode, then run resume-auth before retrying renewal.',state,now);
 if(reviewHeld(state.kind))return failure('needs_review',reviewMessage,state,now);
 if(state.release&&!Number.isFinite(state.release.expiresAt))return failure('needs_review','The registered signing expiry is missing or invalid.',state,now);
 const decision=plan(state,now,{force});
 if(decision==='unconfigured')return failure('unconfigured','Register a verified installed release before requesting renewal.',state,now);
 if(decision==='backoff')return failure('backoff',state.error??'Renewal will retry after its saved backoff.',state,now);
 if(decision==='healthy')return {kind:'healthy',expiresAt:state.release.expiresAt};
 return null;
}

export function saveProductRenewalFailure(product,state,error,{phase,attempt,now}){
 const detail=String(error.message??error).slice(0,1200);
 const auth=phase==='signing'&&authFailure.test([detail,error.stderr,error.stdout].join('\n'));
 const review=phase==='verify'||/Installed identity (?:changed|differs)|Saved data changed|Installed app readback differs/i.test(detail);
 const kind=auth?'needs_auth':review?'needs_review':'failed';
 const saved=saveMaintenance({...state,kind,error:detail,attempt,retryAt:kind==='failed'?now+RETRY_RENEW_AFTER:0,
  summary:auth?'Apple authentication is required.':review?'Review the retained renewal evidence.':'Renewal stopped; a retry is scheduled.'},product.home);
 return kind==='failed'?failure(kind,detail,saved,now):productRenewalDecision(saved,now,false);
}

export function clearProductAuthHold(product){
 const state=readMaintenance(product.home);
 if(state.kind!=='needs_auth')throw Error('No authentication hold');
 saveMaintenance({...state,kind:'retry_pending',retryAt:0,error:null,summary:'Authentication hold cleared by the operator; waiting for renewal.'},product.home);
 return {kind:'resumed',resumed:true};
}
