'use strict';

// Navigation is local to the editor. Only changes to the design enter history.
let advUiPath=[], advUiLayer=0, advUiPage=0, advUiQuery='';
const ADV_UI_PAGE_SIZE=12;
const ADV_UI_FURS=['ermine','ermines','erminois','pean','vair','countervair','potent','counterpotent'];
const ADV_UI_COTISES=['fess','pale','bend','bend-sinister','chevron'];
const ADV_UI_FIXED_LAYOUTS={'center':1,'2-1':3,'1-2':3,'2-2':4,'3-2':5,'3-2-1':6,'4-3-2-1':10};
const advUiTitle=(s) => String(s||'').replace(/-/g,' ').replace(/\b\w/g,(c) => c.toUpperCase());
const advUiAttr=(v) => esc(String(v??''));
function advUiOptions(values,current,label=advUiTitle) {
  return values.map((v) => '<option value="'+advUiAttr(v)+'"'+(String(v)===String(current)?' selected':'')+'>'+esc(label(v))+'</option>').join('');
}
function advUiSelect(key,values,current,label=advUiTitle) {
  return '<select data-adv-change="'+esc(key)+'">'+advUiOptions(values,current,label)+'</select>';
}
function advUiLabel(name,control) {
  return '<label class="adv-ui-label"><span>'+esc(name)+'</span>'+control+'</label>';
}
function advUiButton(action,label,extra='') {
  return '<button type="button" class="adv-ui-button" data-adv-action="'+esc(action)+'" '+extra+'>'+esc(label)+'</button>';
}
function advUiNumber(key,value,min,max) {
  return '<input type="number" min="'+min+'" max="'+max+'" step="1" data-adv-change="'+esc(key)+'" value="'+advUiAttr(value)+'">';
}
function advUiCheck(key,checked,label) {
  return '<label class="adv-ui-check"><input type="checkbox" data-adv-change="'+esc(key)+'"'+(checked?' checked':'')+'> '+esc(label)+'</label>';
}
function advUiColor(key,value) {
  const hex=advColor(value), names=Object.keys(ADV_COLORS);
  const selected=names.find((k) => ADV_COLORS[k]===hex);
  return '<div class="adv-ui-color"><select aria-label="Tincture" data-adv-change="'+esc(key)+'">'+
    (selected?'':'<option selected disabled>Custom color</option>')+advUiOptions(names,selected,advUiTitle)+
    '</select><input aria-label="Custom color" type="color" data-adv-change="'+esc(key)+'" value="'+hex+'"></div>';
}
function advUiArt(key,value) {
  const groups=['Animal','Object','Plant','Symbol'];
  let html='';
  if (value && !artMap.has(value)) html+='<option selected value="'+esc(value)+'">Missing artwork · '+esc(value)+'</option>';
  for (const group of groups) {
    const items=[...artMap.values()].filter((a) => a.category===group).sort((a,b) => a.name.localeCompare(b.name));
    if (items.length) html+='<optgroup label="'+group+'">'+items.map((a) =>
      '<option value="'+esc(a.id)+'"'+(a.id===value?' selected':'')+'>'+esc(a.name)+
      (a.aiGenerated?' · AI generated':a.aiAssisted?' · AI-assisted':'')+'</option>').join('')+'</optgroup>';
  }
  return '<select data-adv-change="'+esc(key)+'" aria-label="Charge artwork">'+html+'</select>';
}
function advUiCurrent() {
  let design=state.advanced;
  for (const part of advUiPath) {
    if (!design) break;
    design=part[0]==='p'?design.field?.parts?.[Number(part.slice(1))]:design.layers?.[Number(part.slice(1))]?.design;
  }
  if (!design && state.advanced) {advUiPath=[];advUiLayer=0;return state.advanced;}
  return design;
}
function advUiRegions(design=state.advanced,path=[],depth=0) {
  if (!design || depth>5) return [];
  const name=path.length?path.map((p) => p[0]==='p'?'Region '+(Number(p.slice(1))+1):'Inner shield '+(Number(p.slice(1))+1)).join(' / '):'Whole shield';
  const result=[{path,name}];
  (design.field?.parts||[]).forEach((part,i) => result.push(...advUiRegions(part,[...path,'p'+i],depth+1)));
  (design.layers||[]).forEach((layer,i) => {
    if (layer.type==='escutcheon') result.push(...advUiRegions(layer.design,[...path,'e'+i],depth+1));
  });
  return result;
}
function advUiRegionControl() {
  const regions=advUiRegions();
  return advUiLabel('Editing region','<select data-adv-change="region">'+regions.map((r) =>
    '<option value="'+esc(r.path.join('.'))+'"'+(r.path.join('.')===advUiPath.join('.')?' selected':'')+'>'+esc(r.name)+'</option>').join('')+'</select>');
}
function advUiBox(box) {
  return '<div class="adv-ui-box">'+['Left','Top','Width','Height'].map((name,i) =>
    advUiLabel(name,advUiNumber('box-'+i,box[i],i<2?0:1,i%2?130:100))).join('')+'</div>';
}
function advUiLayerName(layer,index) {
  if (layer.type==='ordinary') return advUiTitle(layer.kind)+' · '+advUiTitle(layer.color);
  if (layer.type==='escutcheon') return 'Inner shield';
  if (layer.type==='lettering') return 'Lettering · '+layer.text;
  return (layer.count||1)+' × '+(artMap.get(layer.art)?.name||layer.art||'Charge');
}
function advUiLayerControls(layer,index,total) {
  let html='<div class="adv-ui-actions">'+
    advUiButton('move-up','Move up',index===total-1?'disabled':'')+
    advUiButton('move-down','Move down',index===0?'disabled':'')+
    advUiButton('remove-layer','Remove')+'</div>';
  if (layer.type==='ordinary') {
    html+=advUiLabel('Ordinary',advUiSelect('ordinary-kind',ADV_ORDINARIES,layer.kind))+
      advUiLabel('Tincture',advUiColor('layer-color',layer.color))+
      advUiLabel('Fill',advUiSelect('layer-fill-pattern',['',...ADV_UI_FURS],layer.fillPattern||'',(v) => v?advUiTitle(v):'Plain tincture'))+
      (ADV_UI_COTISES.includes(layer.kind)?advUiLabel('Number',advUiNumber('layer-count',layer.count||1,1,12)):'')+
      (layer.kind==='nordic-cross'?advUiLabel('Cross width',advUiNumber('layer-thickness',layer.thickness||20,3,40)):'')+
      advUiLabel('Edge',advUiSelect('layer-line',ADV_LINES,layer.line||'straight'))+
      advUiCheck('edge-enabled',!!layer.edgeColor,'Add edging')+
      (layer.edgeColor?advUiLabel('Edging tincture',advUiColor('layer-edge-color',layer.edgeColor)):'')+
      advUiCheck('layer-counterchanged',layer.counterchanged,'Counterchanged')+
      advUiCheck('layer-flip',layer.flip,'Mirror');
    if (ADV_UI_COTISES.includes(layer.kind)) {
      html+=advUiCheck('cotise-enabled',!!layer.cotise,'Add cotises');
      if (layer.cotise) html+=advUiLabel('Cotise tincture',advUiColor('layer-cotise',layer.cotise));
    }
  } else if (layer.type==='charges') {
    html+=advUiLabel('Artwork',advUiArt('layer-art',layer.art))+
      advUiLabel('Tincture',advUiColor('layer-color',layer.color))+
      advUiLabel('Number',advUiNumber('layer-count',layer.count||1,1,120))+
      advUiLabel('Arrangement',advUiSelect('layer-layout',ADV_LAYOUTS,layer.layout||'center'))+
      advUiLabel('Rotation in degrees',advUiNumber('layer-rotate',layer.rotate||0,-180,180))+
      advUiCheck('layer-counterchanged',layer.counterchanged,'Counterchanged')+
      advUiCheck('layer-flip',layer.flip,'Mirror')+
      advUiCheck('layer-stretch',layer.stretch,'Stretch to fitting area')+
      advUiCheck('box-enabled',!!layer.box,'Use a custom fitting area');
    if (layer.box) html+=advUiBox(layer.box);
    if (!artMap.has(layer.art)) html+='<p class="adv-ui-note">This artwork is unavailable. Select a replacement above.</p>';
  } else if (layer.type==='lettering') {
    html+=advUiLabel('Letters','<input data-adv-change="layer-text" maxlength="6" value="'+esc(layer.text)+'">')+
      advUiLabel('Tincture',advUiColor('layer-color',layer.color))+
      advUiLabel('Rotation in degrees',advUiNumber('layer-rotate',layer.rotate||0,-180,180))+
      advUiCheck('layer-flip',layer.flip,'Mirror')+advUiBox(layer.box||[10,23,80,42]);
  } else if (layer.type==='escutcheon') {
    html+=advUiButton('edit-inner','Edit inner shield')+advUiCheck('layer-flip',layer.flip,'Mirror')+
      advUiBox(layer.box||[30,40,40,50]);
  }
  return html;
}
function renderAdvancedEditor() {
  if (!state.advanced) {
    return '<div class="adv-ui"><h3 class="panel-heading">Composition editor</h3>'+
      '<p class="panel-note">Build divided fields, repeated charges, charges on ordinaries and nested shields. The studio fits each charge automatically.</p>'+
      advUiButton('start','Edit current design')+'</div>';
  }
  const design=advUiCurrent(), field=design.field;
  let html='<div class="adv-ui"><h3 class="panel-heading">Composition editor</h3>'+
    '<p class="adv-ui-note">Layers are drawn in order from bottom to top. Choose arrangements to fit charges automatically.</p>'+
    (state.reference?'<p class="adv-ui-note">Reference design · '+esc(state.reference.status)+
      (state.reference.notes?'<br>'+esc(state.reference.notes):'')+'<br>'+
      externalLink(state.reference.source,'View source')+'</p>':'')+
    advUiRegionControl()+advUiCheck('region-flip',design.flip,'Mirror this region')+
    '<h4>Field</h4>'+advUiLabel('Division or pattern',advUiSelect('field-kind',ADV_FIELDS,field.kind||'solid'))+
    advUiCheck('field-flip',field.flip,'Mirror field');
  const colorCount=field.kind==='solid'?1:Math.max(1,(field.colors||[]).length);
  for(let i=0;i<colorCount;i++) html+=advUiLabel('Tincture '+(i+1),advUiColor('field-color-'+i,field.colors[i]));
  if (field.kind!=='solid' && colorCount<4) html+=advUiButton('add-color','Add tincture');
  if (colorCount>2) html+=advUiButton('remove-color','Remove last tincture');
  if (field.kind!=='solid') {
    if (field.kind==='quarterly') html+=advUiLabel('Number of quarters',advUiSelect('field-count',[4,6,9,11,12,16],field.count||4,String));
    else html+=advUiLabel('Repeat count',advUiNumber('field-count',field.count||8,2,24));
    html+=advUiLabel('Division edge',advUiSelect('field-line',ADV_LINES,field.line||'straight'));
  }
  if (field.kind==='semy') html+=advUiLabel('Repeated charge',advUiArt('field-charge',field.charge||'roundel'));
  const regionCount=advRegions(field.kind,field.count,field.line).length;
  if (regionCount) {
    if (!field.parts) html+=advUiButton('split','Edit each region separately');
    else html+=advUiButton('merge','Remove region details')+'<p class="adv-ui-note">Use the region selector to edit each divided field.</p>';
  }
  html+='<h4>Layers</h4><div class="adv-ui-layer-list">';
  (design.layers||[]).forEach((layer,i) => {
    const open=i===advUiLayer;
    html+='<div class="adv-ui-layer"><button type="button" class="adv-ui-layer-title" data-adv-action="select-layer" data-adv-index="'+i+'" aria-expanded="'+open+'">'+
      '<span>'+(i+1)+'. '+esc(advUiLayerName(layer,i))+'</span><span>'+(open?'−':'+')+'</span></button>'+
      (open?'<div class="adv-ui-layer-body">'+advUiLayerControls(layer,i,design.layers.length)+'</div>':'')+'</div>';
  });
  if (!design.layers?.length) html+='<p class="adv-ui-note">This region has no layers.</p>';
  html+='</div><div class="adv-ui-actions">'+advUiButton('add-ordinary','Add ordinary')+
    advUiButton('add-charges','Add charge')+advUiButton('add-lettering','Add lettering')+
    advUiButton('add-escutcheon','Add inner shield')+'</div></div>';
  return html;
}
function advUiPreviewCost(design,depth=0,seen=new Set()) {
  if (!design || depth>5) return 0;
  let cost=0, field=design.field||{};
  const add=(id) => {
    if (seen.has(id)) return;
    seen.add(id);cost+=artMap.get(id)?.pngBytes?.length||0;
  };
  if (field.kind==='semy' && field.charge) add(field.charge);
  (field.parts||[]).forEach((part) => {cost+=advUiPreviewCost(part,depth+1,seen);});
  (design.layers||[]).forEach((layer) => {
    if (layer.type==='charges') add(layer.art);
    else if (layer.type==='escutcheon') cost+=advUiPreviewCost(layer.design,depth+1,seen);
  });
  return cost;
}
function advUiPreview(preset,index) {
  if (!preset.design || advUiPreviewCost(preset.design)>500000) return '<span class="adv-ui-preview-placeholder">Preview in editor</span>';
  try {
    const design=advNormalize(preset.design), clip='adv-ref-'+index;
    return '<svg class="adv-ui-preview" viewBox="-4 -4 108 138" aria-hidden="true">'+
      '<defs><clipPath id="'+clip+'"><path d="'+SHAPES.Heater+'"/></clipPath></defs>'+
      '<g clip-path="url(#'+clip+')">'+renderAdvanced(design,100,130,clip,'#101010')+'</g>'+
      '<path d="'+SHAPES.Heater+'" fill="none" stroke="#101010" stroke-width="1.5"/></svg>';
  } catch (_) {return '<span class="adv-ui-preview-placeholder">Preview unavailable</span>';}
}
function renderAdvancedGallery() {
  const query=String(search||'').trim().toLowerCase();
  if (query!==advUiQuery) {advUiQuery=query;advUiPage=0;}
  const all=Array.isArray(internationalPresets)?internationalPresets:[];
  const matches=all.filter((p) => [p.name,p.status,p.notes].some((v) => String(v||'').toLowerCase().includes(query)));
  const pages=Math.max(1,Math.ceil(matches.length/ADV_UI_PAGE_SIZE));
  advUiPage=Math.min(advUiPage,pages-1);
  const start=advUiPage*ADV_UI_PAGE_SIZE;
  let html='<div class="adv-ui"><h3 class="panel-heading">International gallery</h3>'+
    '<p class="adv-ui-note">Explore the reference shields. Review flags identify designs needing interpretation or missing artwork.</p>'+
    '<label class="search-box">'+icon('search')+'<input id="reference-search" type="search" placeholder="Search reference designs" value="'+esc(search||'')+'"></label>'+
    '<p class="adv-ui-note">'+matches.length+' designs · Page '+(advUiPage+1)+' of '+pages+'</p>';
  html+='<div class="adv-ui-gallery">';
  matches.slice(start,start+ADV_UI_PAGE_SIZE).forEach((p,i) => {
    const status=p.status||'needs-review';
    html+='<article class="adv-ui-reference">'+advUiPreview(p,start+i)+'<div class="adv-ui-reference-body">'+
      '<strong>'+esc(p.name||p.id)+'</strong><span class="adv-ui-status">'+esc(advUiTitle(status))+'</span>'+
      (p.notes?'<small>'+esc(p.notes)+'</small>':'')+
      '<div class="adv-ui-links">'+
      (/^https?:\/\//.test(p.source||'')?'<a href="'+esc(p.source)+'" target="_blank" rel="noopener noreferrer">Source</a>':'')+
      (/^https?:\/\//.test(p.image||'')?'<a href="'+esc(p.image)+'" target="_blank" rel="noopener noreferrer">Reference image</a>':'')+'</div>'+
      (p.design?advUiButton('load','Open in editor','data-adv-id="'+esc(p.id)+'"'):'<small>No structured design yet.</small>')+
      '</div></article>';
  });
  html+='</div><div class="adv-ui-actions">'+advUiButton('previous-page','Previous',advUiPage===0?'disabled':'')+
    advUiButton('next-page','Next',advUiPage>=pages-1?'disabled':'')+'</div></div>';
  return html;
}
function handleAdvancedClick(button) {
  const action=button?.dataset?.advAction;
  if (!action) return false;
  if (action==='previous-page'||action==='next-page') {
    advUiPage=Math.max(0,advUiPage+(action==='next-page'?1:-1));renderLibrary();return true;
  }
  if (action==='start') {
    advUiPath=[];advUiLayer=0;
    change(() => {state.advanced=advFromSimple(state);});return true;
  }
  if (action==='load') {
    const preset=(internationalPresets||[]).find((p) => p.id===button.dataset.advId);
    if (!preset?.design) return true;
    advUiPath=[];advUiLayer=0;
    change(() => {
      state.advanced=advNormalize(preset.design);state.name=preset.name||state.name;
      state.reference={id:preset.id,source:preset.source,status:preset.status,notes:preset.notes};
    });
    navigate('Composition');toast('Reference design opened');return true;
  }
  const design=advUiCurrent();if (!design) return true;
  if (action==='select-layer') {advUiLayer=Number(button.dataset.advIndex);renderLibrary();return true;}
  if (action==='edit-inner') {advUiPath.push('e'+advUiLayer);advUiLayer=0;renderLibrary();return true;}
  change(() => {
    const layers=design.layers, field=design.field, i=advUiLayer;
    if (action==='add-ordinary') {layers.push({type:'ordinary',kind:'fess',color:advColor('gules'),count:1,line:'straight'});advUiLayer=layers.length-1;}
    else if (action==='add-charges') {layers.push({type:'charges',art:state.charge||'roundel',color:state.colors.charge,count:1,layout:'center'});advUiLayer=layers.length-1;}
    else if (action==='add-lettering') {layers.push({type:'lettering',text:'SPQR',color:state.colors.charge,box:[10,23,80,42]});advUiLayer=layers.length-1;}
    else if (action==='add-escutcheon') {layers.push({type:'escutcheon',box:[30,40,40,50],design:{field:{kind:'solid',colors:[advColor('argent')]},layers:[]}});advUiLayer=layers.length-1;}
    else if (action==='remove-layer' && layers[i]) {layers.splice(i,1);advUiLayer=Math.max(0,i-1);advUiPath=advUiPath.filter((p) => p!=='e'+i);}
    else if (action==='move-up' && layers[i] && i<layers.length-1) {[layers[i],layers[i+1]]=[layers[i+1],layers[i]];advUiLayer=i+1;}
    else if (action==='move-down' && layers[i] && i>0) {[layers[i],layers[i-1]]=[layers[i-1],layers[i]];advUiLayer=i-1;}
    else if (action==='add-color' && field.colors.length<4) field.colors.push(advColor(['or','argent','gules','azure'][field.colors.length]));
    else if (action==='remove-color' && field.colors.length>2) field.colors.pop();
    else if (action==='split') {
      const count=advRegions(field.kind,field.count,field.line).length;
      if (count) field.parts=Array.from({length:count},(_,j) => {
        const index=field.colors.length===2?advRegionIndex(field.kind,j,count):j%field.colors.length;
        return {field:{kind:'solid',colors:[field.colors[index]]},layers:[]};
      });
    } else if (action==='merge') delete field.parts;
  });
  return true;
}
function handleAdvancedChange(target) {
  const key=target?.dataset?.advChange;if (!key) return false;
  if (key==='region') {advUiPath=target.value?target.value.split('.'):[];advUiLayer=0;renderLibrary();return true;}
  const design=advUiCurrent();if (!design) return true;
  const layer=design.layers?.[advUiLayer], field=design.field;
  change(() => {
    const value=target.value, checked=target.checked;
    if (key==='region-flip') design.flip=checked;
    else if (key==='field-flip') field.flip=checked;
    else if (key==='field-kind') {
      field.kind=value;delete field.parts;delete field.boxes;delete field.charge;
      if (value!=='solid' && field.colors.length<2) field.colors.push(advColor('gules'));
      if (value==='solid') field.colors=field.colors.slice(0,1);
      field.count=value==='quarterly'?4:8;
      if (value==='semy') field.charge='roundel';
      advUiLayer=0;
    } else if (key.startsWith('field-color-')) field.colors[Number(key.slice(12))]=advColor(value);
    else if (key==='field-count') {
      field.count=advNumber(value,8,2,24);
      delete field.boxes;
      if (field.parts) {
        const total=advRegions(field.kind,field.count,field.line).length;
        const previous=field.parts;
        field.parts=Array.from({length:Math.min(24,total)},(_,i) => previous[i]||
          {field:{kind:'solid',colors:[field.colors[field.colors.length===2?advRegionIndex(field.kind,i,total):i%field.colors.length]]},layers:[]});
      }
    }
    else if (key==='field-line') field.line=value;
    else if (key==='field-charge') field.charge=value;
    else if (!layer) return;
    else if (key==='ordinary-kind') {
      layer.kind=value;
      if (!ADV_UI_COTISES.includes(value)) {delete layer.cotise;layer.count=1;}
    }
    else if (key==='layer-color') layer.color=advColor(value);
    else if (key==='layer-thickness') layer.thickness=advNumber(value,20,3,40);
    else if (key==='layer-count') {
      layer.count=advNumber(value,1,1,layer.type==='ordinary'?12:120);
      if (layer.type==='charges' && ADV_UI_FIXED_LAYOUTS[layer.layout] &&
          ADV_UI_FIXED_LAYOUTS[layer.layout]!==layer.count) layer.layout=layer.count===1?'center':'fess';
    }
    else if (key==='layer-line') layer.line=value;
    else if (key==='edge-enabled') {if (checked) layer.edgeColor=advColor('or');else delete layer.edgeColor;}
    else if (key==='layer-edge-color') layer.edgeColor=advColor(value);
    else if (key==='layer-fill-pattern') {if (value) layer.fillPattern=value;else delete layer.fillPattern;}
    else if (key==='cotise-enabled') {if (checked) layer.cotise=advColor('or');else delete layer.cotise;}
    else if (key==='layer-cotise') layer.cotise=advColor(value);
    else if (key==='layer-art') layer.art=value;
    else if (key==='layer-text') layer.text=String(value).toUpperCase().replace(/[^A-Z0-9]/g,'').slice(0,6)||'A';
    else if (key==='layer-layout') {
      layer.layout=value;
      if (ADV_UI_FIXED_LAYOUTS[value]) layer.count=ADV_UI_FIXED_LAYOUTS[value];
    }
    else if (key==='layer-rotate') layer.rotate=advNumber(value,0,-180,180);
    else if (key==='layer-counterchanged') layer.counterchanged=checked;
    else if (key==='layer-flip') layer.flip=checked;
    else if (key==='layer-stretch') layer.stretch=checked;
    else if (key==='box-enabled') {if (checked) layer.box=[0,0,100,130];else delete layer.box;}
    else if (key.startsWith('box-') && ['charges','escutcheon','lettering'].includes(layer.type)) {
      const box=layer.box||[0,0,100,130];box[Number(key.slice(4))]=Number(value);layer.box=advBox(box);
    }
  });
  return true;
}
