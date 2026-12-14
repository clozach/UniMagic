import test from 'node:test';
import assert from 'node:assert/strict';
import {existsSync,mkdtempSync,readFileSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {requestProductProfiles} from './product-provision.mjs';
import {UNIMAGIC_PRODUCT} from './products.mjs';

function workspace(t){
 const home=mkdtempSync(join(tmpdir(),'unimagic-provision-test-'));
 t.after(()=>rmSync(home,{recursive:true,force:true}));
 return join(home,'request');
}

test('profile provisioning registers only the selected paired iPhone with Xcode',async t=>{
 const path=workspace(t),phone='00008140-000000000000000000000001',commands=[];
 const io={
  resolvePhone:async options=>{assert.equal(options.product,UNIMAGIC_PRODUCT);return phone;},
  run:async (command,args,options)=>{commands.push({command,args,options});return {stdout:''};},
 };
 await requestProductProfiles(UNIMAGIC_PRODUCT,path,io);
 assert.deepEqual(commands.map(({command})=>command),['/usr/bin/plutil','/opt/homebrew/bin/xcodegen','/usr/bin/xcodebuild']);
 assert.deepEqual(commands[2].args,[
  '-project','ProductProfiles.xcodeproj','-scheme','App','-destination','platform=iOS,id='+phone,
  '-derivedDataPath',join(path,'DerivedData'),'-allowProvisioningUpdates','-allowProvisioningDeviceRegistration','build',
 ]);
 assert.equal(commands[2].options.cwd,path);
 const project=readFileSync(join(path,'project.yml'),'utf8');
 for(const target of UNIMAGIC_PRODUCT.targets)assert.ok(project.includes('PRODUCT_BUNDLE_IDENTIFIER: '+UNIMAGIC_PRODUCT.bundle+target.suffix+'\n'));
 assert.deepEqual(JSON.parse(readFileSync(join(path,'visibility.plist'),'utf8')),{'com.apple.security.application-groups':[UNIMAGIC_PRODUCT.appGroup]});
});

test('missing or unavailable paired iPhone stops before provisioning invokes Xcode',async t=>{
 for(const resolvePhone of [async()=>null,async()=>{throw Error('Select one paired iPhone');}]){
  const path=workspace(t),commands=[];
  await assert.rejects(requestProductProfiles(UNIMAGIC_PRODUCT,path,{
   resolvePhone,run:async command=>commands.push(command),
  }),/paired iPhone/);
  assert.deepEqual(commands,[]);
  assert.equal(existsSync(path),false);
 }
});
