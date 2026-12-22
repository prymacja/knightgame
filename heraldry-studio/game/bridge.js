'use strict';

// Only the embedded game window invokes this after the artwork is ready.
function startKnightStudio() {
  const host=window.chrome.webview;
  const theme=document.createElement('link');
  theme.rel='stylesheet';
  theme.href='game/abbey.css';
  document.head.append(theme);
  $('.brand').textContent='Heraldry Studio';
  $('.utility-bar').remove();
  $('.intro').remove();
  const header=$('.header-end');
  header.querySelector('.local-label').remove();
  header.insertAdjacentHTML('beforeend',
    '<button id="roll-game" class="dark-button">Roll crest</button>'+
    '<button id="leave-game" class="dark-button">Cancel</button>'+
    '<button id="apply-game" class="red-button" disabled>Use these arms</button>');
  const preview=document.createElement('img');
  preview.alt='Live knight preview';
  preview.style.cssText='image-rendering:pixelated;width:228px;min-height:104px';
  const rail=document.createElement('aside');
  rail.className='knight-rail';
  const row=document.createElement('div');
  row.style.cssText='display:flex;flex:1;min-height:0';
  $('.workbench').append(row);
  row.append($('#workspace'),rail);
  rail.append('On the Knight',preview,$('#contrast-note'));
  $('#contrast-note').style.position='static';
  $('.header-end').style.gap='10px';
  $('.site-header').style.gap='16px';
  $('.site-header').style.whiteSpace='nowrap';
  const apply=$('#apply-game');
  $('#roll-game').onclick=randomize;
  let serial=0, timer, loaded=false;
  const cancel=()=>host.postMessage('cancel');
  $('#leave-game').onclick=cancel;
  document.addEventListener('keydown',e=>{
    if (e.key==='Escape' && !document.querySelector('dialog[open]') && $('#export-menu').hidden) cancel();
  },true);
  async function send(final) {
    const revision=++serial;
    clearTimeout(timer);
    apply.disabled=true;
    try {
      const project=projectData();
      const canvas=document.createElement('canvas');
      canvas.width=canvas.height=600;
      const svg='<svg xmlns="http://www.w3.org/2000/svg" width="600" height="600">'+
        composition({...project,background:'transparent'})+'</svg>';
      await drawSvg(canvas,svg);
      if (revision!==serial) return;
      const reduced=samplePixelArt(canvas,128,128,project.colors.outline);
      quantizePixels(reduced,pixelPalette());
      const png=reduced.toDataURL('image/png').split(',')[1];
      host.postMessage((final?'apply:':'preview:')+JSON.stringify({project,png}));
    } catch (error) {
      toast('Cannot render these arms. Check the artwork and retry.');
      console.error(error);
    } finally { if (revision===serial) apply.disabled=false; }
  }
  apply.onclick=()=>send(true);
  host.addEventListener('message',({data})=>{
    if (typeof data==='string') {
      preview.src='data:image/png;base64,'+data;
      return;
    }
    if (loaded) return;
    loaded=true;
    document.documentElement.style.fontFamily=data.fonts.join(', ');
    state=normalizeProject(data.project);
    restoreRendering(data.project);
    undoStack=[]; redoStack=[];
    if (data.roll) {
      randomize();
      state.name='Rolled arms';
      state.reference=null;
      send(true);
      return;
    }
    window.knightPreview=()=>{
      ++serial;
      clearTimeout(timer);
      timer=setTimeout(()=>send(false),120);
    };
    render();
    useKnightTube(data.tube);
  });
  host.postMessage('ready');
}
