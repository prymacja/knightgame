// Evaluated with studio.js and advanced.js by game-catalog.cjs.
// The game rasterizes these shared paths locally as masks.
function buildGameShapes() {
  const svg=[], indexes=new Map();
  const mask=(body) => {
    if (!indexes.has(body)) {indexes.set(body,svg.length);svg.push(body);}
    return indexes.get(body);
  };
  const lines=['straight','wavy','indented','engrailed','invected','nebuly',
    'dancetty','embattled','dovetailed','potenty'];
  const divisions={}, patterns={}, ordinaries={}, cotises={}, layouts={}, counts={};
  const repeats=[4,6,8,10,12,16];
  for (const kind of ADV_FIELDS) {
    if (kind==='solid'||kind==='semy') {counts[kind]=[8];continue;}
    let ns=[8], ls=['straight'];
    if (kind==='quarterly') ns=[4,6,9,11,12,16];
    else if (kind==='gyronny') ns=[4,6,8,10,12,16,20,24];
    else if (!kind.startsWith('per-')&&!kind.startsWith('tierced-')) ns=repeats;
    if (kind.startsWith('per-')||kind==='quarterly'||kind==='barry'||kind==='paly') ls=lines;
    counts[kind]=ns;
    for (const count of ns) for (const line of ls) {
      const key=[kind,count,line].join('|');
      const regions=advRegions(kind,count,line);
      if (regions.length) divisions[key]=regions.map(p => ({
        svg:mask('<path fill="#ffffff" d="'+advPoly(p)+'"/>'),
        box:advBounds(p).map(n=>+n.toFixed(3))
      }));
      else patterns[key]=mask(advFieldPattern({kind,count,line,colors:['#000000','#ffffff']}));
    }
  }
  for (const kind of ADV_ORDINARIES) {
    const ns=['fess','pale','bend','bend-sinister','chevron'].includes(kind)?[1,2,3,4,5,6]:[1];
    const ls=[...lines,'flory','patonce','voided','couped'];
    for (const count of ns) {
      for (const line of ls) {
        const key=[kind,count,line].join('|');
        ordinaries[key]=mask(advOrdinary({kind,count,line,color:'#ffffff'}));
      }
      if (ns.length>1) cotises[[kind,count].join('|')]=mask(
        advCotises({kind,count,cotise:'#ffffff'}));
    }
  }
  const chargeCounts=Array.from({length:30},(_,i)=>i+1);
  for (const layout of ADV_LAYOUTS) for (const count of chargeCounts) {
    layouts[[layout,count].join('|')]=advChargeBoxes({art:'roundel',count,layout})
      .map(box=>box.map(n=>+n.toFixed(3)));
  }
  return {svg,divisions,patterns,ordinaries,cotises,layouts,counts,lines,
    fields:ADV_FIELDS,ordinaryKinds:ADV_ORDINARIES,layoutKinds:ADV_LAYOUTS,
    palette:ADV_COLORS,shield:mask('<path fill="#ffffff" d="'+SHAPES.Heater+'"/>')};
}
