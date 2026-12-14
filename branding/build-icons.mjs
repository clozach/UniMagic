import {execFileSync} from 'node:child_process';
import {mkdirSync,writeFileSync,cpSync,mkdtempSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {resolve,dirname,join} from 'node:path';
import {fileURLToPath} from 'node:url';
const root=resolve(dirname(fileURLToPath(import.meta.url)),'..'),source=join(root,'branding/AppIcon.png');
const scratch=mkdtempSync(join(tmpdir(),'unimagic-icons-')),set=join(scratch,'AppIcon.iconset');mkdirSync(set);
try{for(const size of [16,32,128,256,512])for(const scale of [1,2])execFileSync('sips',['-z',String(size*scale),String(size*scale),source,'--out',join(set,`icon_${size}x${size}${scale===2?'@2x':''}.png`)],{stdio:'ignore'});execFileSync('iconutil',['-c','icns',set,'-o',join(root,'branding/AppIcon.icns')]);
const assets=join(root,'ios/Resources/Assets.xcassets'),app=join(assets,'AppIcon.appiconset');mkdirSync(app,{recursive:true});execFileSync('sips',['-z','1024','1024',source,'--out',join(app,'AppIcon.png')],{stdio:'ignore'});writeFileSync(join(assets,'Contents.json'),JSON.stringify({info:{author:'xcode',version:1}}));writeFileSync(join(app,'Contents.json'),JSON.stringify({images:[{filename:'AppIcon.png',idiom:'universal',platform:'ios',size:'1024x1024'}],info:{author:'xcode',version:1}},null,2));cpSync(source,join(root,'src/hosts/picker/assets/unimagic-icon.png'));
}finally{rmSync(scratch,{recursive:true,force:true})}
