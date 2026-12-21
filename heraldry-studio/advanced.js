'use strict';

// Coordinates for the field are expressed in a 100 × 130 space. Charges are
// fitted to their allotted boxes, including inside divisions and small shields.
const ADV_FIELDS = ['solid','per-pale','per-fess','per-bend','per-bend-sinister',
  'per-chevron','per-saltire','tierced-pale','tierced-fess','tierced-pall',
  'tierced-pall-reversed','quarterly','gyronny','barry','paly','bendy',
  'bendy-sinister','barry-bendy','paly-bendy','chequy','lozengy','fusilly','chevronny','fretty','semy',
  'vair','countervair','potent','counterpotent','ermine','ermines','erminois',
  'pean','masoned','papellony','plumetty','honeycomb'];
const ADV_ORDINARIES = ['fess','pale','bend','bend-sinister','cross','nordic-cross','cross-patonce','cross-bottony','saltire',
  'chevron','chief','base','bordure','canton','orle','flaunches','pile','quarter',
  'gyron','lozenge','inescutcheon','pall','pall-reversed','pile-reversed','tressure','double-tressure','tressure-flory','double-tressure-flory'];
const ADV_LAYOUTS = ['center','2-1','1-2','2-2','3-2','3-2-1','4-3-2-1','fess','pale',
  'bend','bend-sinister','chevron','saltire','cross','orle','semy','chief',
  'base','on-fess','on-pale','on-bend','on-bend-sinister','on-chevron',
  'on-bordure','on-pall','in-chief','in-base','between','in-cross','in-saltire'];
const ADV_LINES = ['straight','wavy','indented','engrailed','invected','nebuly',
  'dancetty','embattled','dovetailed','potenty','flory','patonce','voided','couped'];
const ADV_COLORS = {
  or:'#f1c400',argent:'#e9e9e5',gules:'#bb202d',azure:'#11488f',
  vert:'#28642f',sable:'#101010',purpure:'#713d80',tenne:'#b66a36',
  sanguine:'#74313a',murrey:'#71334b','bleu-celeste':'#6aa6d3',
  proper:'#b66a36',iron:'#92979b',ivory:'#f2e2bd',bronze:'#8f5a2e'
};
function advFromSimple(s) {
  const c=s.colors, ordinary={
    pale:'pale',fess:'fess',bend:'bend',sinister:'bend-sinister',cross:'cross',
    saltire:'saltire',chevron:'chevron',pile:'pile',chief:'chief',bordure:'bordure',
    canton:'canton',flaunches:'flaunches'
  };
  const fields={perpale:'per-pale',perfess:'per-fess',quarterly:'quarterly',
    gyronny:'gyronny',persaltire:'per-saltire',chequy:'chequy',barry:'barry',
    paly:'paly',bendy:'bendy',lozengy:'lozengy',semy:'semy',ermine:'ermine',vair:'vair',
    'barry-bendy':'barry-bendy','paly-bendy':'paly-bendy',papellony:'papellony',
    plumetty:'plumetty',fretty:'fretty',masoned:'masoned',potent:'potent',
    countervair:'countervair',counterpotent:'counterpotent'};
  const field={kind:fields[s.pattern]||'solid',colors:[c.field,c.pattern],
    flip:s.flipPattern===true && !ordinary[s.pattern]};
  if (s.pattern==='semy') field.charge='lozenge';
  const layers=[];
  if (ordinary[s.pattern]) layers.push({type:'ordinary',kind:ordinary[s.pattern],
    color:c.pattern,count:1,flip:s.flipPattern===true});
  layers.push({type:'charges',art:s.charge,color:c.charge,count:1,layout:'center',flip:s.flipCharge===true});
  return advNormalize({field,layers});
}
// The linked drawings use elongated passant lions in a pale. Their source
// tracings have a compact silhouette, so fit these particular reference rows
// to the horizontal space available.
function advPrepareReference(design) {
  if (!design) return design;
  for (const part of design.field?.parts||[]) advPrepareReference(part);
  const passant=new Set(['lion-passant-1','coverage-lion-passant-6',
    'coverage-lion-passant-guardant-4','reference-lion-passant-reguardant']);
  for (const layer of design.layers||[]) {
    if (layer.type==='charges' && layer.layout==='pale' && layer.count>1 && passant.has(layer.art)) layer.stretch=true;
    if (layer.type==='escutcheon') advPrepareReference(layer.design);
  }
  return design;
}
function advColor(value, fallback='#101010') {
  const key=String(value||'').toLowerCase().replace(/é/g,'e').replace(/\s+/g,'-');
  return /^#[\da-f]{6}$/i.test(key)?key:(ADV_COLORS[key]||fallback);
}
function advChoice(value, choices, fallback) {
  return choices.includes(value)?value:fallback;
}
function advNumber(value, fallback, min, max) {
  return Number.isFinite(Number(value))?Math.max(min,Math.min(max,Math.round(Number(value)))):fallback;
}
function advNormalize(raw, depth=0) {
  if (!raw || typeof raw!=='object' || depth>5) return null;
  const f=raw.field||{}, kind=advChoice(f.kind,ADV_FIELDS,'solid');
  const colors=(Array.isArray(f.colors)?f.colors:[]).slice(0,4).map((c) => advColor(c));
  if (!colors.length) colors.push(ADV_COLORS.argent);
  if (colors.length===1 && kind!=='solid') colors.push(ADV_COLORS.gules);
  const field={kind,colors,count:advNumber(f.count,kind==='quarterly'?4:kind==='semy'?20:8,2,24),
    line:advChoice(f.line,ADV_LINES,'straight'),flip:f.flip===true};
  if (typeof f.charge==='string' && /^[a-z0-9][a-z0-9-]*$/.test(f.charge)) field.charge=f.charge;
  if (Array.isArray(f.parts) && depth<5) {
    const parts=f.parts.slice(0,24).map((p) => advNormalize(p,depth+1));
    if (parts.length && parts.every(Boolean)) field.parts=parts;
  }
  if (Array.isArray(f.boxes)) field.boxes=f.boxes.slice(0,16).map(advBox);
  const layers=(Array.isArray(raw.layers)?raw.layers:[]).slice(0,40).map((l) => {
    if (!l || typeof l!=='object') return null;
    const color=advColor(l.color,ADV_COLORS.gules);
    if (l.type==='ordinary') return {type:'ordinary',kind:advChoice(l.kind,ADV_ORDINARIES,'fess'),
      color,count:advNumber(l.count,1,1,12),line:advChoice(l.line,ADV_LINES,'straight'),
      fillPattern:advChoice(l.fillPattern||l.line,['ermine','ermines','erminois','pean','vair','countervair','potent','counterpotent'],null),
      cotise:l.cotise?advColor(l.cotise):null,
      edgeColor:l.edgeColor?advColor(l.edgeColor):null,
      thickness:advNumber(l.thickness,20,3,40),
      counterchanged:l.counterchanged===true,flip:l.flip===true};
    if (l.type==='charges' && /^[a-z0-9][a-z0-9-]*$/.test(l.art||'')) {
      const out={type:'charges',art:l.art,color,count:advNumber(l.count,1,1,120),
        layout:advChoice(l.layout,ADV_LAYOUTS,'center'),counterchanged:l.counterchanged===true,
        flip:l.flip===true,stretch:l.stretch===true,rotate:advNumber(l.rotate,0,-180,180)};
      if (Array.isArray(l.box)) out.box=advBox(l.box);
      return out;
    }
    if (l.type==='lettering') {
      return {type:'lettering',text:String(l.text||'A').toUpperCase().replace(/[^A-Z0-9]/g,'').slice(0,6)||'A',
        color,box:advBox(l.box||[10,23,80,42]),flip:l.flip===true,rotate:advNumber(l.rotate,0,-180,180)};
    }
    if (l.type==='escutcheon' && depth<5) {
      const design=advNormalize(l.design,depth+1);
      if (design) return {type:'escutcheon',design,box:advBox(l.box||[30,40,40,50]),flip:l.flip===true};
    }
    return null;
  }).filter(Boolean);
  return {field,layers,flip:raw.flip===true};
}
function advBox(box) {
  const b=Array.isArray(box)?box:[0,0,100,130];
  const fit=(v,f,min,max) => Number.isFinite(Number(v))?Math.max(min,Math.min(max,Number(v))):f;
  return [fit(b[0],0,0,100),fit(b[1],0,0,130),
    fit(b[2],100,1,100),fit(b[3],130,1,130)];
}
const advPts = (p) => p.map((v) => v.map((n) => +n.toFixed(2)).join(' ')).join(' L');
const advPoly = (p) => 'M'+advPts(p)+'Z';
function advEdge(a,b,line='straight',amp=3) {
  if (line==='straight' || ['flory','patonce','voided','couped'].includes(line)) return [a,b];
  const dx=b[0]-a[0],dy=b[1]-a[1],len=Math.hypot(dx,dy)||1;
  const nx=-dy/len,ny=dx/len,cycles=Math.max(2,Math.round(len/(line==='dancetty'?28:18)));
  const steppedLines={
    embattled:[[0,0],[.25,0],[.25,1],[.75,1],[.75,0],[1,0]],
    dovetailed:[[0,0],[.34,0],[.22,1],[.78,1],[.66,0],[1,0]],
    potenty:[[0,0],[.34,0],[.34,.55],[.2,.55],[.2,1],[.8,1],[.8,.55],[.66,.55],[.66,0],[1,0]],
  };
  if (steppedLines[line]) {
    const points=[];
    for (let i=0;i<cycles;i++) for (const [t,v] of steppedLines[line]) {
      const u=(i+t)/cycles;
      points.push([a[0]+dx*u+nx*amp*v,a[1]+dy*u+ny*amp*v]);
    }
    return points;
  }
  const pts=[], steps=cycles*16;
  for(let i=0;i<=steps;i++) {
    const t=i/steps,u=(t*cycles)%1;
    let v=0;
    if (line==='wavy') v=Math.sin(2*Math.PI*u);
    else if (line==='nebuly') v=Math.sin(2*Math.PI*u)+.25*Math.sin(6*Math.PI*u);
    else if (line==='engrailed'||line==='invected') v=(line==='engrailed'?-1:1)*Math.sqrt(Math.max(0,1-(2*u-1)**2));
    else if (line==='embattled'||line==='potenty'||line==='dovetailed') {
      v=u>.25&&u<.75?1:0;
      if (line==='dovetailed' && u>.25&&u<.75) v=1-(Math.abs(u-.5)*.8);
    } else v=1-Math.abs(2*u-1)*2;
    if (i===0||i===steps) v=0;
    const m=amp*(line==='dancetty'?1.7:1)*v;
    pts.push([a[0]+dx*t+nx*m,a[1]+dy*t+ny*m]);
  }
  return pts;
}
function advDecorated(points,line='straight',amp=2) {
  if (line==='straight') return advPoly(points);
  const all=[];
  for(let i=0;i<points.length;i++) all.push(...advEdge(points[i],points[(i+1)%points.length],line,amp).slice(0,-1));
  return advPoly(all);
}
function advRegions(kind,count=8,line='straight',boxes=null) {
  const W=100,H=130, rect=(x,y,w,h) => [[x,y],[x+w,y],[x+w,y+h],[x,y+h]];
  if (kind==='quarterly' && Array.isArray(boxes) && boxes.length) return boxes.map((b) => rect(...b));
  const edge=(a,b) => advEdge(a,b,line,2);
  let e;
  switch(kind) {
    case 'per-pale': e=edge([50,0],[50,H]);return [[[0,0],...e,[0,H]],[...e.slice().reverse(),[W,0],[W,H]]];
    case 'per-fess': e=edge([0,65],[W,65]);return [[[0,0],[W,0],...e.slice().reverse()],[...e,[W,H],[0,H]]];
    case 'per-bend': e=edge([0,0],[W,H]);return [[[0,0],[W,0],...e.slice().reverse()],[...e,[0,H]]];
    case 'per-bend-sinister': e=edge([W,0],[0,H]);return [[[0,0],...e],[...e,[W,H],[W,0]]];
    case 'per-chevron': e=[...edge([0,85],[50,38]),...edge([50,38],[W,85]).slice(1)];return [[[0,0],[W,0],...e.slice().reverse()],[...e,[W,H],[0,H]]];
    case 'per-saltire': return [[[0,0],[W,0],[50,65]],[[W,0],[W,H],[50,65]],[[W,H],[0,H],[50,65]],[[0,H],[0,0],[50,65]]];
    case 'tierced-pale': return [rect(0,0,W/3,H),rect(W/3,0,W/3,H),rect(2*W/3,0,W/3,H)];
    case 'tierced-fess': return [rect(0,0,W,H/3),rect(0,H/3,W,H/3),rect(0,2*H/3,W,H/3)];
    case 'tierced-pall': return [[[0,0],[W,0],[50,65]],[[0,0],[50,65],[0,H]],[[W,0],[W,H],[0,H],[50,65]]];
    case 'tierced-pall-reversed': return [[[0,H],[W,H],[50,65]],[[0,0],[50,65],[0,H]],[[0,0],[W,0],[W,H],[50,65]]];
    case 'quarterly': {
      const n=[4,6,9,11,12,16].includes(count)?count:4;
      const cols=n===4?2:n===6?3:n===9?3:n<=12?3:4, rows=Math.ceil(n/cols);
      return Array.from({length:n},(_,i) => {
        const x=(i%cols)*W/cols,y=Math.floor(i/cols)*H/rows,w=W/cols,h=H/rows;
        if (line==='straight') return rect(x,y,w,h);
        const hEdge=(a,b,inside) => inside?advEdge(a,b,line,2):[a,b];
        const top=hEdge([x,y],[x+w,y],y>0);
        const right=hEdge([x+w,y],[x+w,y+h],x+w<W-.01);
        const bottom=hEdge([x,y+h],[x+w,y+h],y+h<H-.01).reverse();
        const left=hEdge([x,y],[x,y+h],x>0).reverse();
        return [...top.slice(0,-1),...right.slice(0,-1),...bottom.slice(0,-1),...left.slice(0,-1)];
      });
    }
    case 'gyronny': {
      const n=Math.max(4,Math.min(24,count%2?count+1:count)), cx=50,cy=65;
      const boundary=(a) => {const dx=Math.cos(a),dy=Math.sin(a),s=Math.min(50/(Math.abs(dx)||1e-8),65/(Math.abs(dy)||1e-8));return [cx+dx*s,cy+dy*s];};
      return Array.from({length:n},(_,i) => {
        const a=-Math.PI/2+i*2*Math.PI/n,b=-Math.PI/2+(i+1)*2*Math.PI/n;
        const p=boundary(a),q=boundary(b), corners=[[0,0],[W,0],[W,H],[0,H]];
        const inside=corners.filter(([x,y]) => {let t=Math.atan2(y-cy,x-cx);while(t<a)t+=2*Math.PI;return t>a&&t<b;});
        inside.sort((p,q) => Math.atan2(p[1]-cy,p[0]-cx)-Math.atan2(q[1]-cy,q[0]-cx));
        return [[cx,cy],p,...inside,q];
      });
    }
    default:return [];
  }
}
function advBounds(points) {
  const xs=points.map((p) => p[0]),ys=points.map((p) => p[1]);
  const x=Math.max(0,Math.min(...xs)),y=Math.max(0,Math.min(...ys));
  return [x,y,Math.max(1,Math.min(100,Math.max(...xs))-x),Math.max(1,Math.min(130,Math.max(...ys))-y)];
}
function advRegionIndex(kind,i,total) {
  if (kind==='quarterly') {
    const cols=total===4?2:total<=12?3:4;
    return ((i%cols)+Math.floor(i/cols))%2;
  }
  return i%2;
}
function advFieldPattern(field) {
  const kind=field.kind, c=field.colors[1]||field.colors[0], n=Math.max(2,Math.min(24,field.count||8));
  const rect=(x,y,w,h) => '<rect x="'+x+'" y="'+y+'" width="'+w+'" height="'+h+'" fill="'+c+'"/>';
  const poly=(p) => '<path d="'+advPoly(p)+'" fill="'+c+'"/>';
  let out='';
  if (kind==='barry'||kind==='paly') {
    for(let i=1;i<n;i+=2) {
      if (kind==='barry') {
        const y=i*130/n,h=130/n;
        out+=field.line==='straight'?rect(0,y,100,h):
          '<path d="'+advDecorated([[0,y],[100,y],[100,y+h],[0,y+h]],field.line,2)+'" fill="'+c+'"/>';
      } else {
        const x=i*100/n,w=100/n;
        out+=field.line==='straight'?rect(x,0,w,130):
          '<path d="'+advDecorated([[x,0],[x+w,0],[x+w,130],[x,130]],field.line,2)+'" fill="'+c+'"/>';
      }
    }
  } else if (kind==='barry-bendy'||kind==='paly-bendy') {
    const w=100/n,h=130/n,slant=kind==='barry-bendy'?h:w;
    for (let y=-n;y<2*n;y++) for (let x=-n;x<2*n;x++) if ((x+y)%2===0) {
      if (kind==='barry-bendy') {
        const px=x*w+y*slant,py=y*h;
        out+=poly([[px,py],[px+w,py],[px+w+slant,py+h],[px+slant,py+h]]);
      } else {
        const px=x*w,py=y*h+x*slant;
        out+=poly([[px,py],[px+w,py+slant],[px+w,py+h+slant],[px,py+h]]);
      }
    }
  } else if (kind==='papellony'||kind==='plumetty'||kind==='honeycomb') {
    const w=100/Math.max(4,n),h=w*(kind==='plumetty'?1.5:.65);
    for (let y=-2;y<Math.ceil(130/h)+1;y++) for (let x=-1;x<Math.ceil(100/w)+1;x++) {
      const px=x*w+(Math.abs(y)%2?w/2:0),py=y*h;
      if (kind==='papellony') {
        out+='<path d="M'+px+' '+py+'q'+(w/2)+' '+(h*2)+' '+w+' 0" fill="none" stroke="'+c+'" stroke-width=".8"/>';
      } else if (kind==='plumetty') {
        out+='<path d="M'+(px+w/2)+' '+py+'q'+(w*.65)+' '+(h*.5)+' 0 '+h+'q'+(-w*.65)+' '+(-h*.5)+' 0 '+(-h)+'Z M'+(px+w/2)+' '+(py+h*.2)+'v'+(h*.65)+'" fill="none" stroke="'+c+'" stroke-width=".7"/>';
      } else {
        const points=[[px+w*.25,py],[px+w*.75,py],[px+w,py+h*.5],[px+w*.75,py+h],[px+w*.25,py+h],[px,py+h*.5]];
        out+='<path d="'+advPoly(points)+'" fill="none" stroke="'+c+'" stroke-width=".8"/>';
      }
    }
  } else if (kind==='chequy'||kind==='lozengy'||kind==='fusilly') {
    const cols=Math.max(4,Math.min(16,n)),w=100/cols,h=kind==='chequy'?w:w*.9;
    for(let y=-1;y<Math.ceil(130/h)+1;y++) for(let x=-1;x<cols+1;x++) {
      if (kind==='chequy') {if ((x+y)%2===0) out+=rect(x*w,y*h,w,h);}
      else {
        const px=x*w+(y%2?w/2:0),py=y*h;
        out+=poly([[px+w/2,py],[px+w,py+h/2],[px+w/2,py+h],[px,py+h/2]]);
      }
    }
  } else if (kind==='bendy'||kind==='bendy-sinister'||kind==='chevronny') {
    const step=130/n;
    for(let i=-n;i<n*2;i+=2) {
      const y=i*step;
      if (kind==='chevronny') out+=poly([[-5,y+50],[50,y],[105,y+50],[105,y+50+step],[50,y+step],[-5,y+50+step]]);
      else {const d=kind==='bendy'?100:-100;out+=poly([[0,y],[100,y+d],[100,y+d+step],[0,y+step]]);}
    }
  } else if (kind==='fretty') {
    for(let i=-130;i<230;i+=20) out+='<path d="M'+i+' -5l140 140M'+i+' -5l-140 140" stroke="'+c+'" stroke-width="4" fill="none"/>';
  } else if (kind==='masoned') {
    for(let y=0;y<130;y+=13) {
      out+='<path d="M0 '+y+'H100" stroke="'+c+'" stroke-width="2"/>';
      for(let x=(y/13%2)*10;x<100;x+=20) out+='<path d="M'+x+' '+y+'v13" stroke="'+c+'" stroke-width="2"/>';
    }
  } else if (kind==='semy') {
    return '';
  } else if (['vair','countervair','potent','counterpotent','ermine','ermines','erminois','pean'].includes(kind)) {
    return ['ermine','ermines','erminois','pean'].includes(kind)?patternSvg('ermine',c):vairSvg(c,kind,field.count||5);
  }
  return out;
}
function advTressure(layer) {
  const color=advColor(layer.color), insets=layer.kind==='double-tressure-flory'?[8,15]:[12];
  const flower='M0-7C-3-4-3-1-1 1C-5-4-8-1-5 3L-2 4V6H2V4L5 3C8-1 5-4 1 1C3-1 3-4 0-7Z';
  return insets.map((inset) => {
    const sx=(100-2*inset)/100, sy=(130-2.6*inset)/130, tx=inset, ty=1.3*inset;
    const map=([x,y]) => [tx+x*sx,ty+y*sy];
    const points=[[0,0],[100,0],[100,64]];
    const curve=(a,b,c) => {
      for(let i=1;i<=16;i++) {
        const t=i/16,s=1-t;
        points.push([s*s*a[0]+2*s*t*b[0]+t*t*c[0],s*s*a[1]+2*s*t*b[1]+t*t*c[1]]);
      }
    };
    curve([100,64],[98,98],[50,130]);curve([50,130],[2,98],[0,64]);points.push([0,0]);
    const contour=points.map(map), lengths=contour.slice(1).map(([x,y],i) =>
      Math.hypot(x-contour[i][0],y-contour[i][1]));
    const length=lengths.reduce((a,b) => a+b,0), count=Math.max(12,2*Math.round(length/30));
    let flowers='';
    for(let i=0;i<count;i++) {
      let distance=length*(i+.5)/count,j=0;
      while(j<lengths.length-1 && distance>lengths[j]) {distance-=lengths[j];j++;}
      const a=contour[j],b=contour[j+1],t=distance/(lengths[j]||1);
      const x=a[0]+(b[0]-a[0])*t,y=a[1]+(b[1]-a[1])*t;
      const angle=Math.atan2(b[1]-a[1],b[0]-a[0])*180/Math.PI+(i%2?180:0);
      flowers+='<path d="'+flower+'" transform="translate('+x+' '+y+') rotate('+angle+') scale(.62)"/>';
    }
    return '<path d="'+SHAPES.Heater+'" transform="translate('+tx+' '+ty+') scale('+sx+' '+sy+')" fill="none" stroke="'+color+'" stroke-width="2.5"/>'+
      '<g fill="'+color+'">'+flowers+'</g>';
  }).join('');
}
function advOrdinary(layer) {
  const kind=layer.kind,n=layer.count||1,line=layer.line||'straight';
  if (kind==='tressure-flory'||kind==='double-tressure-flory') return advTressure(layer);
  if (kind==='tressure'||kind==='double-tressure') {
    const rings=kind==='double-tressure'?[10,15]:[12];
    return '<g fill="'+advColor(layer.color)+'">'+rings.map((inset) => {
      const ring=(i) => advDecorated([[i,i*1.3],[100-i,i*1.3],[100-i,75],[50,130-i*1.3],[i,75]],line,2);
      return '<path fill-rule="evenodd" d="'+ring(inset)+ring(inset+2)+'"/>';
    }).join('')+'</g>';
  }
  if (kind==='nordic-cross') {
    const t=advNumber(layer.thickness,20,3,40),x=35,y=55;
    return '<path fill="'+advColor(layer.color)+'" d="M'+(x-t/2)+' -3H'+(x+t/2)+'V'+(y-t/2)+
      'H103V'+(y+t/2)+'H'+(x+t/2)+'V133H'+(x-t/2)+'V'+(y+t/2)+'H-3V'+(y-t/2)+'H'+(x-t/2)+'Z"/>';
  }
  if (kind==='cross-bottony') {
    const bud='M-6 13V4C-17 5-18-7-11-9C-8-10-5-7-3-4C-7-16 7-16 3-4C5-7 8-10 11-9C18-7 17 5 6 4V13Z';
    const ends=[[50,13,0],[87,65,90],[50,117,180],[13,65,270]].map(([x,y,a]) =>
      '<path d="'+bud+'" transform="translate('+x+' '+y+') rotate('+a+')"/>').join('');
    return '<g fill="'+advColor(layer.color)+'"><path d="M44 20H56V58H86V72H56V110H44V72H14V58H44Z"/>'+ends+'</g>';
  }
  const paths=[], poly=(p) => paths.push(advDecorated(p,line,Math.min(2.5,12/n)));
  if (kind==='fess'||kind==='pale'||kind==='bend'||kind==='bend-sinister'||kind==='chevron') {
    for(let i=0;i<n;i++) {
      const t=(i+1)/(n+1),th=Math.min(kind==='pale'?30:36,(kind==='pale'?80:104)/(n+1));
      if (kind==='fess') {const y=130*t;poly([[-3,y-th/2],[103,y-th/2],[103,y+th/2],[-3,y+th/2]]);}
      if (kind==='pale') {const x=100*t;poly([[x-th/2,-3],[x+th/2,-3],[x+th/2,133],[x-th/2,133]]);}
      if (kind==='bend'||kind==='bend-sinister') {
        const y=130*t,d=kind==='bend'?130:-130;
        poly([[-5,y-d/2-th/2],[105,y+d/2-th/2],[105,y+d/2+th/2],[-5,y-d/2+th/2]]);
      }
      if (kind==='chevron') {const y=130*t;poly([[-4,y+22],[50,y-17],[104,y+22],[104,y+22+th*.65],[50,y-17+th*.65],[-4,y+22+th*.65]]);}
    }
  } else {
    const shapes={
      cross:[[-3,47],[35,47],[35,-3],[65,-3],[65,47],[103,47],[103,82],[65,82],[65,133],[35,133],[35,82],[-3,82]],
      'cross-patonce':[[-3,47],[35,47],[35,-3],[65,-3],[65,47],[103,47],[103,82],[65,82],[65,133],[35,133],[35,82],[-3,82]],
      saltire:[[-15,0],[12,-5],[50,45],[88,-5],[115,0],[66,65],[115,130],[88,135],[50,85],[12,135],[-15,130],[34,65]],
      chief:[[-3,-3],[103,-3],[103,33],[-3,33]],base:[[-3,98],[103,98],[103,133],[-3,133]],
      pall:[[-8,-5],[10,-5],[50,41],[90,-5],[108,-5],[63,62],[63,133],[37,133],[37,62]],
      'pall-reversed':[[-8,135],[10,135],[50,89],[90,135],[108,135],[63,68],[63,-3],[37,-3],[37,68]],
      canton:[[-3,-3],[40,-3],[40,42],[-3,42]],quarter:[[-3,-3],[53,-3],[53,67],[-3,67]],
      pile:[[8,-3],[92,-3],[50,108]],'pile-reversed':[[8,133],[92,133],[50,22]],gyron:[[0,0],[100,65],[0,65]],
      lozenge:[[50,5],[90,65],[50,125],[10,65]],inescutcheon:[[28,34],[72,34],[72,70],[50,91],[28,70]],
      flaunches:[[-3,-3],[24,27],[38,65],[24,103],[-3,133]]
    };
    if (shapes[kind]) poly(shapes[kind]);
    if (kind==='flaunches') poly(shapes[kind].map(([x,y]) => [100-x,y]));
    if (kind==='bordure'||kind==='orle') {
      const inset=kind==='bordure'?9:17, t=kind==='bordure'?9:4;
      const outer=[[inset-t,inset-t],[100-inset+t,inset-t],[100-inset+t,83],[50,130-inset+t],[inset-t,83]];
      const inner=[[inset+t,inset+t],[100-inset-t,inset+t],[100-inset-t,78],[50,130-inset-t],[inset+t,78]];
      return '<path d="'+advDecorated(outer,line,2)+advDecorated(inner,line,2)+'" fill-rule="evenodd" fill="'+advColor(layer.color)+'"/>';
    }
  }
  let decoration='';
  if ((kind==='cross' && ['flory','patonce'].includes(line)) || kind==='cross-patonce') {
    const flower='M-5 17V5C-21 1-15-13-7-8L-3-3C-8-16 0-23 0-23S8-16 3-3L7-8C15-13 21 1 5 5V17Z';
    decoration=[[50,12,0],[90,65,90],[50,118,180],[10,65,270]].map(([x,y,a]) =>
      '<path d="'+flower+'" transform="translate('+x+' '+y+') rotate('+a+') scale(.75)"/>').join('');
  }
  return '<g fill="'+advColor(layer.color)+'"'+(line==='voided'?' fill-opacity=".08" stroke="'+advColor(layer.color)+'" stroke-width="3"':'')+'>'+paths.map((d) => '<path d="'+d+'"/>').join('')+decoration+'</g>';
}
function advFur(kind) {
  const palettes={ermine:['#e9e9e5','#101010'],ermines:['#101010','#e9e9e5'],
    erminois:['#f1c400','#101010'],pean:['#101010','#f1c400'],
    vair:['#e9e9e5','#11488f'],countervair:['#e9e9e5','#11488f'],
    potent:['#e9e9e5','#11488f'],counterpotent:['#e9e9e5','#11488f']};
  return palettes[kind]||palettes.ermine;
}
function advOrdinaryMarkup(layer,id) {
  const cotises=advCotises(layer);
  if (!layer.fillPattern) {
    const body=advOrdinary(layer);
    return cotises+(layer.edgeColor?'<g stroke="'+advColor(layer.edgeColor)+'" stroke-width="2.5" stroke-linejoin="round" paint-order="stroke fill">'+body+'</g>':body);
  }
  const [base,ink]=advFur(layer.fillPattern), cid=id+'-fur';
  return cotises+'<defs><mask id="'+cid+'" maskUnits="userSpaceOnUse" x="0" y="0" width="100" height="130">'+
    advOrdinary({...layer,color:'#ffffff',fillPattern:null})+'</mask></defs>'+
    '<g mask="url(#'+cid+')"><rect width="100" height="130" fill="'+base+'"/>'+
    (layer.fillPattern.startsWith('ermin')||layer.fillPattern==='pean'?patternSvg('ermine',ink):vairSvg(ink,layer.fillPattern))+'</g>';
}
function advCotises(layer) {
  if (!layer.cotise || !['fess','pale','bend','bend-sinister','chevron'].includes(layer.kind)) return '';
  const color=advColor(layer.cotise), n=layer.count||1, paths=[];
  const strip=(a,b,c,d) => paths.push('<path d="'+advPoly([a,b,c,d])+'"/>');
  for(let i=0;i<n;i++) {
    const t=(i+1)/(n+1), thick=Math.min(layer.kind==='pale'?30:36,(layer.kind==='pale'?80:104)/(n+1));
    for (const sign of [-1,1]) {
      const gap=sign*(thick/2+5), half=2;
      if (layer.kind==='fess') {
        const y=130*t+gap;strip([-3,y-half],[103,y-half],[103,y+half],[-3,y+half]);
      } else if (layer.kind==='pale') {
        const x=100*t+gap;strip([x-half,-3],[x+half,-3],[x+half,133],[x-half,133]);
      } else if (layer.kind==='bend'||layer.kind==='bend-sinister') {
        const y=130*t+gap,d=layer.kind==='bend'?130:-130;
        strip([-5,y-d/2-half],[105,y+d/2-half],[105,y+d/2+half],[-5,y-d/2+half]);
      } else {
        const y=130*t+gap;
        paths.push('<path d="'+advPoly([[-4,y+22-half],[50,y-17-half],[104,y+22-half],
          [104,y+22+half],[50,y-17+half],[-4,y+22+half]])+'"/>');
      }
    }
  }
  return '<g fill="'+color+'">'+paths.join('')+'</g>';
}
function advChargeBoxes(layer) {
  const count=layer.count||1,layout=layer.layout||'center';
  const region=layer.box||[0,0,100,130], [rx,ry,rw,rh]=region;
  const points=[];
  const add=(x,y) => points.push([x,y]);
  let size;
  const row=(n,y) => {for(let i=0;i<n;i++) add((i+1)/(n+1),y);};
  const boxes=(points,w,h) => points.map(([x,y]) =>
    [rx+rw*(x-w/2),ry+rh*(y-h/2),rw*w,rh*h]);
  if (['2-1','1-2','2-2','3-2','3-2-1','4-3-2-1'].includes(layout)) {
    const rows=layout.split('-').map(Number);
    rows.forEach((n,j) => row(n,(j+1)/(rows.length+1)));
    size=Math.min(.9/(Math.max(...rows)+1),.7/rows.length);
  } else if (layout==='orle'||layout==='on-bordure') {
    const inset=layout==='on-bordure'?8:17;
    const contour=[[50,inset],[100-inset,inset],[100-inset,63],[85-(inset-8),80],
      [72-(inset-8),95],[50,130-1.6*inset],[28+(inset-8),95],
      [15+(inset-8),80],[inset,63],[inset,inset],[50,inset]];
    const lengths=contour.slice(1).map(([x,y],i) => Math.hypot(x-contour[i][0],y-contour[i][1]));
    const length=lengths.reduce((a,b) => a+b,0);
    for(let i=0;i<count;i++) {
      let distance=length*i/count, j=0;
      while(j<lengths.length-1 && distance>lengths[j]) {distance-=lengths[j];j++;}
      const t=distance/lengths[j],a=contour[j],b=contour[j+1];
      add((a[0]+(b[0]-a[0])*t)/100,(a[1]+(b[1]-a[1])*t)/130);
    }
    size=Math.min(.24,.8/Math.max(3,Math.sqrt(count)*1.6));
    if (layout==='on-bordure') size=Math.min(size,.10);
  } else if (layout==='on-pall') {
    const positions=[[.23,.19],[.77,.19],[.5,.58],[.5,.83]];
    for(let i=0;i<count;i++) add(...positions[i%positions.length]);
    size=.13;
  } else if (['saltire','in-saltire','cross','in-cross'].includes(layout)) {
    const diagonal=layout.includes('saltire'),center=count===1||count%4===1;
    if (center) add(.5,.5);
    const remaining=count-points.length;
    const arms=diagonal?[[.25,.25],[.75,.25],[.25,.75],[.75,.75]]:
      [[.5,.25],[.5,.75],[.25,.5],[.75,.5]];
    for(let i=0;i<remaining;i++) {
      const arm=arms[i%4],group=Math.floor(i/4),groups=Math.ceil(remaining/4);
      const t=(group+1)/groups;
      add(.5+(arm[0]-.5)*t,.5+(arm[1]-.5)*t);
    }
    size=Math.min(.24,.8/Math.max(3,Math.sqrt(count)*1.6));
  } else if (layout==='semy') {
    const cols=Math.max(3,Math.round(Math.sqrt(count*.8))),rows=Math.max(2,Math.ceil(count/cols));
    for(let i=0;i<count;i++) add(((i%cols)+.5+(Math.floor(i/cols)%2?.35:0))/cols,(Math.floor(i/cols)+.5)/rows);
    size=Math.min(.85/cols,.8/rows);
  } else if (['pale','on-pale'].includes(layout)) {
    for(let i=0;i<count;i++) add(.5,(i+.5)/count);
    return boxes(points,layout==='on-pale'?.22:.74,Math.min(.80,.86/count));
  } else if (['bend','on-bend','bend-sinister','on-bend-sinister','chevron','on-chevron'].includes(layout)) {
    for(let i=0;i<count;i++) {
      const t=(i+1)/(count+1),rev=layout.includes('sinister');
      if (layout.includes('chevron')) add(t,(layout==='on-chevron'?.46:.38)+Math.abs(t-.5)*.65);
      else add(t,rev?1-t:t);
    }
    size=Math.min(.27,.75/count);
  } else if (layout==='between') {
    const positions=count===3?[[.25,.22],[.75,.22],[.5,.79]]:
      count===4?[[.24,.22],[.76,.22],[.26,.78],[.74,.78]]:
      Array.from({length:count},(_,i) => [.5+.34*Math.cos(2*Math.PI*i/count),.5+.34*Math.sin(2*Math.PI*i/count)]);
    positions.forEach(([x,y]) => add(x,y));size=Math.min(.3,.8/Math.sqrt(count));
  } else if (['fess','on-fess','chief','base','in-chief','in-base'].includes(layout)) {
    const y=['chief','in-chief'].includes(layout)?.17:['base','in-base'].includes(layout)?.80:.5;
    row(count,y);
    const height=['chief','in-chief','base','in-base'].includes(layout)?.24:layout==='on-fess'?.23:.55;
    return boxes(points,Math.min(.80,.90/count),height);
  } else if (count>1) {
    const cols=Math.ceil(Math.sqrt(count*.8)),rows=Math.ceil(count/cols);
    for(let i=0;i<count;i++) add((i%cols+.5)/cols,.06+.76*(Math.floor(i/cols)+.5)/rows);
    return boxes(points,.86/cols,.68/rows);
  } else {add(.5,layer.box ? .5 : layer.art==='roman-letters-spqr' ? .35 : .44);size=layer.box ? .76 : .8;}
  return points.map(([x,y]) => [rx+rw*(x-size/2),ry+rh*(y-size/2),rw*size,rh*size]);
}
function advChargeMarkup(layer,w,h,outline,color,id='charge-art') {
  const art=artMap.get(layer.art), boxes=advChargeBoxes(layer);
  if (!art) return boxes.map(([x,y,bw,bh]) => '<path d="M'+(x*w/100)+' '+(y*h/130)+'l'+(bw*w/100)+' '+(bh*h/130)+'m0 -'+(bh*h/130)+'l-'+(bw*w/100)+' '+(bh*h/130)+'" stroke="#e34477" stroke-width="2"/>').join('');
  const url=artUrl(layer.art,color,outline);
  if (!boxes.length) return '';
  const ww=boxes[0][2]*w/100,hh=boxes[0][3]*h/130, artId=id+'-image';
  const [ix,iy,iw,ih]=artFit(art,0,0,ww,hh,layer.stretch);
  const definition='<defs><image id="'+artId+'" x="'+ix+'" y="'+iy+'" width="'+iw+'" height="'+ih+
    '" preserveAspectRatio="'+(layer.stretch?'none':'xMidYMid meet')+'" href="'+esc(url)+'"/></defs>';
  return definition+boxes.map(([x,y]) => {
    const px=x*w/100,py=y*h/130, image='<use href="#'+artId+'"/>';
    const flipped=layer.flip?'<g transform="translate('+ww+' 0) scale(-1 1)">'+image+'</g>':image;
    const rotated=layer.rotate?'<g transform="rotate('+layer.rotate+' '+ww/2+' '+hh/2+')">'+flipped+'</g>':flipped;
    return '<g transform="translate('+px+' '+py+')">'+rotated+'</g>';
  }).join('');
}
function advLetteringMarkup(layer,w,h,outline) {
  const [x,y,bw,bh]=layer.box||[10,23,80,42];
  const width=bw*w/100,height=bh*h/130,cx=x*w/100+width/2,cy=y*h/130+height/2;
  const text=String(layer.text||'A').toUpperCase().replace(/[^A-Z0-9]/g,'').slice(0,6)||'A';
  const size=Math.min(height*1.12,width/(text.length*.76));
  const markup='<text x="'+cx+'" y="'+(cy+size*.35)+'" font-family="Georgia, serif" font-weight="bold" font-size="'+size+
    '" text-anchor="middle" fill="'+advColor(layer.color)+'" stroke="'+esc(outline)+'" stroke-width="'+(size*.045)+
    '" stroke-linejoin="round" paint-order="stroke fill">'+esc(text)+'</text>';
  return '<g transform="translate('+cx+' '+cy+') rotate('+(layer.rotate||0)+') scale('+(layer.flip?-1:1)+' 1) translate('+(-cx)+' '+(-cy)+')">'+markup+'</g>';
}
function advCounterMask(f,w,h,regions,id) {
  const transform='scale('+w/100+' '+h/130+')';
  let mask=regions.length?regions.filter((_,j) => advRegionIndex(f.kind,j,regions.length)===1).map((p) => '<path d="'+advPoly(p)+'" fill="white"/>').join(''):
    advFieldPattern({...f,colors:['#000000','#ffffff']});
  if (f.kind==='semy' && f.charge) {
    mask=advChargeMarkup({art:f.charge,count:f.count||20,layout:'semy'},100,130,'#ffffff','#ffffff',id+'-semy');
  }
  if (f.flip) mask='<g transform="translate(100 0) scale(-1 1)">'+mask+'</g>';
  return '<rect width="'+w+'" height="'+h+'" fill="black"/><g transform="'+transform+'">'+mask+'</g>';
}
function renderAdvanced(design,w=100,h=130,id='advanced',outline='#101010',depth=0) {
  if (!design || depth>6) return '';
  const f=design.field||{kind:'solid',colors:['argent']}, colors=(f.colors||[]).map((c) => advColor(c));
  const c0=colors[0]||ADV_COLORS.argent,c1=colors[1]||ADV_COLORS.gules;
  const regions=advRegions(f.kind,f.count,f.line,f.boxes), transform='scale('+w/100+' '+h/130+')';
  let field='<rect width="100" height="130" fill="'+c0+'"/>';
  if (regions.length) {
    regions.forEach((p,i) => {
      const index=colors.length===2?advRegionIndex(f.kind,i,regions.length):i%colors.length;
      field+='<path d="'+advPoly(p)+'" fill="'+(colors[index]||c0)+'"/>';
    });
  } else if (f.kind!=='solid') field+=advFieldPattern({...f,colors:[c0,c1]});
  if (f.kind==='semy' && f.charge) {
    field+='<g>'+advChargeMarkup({art:f.charge,color:c1,count:f.count||20,layout:'semy'},100,130,outline,c1,id+'-field-semy')+'</g>';
  }
  let out='<g transform="'+transform+'">'+field+'</g>';
  if (regions.length && Array.isArray(f.parts)) {
    regions.forEach((p,i) => {
      const index=f.parts.length===2?advRegionIndex(f.kind,i,regions.length):i%f.parts.length;
      const part=f.parts[index];if (!part) return;
      const b=f.boxes?.[i]||advBounds(p), [x,y,bw,bh]=b;
      const cid=id+'-part-'+i;
      out+='<defs><clipPath id="'+cid+'"><path d="'+advPoly(p)+'" transform="'+transform+'"/></clipPath></defs>'+
        '<g clip-path="url(#'+cid+')"><g transform="translate('+x*w/100+' '+y*h/130+')">'+
        renderAdvanced(part,bw*w/100,bh*h/130,cid,outline,depth+1)+'</g></g>';
    });
  }
  if (f.flip) out='<g transform="translate('+w+' 0) scale(-1 1)">'+out+'</g>';
  (design.layers||[]).forEach((layer,i) => {
    if (layer.type==='ordinary') {
      const wrap=(ordinary) => '<g transform="'+transform+'">'+
        (layer.flip?'<g transform="translate(100 0) scale(-1 1)">'+ordinary+'</g>':ordinary)+'</g>';
      if (layer.counterchanged && f.kind!=='solid') {
        const mid=id+'-ordinary-counter-'+i;
        out+=wrap(advOrdinary({...layer,color:c1,fillPattern:null}))+
          '<defs><mask id="'+mid+'" maskUnits="userSpaceOnUse" x="0" y="0" width="'+w+'" height="'+h+'">'+
          advCounterMask(f,w,h,regions,mid)+'</mask></defs><g mask="url(#'+mid+')">'+
          wrap(advOrdinary({...layer,color:c0,fillPattern:null}))+'</g>';
      } else out+=wrap(advOrdinaryMarkup(layer,id+'-ordinary-'+i));
    }
    else if (layer.type==='charges') {
      const counter=layer.counterchanged && f.kind!=='solid';
      const base=advChargeMarkup(layer,w,h,outline,counter?c1:advColor(layer.color),id+'-charge-'+i);
      out+=base;
      if (counter) {
        const mid=id+'-counter-'+i;
        const mask=advCounterMask(f,w,h,regions,mid);
        out+='<defs><mask id="'+mid+'" maskUnits="userSpaceOnUse" x="0" y="0" width="'+w+'" height="'+h+'">'+mask+'</mask></defs>'+
          '<g mask="url(#'+mid+')">'+advChargeMarkup(layer,w,h,outline,c0,mid+'-overlay')+'</g>';
      }
    } else if (layer.type==='lettering') {
      out+=advLetteringMarkup(layer,w,h,outline);
    } else if (layer.type==='escutcheon' && layer.design) {
      const [x,y,bw,bh]=layer.box||[30,40,40,50],cid=id+'-escutcheon-'+i;
      const iw=bw*w/100,ih=bh*h/130;
      out+='<g transform="translate('+x*w/100+' '+y*h/130+')">'+
        (layer.flip?'<g transform="translate('+iw+' 0) scale(-1 1)">':'')+
        '<defs><clipPath id="'+cid+'"><path d="'+SHAPES.Heater+'" transform="scale('+bw*w/10000+' '+bh*h/16900+')"/></clipPath></defs>'+
        '<g clip-path="url(#'+cid+')">'+renderAdvanced(layer.design,iw,ih,cid,outline,depth+1)+'</g>'+
        (layer.flip?'</g>':'')+'</g>';
    }
  });
  return design.flip?'<g transform="translate('+w+' 0) scale(-1 1)">'+out+'</g>':out;
}
