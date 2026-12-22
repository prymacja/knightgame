const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.resolve(__dirname, '..');
const read = (file) => fs.readFileSync(path.join(root, file), 'utf8');
const manifests = ['catalog','charges-extra','charges-coverage','charges-ai','charges-reference','charges-medieval','charges-boreyko','charges-site'];
const records = (name) => JSON.parse(read('assets/' + name + '.json').replace(/^\uFEFF/, ''));
const extra = records('charges-extra');
const coverage = records('charges-coverage');
const placements = records('art-placement');
const artwork = manifests.flatMap(records).filter((a) => a.category !== 'Top').map((a) => ({
  ...a, placement: placements[a.id], pngBytes: new Uint8Array(fs.readFileSync(path.join(root, 'assets/art/' + a.id + '.png')))
}));

function studio() {
  const context = vm.createContext({document: {addEventListener() {}}, console, artwork, btoa});
  vm.runInContext(read('studio.js'), context);
  vm.runInContext(read('advanced.js'), context);
  vm.runInContext(read('advanced-ui.js'), context);
  vm.runInContext(read('builder.js').replace(/\bboot\(\);\s*$/, ''), context);
  vm.runInContext('artMap = new Map(artwork.map(a => [a.id, a]))', context);
  return (expression) => vm.runInContext(expression, context);
}

function chunks(bytes) {
  const b = Buffer.from(bytes), out = [];
  for (let p = 8; p + 12 <= b.length;) {
    const length = b.readUInt32BE(p), type = b.toString('ascii', p + 4, p + 8);
    assert.ok(p + length + 12 <= b.length, 'invalid PNG chunk');
    out.push({type, data: b.subarray(p + 8, p + 8 + length), crc: b.readUInt32BE(p + 8 + length), start:p+4, end:p+8+length});
    p += length + 12;
  }
  return out;
}
function crc32(bytes) {
  let crc = 0xffffffff;
  for (const byte of bytes) {
    crc ^= byte;
    for (let j = 0; j < 8; j++) crc = (crc >>> 1) ^ ((crc & 1) ? 0xedb88320 : 0);
  }
  return (crc ^ 0xffffffff) >>> 0;
}
function urlPng(url) {
  assert.match(url, /^data:image\/png;base64,/);
  return Buffer.from(url.split(',')[1], 'base64');
}
function palette(bytes) {
  return chunks(bytes).find((c) => c.type === 'PLTE').data;
}
function hasRgb(p, rgb) {
  for (let i=0; i<p.length; i+=3) if (rgb.every((v,j) => p[i+j]===v)) return true;
  return false;
}

test('charge thumbnails use the selected tincture and outline', () => {
  const run = studio();
  const png = urlPng(run("artUrl('lion-1', '#123456', '#234567')"));
  assert.ok(hasRgb(palette(png), [0x12,0x34,0x56]));
  assert.ok(hasRgb(palette(png), [0x23,0x45,0x67]));
  assert.match(run("artThumb(artMap.get('lion-1'))"), /data:image\/png;base64/);
  const plte=chunks(png).find((c) => c.type==='PLTE');
  assert.equal(crc32(png.subarray(plte.start,plte.end)), plte.crc);
});

test('pattern and charge flips are independent and included in composition', () => {
  const run = studio();
  run("state.pattern = 'bend'; state.flipPattern = true; state.flipCharge = true");
  const svg = run('composition()');
  assert.match(svg, /translate\(100 0\) scale\(-1 1\)/);
  assert.match(svg, /translate\(600 0\) scale\(-1 1\)/);
  run('state.flipPattern = false');
  assert.doesNotMatch(run('composition()'), /translate\(100 0\) scale\(-1 1\)/);
  assert.match(run('composition()'), /translate\(600 0\) scale\(-1 1\)/);
});

test('historical selection hides excluded artwork while retaining legacy rendering', () => {
  const run=studio();
  for (const id of ['yin-yang','ugandan-shield-emblem','roman-letters-spqr']) {
    assert.equal(run(`selectableArt(artMap.get('${id}'))`),false,id);
  }
  const {groups}=JSON.parse(fs.readFileSync(require('node:path').join(__dirname,'../reviews/charge-choices.json'),'utf8'));
  for(const {options,keep} of groups) for(const id of options)
    assert.equal(run(`selectableArt(artMap.get('${id}'))`),keep.includes(id),id);
  assert.equal(run("selectableArt(artMap.get('coverage-helm-affronty-1'))"),true);
  assert.ok(urlPng(run("artUrl('roman-letters-spqr', '#123456', '#234567')")).length>0);
});

test('repeated vertical charges use the available width', () => {
  const run=studio();
  const boxes=JSON.parse(run("JSON.stringify(advChargeBoxes({art:'lion-passant-1',count:3,layout:'pale'}))"));
  assert.equal(boxes.length,3);
  assert.ok(boxes.every(b => b[2]>=70 && b[3]<40));
  assert.ok(boxes[0][1]<boxes[1][1] && boxes[1][1]<boxes[2][1]);
  assert.equal(JSON.parse(run("JSON.stringify(advChargeBoxes({art:'roundel',count:6,layout:'center'}))")).length,6);
});

test('curated reference designs exclude removed artwork and retain source links', () => {
  const run=studio();
  const scope=new Set(records('reference-scope'));
  const rows=['international-presets','international-home-presets','international-studies'].flatMap(records)
    .filter(p=>scope.has(p.id));
  assert.equal(rows.length,scope.size);
  assert.ok(rows.length>400);
  function check(design,id) {
      if (design.field.charge) assert.equal(run(`!!artMap.get(${JSON.stringify(design.field.charge)}) && !OUT_OF_SCOPE_ART.has(${JSON.stringify(design.field.charge)})`),true,id);
    for (const part of design.field.parts||[]) check(part,id);
    for (const layer of design.layers||[]) {
      assert.notEqual(layer.type,'lettering',id);
        if (layer.type==='charges') assert.equal(run(`!!artMap.get(${JSON.stringify(layer.art)}) && !OUT_OF_SCOPE_ART.has(${JSON.stringify(layer.art)})`),true,id+': '+layer.art);
      if (layer.type==='escutcheon') check(layer.design,id);
    }
  }
  for (const row of rows) {
    assert.match(row.source,/^https:\/\/www\.internationalheraldry\.com\//,row.id);
    check(row.design,row.id);
  }
});

test('optical fitting keeps artwork within its box and raises the default charge', () => {
  const run=studio();
  for (const art of artwork) {
    assert.ok(art.placement, art.id);
    const [x,y,w,h]=JSON.parse(run(`JSON.stringify(artFit(artMap.get('${art.id}'),10,20,80,90))`));
    assert.ok(x>=10-1e-8 && y>=20-1e-8 && x+w<=90+1e-8 && y+h<=110+1e-8, art.id);
    assert.ok(Math.abs(w/h-art.placement.width/art.placement.height)<1e-8, art.id);
  }
  const box=JSON.parse(run("JSON.stringify(advChargeBoxes({art:'lion-1',count:1})[0])"));
  const spqr=JSON.parse(run("JSON.stringify(advChargeBoxes({art:'roman-letters-spqr',count:1})[0])"));
  assert.ok(Math.abs((box[1]+box[3]/2)/130-.44)<1e-8);
  assert.ok(Math.abs((spqr[1]+spqr[3]/2)/130-.35)<1e-8);
});

test('lettering and inner shields retain their independent flips', () => {
  const run=studio();
  const design=JSON.parse(run(`JSON.stringify(advNormalize({
    field:{kind:'solid',colors:['argent']},
    layers:[
      {type:'lettering',text:'SPQR',flip:true},
      {type:'escutcheon',flip:true,design:{field:{kind:'solid',colors:['gules']},layers:[]}}
    ]
  }))`));
  assert.equal(design.layers[0].flip,true);
  assert.equal(design.layers[1].flip,true);
  const svg=run(`renderAdvanced(${JSON.stringify(design)})`);
  assert.equal((svg.match(/scale\(-1 1\)/g)||[]).length,2);
  assert.match(svg,/SPQR/);
});

test('legacy projects retain supported choices and ignore removed slots', () => {
  const run = studio();
  const project = JSON.parse(run(`JSON.stringify(normalizeProject({
    version: 2, pattern: 'bend', charge: 'lion-1', ornament: 'studio-crown',
    supporter: 'wolf-rampant-1', motto: 'Test', flipCharge: true,
    colors: {field: '#123456', ornament: '#abcdef'}
  }))`));
  assert.equal(project.pattern, 'bend');
  assert.equal(project.charge, 'lion-1');
  assert.equal(project.colors.field, '#123456');
  assert.equal(project.flipCharge, true);
  assert.equal(project.flipPattern, false);
  for (const key of ['ornament', 'supporter', 'motto']) {
    assert.equal(key in project, false);
    assert.equal(key in project.colors, false);
  }
});

test('artwork is high-resolution indexed PNG with unique IDs and provenance', () => {
  assert.equal(new Set(artwork.map((a) => a.id)).size, artwork.length);
  for (const a of artwork) {
    const b=Buffer.from(a.pngBytes);
    assert.equal(b.toString('hex',0,8),'89504e470d0a1a0a',a.id);
    assert.equal(b[25],3,a.id);
    assert.equal(Math.max(b.readUInt32BE(16),b.readUInt32BE(20)),1536,a.id);
    const cs=chunks(b), plte=cs.find((c) => c.type==='PLTE');
    assert.ok(plte && cs.some((c) => c.type==='tRNS'),a.id);
    assert.equal(crc32(b.subarray(plte.start,plte.end)),plte.crc,a.id);
    assert.ok(a.attribution && a.source && a.page,a.id);
  }
  assert.ok(artwork.find((a) => a.id==='coverage-moors-head-couped-1').source.startsWith('https://heraldicart.org/'));
  assert.equal(artwork.find((a) => a.id==='coverage-moors-head-couped-1').aiAssisted,undefined);
  assert.ok(artwork.some((a) => a.id==='latin-cross'));
});

test('AI provenance is visible in the library and exported credits', () => {
  const run=studio();
  assert.match(run("artThumb(artMap.get('roman-letters-spqr'))"), /AI<\/span>/);
  run("state.charge='roman-letters-spqr'");
  assert.match(run('creditText()'), /AI-generated artwork/);
  run("state.charge='coverage-moors-head-couped-1'");
  assert.doesNotMatch(run('creditText()'), /AI-assisted adaptation/);
  for (const id of ['yin-yang','roman-letters-spqr','ugandan-shield-emblem','maple-leaves-conjoined',
      'reference-maple-leaf','coverage-icicle']) {
    assert.equal(run(`selectableArt(artMap.get('${id}'))`),false,id);
  }
  assert.equal(run("selectableArt(artMap.get('latin-cross'))"),true);
  assert.equal(run("selectableArt(artMap.get('reference-fasces'))"),true);
  assert.equal(run("selectableArt(artMap.get('boreyko'))"),true);
  assert.equal(run("artDisplayName(artMap.get('latin-cross'))"),'Christian cross (Latin)');
  assert.equal(run("selectableArt(artMap.get('castle-3'))"),false);
  assert.equal(run("selectableArt(artMap.get('extra-castle-14'))"),true);
  assert.deepEqual(artwork.filter(a => (a.aiGenerated || a.aiAssisted) &&
    run(`selectableArt(artMap.get('${a.id}'))`)).map(a => a.id),[]);
});

test('credits preserve source licenses and flag noncommercial artwork', () => {
  const run = studio();
  run("state.charge = 'dragon-7'");
  const credits = JSON.parse(run('JSON.stringify(selectedCredits())'));
  assert.match(credits[0].license, /BY-NC-SA/);
  assert.match(credits[0].licenseUrl, /by-nc-sa/);
  run(`state.charge = '${extra[0].id}'`);
  assert.equal(JSON.parse(run('JSON.stringify(selectedCredits())'))[0].license, extra[0].license);
});

test('quarterly fields and counterchanging use a checkerboard', () => {
  const run = studio();
  assert.equal(run("JSON.stringify([0,1,2,3].map(i=>advRegionIndex('quarterly',i,4)))"), '[0,1,1,0]');
  assert.equal(run("JSON.stringify([0,1,2,3,4,5].map(i=>advRegionIndex('quarterly',i,6)))"), '[0,1,0,1,0,1]');
  const svg = run(`renderAdvanced(advNormalize({
    field:{kind:'quarterly',colors:['argent','gules']},
    layers:[{type:'charges',art:'roundel',count:1,counterchanged:true}]
  }))`);
  assert.match(svg, /fill="#bb202d"/);
  assert.match(svg, /mask id="advanced-counter-0"/);
  assert.doesNotMatch(svg, /NaN|undefined/);
});

test('dark charges retain visible internal detail', () => {
  const run=studio(), p=palette(urlPng(run("artUrl('lion-1', '#101010', '#101010')")));
  assert.ok(hasRgb(p,[16,16,16]));
  assert.ok(hasRgb(p,[166,166,160]));
});

test('vair uses separate tiles and distinguishes its variants', () => {
  const run=studio();
  const vair=run("vairSvg('#123456')");
  assert.match(vair, /<polygon/);
  assert.doesNotMatch(vair, /stroke=/);
  assert.notEqual(vair,run("vairSvg('#123456','countervair')"));
  assert.notEqual(run("vairSvg('#123456','potent')"),vair);
  assert.notEqual(run("vairSvg('#123456','counterpotent')"),run("vairSvg('#123456','potent')"));
});

test('repeated charges share artwork and retain stretch and tressures', () => {
  const run = studio();
  const svg = run(`renderAdvanced(advNormalize({
    field:{kind:'solid',colors:['or']},
    layers:[
      {type:'ordinary',kind:'double-tressure-flory',color:'gules'},
      {type:'charges',art:'roundel',count:3,layout:'2-1',color:'gules',stretch:true}
    ]
  }))`);
  assert.match(svg, /preserveAspectRatio="none"/);
  assert.equal((svg.match(/<use href="#advanced-charge-1-image"/g) || []).length, 3);
  assert.equal((svg.match(/<image id="advanced-charge-1-image"/g) || []).length, 1);
  assert.match(svg, /stroke="#bb202d"/);
  assert.doesNotMatch(svg, /NaN|undefined/);
});

test('nested fields, layers, flips and source information survive a project round trip', () => {
  const run = studio();
  const result = JSON.parse(run(`JSON.stringify(normalizeProject({
    ...starter(), reference:{id:'sample',source:'https://www.internationalheraldry.com/examples.htm',status:'needs-review',notes:'Check placement'},
    advanced:{field:{kind:'quarterly',colors:['argent','gules'],parts:[
      {field:{kind:'solid',colors:['or']},layers:[{type:'charges',art:'roundel',color:'sable',count:3,layout:'2-1',rotate:90,flip:true}]},
      {field:{kind:'solid',colors:['azure']},layers:[]}
    ]},layers:[
      {type:'ordinary',kind:'bend',color:'vert',line:'wavy',cotise:'or'},
      {type:'escutcheon',box:[30,40,40,50],design:{field:{kind:'semy',colors:['argent','gules'],charge:'roundel'},layers:[]}}
    ]}
  }))`));
  assert.equal(result.reference.status, 'needs-review');
  assert.equal(result.advanced.field.parts[0].layers[0].rotate, 90);
  assert.equal(result.advanced.field.parts[0].layers[0].flip, true);
  assert.equal(result.advanced.layers[0].cotise, '#f1c400');
  assert.equal(result.advanced.layers[1].design.field.count, 20);
  assert.match(run(`renderAdvanced(advNormalize(${JSON.stringify(result.advanced)}))`), /clipPath/);
});

test('reference designs use supported fields, layouts and local artwork', () => {
  const run = studio();
  const supported = JSON.parse(run('JSON.stringify({fields:ADV_FIELDS,ordinaries:ADV_ORDINARIES,layouts:ADV_LAYOUTS,lines:ADV_LINES,art:[...artMap.keys()]})'));
  const art = new Set(supported.art);
  const manifests = ['assets/international-presets.json', 'assets/international-home-presets.json', 'assets/international-studies.json'];
  const ids = new Set();
  function checkDesign(design, id) {
    assert.ok(supported.fields.includes(design.field.kind), id + ': field ' + design.field.kind);
    if (design.field.line) assert.ok(supported.lines.includes(design.field.line), id + ': field line');
    if (design.field.charge) assert.ok(art.has(design.field.charge), id + ': field charge ' + design.field.charge);
    for (const part of design.field.parts || []) checkDesign(part, id);
    for (const layer of design.layers || []) {
      if (layer.type === 'ordinary') assert.ok(supported.ordinaries.includes(layer.kind), id + ': ordinary ' + layer.kind);
      else if (layer.type === 'charges') {
        assert.ok(art.has(layer.art), id + ': artwork ' + layer.art);
        if (layer.layout) assert.ok(supported.layouts.includes(layer.layout), id + ': layout ' + layer.layout);
      } else if (layer.type === 'lettering') assert.match(layer.text,/^[A-Z0-9]{1,6}$/,id);
      else if (layer.type === 'escutcheon') checkDesign(layer.design, id);
      else assert.fail(id + ': layer type ' + layer.type);
    }
  }
  for (const file of manifests) {
    for (const preset of JSON.parse(read(file))) {
      assert.ok(!ids.has(preset.id), 'duplicate reference ' + preset.id); ids.add(preset.id);
      assert.match(preset.source, /^https:\/\/www\.internationalheraldry\.com\//, preset.id);
      if (preset.design) checkDesign(preset.design, preset.id);
      else assert.notEqual(preset.status, 'ready', preset.id);
    }
  }
  assert.ok(ids.size > 100);
});

test('all reference designs render and round-trip without broken SVG references', () => {
  const run = studio();
  const designs = ['international-presets', 'international-home-presets', 'international-studies']
    .flatMap((file) => JSON.parse(read('assets/' + file + '.json')))
    .filter((preset) => preset.design);
  const problems = JSON.parse(run(`JSON.stringify((() => {
    const problems=[];
    for (const p of ${JSON.stringify(designs)}) {
      try {
        const d=advNormalize(p.design);
        const copy=advNormalize(JSON.parse(JSON.stringify(d)));
        if (JSON.stringify(d)!==JSON.stringify(copy)) problems.push(p.id+': round trip');
        const svg=renderAdvanced(d);
        if (/NaN|undefined/.test(svg.replace(/data:image[/]png;base64,[a-z0-9+/=]+/gi,''))) problems.push(p.id+': invalid number');
        const ids=[...svg.matchAll(/\\bid="([^"]+)"/g)].map(m=>m[1]);
        const unique=new Set(ids);
        if (unique.size!==ids.length) problems.push(p.id+': duplicate SVG ID');
        for (const m of svg.matchAll(/(?:href="#|url\\(#)([a-z0-9-]+)/gi)) {
          if (!unique.has(m[1])) problems.push(p.id+': missing '+m[1]);
        }
      } catch (error) { problems.push(p.id+': '+error.message); }
    }
    return problems;
  })())`));
  assert.deepEqual(problems, []);
});

test('the charge outline does not draw an editable heater rim', () => {
  const run=studio();
  run("state.pattern='bend';state.charge='';state.colors.outline='#12f4fe'");
  const pattern=run('composition()');
  run("state.colors.outline='#f024e0'");
  assert.equal(run('composition()'),pattern,'changing outline must not recolor a bare patterned field');
  run("state.advanced={field:{kind:'per-pale',colors:['azure','gules']},layers:[]}");
  const advanced=run('composition()');
  run("state.colors.outline='#12f4fe'");
  assert.equal(run('composition()'),advanced,'advanced fields must not include an outline stroke');
  run("state.advanced=null;state.charge='lion-1'");
  const charged=run('composition()');
  run("state.colors.outline='#f024e0'");
  assert.notEqual(run('composition()'),charged,'charge linework must remain editable');
  assert.doesNotMatch(run('composition()'),/stroke="#f024e0"/,'no separate editable shield stroke');
});
