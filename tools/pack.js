// Packs src/ into one .rbxmx (Folder "Phase3Sync" with Shared/Server/Client script copies) for Open Cloud upload.
const fs=require('fs'),path=require('path');
const src=path.join(__dirname,'..','src');
const groups={Shared:'ReplicatedStorage/Shared',Server:'ServerScriptService/Server',Client:'StarterPlayer/StarterPlayerScripts'};
let ref=0;const item=(cls,name,body)=>`<Item class="${cls}" referent="RBX${ref++}"><Properties><string name="Name">${name}</string>${body||''}</Properties>`;
let x='<roblox version="4">'+item('Folder','Phase3Sync');
for(const [g,dir] of Object.entries(groups)){x+=item('Folder',g);
 for(const f of fs.readdirSync(path.join(src,dir))){const s=fs.readFileSync(path.join(src,dir,f),'utf8');
  const cls=f.endsWith('.server.lua')?'Script':f.endsWith('.client.lua')?'LocalScript':'ModuleScript';
  const name=f.replace(/(\.server|\.client)?\.lua$/,'');
  x+=item(cls,name,`<ProtectedString name="Source"><![CDATA[${s.split(']]>').join(']]]]><![CDATA[>')}]]></ProtectedString>`)+'</Item>';}
 x+='</Item>';}
x+='</Item></roblox>';fs.writeFileSync(process.argv[2],x);console.log(x.length);
