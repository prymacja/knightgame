'use strict';

const $ = (selector) => document.querySelector(selector);
const $$ = (selector) => Array.from(document.querySelectorAll(selector));
const esc = (value) => String(value ?? '').replace(/[&<>"']/g, (c) => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const clamp = (n, low, high) => Math.max(low, Math.min(high, n));
const uid = () => 'obj-' + Math.random().toString(36).slice(2, 11);
const ICONS = {
  layers:'<path d="m3 8 9-5 9 5-9 5-9-5Z"/><path d="m3 12 9 5 9-5M3 16l9 5 9-5"/>',
  shield:'<path d="M5 3h14v9c0 4-3 7-7 9-4-2-7-5-7-9V3Z"/>',
  heater:'<path d="M4 3h16v9c0 4-3 7-8 9-5-2-8-5-8-9V3Z"/>',
  flag:'<path d="M5 21V3m0 1h14l-3 5 3 5H5"/>',
  circle:'<circle cx="12" cy="12" r="8"/>',
  diamond:'<path d="m12 3 9 9-9 9-9-9 9-9Z"/>',
  custom:'<path d="M5 3h14v9c0 4-3 7-7 9-4-2-7-5-7-9V3Z"/><path d="M9 10h6m-3-3v6"/>',
  animal:'<path d="m5 7 3 2 4-5 4 5 3-2-1 8-6 5-6-5-1-8Z"/><path d="m8 13 2 1m6-1-2 1m-4 3h4"/>',
  crown:'<path d="m3 7 5 5 4-8 4 8 5-5-2 11H5L3 7Zm2 14h14"/>',
  plant:'<path d="M5 19C5 9 10 5 20 4c0 10-5 15-15 15Zm0 0 11-11"/>',
  person:'<circle cx="12" cy="7" r="3"/><path d="M5 21v-3c0-4 3-6 7-6s7 2 7 6v3"/>',
  cross:'<path d="M10 3h4v7h6v4h-6v7h-4v-7H4v-4h6V3Z"/>',
  upload:'<path d="M12 16V4m-5 5 5-5 5 5M4 17v4h16v-4"/>',
  download:'<path d="M12 3v12m-5-5 5 5 5-5M4 16v5h16v-5"/>',
  object:'<path d="m5 6 13 13m-2-16 5 5L8 21l-5-5L16 3Z"/>',
  template:'<rect x="3" y="3" width="18" height="18" rx="2"/><path d="M3 9h18M10 9v12"/>',
  pixels:'<path d="M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z"/>',
  palette:'<path d="M12 3a9 9 0 1 0 0 18h2a2 2 0 0 0 1-4c-1-1 0-3 2-3h2c3 0 3-4 1-7-2-3-5-4-8-4Z"/><circle cx="7.5" cy="11" r="1"/><circle cx="11" cy="7" r="1"/><circle cx="16" cy="8" r="1"/>',
  tools:'<path d="M14 6a5 5 0 0 0-6 6l-5 5 4 4 5-5a5 5 0 0 0 6-6l-4 3-3-3 3-4Z"/>',
  help:'<circle cx="12" cy="12" r="9"/><path d="M9 9a3 3 0 1 1 4 3c-1 1-1 2-1 3m0 3h.01"/>',
  settings:'<circle cx="12" cy="12" r="3"/><path d="m9 3 1 2h4l1-2 3 2-1 3 2 3 2 1-1 4-3 1-2 3-3 1-2-2-3-1-3 1-2-4 3-2V9L3 7l3-3 3 1Z"/>',
  chevron:'<path d="m6 9 6 6 6-6"/>',
  search:'<circle cx="10.5" cy="10.5" r="6.5"/><path d="m16 16 5 5"/>',
  undo:'<path d="M9 7 4 12l5 5M4 12h10a6 6 0 0 1 6 6"/>',
  redo:'<path d="m15 7 5 5-5 5m5-5H10a6 6 0 0 0-6 6"/>',
  magnet:'<path d="M5 4v9a7 7 0 0 0 14 0V4h-5v9a2 2 0 0 1-4 0V4H5Zm0 5h5m4 0h5"/>',
  paint:'<rect x="3" y="3" width="14" height="7" rx="2"/><path d="M17 6h3v7h-8v3m-2 0h4v5h-4z"/>',
  move:'<path d="M12 3v18M8 7l4-4 4 4M8 17l4 4 4-4"/>',
  flipH:'<path d="M12 3v3m0 3v3m0 3v3m0 3v1M9 6 3 18h6V6Zm6 0 6 12h-6V6Z"/>',
  flipV:'<path d="M3 12h3m3 0h3m3 0h3m3 0h1M6 9l12-6v6H6Zm0 6 12 6v-6H6Z"/>',
  align:'<path d="M3 12h18m-15-3-3 3 3 3m12-6 3 3-3 3"/>',
  lock:'<rect x="5" y="10" width="14" height="11" rx="2"/><path d="M8 10V7a4 4 0 0 1 8 0v3"/>',
  unlock:'<rect x="5" y="10" width="14" height="11" rx="2"/><path d="M9 10V7a4 4 0 0 1 7-3"/>',
  eye:'<path d="M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12Z"/><circle cx="12" cy="12" r="3"/>',
  eyeOff:'<path d="m3 3 18 18M10 5c7-1 12 7 12 7a19 19 0 0 1-4 5M6 7a20 20 0 0 0-4 5s4 7 10 7a12 12 0 0 0 4-1"/>',
  copy:'<rect x="8" y="8" width="12" height="13" rx="2"/><path d="M15 8V5a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v10a2 2 0 0 0 2 2h3"/>',
  trash:'<path d="M4 6h16M9 6V3h6v3m3 0-1 15H7L6 6m4 4v7m4-7v7"/>',
  fit:'<path d="M8 3H3v5m13-5h5v5M3 16v5h5m13-5v5h-5"/>',
  zoomOut:'<circle cx="10" cy="10" r="6"/><path d="m15 15 6 6M7 10h6"/>',
  text:'<path d="M4 7V4h16v3M12 4v17m-4 0h8"/>',
  rotate:'<path d="M20 7v5h-5M4 17v-5h5"/><path d="M5 9a8 8 0 0 1 14-2l1 5M4 12l1 5a8 8 0 0 0 14-2"/>',
  plus:'<path d="M12 4v16M4 12h16"/>',
  book:'<path d="M12 6c-3-3-6-3-9-2v15c3-1 6-1 9 2 3-3 6-3 9-2V4c-3-1-6-1-9 2Zm0 0v15"/>',
  close:'<path d="m5 5 14 14M19 5 5 19"/>',
  up:'<path d="m6 15 6-6 6 6"/>',
  down:'<path d="m6 9 6 6 6-6"/>',
  save:'<path d="M4 3h14l3 3v15H3V3h1Zm3 0v7h10V3M7 21v-8h10v8"/>'
};
const icon = (name) => '<svg class="icon" viewBox="0 0 24 24" aria-hidden="true">' + (ICONS[name] || ICONS.diamond) + '</svg>';
const tool = (action, name, title, extra = '') => '<button class="tool-btn ' + extra + '" data-action="' + action + '" title="' + esc(title) + '" aria-label="' + esc(title) + '">' + icon(name) + '</button>';
const SHAPES = {Heater:'M0 0H100V64Q98 98 50 130Q2 98 0 64Z'};
const PATTERNS = [
  ['Plain','plain'], ['Pale','pale'], ['Fess','fess'], ['Bend','bend'],
  ['Cross','cross'], ['Saltire','saltire'], ['Chevron','chevron'], ['Pile','pile'],
  ['Chief','chief'], ['Bordure','bordure'], ['Canton','canton'], ['Flaunches','flaunches'],
  ['Chequy','chequy'], ['Barry','barry'], ['Per pale','perpale'], ['Per fess','perfess'],
  ['Quarterly','quarterly'], ['Gyronny','gyronny'], ['Bend sinister','sinister'], ['Lozengy','lozengy'],
  ['Per saltire','persaltire'], ['Paly','paly'], ['Bendy','bendy'], ['Semy of lozenges','semy'],
  ['Ermine','ermine'], ['Vair','vair'], ['Countervair','countervair'], ['Potent','potent'],
  ['Counterpotent','counterpotent'], ['Barry bendy','barry-bendy'], ['Paly bendy','paly-bendy'],
  ['Papellony','papellony'], ['Plumetty','plumetty'], ['Fretty','fretty'], ['Masoned','masoned']
];
const TINCTURES = [
  ['Or','#f1c400'], ['Sable','#101010'], ['Gules','#bb202d'], ['Azure','#11488f'],
  ['Vert','#28642f'], ['Argent','#e9e9e5'], ['Purpure','#713d80'], ['Tenné','#b66a36'],
  ['Sanguine','#74313a'], ['Iron','#92979b'], ['Ivory','#f2e2bd'], ['Bronze','#8f5a2e']
];

// Hidden artwork remains available when opening an older project.
const OUT_OF_SCOPE_ART = new Set([
  'yin-yang','ugandan-shield-emblem','roman-letters-spqr',
  'maple-leaves-conjoined','reference-maple-leaf','coverage-icicle',
  'helm-and-mantling-2','helm-and-mantling-3','helm-and-mantling-4',
  'studio-helm','studio-crown'
]);
// Review choices may hide every drawing in a group. Keep the IDs available
// when loading older projects.
const USER_HIDDEN_ART = new Set([
  'medieval-lion-queue-nowed',
  'medieval-lion-regardant',
  'reference-lion-queue-nowed',
  'reference-lion-regardant',
]);
// Several source collections contain the same charge. Prefer a single
// selectable illustration while retaining the other IDs for saved projects.
const ART_ALIASES = {
  'castle-3':'extra-castle-14',
  'coverage-cross-crosslet-fitchy-1':'cross-crosslet-fitchy',
  'coverage-cross-patonce-1':'cross-patonce',
  'coverage-eye-4':'coverage-eye-3',
  'coverage-lion-13':'coverage-lion-2',
  'coverage-lion-couchant-2':'medieval-lion-couchant',
  'coverage-lion-passant-6':'lion-passant-1',
  'crescent-1':'crescent',
  'cross':'reference-greek-cross',
  'cross-couped-2':'reference-greek-cross',
  'cross-formee':'coverage-cross-formy-1',
  'crown-2':'coverage-crown-2',
  'dragon-5':'dragon-1',
  'dragon-7':'dragon-1',
  'extra-dolphin-6':'medieval-dolphin',
  'george-cross':'reference-greek-cross',
  'lion-1':'coverage-lion-2',
  'lion-8':'coverage-lion-2',
  'mullet-of-5-points-1-1':'mullet',
  'reference-horse-passant':'extra-horse-salient-1',
  'reference-lion-guardant':'medieval-lion-guardant',
  'reference-lion-sejant-guardant':'medieval-lion-sejant-guardant',
  'reference-lion-statant-guardant':'medieval-lion-statant-guardant',
};
const ART_NAMES = {
  'latin-cross':'Christian cross (Latin)',
  'lion-1':'Lion rampant','lion-8':'Lion rampant (Kolfinnsson)',
  'eagle-1':'Eagle (Bossewell)','eagle-2':'Eagle (Viking Answer Lady)',
  'dragon-1':'Dragon rampant','dragon-5':'Dragon walking',
  'extra-horse-salient-1':'Horse salient',
  'reference-greek-cross':'Greek cross',
  'coverage-cross-formy-1':'Cross formée',
  'cross-crosslet-fitchy':'Cross crosslet fitchée',
  'coverage-moors-head-couped-1':"Moor's head couped",
  'coverage-eagles-head-erased-2':"Eagle's head erased",
  'coverage-cocks-head-erased-1':"Cock's head erased",
  'coverage-falcons-head-erased-1':"Falcon's head erased",
  'coverage-horses-head-erased':"Horse's head erased",
  'coverage-ravens-head-erased-1':"Raven's head erased",
  'leopards-head':"Leopard's head cabossed",
  'argent-cloth-face':"Veronica's veil",
  'extra-triskelion-of-legs-1':'Triskelion of legs'
};
function canonicalArtId(id) { return ART_ALIASES[id] || id; }
function artDisplayName(art) { return ART_NAMES[art.id] || art.name; }
function selectableArt(art) {
  return !!art && art.category!=='Top' && !OUT_OF_SCOPE_ART.has(art.id)
    && !USER_HIDDEN_ART.has(art.id)
    && canonicalArtId(art.id)===art.id;
}
let nextClip = 0;
function vairSvg(color, kind='vair', count=5) {
  const c=esc(color), size=100/clamp(Math.round(count),3,12);
  const bell=[[0,1],[.25,.75],[.25,.25],[.5,0],[.75,.25],[.75,.75],[1,1]];
  const counter=[...bell,[.75,1.25],[.75,1.75],[.5,2],[.25,1.75],[.25,1.25]];
  const stepped=[[0,1],[.25,1],[.25,.25],[.5,.25],[.5,0],[.5,.25],[.75,.25],[.75,1],[1,1]];
  const counterStepped=[...stepped,[.75,1],[.75,1.75],[.5,1.75],[.5,2],[.25,1.75],[.25,1]];
  const tile=kind==='countervair'?counter:kind==='potent'?stepped:kind==='counterpotent'?counterStepped:bell;
  let out='';
  for (let row=-2;row<=Math.ceil(130/size)+1;row++) {
    for (let col=-1;col<=Math.ceil(100/size)+1;col++) {
      const x=(col+(Math.abs(row)%2)*.5)*size, y=row*size;
      const points=tile.map(([a,b]) => (x+a*size).toFixed(3)+','+(y+b*size).toFixed(3)).join(' ');
      out+='<polygon points="'+points+'" fill="'+c+'"/>';
    }
  }
  return out;
}
function patternSvg(pattern, secondary) {
  const c = esc(secondary);
  const p = (d) => '<path d="' + d + '" fill="' + c + '" stroke="#111" stroke-width=".8" stroke-linejoin="round"/>';
  const r = (x,y,w,h) => '<rect x="' + x + '" y="' + y + '" width="' + w + '" height="' + h + '" fill="' + c + '" stroke="#111" stroke-width=".8"/>';
  switch (pattern) {
    case 'pale': return r(35,-2,30,134);
    case 'fess': return r(-2,46,104,38);
    case 'bend': return p('M-16 0H13L116 103V136H91L-16 29Z');
    case 'sinister': return p('M87 0H116V27L10 136H-16V104Z');
    case 'cross': return p('M35 -2H65V46H102V83H65V132H35V83H-2V46H35Z');
    case 'saltire': return p('M-16 0H15L50 43 85 0H116V17L65 65 116 113V134H84L50 87 16 134H-16V113L35 65-16 17Z');
    case 'chevron': return p('M-2 77 50 36 102 77V104L50 64-2 104Z');
    case 'pile': return p('M12 -2H88L50 103Z');
    case 'chief': return r(-2,-2,104,35);
    case 'bordure': return p('M-2-2H102V132H-2ZM15 15V75Q15 99 50 114Q85 99 85 75V15Z');
    case 'canton': return r(-2,-2,39,39);
    case 'flaunches': return p('M-2-2Q70 65-2 132ZM102-2Q30 65 102 132Z');
    case 'perpale': return r(50,-2,52,134);
    case 'perfess': return r(-2,65,104,67);
    case 'quarterly': return r(50,-2,52,67) + r(-2,65,52,67);
    case 'gyronny': return p('M50 65 0 0H50ZM50 65 100 0V65ZM50 65 100 130H50ZM50 65 0 130V65Z');
    case 'persaltire': return p('M-2-2 50 65 102-2ZM-2 132 50 65 102 132Z');
    case 'paly': return Array.from({length:4},(_,i) => r(i*25,-2,12.5,134)).join('');
    case 'bendy': return Array.from({length:7},(_,i) => p('M'+(-130+i*29)+' -2h15l135 134h-15Z')).join('');
    case 'semy': {
      let out='';
      for (let y=0;y<6;y++) for (let x=0;x<5;x++) out+=p('M'+(x*24+(y%2?12:0))+' '+(y*25)+'l4 6-4 6-4-6Z');
      return out;
    }
    case 'ermine': {
      let out='';
      for (let y=0;y<7;y++) for (let x=0;x<5;x++) {
        const px=x*24+(y%2?12:0), py=y*20-2;
        out+='<g transform="translate('+px+' '+py+')" fill="'+c+'">'+
          '<circle cx="0" cy="0" r="1.7"/><circle cx="-4" cy="2" r="1.5"/><circle cx="4" cy="2" r="1.5"/>'+
          '<path d="M0 3Q-2 8-5 12L0 10 5 12Q2 8 0 3Z"/></g>';
      }
      return out;
    }
    case 'vair': return vairSvg(secondary);
    case 'countervair': case 'potent': case 'counterpotent': return vairSvg(secondary,pattern);
    case 'barry-bendy': case 'paly-bendy': case 'papellony': case 'plumetty': case 'fretty': case 'masoned':
      return advFieldPattern({kind:pattern,colors:['',c],count:8,line:'straight'});
    case 'barry': return Array.from({length:5}, (_,i) => r(-2, i*26, 104, 13)).join('');
    case 'chequy': {
      let out = '';
      for (let y=0;y<10;y++) for (let x=0;x<8;x++) if ((x+y)%2===0) out += r(x*12.5,y*13,12.5,13);
      return out;
    }
    case 'lozengy': {
      let out = '';
      for (let y=0;y<7;y++) for (let x=0;x<5;x++) out += p('M'+(x*25+(y%2?12.5:0))+' '+(y*22-11)+'l12.5 11-12.5 11-12.5-11Z');
      return out;
    }
    default: return '';
  }
}
function shieldSvg(obj, id) {
  const d = SHAPES.Heater;
  const clip = 'shield-clip-' + id;
  const stroke = esc(obj.stroke || '#101010');
  // Native plates are clipped with a matching hard-alpha heater after
  // rasterization. Keep their source field fully opaque to avoid a second
  // anti-aliased clip producing stray colors at the tapered point.
  if (obj.fieldPlate===true) return '<rect x="-2" y="-2" width="104" height="134" fill="'+esc(obj.color)+'"/>'+
    (obj.flipPattern ? '<g transform="translate(100 0) scale(-1 1)">'+patternSvg(obj.pattern,obj.secondary)+'</g>' : patternSvg(obj.pattern,obj.secondary));
  return '<defs><clipPath id="' + clip + '"><path d="' + d + '"/></clipPath></defs>' +
    '<path d="' + d + '" fill="' + esc(obj.color) + '"/>' +
    '<g clip-path="url(#' + clip + ')">' +
    (obj.flipPattern ? '<g transform="translate(100 0) scale(-1 1)">' + patternSvg(obj.pattern, obj.secondary) + '</g>' : patternSvg(obj.pattern, obj.secondary)) + '</g>' +
    (obj.outline===false ? '' : '<path d="' + d + '" fill="none" stroke="' + stroke + '" stroke-width="' + (obj.strokeWidth ?? 1.1) + '" stroke-linejoin="round"/>');
}
let catalog = [], archive = [], modernExamples = [], artMap = new Map(), imageCache = new Map();
function pngPalette(bytes) {
  for (let p=8;p+12<=bytes.length;) {
    const length=((bytes[p]<<24)|(bytes[p+1]<<16)|(bytes[p+2]<<8)|bytes[p+3])>>>0;
    if (p+12+length>bytes.length) break;
    if (String.fromCharCode(...bytes.subarray(p+4,p+8))==='PLTE') return {start:p+8,length,crc:p+8+length};
    p+=length+12;
  }
  return null;
}
function pngCrc(bytes,start,end) {
  let crc=0xffffffff;
  for (let i=start;i<end;i++) {
    crc^=bytes[i];
    for (let j=0;j<8;j++) crc=(crc>>>1)^((crc&1)?0xedb88320:0);
  }
  return (crc^0xffffffff)>>>0;
}
function pngDataUrl(bytes) {
  let binary='';
  for (let i=0;i<bytes.length;i+=8192) binary+=String.fromCharCode(...bytes.subarray(i,i+8192));
  return 'data:image/png;base64,'+btoa(binary);
}
function rasterArtUrl(art,color,stroke) {
  if (!art?.pngBytes) return '';
  const bytes=art.pngBytes.slice(), palette=art.palette||pngPalette(bytes);
  if (!palette) return '';
  const rgb=(hex) => [1,3,5].map((i) => parseInt(hex.slice(i,i+2),16));
  const fill=rgb(color), outline=rgb(stroke);
  const dark=(v) => .2126*v[0]+.7152*v[1]+.0722*v[2]<55;
  const ink=dark(fill)&&dark(outline)?[166,166,160]:outline;
  for (let i=palette.start;i<palette.start+palette.length;i+=3) {
    const original=[bytes[i],bytes[i+1],bytes[i+2]];
    if (Math.max(...original)-Math.min(...original)>8) continue;
    const luminance=(original[0]+original[1]+original[2])/3;
    const t=clamp((luminance-32)/158,0,1);
    const low=art.aiAssisted?[16,16,16]:ink;
    for (let channel=0;channel<3;channel++) bytes[i+channel]=Math.round(low[channel]*(1-t)+fill[channel]*t);
  }
  const crc=pngCrc(bytes,palette.start-4,palette.crc);
  new DataView(bytes.buffer,bytes.byteOffset,bytes.byteLength).setUint32(palette.crc,crc);
  return pngDataUrl(bytes);
}
function artUrl(id, color, stroke = '#101010') {
  const key=id+'|'+color+'|'+stroke;
  if (imageCache.has(key)) return imageCache.get(key);
  const url=rasterArtUrl(artMap.get(id),color,stroke);
  if (!url) return '';
  if (imageCache.size>=128) imageCache.delete(imageCache.keys().next().value);
  imageCache.set(key,url);
  return url;
}
function artFit(art,x,y,w,h,stretch=false) {
  if (stretch || !art?.pngBytes) return [x,y,w,h];
  const m=art.placement||{}, bytes=art.pngBytes;
  const view=new DataView(bytes.buffer,bytes.byteOffset,bytes.byteLength);
  const iw=m.width||view.getUint32(16), ih=m.height||view.getUint32(20);
  // Give the visible mass a modest correction while keeping the entire
  // image inside its fitting area.
  const ax=.5+clamp(((m.centerX??.5)-.5)*.5,-.05,.05);
  const ay=.5+clamp(((m.centerY??.5)-.5)*.35,-.04,.04);
  const scale=Math.min(w/(2*Math.max(ax,1-ax)*iw),h/(2*Math.max(ay,1-ay)*ih));
  const aw=iw*scale, ah=ih*scale;
  return [x+w/2-ax*aw,y+h/2-ay*ah,aw,ah];
}
