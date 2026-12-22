'use strict';

// Adapt only the canvas_item entry point. The fragment program itself
// comes from the same ShaderInclude used by the Godot pause menu.
function useKnightTube(source) {
  const canvas=document.createElement('canvas');
  const gl=canvas.getContext('webgl2',{alpha:false,antialias:false});
  const screen=document.createElement('div');
  screen.id='knight-screen';
  screen.setAttribute('drawable','');
  canvas.setAttribute('content','drawable');
  const fallback=()=>{
    document.body.classList.add('soft-tube');
    if (canvas.isConnected) canvas.replaceWith(screen);
  };
  if (!gl?.texElementSubImage2D || !canvas.updateElementGeometry) return fallback();
  try {
    const program=gl.createProgram();
    function compile(type,code) {
      const shader=gl.createShader(type);
      gl.shaderSource(shader,'#version 300 es\nprecision highp float;\n'+code);
      gl.compileShader(shader);
      if (!gl.getShaderParameter(shader,gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(shader));
      gl.attachShader(program,shader);
    }
    compile(gl.VERTEX_SHADER,`
      out vec2 TUBE_UV;
      void main(){
        vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);
        gl_Position=vec4(p*2.-1.,0.,1.);
        TUBE_UV=vec2(p.x,1.-p.y);
      }`);
    compile(gl.FRAGMENT_SHADER,`
      in vec2 TUBE_UV;
      uniform sampler2D TUBE_TEXTURE;
      uniform float TIME;
      const bool enabled=true;
      out vec4 COLOR;
    `+source.replace('void fragment()', 'void main()'));
    gl.linkProgram(program);
    if (!gl.getProgramParameter(program,gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(program));
    gl.useProgram(program);
    const time=gl.getUniformLocation(program,'TIME');
    gl.bindTexture(gl.TEXTURE_2D,gl.createTexture());
    for (const name of [gl.TEXTURE_MAG_FILTER,gl.TEXTURE_MIN_FILTER]) gl.texParameteri(gl.TEXTURE_2D,name,gl.NEAREST);
    for (const name of [gl.TEXTURE_WRAP_S,gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D,name,gl.CLAMP_TO_EDGE);
    let active=false, last=0, storageWidth=0, storageHeight=0;
    function sizeToWindow() {
      canvas.width=Math.round(innerWidth*devicePixelRatio);
      canvas.height=Math.round(innerHeight*devicePixelRatio);
      gl.viewport(0,0,canvas.width,canvas.height);
    }
    sizeToWindow();
    window.addEventListener('resize',sizeToWindow);
    function draw(now) {
      if (!canvas.isConnected) return;
      if (active && now-last>=40) {
        last=now;
        gl.uniform1f(time,now/1000);
        gl.drawArrays(gl.TRIANGLES,0,3);
      }
      requestAnimationFrame(draw);
    }
    canvas.addEventListener('webglcontextlost',fallback);
    canvas.onpaint=()=>{
      try {
        const {width,height}=canvas.getElementImageDefaultSize(screen);
        if (!width || !height) return;
        if (storageWidth!==Math.ceil(width) || storageHeight!==Math.ceil(height)) {
          storageWidth=Math.ceil(width);
          storageHeight=Math.ceil(height);
          gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA8,storageWidth,storageHeight,0,gl.RGBA,gl.UNSIGNED_BYTE,null);
        }
        gl.texElementSubImage2D(gl.TEXTURE_2D,0,0,0,screen);
        canvas.updateElementGeometry(screen,{canvasTransform:new DOMMatrix()});
        active=true;
      } catch (error) { console.warn(error); fallback(); }
    };
    screen.append($('.site-header'),$('main'));
    canvas.append(screen);
    document.body.prepend(canvas);
    requestAnimationFrame(draw);
    setTimeout(()=>{if (!active) fallback();},1200);
  } catch (error) { console.warn(error); fallback(); }
}
