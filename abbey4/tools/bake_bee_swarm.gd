extends SceneTree
# Original native pixel bake, no external art dependency. Real three-axis
# poses and depth-sort each triangle before orthographic rasterization.
const W:=80
const H:=78
const PIVOT:=Vector2(40,56)
const N:=24
const BEES:=21
const COLS:=8
const CLIPS={"Idle":Vector2i(0,24),"Walk":Vector2i(0,24),"Strike":Vector2i(24,16),"Recoil":Vector2i(40,8),"Fall":Vector2i(48,12)}
const TOTAL:=60
const SHADOW:=Color("191617")
const LIGHT:=Vector3(-.6,.15,.78)
var img:Image
var mat:Image
var zbuf:PackedFloat32Array
var random:RandomNumberGenerator
var flock:Array=[]
var occupancy:=PackedByteArray()
var all_occ:=PackedByteArray()
var occ_bounds:Array=[]
func _initialize()->void:
	random=RandomNumberGenerator.new()
	random.seed=733101
	for i in range(BEES):
		flock.append({"a":TAU*float(i)/BEES+random.randf_range(-.25,.25),"r":random.randf_range(9.,22.),"h":random.randf_range(9.,33.),"p":random.randf()*TAU,"s":random.randf_range(.85,1.12),"n":1+int(i%4==0),"flaps":7+i%4})
	var atlas:=Image.create_empty(COLS*W,ceili(float(TOTAL)/COLS)*H,false,Image.FORMAT_RGBA8)
	var surface:=Image.create_empty(atlas.get_width(),atlas.get_height(),false,Image.FORMAT_RGBA8)
	var cells:Array[Rect2]=[]
	var anchors:=PackedVector2Array()
	var mask:=BitMap.new()
	for idx in range(TOTAL):
		var phase:=float(idx)/N
		var swell:=1.
		var fall:=0.
		var recoil:=0.
		if idx>=48:
			phase=float(idx-48)/N
			fall=float(idx-48)/11.
		elif idx>=40:
			phase=float(idx-40)/N
			recoil=sin(PI*float(idx-40)/7.)
		elif idx>=24:
			phase=float(idx-24)/16.
			swell=1.-.24*sin(PI*phase)
		frame(phase,swell,recoil,fall)
		all_occ.append_array(occupancy)
		record_occ_bounds()
		var at:=Vector2i(idx%COLS*W,(idx/COLS)*H)
		atlas.blit_rect(img,Rect2i(0,0,W,H),at)
		surface.blit_rect(mat,Rect2i(0,0,W,H),at)
		# The cloud turns continuously within the clip. All eight renderer
		# headings point to the same baked frame, with no sudden rotations.
		for k in range(8):
			cells.append(Rect2(at,Vector2(W,H)))
			anchors.append(PIVOT)
	var path:="res://art/bee_swarm_turn"
	var raw:=FileAccess.open(OS.get_temp_dir().path_join("bee_swarm_voxels.bin"),FileAccess.WRITE)
	raw.store_buffer(all_occ)
	raw.close()
	var meta:=FileAccess.open(OS.get_temp_dir().path_join("bee_swarm_voxels.json"),FileAccess.WRITE)
	meta.store_string(JSON.stringify({"grid":48,"cell":4,"zmin":-16,"count":TOTAL,"bounds":occ_bounds}))
	meta.close()
	atlas.save_png(path+".png")
	surface.save_png(path+"_spec.png")
	var resource:=Resource.new()
	var rects:Array[Rect2i]=[]
	for cell in cells:rects.append(Rect2i(cell))
	resource.set_meta("clips",CLIPS)
	resource.set_meta("cells",rects)
	resource.set_meta("anchors",anchors)
	resource.set_meta("directions",8)
	ResourceSaver.save(resource,path+".tres")
	mask.create_from_image_alpha(atlas,.13)
	ResourceSaver.save(mask,path+"_hit_mask.res",ResourceSaver.FLAG_COMPRESS)
	var preview:=Image.create_empty(W*6,H*4,false,Image.FORMAT_RGBA8)
	preview.fill(Color("685f4a"))
	for i in range(N):
		var rect:=Rect2i(i%COLS*W,(i/COLS)*H,W,H)
		preview.blend_rect(atlas,rect,Vector2i(i%6*W,(i/6)*H))
	preview.save_png(OS.get_temp_dir().path_join("bee-swarm-native.png"))
	preview.resize(preview.get_width()*2,preview.get_height()*2,Image.INTERPOLATE_NEAREST)
	preview.save_png(OS.get_temp_dir().path_join("bee-swarm-zoom.png"))
	print("Baked bee swarm: ",TOTAL," native frames, ",BEES," individual bees")
	quit()
func project(v:Vector3)->Vector3:
	return Vector3(v.x+PIVOT.x,v.y*.5-v.z*.866+PIVOT.y,v.y*.866+v.z*.5)
func frame(phase:float,swell:float,recoil:float,fall:float)->void:
	img=Image.create_empty(W,H,false,Image.FORMAT_RGBA8)
	mat=Image.create_empty(W,H,false,Image.FORMAT_RGBA8)
	zbuf.resize(W*H)
	zbuf.fill(-INF)
	occupancy.resize(48*48*4)
	occupancy.fill(0)
	for i in range(flock.size()):
		var b:Dictionary=flock[i]
		var angle:float=b.a+TAU*phase*b.n
		var bob:=sin(2.*angle+b.p)*3.2
		var radial:float=b.r*swell*(1.+.12*sin(2.*angle+b.p))*(1.+.23*recoil+.32*fall)
		var center:=Vector3(cos(angle)*radial,sin(angle)*radial*.90,maxf(2.,(b.h+bob)*(1.-fall)))
		var forward:=Vector2(-sin(angle),cos(angle)).normalized()
		var flap:=sin(TAU*phase*b.flaps+b.p)
		if fall>.01:flap=lerpf(flap,-.5,fall)
		draw_bee(center,forward,b.s,flap,b.p,i,fall)
func v(center:Vector3,forward:Vector2,s:float,x:float,y:float,z:float)->Vector3:
	var across:=Vector2(forward.y,-forward.x)
	return center+Vector3((across.x*x+forward.x*y*1.65)*s,(across.y*x+forward.y*y*1.65)*s,z*s)
func tri(a:Vector3,b:Vector3,c:Vector3,tone:float,seed:int,pigment:Color)->void:
	voxelize(a,b,c)
	var normal:Vector3=(b-a).cross(c-a).normalized()
	if normal.z<0.:normal=-normal
	var shade:=clampf(.15+.65*absf(normal.dot(LIGHT.normalized()))+tone,0.,1.)
	var p:=project(a);var q:=project(b);var r:=project(c)
	var pp:=Vector2(p.x,p.y);var qq:=Vector2(q.x,q.y);var rr:=Vector2(r.x,r.y)
	var den:float=(qq-pp).cross(rr-pp)
	if absf(den)<.05:return
	for y in range(maxi(0,floori(minf(pp.y,minf(qq.y,rr.y)))),mini(H,ceili(maxf(pp.y,maxf(qq.y,rr.y)))+1)):
		for x in range(maxi(0,floori(minf(pp.x,minf(qq.x,rr.x)))),mini(W,ceili(maxf(pp.x,maxf(qq.x,rr.x)))+1)):
			var point:=Vector2(x+.5,y+.5)
			var u:float=(point-pp).cross(rr-pp)/den
			var w:float=(qq-pp).cross(point-pp)/den
			if u<-.001 or w<-.001 or u+w>1.001:continue
			var depth:=p.z*(1.-u-w)+q.z*u+r.z*w
			var index:=y*W+x
			if depth<zbuf[index]:continue
			zbuf[index]=depth
			var grain:=float(posmod(floori(u*15.)*13+floori(w*17.)*11+seed*3,11)-5)*.012
			var value:=floorf(clampf(shade+grain,0.,1.)*7.)/7.
			img.set_pixel(x,y,pigment.darkened(.44*(1.-value)).lightened(.10*value))
			mat.set_pixel(x,y,Color(.12+value*.08,.16,.12,1.))
# Bees have three rounded body sections, an ochre-brown striped abdomen,
# low-contrast pale wings and a small dark head. Each section is a true
# local triangle surface; individual wings flutter at different rates.
func ring(center:Vector3,forward:Vector2,s:float,y:float,r:float,h:float)->PackedVector3Array:
	var points:=PackedVector3Array()
	for i in 8:
		var theta:=TAU*i/8.
		points.append(v(center,forward,s,cos(theta)*r,y,sin(theta)*h))
	return points

func body_band(center:Vector3,forward:Vector2,s:float,y0:float,y1:float,r0:float,r1:float,pigment:Color,seed:int)->void:
	var a:=ring(center,forward,s,y0,r0,r0*.86)
	var b:=ring(center,forward,s,y1,r1,r1*.86)
	for i in 8:
		var j:=(i+1)%8
		tri(a[i],a[j],b[i],.13,seed,pigment)
		tri(a[j],b[j],b[i],.13,seed,pigment)

func draw_bee(center:Vector3,forward:Vector2,s:float,flap:float,phase:float,seed:int,fall:float)->void:
	var amber:=Color("b39443")
	var dark:=Color("443626")
	var fur:=Color("8b6a36")
	var wing:=Color("b7b7a0")
	# The broad translucent insect wings are stylized as two muted thin
	# pale forms; never reuse bat membranes. Wing hinge angles vary.
	for side:float in [-1.,1.]:
		var angle:=flap*1.0+.12*sin(phase+side)
		var x:=cos(angle);var z:=sin(angle)
		var root:=v(center,forward,s,side*.4,.65,.6)
		var tip:=v(center,forward,s,side*3.4*x,.25,3.4*z+.55)
		var back:=v(center,forward,s,side*2.7*x,-.9,2.7*z+.3)
		var end:=v(center,forward,s,side*.7*x,-.65,.45)
		tri(root,tip,back,.08,seed,wing)
		tri(root,back,end,-.08,seed,wing.darkened(.15))
	# Keep body banding readable at native pixels, rather than adding
	# subpixel detail. The broad bands are deliberately >1 texel.
	body_band(center,forward,s,-2.20,-1.62,.12,.92,dark,seed)
	body_band(center,forward,s,-1.62,-.87,.92,1.11,amber,seed)
	body_band(center,forward,s,-.87,-.22,1.11,1.02,dark,seed)
	body_band(center,forward,s,-.22,.44,1.02,.76,amber,seed)
	body_band(center,forward,s,.44,1.36,.76,.96,fur,seed)
	body_band(center,forward,s,1.36,1.83,.96,.58,dark,seed)
	body_band(center,forward,s,1.83,2.22,.58,.12,dark,seed)

# Occupancy shares the runtime's x/2,(y-z)/2 projection. Put the art's
# orthographic ground and vertical components into those same world axes.
# 4 world units per column and bit, zmin -16, little-endian RGBA bytes.
func voxelize(a:Vector3,b:Vector3,c:Vector3)->void:
	var scaler:=Vector3(2.,1.,1.732)
	a*=scaler;b*=scaler;c*=scaler
	var n:=maxi(1,ceili(maxf(a.distance_to(b),maxf(b.distance_to(c),c.distance_to(a)))))
	for i in range(n+1):
		for j in range(n+1-i):
			var p:=a+(b-a)*float(i)/n+(c-a)*float(j)/n
			var x:=floori((p.x+96.)/4.)
			var y:=floori((p.y+96.)/4.)
			var z:=floori((p.z+16.)/4.)
			assert(x>=0 and x<48 and y>=0 and y<48 and z>=0 and z<32)
			var k:=(y*48+x)*4+z/8
			occupancy[k]=occupancy[k]|(1<<(z%8))
func record_occ_bounds()->void:
	var low:=Vector3i(48,48,32)
	var high:=Vector3i.ZERO
	for y in range(48):
		for x in range(48):
			for byte in range(4):
				var mask:=occupancy[(y*48+x)*4+byte]
				if mask==0:continue
				for bit in range(8):
					if mask&(1<<bit):
						var z:=byte*8+bit
						low=Vector3i(mini(x,low.x),mini(y,low.y),mini(z,low.z))
						high=Vector3i(maxi(x+1,high.x),maxi(y+1,high.y),maxi(z+1,high.z))
	occ_bounds.append([low.x*4-96,low.y*4-96,low.z*4-16,high.x*4-96,high.y*4-96,high.z*4-16])
