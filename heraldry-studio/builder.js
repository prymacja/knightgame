'use strict';

// Each choice replaces a single slot. Geometry is derived entirely from the
// chosen slots, so projects cannot contain manually positioned objects.
const SLOTS = {
  Pattern: [['All','layers'],['Ordinaries','cross'],['Divisions','shield'],['Repeats','template']],
  'Main charge': [['Animals','animal'],['Objects','object'],['Plants','plant'],['Symbols','cross']],
  Colors: [['Tinctures','palette'],['Palettes','layers']],
  Composition: [],
  'Reference designs': [],
  Templates: [['Classic','template'],['Fantasy','crown']],
  'Medieval archive': [['Charges','animal'],['Ordinaries','cross'],['Divisions','shield'],['Patterns','template'],['Tinctures','palette']],
  Settings: [],
  'How-to': []
};
const SECTION_ICONS = {
  Shield:'shield',Pattern:'layers','Main charge':'animal',Colors:'palette',Templates:'template',
  'Medieval archive':'book',Composition:'layers','Reference designs':'book',Settings:'settings','How-to':'help'
};
const PATTERN_GROUPS = {
  Ordinaries:['pale','fess','bend','cross','saltire','chevron','pile','chief','bordure','canton','flaunches','sinister'],
  Divisions:['perpale','perfess','quarterly','gyronny','persaltire'],
  Repeats:['chequy','barry','lozengy','paly','bendy','semy','ermine','vair','countervair',
    'potent','counterpotent','barry-bendy','paly-bendy','papellony','plumetty','fretty','masoned']
};
const PALETTES = [
  ['Traditional','#f1c400','#bb202d','#28642f'],
  ['Royal','#11488f','#f1c400','#e9e9e5'],
  ['Forest','#28642f','#e9e9e5','#f1c400'],
  ['Imperial','#713d80','#f1c400','#e9e9e5'],
  ['Crimson','#bb202d','#e9e9e5','#f1c400']
];
const COLOR_SLOTS = [
  ['field','Field'],['pattern','Pattern'],['charge','Main charge'],['outline','Outline']
];
const TEMPLATES = [
  {name:'Red lion',kind:'Classic',pattern:'plain',charge:'coverage-lion-2',field:'#f1c400',ink:'#bb202d'},
  {name:'Silver eagle',kind:'Classic',pattern:'plain',charge:'eagle-1',field:'#11488f',ink:'#e9e9e5'},
  {name:'Cross and rose',kind:'Classic',pattern:'cross',charge:'rose-1',field:'#bb202d',ink:'#e9e9e5'},
  {name:'Quartered tree',kind:'Classic',pattern:'quarterly',charge:'tree-eradicated-1',field:'#e9e9e5',ink:'#28642f'},
  {name:'Forest dragon',kind:'Fantasy',pattern:'plain',charge:'dragon-1',field:'#f1c400',ink:'#28642f'},
  {name:'Griffin guard',kind:'Fantasy',pattern:'fess',charge:'griffin-1',field:'#713d80',ink:'#f1c400'},
  {name:'Vale unicorn',kind:'Fantasy',pattern:'bend',charge:'unicorn-1',field:'#28642f',ink:'#e9e9e5'}
];
function starter() {
  return {
    version:2, name:'Untitled coat of arms', pattern:'plain', charge:'dragon-1',
    flipPattern:false, flipCharge:false, advanced:null, reference:null, background:'transparent',
    colors:{field:'#f1c400',pattern:'#bb202d',charge:'#28642f',outline:'#101010'}
  };
}
let state=starter(), section='Pattern', sub='All', expanded=new Set(['Pattern']);
let search='', undoStack=[], redoStack=[], colorTarget=null, saveTimer, toastTimer;
let pixelMode=false, pixelSize=96, pixelRevision=0;
let internationalPresets=[];
const clone = (x) => JSON.parse(JSON.stringify(x));
const patternName = (id) => PATTERNS.find((p) => p[1]===id)?.[0] || 'Plain';
  const artName = (id) => artMap.has(id) ? artDisplayName(artMap.get(id)) : 'Unknown';
const nonCommercial = (art) => /CC BY-NC/i.test(art?.license || art?.attribution || '');
function toast(message) {
  const el=$('#toast');el.textContent=message;el.classList.add('show');
  clearTimeout(toastTimer);toastTimer=setTimeout(() => el.classList.remove('show'),2200);
}
function persist() {
  clearTimeout(saveTimer);
  saveTimer=setTimeout(() => {
    try {localStorage.setItem('heraldry-studio-current-v2',JSON.stringify(state));} catch (_) {}
  },150);
}
function change(fn) {
  const before=JSON.stringify(state);fn();
  if (before!==JSON.stringify(state)) {
    undoStack.push(before);if (undoStack.length>80) undoStack.shift();
    redoStack=[];persist();
  }
  render();
}
function historyStep(from,to) {
  if (!from.length) return;
  to.push(JSON.stringify(state));state=JSON.parse(from.pop());persist();render();
}
function compositionBounds() {return {x:90,y:30,w:420,h:540};}
function artImage(id, color, outline, x,y,w,h, flip=false) {
  const url=artUrl(id,color,outline);
  if (!url) return '';
  const [ix,iy,iw,ih]=artFit(artMap.get(id),x,y,w,h);
  const image='<image x="'+ix+'" y="'+iy+'" width="'+iw+'" height="'+ih+'" preserveAspectRatio="xMidYMid meet" href="'+esc(url)+'"/>';
  return flip?'<g transform="translate('+(2*x+w)+' 0) scale(-1 1)">'+image+'</g>':image;
}
function composition(s=state) {
  const b=compositionBounds(s), c=s.colors;
  if (s.advanced) {
    const bg=s.background==='transparent'?'':'<rect width="600" height="600" fill="'+esc(s.background)+'"/>';
    const clip='advanced-shield-clip';
    return bg+'<g transform="translate('+b.x+' '+b.y+') scale('+(b.w/100)+' '+(b.h/130)+')">'+
      '<defs><clipPath id="'+clip+'"><path d="'+SHAPES.Heater+'"/></clipPath></defs>'+
      '<g clip-path="url(#'+clip+')">'+renderAdvanced(s.advanced,100,130,'studio-advanced',c.outline)+'</g>'+
      '<path d="'+SHAPES.Heater+'" fill="none" stroke="'+esc(c.outline)+'" stroke-width="1.1" stroke-linejoin="round"/></g>';
  }
  const shield={shape:'Heater',pattern:s.pattern,flipPattern:s.flipPattern,color:c.field,secondary:c.pattern,stroke:c.outline,strokeWidth:1.1};
  let html=s.background==='transparent'?'':'<rect width="600" height="600" fill="'+esc(s.background)+'"/>';
  html+='<g transform="translate('+b.x+' '+b.y+') scale('+(b.w/100)+' '+(b.h/130)+')">'+shieldSvg(shield,'field')+'</g>';
  html+='<defs><clipPath id="charge-clip"><path d="'+SHAPES.Heater+'" transform="translate('+b.x+' '+b.y+') scale('+(b.w/100)+' '+(b.h/130)+')"/></clipPath></defs>'+
    '<g clip-path="url(#charge-clip)">'+artImage(s.charge,c.charge,c.outline,b.x+b.w*.08,
      b.y+b.h*(s.charge==='roman-letters-spqr'?-.05:.04),b.w*.84,b.h*.80,s.flipCharge)+'</g>';
  return html;
}
function loadImage(src) {
  return new Promise((resolve,reject) => {
    const image=new Image();image.onload=() => resolve(image);image.onerror=reject;image.src=src;
  });
}
function pixelPalette() {
  const c=state.colors, colors=[c.field,c.charge,c.outline,'#000000','#ffffff'];
  if (state.advanced) {
    const visit=(d) => {
      if (!d) return;
      colors.push(...(d.field?.colors||[]).map((v) => advColor(v)));
      for (const p of d.field?.parts||[]) visit(p);
      for (const l of d.layers||[]) {
        if (l.color) colors.push(advColor(l.color));
        if (l.type==='escutcheon') visit(l.design);
      }
    };
    visit(state.advanced);
    if (state.background!=='transparent') colors.push(state.background);
    return [...new Set(colors)].slice(0,24);
  }
  if (state.pattern!=='plain') colors.push(c.pattern);
  if (state.background!=='transparent') colors.push(state.background);
  return colors;
}
function quantizePixels(canvas,colors) {
  const ctx=canvas.getContext('2d'), data=ctx.getImageData(0,0,canvas.width,canvas.height), px=data.data;
  const palette=[...new Set(colors)].map((c) => [1,3,5].map((i) => parseInt(c.slice(i,i+2),16)));
  const pairs=[];
  for (let a=0;a<palette.length;a++) for (let b=a+1;b<palette.length;b++) {
    const p=palette[a], q=palette[b], d=q.map((v,i) => v-p[i]);
    const length=d[0]**2+d[1]**2+d[2]**2;
    if (length) pairs.push({p,q,d,length});
  }
  for (let i=0;i<px.length;i+=4) {
    if (px[i+3]<120) {px[i+3]=0;continue;}
    const exact=palette.find((p) => p[0]===px[i] && p[1]===px[i+1] && p[2]===px[i+2]);
    if (exact) {px[i+3]=255;continue;}
    let best=palette[0], distance=Infinity;
    // Match antialiased pixels to the closest palette-color blend first.
    // Choosing its nearer endpoint preserves thin dark outlines.
    for (const {p,q,d,length} of pairs) {
      const t=clamp(((px[i]-p[0])*d[0]+(px[i+1]-p[1])*d[1]+(px[i+2]-p[2])*d[2])/length,0,1);
      const error=(px[i]-p[0]-t*d[0])**2+(px[i+1]-p[1]-t*d[1])**2+(px[i+2]-p[2]-t*d[2])**2;
      if (error<distance) {distance=error;best=t<.5?p:q;}
    }
    px[i]=best[0];px[i+1]=best[1];px[i+2]=best[2];px[i+3]=255;
  }
  ctx.putImageData(data,0,0);
}
function samplePixelArt(source,width,height,outline) {
  const sw=source.width, sh=source.height;
  const src=source.getContext('2d').getImageData(0,0,sw,sh).data;
  const out=document.createElement('canvas');out.width=width;out.height=height;
  const ctx=out.getContext('2d'), data=ctx.createImageData(width,height), dst=data.data;
  const ink=[1,3,5].map((i) => parseInt(outline.slice(i,i+2),16));
  for (let y=0;y<height;y++) for (let x=0;x<width;x++) {
    const x0=Math.floor(x*sw/width), x1=Math.max(x0+1,Math.floor((x+1)*sw/width));
    const y0=Math.floor(y*sh/height), y1=Math.max(y0+1,Math.floor((y+1)*sh/height));
    let r=0,g=0,b=0,alpha=0,inkCount=0,count=0;
    for (let sy=y0;sy<y1;sy++) for (let sx=x0;sx<x1;sx++) {
      const i=(sy*sw+sx)*4, a=src[i+3]/255;
      r+=src[i]*a;g+=src[i+1]*a;b+=src[i+2]*a;alpha+=a;count++;
      if (a>.85 && (src[i]-ink[0])**2+(src[i+1]-ink[1])**2+(src[i+2]-ink[2])**2<1600) inkCount++;
    }
    const i=(y*width+x)*4;
    if (!alpha) continue;
    if (inkCount/count>=.2) {dst[i]=ink[0];dst[i+1]=ink[1];dst[i+2]=ink[2];}
    else {dst[i]=r/alpha;dst[i+1]=g/alpha;dst[i+2]=b/alpha;}
    dst[i+3]=255*alpha/count;
  }
  ctx.putImageData(data,0,0);return out;
}
async function drawSvg(canvas,svg) {
  const url=URL.createObjectURL(new Blob([svg],{type:'image/svg+xml'}));
  try {
    const image=await loadImage(url);
    canvas.getContext('2d').drawImage(image,0,0,canvas.width,canvas.height);
  } finally {URL.revokeObjectURL(url);}
}
async function updatePixelPreview() {
  const revision=++pixelRevision, board=$('#board'), canvas=$('#pixel-preview');
  if (!pixelMode) {board.classList.remove('pixel-mode');canvas.hidden=true;return;}
  const size=pixelSize, high=document.createElement('canvas');
  high.width=high.height=600;
  const svg='<svg xmlns="http://www.w3.org/2000/svg" width="600" height="600" viewBox="0 0 600 600">'+composition()+'</svg>';
  try {
    await drawSvg(high,svg);
    if (revision!==pixelRevision || !pixelMode) return;
    const buffer=samplePixelArt(high,size,size,state.colors.outline);
    quantizePixels(buffer,pixelPalette());
    canvas.width=canvas.height=size;
    canvas.getContext('2d').drawImage(buffer,0,0);
    canvas.hidden=false;board.classList.add('pixel-mode');
  } catch (_) {
    if (revision===pixelRevision) {
      board.classList.remove('pixel-mode');canvas.hidden=true;toast('Pixel preview could not be rendered');
    }
  }
}
function pixelateThumbnails() {
  if (!pixelMode) return;
  $$('.thumb > svg, .thumb > img, .fixed-preview > svg, svg.adv-ui-preview').forEach(async (element) => {
    if (element.dataset.pixelPending) return;
    element.dataset.pixelPending='1';
    try {
      let image, ratio;
      if (element.tagName.toLowerCase()==='svg') {
        const clone=element.cloneNode(true), box=element.viewBox.baseVal;
        ratio=box.width/box.height || 1;
        clone.setAttribute('width',box.width||100);clone.setAttribute('height',box.height||100);
        const svg=new XMLSerializer().serializeToString(clone);
        const url=URL.createObjectURL(new Blob([svg],{type:'image/svg+xml'}));
        try {image=await loadImage(url);} finally {URL.revokeObjectURL(url);}
      } else {
        image=await loadImage(element.src);
        ratio=image.naturalWidth/image.naturalHeight || 1;
      }
      if (!pixelMode || !element.isConnected) return;
      const canvas=document.createElement('canvas'), max=32;
      if (element.classList.contains('adv-ui-preview')) canvas.className='adv-ui-preview';
      canvas.width=ratio>=1?max:Math.max(1,Math.round(max*ratio));
      canvas.height=ratio>=1?Math.max(1,Math.round(max/ratio)):max;
      canvas.setAttribute('aria-hidden','true');
      canvas.getContext('2d').drawImage(image,0,0,canvas.width,canvas.height);
      quantizePixels(canvas,[...TINCTURES.map((t) => t[1]),...Object.values(state.colors),'#000000','#ffffff']);
      element.replaceWith(canvas);
    } catch (_) {}
  });
}
function savePixelPreference() {
  try {localStorage.setItem('heraldry-studio-pixel-v1',JSON.stringify({enabled:pixelMode,size:pixelSize}));} catch (_) {}
}
function projectData() {
  return {...clone(state),rendering:{pixelArt:pixelMode,pixelSize}};
}
function restoreRendering(project) {
  if (!project?.rendering) return;
  pixelMode=project.rendering.pixelArt===true;
  if ([64,96,128,256].includes(project.rendering.pixelSize)) pixelSize=project.rendering.pixelSize;
  savePixelPreference();
}
function renderBoard() {
  $('#artboard').innerHTML=composition();
  $('#artboard').setAttribute('aria-label',state.advanced?'Coat of arms preview. Heater shield, '+state.name:
    'Coat of arms preview. Heater shield, '+patternName(state.pattern)+', '+artName(state.charge));
  $('#pixel-preview').setAttribute('aria-label',$('#artboard').getAttribute('aria-label')+' in pixel art');
  updatePixelPreview();
  const kind=(color) => {
    const name=TINCTURES.find(([,hex]) => hex.toLowerCase()===color.toLowerCase())?.[0];
    if (['Or','Argent','Ivory','Bronze','Iron'].includes(name)) return 'metal';
    if (['Sable','Gules','Azure','Vert','Purpure','Tenné','Sanguine'].includes(name)) return 'color';
    return null;
  };
  const field=kind(state.colors.field), charge=kind(state.colors.charge), pattern=kind(state.colors.pattern);
  const note=$('#contrast-note');
  const warning=state.advanced?'':field && charge && field===charge?'The charge and field use the same tincture class. Check their contrast.':
    state.pattern!=='plain' && charge && charge===pattern?'The charge may overlap a pattern of the same tincture class. Check contrast.':'';
  const licenseWarning=selectedArtworkIds().some((id) => nonCommercial(artMap.get(id)))?'A charge has a noncommercial license. Review its artwork credits.':'';
  const missing=selectedArtworkIds().filter((id) => !artMap.has(id));
  note.textContent=[warning,licenseWarning,missing.length?'Missing artwork: '+missing.join(', ')+'. Replace it in Composition.':''].filter(Boolean).join(' ');note.hidden=!note.textContent;
}
function renderToolbar() {
  const sep='<span class="tool-separator"></span>';
  let html=tool('undo','undo','Undo')+tool('redo','redo','Redo')+sep;
  html+=(state.advanced?['outline']:['field','outline']).map((key) => '<button class="swatch" data-color="'+key+'" title="'+esc(COLOR_SLOTS.find((x) => x[0]===key)[1])+'" aria-label="Edit '+key+' color" style="background:'+esc(state.colors[key])+'"></button>').join('');
  html+=sep+(state.advanced?'<button class="flip-toggle" data-flip-advanced aria-pressed="'+state.advanced.flip+'">'+icon('flipH')+'Flip design</button><button class="flip-toggle" data-open-composition>'+icon('layers')+'Edit composition</button>':
    [['Pattern','flipPattern'],['Charge','flipCharge']].map(([label,key]) =>
    '<button class="flip-toggle" data-flip="'+key+'" aria-pressed="'+state[key]+'" title="Flip '+label.toLowerCase()+' horizontally">'+icon('flipH')+'Flip '+label.toLowerCase()+'</button>').join(''));
  html+='<span class="tool-spacer"></span><button class="pixel-toggle" data-pixel-toggle aria-pressed="'+pixelMode+'" title="Toggle pixel-art preview and raster export">'+icon('pixels')+'Pixel art</button>'+
    (pixelMode?'<select class="pixel-size" id="pixel-size" aria-label="Pixel art resolution">'+[64,96,128,256].map((n) => '<option '+(n===pixelSize?'selected':'')+' value="'+n+'">'+n+' px</option>').join('')+'</select>':'')+sep+
    '<span class="fixed-shield" title="Shield shape is locked to Heater">'+icon('lock')+'<span>Heater</span></span>'+sep+
    tool('random','rotate','Randomize choices')+tool('reset','settings','Reset design');
  $('#toolbar').innerHTML=html;
  $('#toolbar [data-action=undo]').disabled=!undoStack.length;
  $('#toolbar [data-action=redo]').disabled=!redoStack.length;
  $('#project-label').textContent=state.name;
}
function renderSidebar() {
  $('#sidebar').innerHTML=Object.entries(SECTION_ICONS).map(([name,glyph]) => {
    const children=SLOTS[name]||[], open=expanded.has(name);
    return '<div class="nav-group"><button class="nav-parent '+(section===name?'current ':'')+(open?'open':'')+'" data-section="'+esc(name)+'" aria-expanded="'+open+'">'+
      icon(glyph)+'<span>'+esc(name)+'</span>'+(children.length?'<span class="chevron">'+icon('chevron')+'</span>':'')+'</button>'+
      (open && children.length?'<div class="nav-children">'+children.map(([child,g]) =>
        '<button class="nav-child '+(section===name && sub===child?'active':'')+'" data-parent="'+esc(name)+'" data-sub="'+esc(child)+'">'+icon(g)+esc(child)+'</button>').join('')+'</div>':'')+'</div>';
  }).join('');
  const children=SLOTS[section]||[], mobile=$('#mobile-sub');
  mobile.hidden=!children.length;
  mobile.innerHTML=children.map(([name]) => '<option '+(name===sub?'selected':'')+'>'+esc(name)+'</option>').join('');
}
function navigate(name,child, toggle=false) {
  if (!(name in SLOTS) && name!=='Shield') return;
  const children=SLOTS[name]||[];
  if (toggle && name===section && children.length && expanded.has(name)) {
    expanded.delete(name);renderSidebar();return;
  }
  section=name;sub=child||children[0]?.[0]||'';
  if(children.length) expanded.add(name);
  search='';$('#library').scrollTop=0;renderSidebar();renderLibrary();
}
function searchBox(label,extra='') {
  return '<label class="search-box">'+icon('search')+'<input id="library-search" type="search" placeholder="'+esc(label)+'" aria-label="'+esc(label)+'" value="'+esc(search)+'"></label>'+extra+'<div id="results"></div>';
}
function searchMatches(text) {return !search || text.toLowerCase().includes(search.toLowerCase());}
function patternThumb(p,i) {
  const o={pattern:p[1],color:i===0?'#f1c400':'#bb202d',secondary:'#f1c400',stroke:'#101010',strokeWidth:1.3};
  if (p[1]==='ermine'||p[1]==='vair') {
    o.color='#e9e9e5';o.secondary=p[1]==='ermine'?'#101010':'#11488f';
  }
  return '<button class="thumb '+(state.pattern===p[1]?'selected':'')+'" data-pattern="'+p[1]+'" title="'+esc(p[0])+'" aria-label="Choose '+esc(p[0])+' pattern" aria-pressed="'+(state.pattern===p[1])+'">'+
    '<svg viewBox="-4 -4 108 138">'+shieldSvg(o,'thumb-'+i)+'</svg><span class="thumb-label">'+esc(p[0])+'</span></button>';
}
function artThumb(a) {
  const chosen=state.charge===a.id;
    const name=artDisplayName(a);
    return '<button class="thumb charge '+(chosen?'selected':'')+'" data-art="'+esc(a.id)+'" title="'+esc(name)+'" aria-label="Choose '+esc(name)+'" aria-pressed="'+chosen+'">'+
    '<img alt="" src="'+esc(artUrl(a.id,state.colors.charge,state.colors.outline))+'">'+
    (nonCommercial(a)?'<span class="license-badge" title="Noncommercial license" aria-hidden="true">NC</span>':'')+
    (a.aiGenerated?'<span class="ai-badge">AI</span>':a.aiAssisted?'<span class="ai-badge">AI edit</span>':'')+
      '<span class="thumb-label">'+esc(name)+'</span></button>';
}
function renderResults() {
  const el=$('#results');if (!el) return;
  if (section==='Pattern') {
    const allowed=PATTERN_GROUPS[sub];
    el.innerHTML='<div class="thumb-grid">'+PATTERNS.map((p,i) =>
      (!allowed||allowed.includes(p[1]))&&searchMatches(p[0])?patternThumb(p,i):'').join('')+'</div>';
  } else if (section==='Main charge') {
    const category={Animals:'Animal',Objects:'Object',Plants:'Plant',Symbols:'Symbol'}[sub];
    const items=catalog.filter((a) => selectableArt(a) && a.category===category && searchMatches(artDisplayName(a)+' '+a.id+(a.id==='boreyko'?' Borejko Boreiko':'')));
    el.innerHTML='<div class="thumb-grid">'+items.map(artThumb).join('')+'</div>'+
      (!items.length?'<p class="panel-note">No matching artwork.</p>':'');
  } else if (section==='Templates') {
    el.innerHTML='<div class="thumb-grid">'+TEMPLATES.map((t,i) => {
      if (t.kind!==sub || !searchMatches(t.name)) return '';
      const svg='<svg xmlns="http://www.w3.org/2000/svg" width="600" height="600" viewBox="0 0 600 600">'+composition(templateProject(t))+'</svg>';
      return '<button class="thumb" data-template="'+i+'" title="'+esc(t.name)+'" aria-label="Load '+esc(t.name)+'"><img alt="" src="'+esc('data:image/svg+xml;charset=utf-8,'+encodeURIComponent(svg))+'"><span class="thumb-label">'+esc(t.name)+'</span></button>';
    }).join('')+'</div>';
  } else if (section==='Medieval archive') {
    if (sub==='Modern examples') {
      el.innerHTML='<p class="panel-note">A few modern concepts for comparison. These are not available as medieval charges.</p>'+
        modernExamples.filter((e) => searchMatches(e.name+' '+e.summary)).map((e) =>
          '<button class="archive-entry" data-archive="'+esc(e.id)+'"><strong>'+esc(e.name)+'</strong><small>Modern concept</small></button>').join('');
      return;
    }
    const category=({Charges:'charge',Ordinaries:'ordinary',Divisions:'division',Patterns:'pattern',Tinctures:'tincture'})[sub];
    const items=archive.filter((e) => e.category===category && searchMatches(e.name+' '+e.summary+' '+e.region));
    el.innerHTML='<p class="panel-note">Dated evidence and qualified examples. Select an entry to inspect its sources.</p>'+
      items.map((e) => '<button class="archive-entry" data-archive="'+esc(e.id)+'"><strong>'+esc(e.name)+'</strong><small>'+esc(e.date)+' · '+esc(e.confidence)+'</small></button>').join('')+
      (!items.length?'<p class="panel-note">No matching entries.</p>':'');
  }
  pixelateThumbnails();
}
function renderLibrary() {
  const el=$('#library-content');
  if (section==='Composition') {el.innerHTML=renderAdvancedEditor();return;}
  if (section==='Reference designs') {el.innerHTML=renderAdvancedGallery();pixelateThumbnails();return;}
  if (state.advanced && ['Pattern','Main charge','Colors'].includes(section)) {
    el.innerHTML='<h3 class="panel-heading">Composition active</h3><p class="panel-note">This design has its own fields, layers and colors. Edit them in Composition.</p>'+
      '<button class="panel-button" data-open-composition>Edit composition</button><button class="panel-button" data-use-simple>Switch to simple editor</button>';return;
  }
  if (['Pattern','Main charge','Templates','Medieval archive'].includes(section)) {
    const placeholder={Pattern:'Search Patterns','Main charge':'Search Charges',Templates:'Search Coats of Arms','Medieval archive':'Search Archive'}[section];
    const credits=section==='Main charge'?'<button class="selected-credit" data-credits>Selected · '+esc(artName(state.charge))+' · Credits</button>':'';
    el.innerHTML=searchBox(placeholder,credits);renderResults();return;
  }
  if (section==='Shield') {
    el.innerHTML='<h3 class="panel-heading">Heater shield</h3><div class="fixed-preview"><svg viewBox="-4 -4 108 138">'+
      shieldSvg({color:state.colors.field,secondary:state.colors.pattern,pattern:state.pattern,flipPattern:state.flipPattern,stroke:state.colors.outline,strokeWidth:1.3},'fixed')+
      '</svg></div><p class="panel-note">The Heater shape is locked for every coat of arms. The field and charges fit automatically.</p>';pixelateThumbnails();return;
  }
  if (section==='Colors') {
    if (sub==='Palettes') {
      el.innerHTML='<h3 class="panel-heading">Palettes</h3><p class="panel-note">Apply a coordinated color set.</p>'+
        PALETTES.map((p,i) => '<button class="panel-button" data-palette="'+i+'">'+esc(p[0])+' &nbsp; '+p.slice(1).map((c) => '<span class="mini-swatch" style="background:'+c+'"></span>').join(' ')+'</button>').join('');return;
    }
    el.innerHTML='<h3 class="panel-heading">Tinctures</h3><p class="panel-note">Select a slot to change its color.</p>'+
      COLOR_SLOTS.map(([k,n]) => '<button class="color-row" data-color="'+k+'"><span class="mini-swatch" style="background:'+esc(state.colors[k])+'"></span>'+esc(n)+'<small>'+esc(state.colors[k])+'</small></button>').join('');return;
  }
  if (section==='Settings') {
    el.innerHTML='<h3 class="panel-heading">Canvas background</h3><p class="panel-note">The background is included in exports.</p>'+
      ['transparent','#ffffff','#ede8df','#101010'].map((c) => '<button class="panel-button" data-background="'+c+'">'+(c==='transparent'?'Transparent':c)+'</button>').join('')+
      '<button class="panel-button" data-action="reset">Reset design</button>';return;
  }
  if (section==='How-to') {
    el.innerHTML='<h3 class="panel-heading">Builder guide</h3><p class="panel-note">Choose one pattern and one main charge. The studio fits both automatically. Use the toolbar to flip either choice.</p>'+
      '<button class="panel-button" data-dialog="guide">Open help center</button>';return;
  }
}
function render() {
  renderBoard();renderToolbar();renderLibrary();
}

function showDialog(title, body) {
  const d=$('#dialog');
  $('#dialog-content').innerHTML='<div class="dialog-head"><h2>'+esc(title)+'</h2><button class="tool-btn" data-close title="Close" aria-label="Close">'+icon('close')+'</button></div>'+body;
  if (!d.open) d.showModal();
}
function readSaved() {
  try {const a=JSON.parse(localStorage.getItem('heraldry-studio-saved-v2')||'[]');return Array.isArray(a)?a:[];} catch (_) {return [];}
}
function saveDialog() {
  showDialog('Save design','<form id="save-form"><label for="save-name">Design name</label><input id="save-name" class="text-input" maxlength="80" required value="'+esc(state.name)+'">'+
    '<div class="dialog-actions"><button type="button" class="dark-button" data-close>Cancel</button><button type="submit" class="red-button">Save locally</button></div></form>');
  $('#save-name').focus();$('#save-name').select();
}
function dialog(kind) {
  if (kind==='guide') {
    showDialog('Builder guide','<p>Build a coat of arms by selecting one choice for each required slot.</p>'+
      '<ol><li>Choose a field pattern on the fixed Heater shield.</li><li>Choose a main charge.</li><li>Adjust tinctures in Colors and use the flip buttons to mirror the pattern or charge.</li><li>Export for the game.</li></ol>'+
      '<p>The studio centers and scales every element automatically. Choices replace the previous item in that slot.</p>'+
      '<p>Use Composition for multiple charges, divided fields and inner shields. Reference designs contains editable International Heraldry examples with review notes and source links.</p>'+
      '<p>Pixel art mode previews the design and library at low resolution. PNG, JPG and PDF exports use the selected pixel size while the mode is on. SVG exports retain vector fields and embed PNG charges.</p>'+
      '<p><strong>Shortcuts</strong><br>Ctrl+Z undo · Ctrl+Y redo · Ctrl+S save</p>'+
      '<div class="dialog-actions"><button class="dark-button" data-credits>Artwork credits</button></div>');
  } else if (kind==='changes') {
    showDialog('Changelog','<p><strong>Local edition</strong></p><ul><li>Fixed Heater shield and guided composition.</li><li>Automatic charge placement and independent flip controls.</li><li>Sourced medieval archive, local saves and image export.</li></ul>');
  } else if (kind==='history') {
    showDialog('Medieval archive','<p>'+esc(window.ARCHIVE_SCOPE||'Selected Western European medieval heraldic motifs and conventions.')+'</p>'+
      '<p>The archive distinguishes attested and qualified examples. Modern illustrations may resemble a historical motif without reproducing its exact pose.</p>'+
      '<p>'+archive.length+' entries are available to browse.</p><div class="dialog-actions"><button class="red-button" data-open-archive>Browse archive</button></div>');
  } else if (kind==='designs') {
    const saved=readSaved();
    showDialog('My Designs',(saved.length?saved.map((d,i) =>
      '<div class="layer-row"><button class="layer-name" data-load-saved="'+i+'">'+esc(d.name)+'<br><small>'+esc(new Date(d.updated).toLocaleString())+'</small></button>'+
      '<button class="tool-btn" data-delete-saved="'+i+'" title="Delete saved design">'+icon('trash')+'</button></div>').join(''):
      '<p>No saved designs yet. Save a named copy in this browser.</p>')+
      '<div class="dialog-actions"><button class="dark-button" data-import>Import JSON</button><button class="red-button" data-save>Save design</button></div>');
  }
}
function archiveDialog(id) {
  const e=[...archive,...modernExamples].find((x) => x.id===id);if(!e)return;
  let body='<p><strong>'+esc(e.category)+' · '+esc(e.confidence)+'</strong>'+(e.date?'<br>'+esc(e.date)+' · '+esc(e.region):'')+'</p><p>'+esc(e.summary)+'</p>'+
    '<h3>Evidence</h3><ul>'+(e.evidence||[]).filter((s) => /^https?:\/\//.test(s.url)).map((s) =>
      '<li><a href="'+esc(s.url)+'" target="_blank" rel="noopener noreferrer">'+esc(s.title)+'</a></li>').join('')+'</ul>';
  const arts=state.advanced?[]:(e.artIds||[]).filter((a) => selectableArt(artMap.get(a)));
  if (arts.length) body+='<p>These are modern illustrations of related motifs. Their exact poses may differ from the evidence.</p>'+
    arts.map((a) => '<button class="panel-button" data-archive-art="'+esc(a)+'">Use '+esc(artName(a))+'</button>').join('');
  const patterns={pale:'pale',fess:'fess',bend:'bend','bend-sinister':'sinister',chevron:'chevron',chief:'chief',saltire:'saltire',cross:'cross',bordure:'bordure','per-pale':'perpale','per-fess':'perfess',quarterly:'quarterly','per-saltire':'persaltire',paly:'paly',barry:'barry',bendy:'bendy',chequy:'chequy',lozengy:'lozengy',semy:'semy'};
  if (patterns[id] && !state.advanced) body+='<button class="panel-button" data-archive-pattern="'+patterns[id]+'">Use this pattern</button>';
  const tincture=TINCTURES.find(([n]) => n.toLowerCase()===id);
  if (tincture && !state.advanced) body+='<button class="panel-button" data-archive-color="'+tincture[1]+'">Use as field color</button>';
  if ((id==='ermine'||id==='vair') && !state.advanced) body+='<button class="panel-button" data-archive-fur="'+id+'">Use this fur</button>';
  showDialog(e.name,body);
}
function openColor(anchor,key) {
  if (!(key in state.colors)) return;
  colorTarget=key;
  const pop=$('#popover'), rect=anchor.getBoundingClientRect(), current=state.colors[key];
  pop.innerHTML='<h3>'+esc(COLOR_SLOTS.find(([k]) => k===key)?.[1]||'Color')+'</h3>'+
    '<div class="palette">'+TINCTURES.map(([n,c]) => '<button data-pick="'+c+'" style="background:'+c+'" title="'+esc(n)+'" aria-label="'+esc(n)+'"></button>').join('')+'</div>'+
    '<div class="field-row"><input id="native-color" type="color" value="'+esc(current)+'" aria-label="Custom color"><input id="hex-color" value="'+esc(current)+'" maxlength="7" aria-label="Hex color"></div>'+
    '<button class="panel-button" data-apply-color>Apply color</button>';
  pop.hidden=false;pop.style.left=clamp(rect.left,8,window.innerWidth-258)+'px';
  pop.style.top=clamp(rect.bottom+5,8,window.innerHeight-pop.offsetHeight-8)+'px';
}
function setColor(c) {
  if (!/^#[0-9a-f]{6}$/i.test(c||'')) {toast('Enter a six-digit hex color');return;}
  if (colorTarget) change(() => {state.colors[colorTarget]=c;});
  $('#popover').hidden=true;colorTarget=null;
}
function applyPalette(i) {
  const p=PALETTES[i];if(!p)return;
  change(() => {
    Object.assign(state.colors,{field:p[1],pattern:p[2],charge:p[3],outline:'#101010'});
  });
}
function templateProject(t) {
  const project=starter();
  Object.assign(project,{name:t.name,pattern:t.pattern,charge:t.charge});
  project.colors.field=t.field;project.colors.charge=t.ink;
  return project;
}
function loadTemplate(i) {
  const t=TEMPLATES[i];if(!t)return;
  change(() => {state=templateProject(t);});toast('Template applied');
}
function randomize() {
  const pick=(a) => a[Math.floor(Math.random()*a.length)];
  change(() => {
    state.advanced=null;
    state.reference=null;
    state.pattern=pick(PATTERNS)[1];
    state.charge=pick(catalog.filter(a=>selectableArt(a) && !nonCommercial(a))).id;
    state.flipPattern=false;state.flipCharge=false;
    const p=pick(PALETTES);
    Object.assign(state.colors,{field:p[1],pattern:p[2],charge:p[3],outline:'#101010'});
  });toast('Choices randomized');
}
function normalizeProject(raw) {
  if (!raw || typeof raw!=='object' || raw.version!==2) throw new Error('Unsupported project version');
  const out=starter();
  out.name=String(raw.name||out.name).slice(0,80);
  if (PATTERNS.some((p) => p[1]===raw.pattern)) out.pattern=raw.pattern;
  if (artMap.has(raw.charge) && artMap.get(raw.charge).category!=='Top') out.charge=raw.charge;
  out.flipPattern=raw.flipPattern===true;
  out.flipCharge=raw.flipCharge===true;
  out.advanced=advNormalize(raw.advanced);
  if (raw.reference && /^https:\/\/www\.internationalheraldry\.com\//i.test(raw.reference.source||'')) {
    out.reference={source:String(raw.reference.source).slice(0,1000),
      id:String(raw.reference.id||'').slice(0,100),
      status:String(raw.reference.status||'needs-review').slice(0,40),
      notes:String(raw.reference.notes||'').slice(0,1000)};
  }
  if (raw.background==='transparent'||/^#[0-9a-f]{6}$/i.test(raw.background||'')) out.background=raw.background;
  for (const [k] of COLOR_SLOTS) if (/^#[0-9a-f]{6}$/i.test(raw.colors?.[k]||'')) out.colors[k]=raw.colors[k];
  return out;
}
function selectedArtworkIds() {
  if (!state.advanced) return [state.charge].filter(Boolean);
  const ids=new Set();
  const visit=(d) => {
    if (!d) return;
    if (d.field?.kind==='semy' && d.field.charge) ids.add(d.field.charge);
    for (const p of d.field?.parts||[]) visit(p);
    for (const l of d.layers||[]) {
      if (l.type==='charges' && l.art) ids.add(l.art);
      if (l.type==='escutcheon') visit(l.design);
    }
  };
  visit(state.advanced);return [...ids];
}
function selectedCredits() {
  const ids=selectedArtworkIds();
  return ids.map((id) => {
    const a=artMap.get(id);if(!a)return null;
    const license=a.license || (nonCommercial(a)?'CC BY-NC-SA (version unspecified)':a.source?.startsWith('assets/')?'Original studio artwork':
      a.attribution?.includes('Viking Answer Lady')?'CC BY-SA 3.0':'CC BY-SA 4.0');
    const licenseUrl=a.licenseUrl || (license==='CC BY-SA 3.0'?'https://creativecommons.org/licenses/by-sa/3.0/':
      license==='CC BY-SA 4.0'?'https://creativecommons.org/licenses/by-sa/4.0/':
      license.startsWith('CC BY-NC-SA')?'https://creativecommons.org/licenses/by-nc-sa/':'');
    return {name:a.name,credit:a.attribution,source:a.page||a.source,license,licenseUrl,
      aiGenerated:a.aiGenerated===true,aiAssisted:a.aiAssisted===true,
      originalLicenseUrl:a.originalLicenseUrl,originalSourceUrl:a.originalSourceUrl,
      evidenceType:a.evidenceType,historicalEvidence:a.historicalEvidence,historicalUrl:a.historicalUrl};
  }).filter(Boolean);
}
function creditText() {
  const reference=state.reference?'Reference design: '+state.reference.source+'\n\n':'';
  return 'Coat of Arms Studio artwork credits\n\n'+reference+selectedCredits().map((a) =>
    [a.name,a.aiGenerated?'AI-generated artwork':a.aiAssisted?'AI-assisted adaptation':'',a.credit,a.source,a.license,a.licenseUrl,
      a.originalSourceUrl?'Original artwork: '+a.originalSourceUrl:'',
      a.originalLicenseUrl?'Original terms: '+a.originalLicenseUrl:'',
      'Adaptation: recolored, scaled and arranged in the studio.'].filter(Boolean).join('\n')
  ).join('\n\n')+'\n';
}
function externalLink(url,label) {
  return /^https?:\/\//.test(url||'')?'<a href="'+esc(url)+'" target="_blank" rel="noopener noreferrer">'+esc(label)+'</a>':'';
}
function creditsDialog() {
  showDialog('Artwork credits','<p>These credits cover the artwork in the current design. Keep the credits and applicable license when sharing an adaptation.</p>'+
    selectedCredits().map((a) => '<p><strong>'+esc(a.name)+'</strong>'+
      (a.aiGenerated?' · AI generated':a.aiAssisted?' · AI-assisted edit':'')+'<br>'+esc(a.credit)+'<br>'+
      [externalLink(a.licenseUrl,a.license)||esc(a.license),externalLink(a.source,'Source'),
        externalLink(a.originalSourceUrl,'Original artwork'),externalLink(a.originalLicenseUrl,'Original terms')].filter(Boolean).join(' · ')+'</p>'+
      (a.historicalEvidence?'<h3>'+esc(a.evidenceType||'Historical evidence')+'</h3><p>'+esc(a.historicalEvidence)+' '+
        externalLink(a.historicalUrl,'Historical source')+'</p>':'')).join('')+
    '<div class="dialog-actions"><button class="dark-button" data-credit-download>Download credits</button></div>');
}
function exportSvg() {
  return '<svg xmlns="http://www.w3.org/2000/svg" width="600" height="600" viewBox="0 0 600 600"><metadata>'+esc(creditText())+'</metadata>'+composition()+'</svg>';
}
function download(blob,extension) {
  const url=URL.createObjectURL(blob), a=document.createElement('a');
  a.href=url;a.download=(state.name.replace(/[^a-z0-9_-]+/gi,'-').replace(/^-|-$/g,'')||'coat-of-arms')+'.'+extension;
  document.body.append(a);a.click();a.remove();setTimeout(() => URL.revokeObjectURL(url),2000);
}
function pdfFromJpeg(bytes,width,height) {
  const encoder=new TextEncoder(), chunks=[], offsets=[0];let length=0;
  function write(v) {const b=typeof v==='string'?encoder.encode(v):v;chunks.push(b);length+=b.length;}
  function obj(n,body) {offsets[n]=length;write(n+' 0 obj\n');write(body);write('\nendobj\n');}
  write('%PDF-1.4\n');obj(1,'<< /Type /Catalog /Pages 2 0 R >>');
  obj(2,'<< /Type /Pages /Kids [3 0 R] /Count 1 >>');
  obj(3,'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 600 600] /Resources << /XObject << /Im0 4 0 R >> >> /Contents 5 0 R >>');
  offsets[4]=length;write('4 0 obj\n<< /Type /XObject /Subtype /Image /Width '+width+' /Height '+height+' /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length '+bytes.length+' >>\nstream\n');
  write(bytes);write('\nendstream\nendobj\n');
  const stream='q\n600 0 0 600 0 0 cm\n/Im0 Do\nQ\n';
  obj(5,'<< /Length '+encoder.encode(stream).length+' >>\nstream\n'+stream+'endstream');
  const start=length;write('xref\n0 6\n0000000000 65535 f \n');
  for(let i=1;i<=5;i++) write(String(offsets[i]).padStart(10,'0')+' 00000 n \n');
  write('trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n'+start+'\n%%EOF');
  return new Blob(chunks,{type:'application/pdf'});
}
async function exportDesign(format) {
  const size=Number($('#export-size')?.value||1200);
  closeExport();
  if (format==='json') {download(new Blob([JSON.stringify(projectData(),null,2)],{type:'application/json'}),'json');return;}
  if (format==='credits') {download(new Blob([creditText()],{type:'text/plain;charset=utf-8'}),'credits.txt');return;}
  if (format==='import') {$('#import-file').click();return;}
  const svg=exportSvg(), blob=new Blob([svg],{type:'image/svg+xml'});
  if (format==='svg') {download(blob,'svg');return;}
  const url=URL.createObjectURL(blob);
  try {
    const img=new Image();
    await new Promise((resolve,reject) => {img.onload=resolve;img.onerror=reject;img.src=url;});
    const canvas=document.createElement('canvas');canvas.width=canvas.height=size;
    const ctx=canvas.getContext('2d');
    if (format!=='png') {ctx.fillStyle='#fff';ctx.fillRect(0,0,size,size);}
    if (pixelMode) {
      const high=document.createElement('canvas');high.width=high.height=600;
      high.getContext('2d').drawImage(img,0,0,600,600);
      const low=samplePixelArt(high,pixelSize,pixelSize,state.colors.outline);
      quantizePixels(low,pixelPalette());
      ctx.imageSmoothingEnabled=false;ctx.drawImage(low,0,0,size,size);
    } else ctx.drawImage(img,0,0,size,size);
    const result=await new Promise((resolve) => canvas.toBlob(resolve,format==='png'?'image/png':'image/jpeg',.95));
    if (!result) throw new Error('Canvas export failed');
    if (format==='pdf') download(pdfFromJpeg(new Uint8Array(await result.arrayBuffer()),size,size),'pdf');
    else download(result,format==='jpg'?'jpg':'png');
    toast('Export ready');
  } catch (_) {toast('Export failed. Try SVG export.');}
  finally {URL.revokeObjectURL(url);}
}
function closeExport() {
  $('#export-menu').hidden=true;$('#export-button').setAttribute('aria-expanded','false');
}
function toggleExport() {
  const menu=$('#export-menu');
  if (!menu.hidden) {closeExport();return;}
  menu.innerHTML='<div class="field-row"><label for="export-size">Pixel size</label><select id="export-size">'+
    [64,128,256,512,600,1200,2400].map((n) => '<option value="'+n+'" '+(n===1200?'selected':'')+'>'+n+' × '+n+'</option>').join('')+'</select></div>'+
    [['png','PNG image'],['jpg','JPG image'],['svg','SVG vector'],['pdf','PDF document'],['json','Project JSON'],['credits','Artwork credits'],['import','Import JSON']].map(([f,n]) =>
      '<button data-export="'+f+'">'+icon(f==='import'?'upload':'download')+n+'</button>').join('');
  menu.hidden=false;$('#export-button').setAttribute('aria-expanded','true');
}
function resizeBoard() {
  const workspace=$('#workspace'), zoom=Number($('#zoom').value);
  const base=Math.max(100,Math.min(460,workspace.clientWidth-48,workspace.clientHeight-60));
  $('#board').style.setProperty('--board-size',base*zoom/43+'px');
  $('#zoom-value').textContent=zoom+'%';
}

document.addEventListener('click',(event) => {
  const b=event.target.closest('button');
  if (!event.target.closest('#popover') && !b?.hasAttribute('data-color')) {
    $('#popover').hidden=true;colorTarget=null;
  }
  if (!event.target.closest('.export-wrap')) closeExport();
  if (!b) return;
  if (handleAdvancedClick(b)) return;
  const d=b.dataset;
  if (b.hasAttribute('data-open-composition')) {navigate('Composition');return;}
  if (b.hasAttribute('data-flip-advanced') && state.advanced) {
    change(() => {state.advanced.flip=!state.advanced.flip;});return;
  }
  if (b.hasAttribute('data-use-simple')) {
    showDialog('Switch to simple editor','<p>This restores the earlier simple pattern and charge. You can undo the switch.</p>'+
      '<div class="dialog-actions"><button class="dark-button" data-close>Cancel</button><button class="red-button" data-confirm-simple>Switch editor</button></div>');return;
  }
  if (b.hasAttribute('data-confirm-simple')) {change(() => {state.advanced=null;});$('#dialog').close();return;}
  if (d.section) {navigate(d.section,null,true);return;}
  if (d.sub) {navigate(d.parent,d.sub);return;}
  if (d.pattern) {change(() => {state.pattern=d.pattern;});return;}
  if (d.art && selectableArt(artMap.get(d.art))) {
    change(() => {state.charge=d.art;});return;
  }
  if (['flipPattern','flipCharge'].includes(d.flip)) {
    change(() => {state[d.flip]=!state[d.flip];});return;
  }
  if (d.template!==undefined) {loadTemplate(Number(d.template));return;}
  if (d.color) {openColor(b,d.color);return;}
  if (d.pick) {setColor(d.pick);return;}
  if (b.hasAttribute('data-apply-color')) {setColor($('#hex-color').value);return;}
  if (d.palette!==undefined) {applyPalette(Number(d.palette));return;}
  if (d.background) {change(() => {state.background=d.background;});return;}
  if (d.archive) {archiveDialog(d.archive);return;}
  if (d.archiveArt) {
    const a=artMap.get(d.archiveArt);if(!a)return;
    if (selectableArt(a)) change(() => {state.charge=a.id;});
    $('#dialog').close();return;
  }
  if (d.archivePattern) {change(() => {state.pattern=d.archivePattern;});$('#dialog').close();return;}
  if (d.archiveColor) {change(() => {state.colors.field=d.archiveColor;});$('#dialog').close();return;}
  if (d.archiveFur) {
    change(() => {state.pattern=d.archiveFur;state.colors.field='#e9e9e5';state.colors.pattern=d.archiveFur==='ermine'?'#101010':'#11488f';});
    $('#dialog').close();return;
  }
  if (d.openArchive!==undefined) {$('#dialog').close();navigate('Medieval archive');return;}
  if (d.dialog) {dialog(d.dialog);return;}
  if (b.hasAttribute('data-credits')) {creditsDialog();return;}
  if (b.hasAttribute('data-credit-download')) {download(new Blob([creditText()],{type:'text/plain;charset=utf-8'}),'credits.txt');return;}
  if (b.hasAttribute('data-close')) {$('#dialog').close();return;}
  if (b.hasAttribute('data-save') || b.id==='save-design') {saveDialog();return;}
  if (b.hasAttribute('data-import')) {$('#dialog').close();$('#import-file').click();return;}
  if (d.loadSaved!==undefined) {
    try {const saved=readSaved()[Number(d.loadSaved)];change(() => {state=normalizeProject(saved.project);restoreRendering(saved.project);});$('#dialog').close();toast('Design loaded');}
    catch (_) {toast('Could not load this design');}return;
  }
  if (d.deleteSaved!==undefined) {
    const saved=readSaved(), i=Number(d.deleteSaved);
    if (saved[i] && window.confirm('Delete the saved design “'+saved[i].name+'”?')) {
      saved.splice(i,1);localStorage.setItem('heraldry-studio-saved-v2',JSON.stringify(saved));dialog('designs');
    }return;
  }
  if (d.export) {exportDesign(d.export);return;}
  if (b.id==='export-button') {toggleExport();return;}
  if (b.id==='library-toggle') {
    const layout=$('.editor-layout');layout.classList.toggle('collapsed');
    const collapsed=layout.classList.contains('collapsed');
    b.innerHTML='<span>'+(collapsed?'›':'‹')+'</span>';b.title=collapsed?'Show library':'Collapse library';
    b.setAttribute('aria-label',b.title);resizeBoard();return;
  }
  if (b.id==='fit') {$('#zoom').value=43;resizeBoard();return;}
  if (b.hasAttribute('data-pixel-toggle')) {
    pixelMode=!pixelMode;savePixelPreference();render();return;
  }
  if (d.action==='undo') {historyStep(undoStack,redoStack);return;}
  if (d.action==='redo') {historyStep(redoStack,undoStack);return;}
  if (d.action==='random') {randomize();return;}
  if (d.action==='reset') {
    showDialog('Reset design','<p>Restore the starter choices? You can undo this change.</p>'+
      '<div class="dialog-actions"><button class="dark-button" data-close>Cancel</button><button class="red-button" data-reset-confirm>Reset</button></div>');return;
  }
  if (b.hasAttribute('data-reset-confirm')) {change(() => {state=starter();});$('#dialog').close();return;}
});
document.addEventListener('input',(event) => {
  if (event.target.id==='reference-search') {
    search=event.target.value;const position=event.target.selectionStart;
    renderLibrary();const input=$('#reference-search');input?.focus();input?.setSelectionRange(position,position);return;
  }
  if (event.target.id==='library-search') {search=event.target.value;renderResults();}
  if (event.target.id==='native-color') $('#hex-color').value=event.target.value;
  if (event.target.id==='zoom') resizeBoard();
});
document.addEventListener('change',async (event) => {
  if (handleAdvancedChange(event.target)) return;
  if (event.target.id==='pixel-size') {
    pixelSize=Number(event.target.value);savePixelPreference();renderBoard();return;
  }
  if (event.target.id==='mobile-sub') {navigate(section,event.target.value);return;}
  if (event.target.id==='import-file') {
    const file=event.target.files?.[0];event.target.value='';if(!file)return;
    try {const raw=JSON.parse(await file.text()), project=normalizeProject(raw);change(() => {state=project;restoreRendering(raw);});toast('Project imported');}
    catch (_) {toast('Invalid or unsupported project file');}
  }
});
document.addEventListener('submit',(event) => {
  if (event.target.id!=='save-form') return;
  event.preventDefault();
  const name=$('#save-name').value.trim();if(!name)return;
  try {
    const project={...projectData(),name}, saved=readSaved();
    saved.unshift({name,updated:new Date().toISOString(),project});
    localStorage.setItem('heraldry-studio-saved-v2',JSON.stringify(saved));
    change(() => {state.name=name;});$('#dialog').close();toast('Design saved locally');
  } catch (_) {toast('Could not save in this browser');}
});
document.addEventListener('keydown',(event) => {
  const typing=event.target.matches('input,textarea,select,[contenteditable=true]');
  if (event.key==='Escape') {$('#popover').hidden=true;colorTarget=null;closeExport();return;}
  if (event.key==='Enter' && event.target.id==='hex-color') {event.preventDefault();setColor(event.target.value);return;}
  if ((event.ctrlKey||event.metaKey) && !typing) {
    const k=event.key.toLowerCase();
    if(k==='z') {event.preventDefault();event.shiftKey?historyStep(redoStack,undoStack):historyStep(undoStack,redoStack);}
    if(k==='y') {event.preventDefault();historyStep(redoStack,undoStack);}
    if(k==='s') {event.preventDefault();saveDialog();}
  }
});
async function boot() {
  $$('[data-icon]').forEach((el) => {el.innerHTML=icon(el.dataset.icon);});
  try {
    const response=await fetch('assets/catalog.json');
    if (!response.ok) throw new Error('Catalog unavailable');
    catalog=(await response.json()).filter((a) => a.category!=='Top');
    const ids=new Set(catalog.map((a) => a.id));
    for (const manifest of ['assets/charges-extra.json','assets/charges-coverage.json','assets/charges-ai.json','assets/charges-reference.json','assets/charges-medieval.json','assets/charges-boreyko.json','assets/charges-site.json']) {
      try {
        const extra=await fetch(manifest);
        if (extra.ok) {
          for (const a of await extra.json()) {
            if (/^[a-z0-9][a-z0-9-]*$/.test(a.id) && !ids.has(a.id) &&
                ['Animal','Object','Plant','Symbol'].includes(a.category)) {
              catalog.push(a);ids.add(a.id);
            }
          }
        }
      } catch (error) {console.warn('Additional charge catalog unavailable',error);}
    }
    catalog=(await Promise.all(catalog.map(async (a) => {
      try {
        const r=await fetch('assets/art/'+a.id+'.png');
        if (!r.ok) throw new Error('Artwork unavailable: '+a.id);
        a.pngBytes=new Uint8Array(await r.arrayBuffer());
        a.palette=pngPalette(a.pngBytes);
        if (!a.palette) throw new Error('Invalid indexed PNG: '+a.id);
        return a;
      } catch (error) {console.warn(error);return null;}
    }))).filter(Boolean);
    try {
      const r=await fetch('assets/art-placement.json');
      if (r.ok) {
        const measurements=await r.json();
        catalog.forEach((a) => {a.placement=measurements[a.id];});
      }
    } catch (error) {console.warn('Optical placement data unavailable',error);}
    artMap=new Map(catalog.map((a) => [a.id,a]));
    if (!artMap.has(starter().charge)) throw new Error('Starter charge unavailable');
    for (const path of ['assets/international-presets.json','assets/international-home-presets.json','assets/international-studies.json']) {
      try {
        const r=await fetch(path);
        if (r.ok) internationalPresets.push(...(await r.json()).map((p) => ({...p,design:advNormalize(advPrepareReference(p.design))})));
      } catch (error) {console.warn('Reference designs unavailable',error);}
    }
    try {
      const r=await fetch('assets/reference-scope.json');
      if (r.ok) {
        const scope=new Set(await r.json());
        internationalPresets=internationalPresets.filter((p) => scope.has(p.id));
      }
    } catch (error) {console.warn('Reference selection unavailable',error);}
    try {
      const r=await fetch('assets/medieval.json');
      if (r.ok) {
        const db=await r.json();archive=db.entries||[];window.ARCHIVE_SCOPE=db.scope;
        modernExamples=(db.modernExamples||[]).map((e,i) => ({...e,id:'modern-'+i,category:'modern concept',confidence:'modern'}));
      }
    } catch (_) {}
    try {
      const current=localStorage.getItem('heraldry-studio-current-v2');
      if (current) state=normalizeProject(JSON.parse(current));
    } catch (_) {}
    try {
      const pref=JSON.parse(localStorage.getItem('heraldry-studio-pixel-v1')||'{}');
      pixelMode=pref.enabled===true;
      if ([64,96,128,256].includes(pref.size)) pixelSize=pref.size;
    } catch (_) {}
    renderSidebar();render();resizeBoard();
    new ResizeObserver(resizeBoard).observe($('#workspace'));
  } catch (error) {
    $('#library-content').innerHTML='<p class="panel-note">The artwork could not be loaded. Start the local server with Start Studio.cmd, then open the displayed address.</p>';
    console.error(error);
  }
}
boot();
