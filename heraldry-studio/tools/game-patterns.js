// Additional patterns for the game gallery. Evaluate after studio.js and
// advanced.js, as game-catalog.cjs does. Coordinates match the 100 x 130
// Heater used by the rest of the studio. Gray is the field, white is the
// second tincture, black is the outline, and #595959 is a third tincture.
//
// Names and forms follow International Heraldry's Divisions of the Field,
// Variations of the Field, Ordinaries & Subordinaries sections:
// https://www.internationalheraldry.com/
function buildAdditionalGamePatterns() {
  const rows=[];
  const shield=SHAPES.Heater;
  const gray='#808080', white='#ffffff', third='#595959';
  const path=(d,fill=white,more='') => '<path d="'+d+'" fill="'+fill+'" '+more+'/>';
  const add=(id,name,body,extra={}) => {
    const svg='<defs><clipPath id="game-pattern-shield"><path d="'+shield+'"/></clipPath></defs>'+
      path(shield,gray)+'<g clip-path="url(#game-pattern-shield)">'+body+'</g>'+
      path(shield,'none','stroke="#000000" stroke-width="1.1" stroke-linejoin="round"');
    rows.push({id:'ih-pattern-'+id,name,svg,...extra});
  };
  const region=(points,fill) => path(advPoly(points),fill);

  // The straight two-part divisions already in PATTERNS are left there.
  for (const [kind,label] of [
    ['per-bend','Per bend'],['per-bend-sinister','Per bend sinister'],
    ['per-chevron','Per chevron']
  ]) {
    const parts=advRegions(kind,8,'straight');
    add(kind,label,region(parts[1],white));
  }
  for (const [kind,label] of [['tierced-pale','Tierced per pale'],['tierced-fess','Tierced per fess']]) {
    const parts=advRegions(kind,8,'straight');
    add(kind,label,region(parts[1],white)+region(parts[2],third),{third:true});
  }
  // The junction is joined to the middle of the opposite edge. Draw the
  // regions explicitly to keep the three colors from overlapping.
  add('tierced-pall','Tierced per pall',
    region([[0,0],[50,65],[50,130],[0,130]],white)+
    region([[100,0],[100,130],[50,130],[50,65]],third),{third:true});
  add('tierced-pall-reversed','Tierced per pall reversed',
    region([[0,0],[50,0],[50,65],[0,130]],white)+
    region([[50,0],[100,0],[100,130],[50,65]],third),{third:true});
  // The original Gyronny selection is already of eight.
  for (const count of [12]) {
    const parts=advRegions('gyronny',count);
    add('gyronny-'+count,'Gyronny of '+count,
      parts.filter((_,i)=>i%2===1).map(p=>region(p,white)).join(''));
  }

  // The site shows these variations on a per-fess field.
  const lineNames=[
    ['wavy','Wavy'],['indented','Indented'],['embattled','Embattled'],
    ['engrailed','Engrailed'],['nebuly','Nebuly'],['potenty','Potenty'],
    ['dovetailed','Dovetailed'],['invected','Invected'],['dancetty','Dancetty']
  ];
  for (const [line,label] of lineNames) {
    const parts=advRegions('per-fess',8,line);
    add('per-fess-'+line,'Per fess '+label.toLowerCase(),region(parts[1],white));
  }
  for (const [kind,label] of [
    ['per-pale','Per pale'],['per-bend','Per bend'],['per-bend-sinister','Per bend sinister'],
    ['per-chevron','Per chevron']
  ]) for (const [line,style] of lineNames) {
    const parts=advRegions(kind,8,line);
    add(kind+'-'+line,label+' '+style.toLowerCase(),region(parts[1],white));
  }

  // The field's number of divisions is part of the name in blazon.
  for (const [kind,label,counts] of [
    ['paly','Paly',[6]],['barry','Barry',[4,6,8]],['bendy','Bendy',[6]],
    ['bendy-sinister','Bendy sinister',[6]],['chevronny','Chevronny',[6,8]]
  ]) for (const count of counts) {
    add(kind+'-'+count,label+' of '+count,
      advFieldPattern({kind,count,line:'straight',colors:[gray,white]}));
  }
  add('honeycomb','Honeycomb',advFieldPattern({kind:'honeycomb',count:8,colors:[gray,white]}));
  // Fusils are noticeably narrower and taller than lozenges.
  let fusilly='';
  for (let y=-1;y<10;y++) for (let x=-1;x<9;x++) {
    const cx=x*15+(Math.abs(y)%2?7.5:0),cy=y*17.5;
    fusilly+=region([[cx,cy-17.5],[cx+7.5,cy],[cx,cy+17.5],[cx-7.5,cy]],white);
  }
  add('fusilly','Fusilly',fusilly);
  add('barry-nebuly-6','Barry nebuly of 6',
    advFieldPattern({kind:'barry',count:6,line:'nebuly',colors:[gray,white]}));
  // Tapissé uses repeated wheat ears over the whole field.
  let wheat='';
  for (let y=-1;y<8;y++) for (let x=-1;x<10;x++) {
    const cx=x*12+(Math.abs(y)%2?6:0),cy=y*20+7;
    let ear=path('M0 10 V-8','none','stroke="#ffffff" stroke-width="1"')+
      path('M0 -9 Q-3 -6 0 -3 Q3 -6 0 -9 Z');
    for (let k=0;k<4;k++) {
      const yy=-4+k*3;
      ear+=path('M0 '+yy+' Q-5 '+(yy-1)+' -4 '+(yy-4)+' Q0 '+(yy-3)+' 0 '+yy+' Z')+
        path('M0 '+(yy+1)+' Q5 '+yy+' 4 '+(yy-3)+' Q0 '+(yy-2)+' 0 '+(yy+1)+' Z');
    }
    wheat+='<g transform="translate('+cx+' '+cy+')">'+ear+'</g>';
  }
  add('tapisse-wheat','Tapissé of wheat',wheat);
  add('papellony-reversed','Papellony reversed',
    '<g transform="translate(0 130) scale(1 -1)">'+
    advFieldPattern({kind:'papellony',count:8,line:'straight',colors:[gray,white]})+'</g>');
  // The same fur can be drawn in any pair of tinctures. Defaults distinguish
  // these conventional inversions in the color controls where supported.
  for (const [kind,label,colors] of [
    ['ermines','Ermines',['#101010','#e9e9e5']],
    ['erminois','Erminois',['#f1c400','#101010']],
    ['pean','Pean',['#101010','#f1c400']]
  ]) add(kind,label,advFieldPattern({kind,count:8,colors:[gray,white]}),{colors});

  // Semy fields. Each motif is centered within its own repeat cell.
  const motifs={
    'fleur-de-lis':'<path d="M0 -7 C-3 -3 -2 0 -1 2 C-4 -1 -7 -2 -7 1 C-7 4 -4 5 -2 4 L-3 6 H3 L2 4 C4 5 7 4 7 1 C7 -2 4 -1 1 2 C2 0 3 -3 0 -7 Z"/>',
    'rose':'<path d="M0 -6 C3 -8 5 -5 4 -3 C8 -3 8 1 5 2 C7 5 4 7 2 5 C0 8 -3 7 -3 4 C-7 5 -8 1 -5 -1 C-7 -4 -3 -7 0 -6 Z"/><circle r="1.7" fill="#595959"/>',
    'cross-crosslet':'<path d="M-1 -6 H1 V-4 H4 V-2 H1 V-1 H4 V-4 H6 V4 H4 V1 H1 V4 H4 V6 H-4 V4 H-1 V1 H-4 V4 H-6 V-4 H-4 V-1 H-1 V-2 H-4 V-4 H-1 Z"/>',
    'roundels':'<circle r="4.3"/>',
    'billets':'<rect x="-2.7" y="-5.5" width="5.4" height="11"/>',
    'annulets':'<circle r="4.5" fill="none" stroke="#ffffff" stroke-width="2.2"/>',
    'gouttes':'<path d="M0 -6 C-1 -3 -4 0 -4 3 C-4 8 4 8 4 3 C4 0 1 -3 0 -6 Z"/>',
    'estoiles':'<path d="M0 -7 Q1 -2 3 -3 Q4 -4 6 -4 Q3 -1 4 1 Q5 3 6 4 Q2 3 2 5 Q1 6 0 8 Q-1 4 -3 4 Q-5 4 -6 5 Q-4 2 -4 0 Q-5 -3 -6 -4 Q-2 -3 0 -7 Z"/>'
  };
  for (const [motif,body] of Object.entries(motifs)) {
    let tiles='';
    for (let y=-1;y<8;y++) for (let x=-1;x<6;x++)
      tiles+='<g transform="translate('+(x*24+(Math.abs(y)%2?12:0))+' '+(y*21+8)+') scale(.9)" fill="'+white+'">'+body+'</g>';
    add('semy-'+motif,'Semé of '+motif.replace(/-/g,' '),tiles);
  }

  // Subordinaries and narrow ordinaries. These go in the pattern slot so
  // they can be combined with any independently selected main charge.
  for (const [kind,label] of [
    ['pall','Pall'],['pall-reversed','Pall reversed'],['quarter','Quarter'],
    ['gyron','Gyron'],['lozenge','Lozenge'],['inescutcheon','Inescutcheon'],
    ['pile-reversed','Pile reversed'],['orle','Orle'],['base','Base'],
    ['tressure-flory','Tressure flory'],['double-tressure-flory','Double tressure flory']
  ]) add('ordinary-'+kind,label,advOrdinary({kind,count:1,line:'straight',color:white}));
  for (const [kind,label,counts] of [
    ['pale','Pallets',[2,4]],['fess','Bars',[2,3]],['bend','Bendlets',[2,3,4]],
    ['bend-sinister','Bendlets sinister',[2,3]],['chevron','Chevronels',[2,3]]
  ]) for (const count of counts)
    add(kind+'-count-'+count,count+' '+label.toLowerCase(),
      advOrdinary({kind,count,line:'straight',color:white}));

  // Orles and tressures follow the curved Heater outline.
  const innerShield=(i) => {
    const x=i,y=1.3*i,sx=(100-2*i)/100,sy=(130-2.6*i)/130;
    return 'M'+x+' '+y+' H'+(100-x)+' V'+(y+64*sy)+
      ' Q'+(x+98*sx)+' '+(y+98*sy)+' 50 '+(y+130*sy)+
      ' Q'+(x+2*sx)+' '+(y+98*sy)+' '+x+' '+(y+64*sy)+' Z';
  };
  const ring=(i,w) => path(innerShield(i)+innerShield(i+w),white,'fill-rule="evenodd"');
  add('tressure','Tressure',ring(11,2.4));
  add('double-tressure','Double tressure',ring(9,2.2)+ring(15,2.2));

  // Label, rustre, fillet piles and the curved base en pointe are not
  // rectangular field divisions.
  for (const points of [3,5]) {
    let label=path('M-3 13 H103 V18 H-3 Z');
    for (let i=0;i<points;i++) {
      const x=(i+1)*100/(points+1);
      label+=path('M'+(x-3.5)+' 17 H'+(x+3.5)+' V35 H'+(x-3.5)+' Z');
    }
    add('label-'+points,points+'-point label',label);
  }
  add('rustre','Rustre',path('M50 10 L80 65 L50 120 L20 65 Z '+
    'M50 51 C58 51 64 57 64 65 C64 73 58 79 50 79 '+
    'C42 79 36 73 36 65 C36 57 42 51 50 51 Z',white,'fill-rule="evenodd"'));
  add('ente-en-pointe','Enté en pointe',path('M-3 101 Q27 94 50 60 Q73 94 103 101 V134 H-3 Z'));
  add('fillet-pile','Fillet pile',path('M34 -3 L50 124 L66 -3','none','stroke="#ffffff" stroke-width="3"'));
  add('fillet-pile-reversed','Fillet pile reversed',path('M34 134 L50 6 L66 134','none','stroke="#ffffff" stroke-width="3"'));

  // Ordinaries may have the same decorated lines as divisions.
  for (const [kind,label] of [
    ['cross','Cross'],['chief','Chief'],['pale','Pale'],['bend','Bend'],
    ['bend-sinister','Bend sinister'],['fess','Fess'],['saltire','Saltire'],
    ['chevron','Chevron'],['bordure','Bordure'],['pile','Pile']
  ]) for (const [line,style] of lineNames) {
    add('ordinary-'+kind+'-'+line,label+' '+style.toLowerCase(),
      advOrdinary({kind,count:1,line,color:white}));
  }
  return rows;
}
