/* Run from the repository root with Node, then run tools/bake_arms.gd
   in Godot. Only the baked resource is used while playing. */
const fs = require("node:fs"), vm = require("node:vm"), os = require("node:os");
const read = f => fs.readFileSync("heraldry-studio/"+f,"utf8");
const manifest = f => JSON.parse(read("assets/"+f+".json"));
const ctx = vm.createContext({});
vm.runInContext(read("studio.js")+"\n"+read("advanced.js"),ctx);
vm.runInContext(read("tools/game-shapes.js"),ctx);
vm.runInContext(read("tools/game-patterns.js"),ctx);
const data=vm.runInContext(`({
  colors:TINCTURES,
  patterns:PATTERNS.map(([name,id])=>({name,id,svg:shieldSvg({pattern:id,color:'#808080',secondary:'#ffffff',stroke:'#000000'},'p')}))
})`,ctx);
data.patterns.push(...vm.runInContext("buildAdditionalGamePatterns()",ctx));
data.geometry=vm.runInContext("buildGameShapes()",ctx);
const placement=manifest("art-placement");
data.charges=[];
for(const file of ["catalog","charges-extra","charges-coverage","charges-ai","charges-reference","charges-medieval","charges-boreyko","charges-site","tops"]){
  for(const record of (file==="tops"?["crown","helm"].map(n=>({id:"studio-"+n,name:n[0].toUpperCase()+n.slice(1),category:"Top"})):manifest(file))){
    const {id,category,aiGenerated,aiAssisted,source,page,license,licenseUrl,attribution}=record;
    if(data.charges.some(a=>a.id===id))continue;
    ctx.art={placement:placement[id],pngBytes:new Uint8Array(fs.readFileSync("heraldry-studio/assets/art/"+id+".png"))};
    const box=vm.runInContext("artFit(art,0,0,160,160)",ctx);
    ctx.art=record;
    const name=vm.runInContext("artDisplayName(art)",ctx);
    const canonicalId=vm.runInContext("canonicalArtId(art.id)",ctx);
    const keywords=id==="latin-cross"?"plain christian cross latin cross passion cross":
      id==="boreyko"?"Borejko Boreiko Polish arms":undefined;
    data.charges.push({id,name,category,canonicalId,keywords,selectable:vm.runInContext("selectableArt(art)",ctx),
      aiGenerated:!!aiGenerated,aiAssisted:!!aiAssisted,source,page,license,licenseUrl,attribution,box});
  }
}
data.charges.sort((a,b)=>a.category.localeCompare(b.category)||a.name.localeCompare(b.name));
const scope=new Set(manifest("reference-scope"));
data.references=["international-presets","international-home-presets","international-studies"]
  .flatMap(manifest).filter(p=>scope.has(p.id))
  .map(p=>({...p,design:vm.runInContext("advPrepareReference(design)",Object.assign(ctx,{design:p.design}))}))
  .map(({id,name,source,image,design,notes,status})=>({id,name,source,image,design,notes,status}));
console.log(data.patterns.length,data.charges.length);
fs.writeFileSync(os.tmpdir()+"/abbey-catalog.json",JSON.stringify(data));
