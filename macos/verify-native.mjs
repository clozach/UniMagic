#!/usr/bin/env node
import {mkdtempSync,mkdirSync,symlinkSync,writeFileSync,readdirSync,rmSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import {tmpdir} from 'node:os';
import {join,resolve} from 'node:path';
const dir=mkdtempSync(join(tmpdir(),'unimagic-native-model-'));
try {
 const app=join(dir,'Checks.app'),contents=join(app,'Contents'),bin=join(contents,'MacOS');mkdirSync(bin,{recursive:true});
 const resources=join(contents,'Resources');mkdirSync(join(resources,'paired-mac/keeper'),{recursive:true});
 for(const name of ['node','bridge.cjs'])symlinkSync(resolve('macos/build/UniMagic.app/Contents/Resources',name),join(resources,name));
 writeFileSync(join(resources,'paired-mac/keeper/product-cli.mjs'),`import fs from 'node:fs';
const command=process.argv[2];fs.appendFileSync(process.env.UNIMAGIC_LIBRARY+'/calls.jsonl',JSON.stringify({command,forced:process.argv.includes('--force')})+'\\n');
console.log(JSON.stringify({kind:'healthy',expiresAt:Date.now()+604800000}));`);
 writeFileSync(join(contents,'Info.plist'),'<?xml version="1.0"?><plist version="1.0"><dict><key>CFBundleExecutable</key><string>Checks</string><key>CFBundleIdentifier</key><string>com.clozach.unimagic.fixture</string></dict></plist>');
 const sources=['Bridge.swift','SettingsModel.swift','PickerProcess.swift','DesktopPaste.swift','LoginItem.swift','ReleaseSettings.swift','PhoneSigningService.swift','KeeperCommand.swift','PublishButton.swift','SettingsDesign.swift','SettingsFixtures.swift','tests/ModelChecks.swift'].map(p=>'macos/'+p);
 execFileSync('swiftc',['-O','-parse-as-library',...sources,...readdirSync('release-kit').filter(p=>p.endsWith('.swift')).map(p=>'release-kit/'+p),'-o',join(bin,'Checks'),'-framework','AppKit','-framework','SwiftUI','-framework','Security','-framework','ServiceManagement'],{stdio:'inherit'});
 const repetitions=Number(process.env.UNIMAGIC_NATIVE_REPEAT??1);if(!Number.isInteger(repetitions)||repetitions<1||repetitions>50)throw new Error('UNIMAGIC_NATIVE_REPEAT must be1–50');
 for(let iteration=0;iteration<repetitions;iteration++){
  console.log(`Native model check ${iteration+1}/${repetitions}`);
  execFileSync(join(bin,'Checks'),[],{env:{...process.env,UNIMAGIC_FIXTURE:'1',UNIMAGIC_LIBRARY:join(dir,'library-'+iteration)},stdio:'inherit',timeout:20000});
 }
 const settings=(name,extra)=>execFileSync(resolve('macos/build/UniMagic.app/Contents/MacOS/UniMagic'),[],{env:{...process.env,UNIMAGIC_FIXTURE:'1',UNIMAGIC_CAPTURE_SETTINGS:'1',UNIMAGIC_LIBRARY:join(dir,'window-'+name),UNIMAGIC_CAPTURE:join(dir,name+'.png'),...extra},stdio:'inherit',timeout:30000});
 settings('plain',{UNIMAGIC_CHECK_PUBLISH:'hidden',UNIMAGIC_CHECK_TABS:'1'});
 settings('publish',{UNIMAGIC_FIXTURE_PUBLISH:'bright',UNIMAGIC_CHECK_PUBLISH:'bright'});
 settings('publishing',{UNIMAGIC_FIXTURE_PUBLISH:'progress',UNIMAGIC_CHECK_PUBLISH:'bright',UNIMAGIC_CAPTURE_SETTINGS_CATEGORIES:'1'});
 console.log('Native settings window checks passed: no Publish button in a copy that does not publish; shown pink, alone and clickable in the top-right corner on both tabs when a release is on offer; a press on a tab in the title-bar strip opens it; ⇧⌘P presses the button only when it can be pressed; ⌘1, ⌘2 and ⌘F move between tabs and Esc closes the window.');
} finally {rmSync(dir,{recursive:true,force:true});}
