extends SceneTree
# Original native pixel bake, no external art dependency. Real three-axis
# poses and depth-sort each triangle before orthographic rasterization.
const W:=80
const H:=78
const PIVOT:=Vector2(40,56)
const N:=24
const BATS:=13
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
	random.seed=736101
	for i in range(BATS):
		flock.append({"a":TAU*float(i)/BATS+random.randf_range(-.25,.25),"r":random.randf_range(14.,25.),"h":random.randf_range(8.,40.),"p":random.randf()*TAU,"s":random.randf_range(1.02,1.38),"n":1+int(i%4==0),"flaps":4+i%3})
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
	var path:="res://art/bat_swarm_turn"
	var raw:=FileAccess.open(OS.get_temp_dir().path_join("bat_swarm_voxels.bin"),FileAccess.WRITE)
	raw.store_buffer(all_occ)
	raw.close()
	var meta:=FileAccess.open(OS.get_temp_dir().path_join("bat_swarm_voxels.json"),FileAccess.WRITE)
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
	preview.save_png(OS.get_temp_dir().path_join("bat-swarm-native.png"))
	preview.resize(preview.get_width()*2,preview.get_height()*2,Image.INTERPOLATE_NEAREST)
	preview.save_png(OS.get_temp_dir().path_join("bat-swarm-zoom.png"))
	print("Baked bat swarm: ",TOTAL," native frames, ",BATS," individual bats")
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
		var loss:=0.
		if fall>.0:
			# Every bat loses flight on its own staggered beat, carries a
			# little tangent momentum, then crumples one membrane followed
			# by the other. The grounded flock does not continue orbiting.
			var delay:=float(posmod(i*7,11))*.019
			var f:=clampf((fall-delay)/(.72-delay),0.,1.)
			var landing:=smoothstep(.0,.82,f)
			var a0:float=b.a+TAU*minf(phase,delay*.46)*b.n
			var travel:=sin(landing*PI*.5)*(9.+float(i%3)*3.)
			var r0:float=b.r*(1.+.12*sin(2.*a0+b.p))
			var drift:=Vector2(-sin(a0),cos(a0))*travel
			center=Vector3(cos(a0)*r0+drift.x,sin(a0)*r0*.90+drift.y*.75,lerpf(b.h+sin(2.*a0+b.p)*3.2,1.3,landing*landing))
			forward=Vector2(-sin(a0),cos(a0)).rotated(float(i%3-1)*landing*.85)
			loss=smoothstep(.35,1.,f)
			flap=lerpf(flap,.05,loss)
		draw_bat(center,forward,b.s,flap,b.p,i,loss)

func v(center:Vector3,forward:Vector2,s:float,x:float,y:float,z:float)->Vector3:
	var across:=Vector2(forward.y,-forward.x)
	return center+Vector3((across.x*x+forward.x*y*1.65)*s,(across.y*x+forward.y*y*1.65)*s,z*s)
func tri(a:Vector3,b:Vector3,c:Vector3,tone:float,seed:int)->void:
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
			img.set_pixel(x,y,SHADOW.lerp(Color("7c6256"),value*.78))
			mat.set_pixel(x,y,Color(.12+value*.08,.16,.12,1.))
func draw_bat(center:Vector3,forward:Vector2,s:float,flap:float,phase:float,seed:int,fall:float)->void:
	# Bats' stretched membranous fingers and recessed scallops rotate
	# about a mobile shoulder/wrist. Broad knuckles retain visible depth
	# and the nose, ears and abdomen are their own articulated forms.
	for side in [-1.,1.]:
		var angle:=flap*.78+.08*sin(phase+side)
		if fall>0.:angle=lerpf(angle,0.,fall)
		var lateral:=cos(angle)*(1.-fall*(.28 if (seed%2==0)==(side>0.) else .52))
		var rise:=sin(angle)*(1.-fall)
		var root:=v(center,forward,s,side*.6,.1,.1)
		var wrist:=v(center,forward,s,side*3.5*lateral,1.3,3.5*rise+.25)
		var leading:=v(center,forward,s,side*7.4*lateral,.2,7.4*rise-.18)
		var dip_a:=v(center,forward,s,side*5.7*lateral,-1.7,5.7*rise+.42)
		var finger_a:=v(center,forward,s,side*6.2*lateral,-3.0,6.2*rise)
		var dip_b:=v(center,forward,s,side*3.8*lateral,-2.1,3.8*rise+.26)
		var finger_b:=v(center,forward,s,side*3.1*lateral,-3.8,3.1*rise-.22)
		var dip_c:=v(center,forward,s,side*1.6*lateral,-2.1,1.6*rise)
		var tail:=v(center,forward,s,side*.32,-2.5,-.05)
		tri(root,wrist,tail,-.08,seed)
		tri(wrist,leading,dip_a,-.01,seed+1)
		tri(wrist,dip_a,finger_a,-.09,seed+2)
		tri(wrist,finger_a,dip_b,-.15,seed+3)
		tri(wrist,dip_b,finger_b,-.05,seed+4)
		tri(wrist,finger_b,dip_c,-.15,seed+5)
		tri(wrist,dip_c,tail,-.08,seed+6)
		# Slightly raised membrane ridge along a load-bearing finger.
		var rib:=v(center,forward,s,side*4.2*lateral,-.1,4.2*rise+.20)
		tri(wrist,rib,finger_a,.07,seed+7)
	# A tapered furry torso, not a dot or a generic flying V.
	var chest:=v(center,forward,s,0.,.35,1.25)
	var abdomen:=v(center,forward,s,0.,-2.5,.10)
	var l:=v(center,forward,s,-1.0,-.28,.0)
	var r:=v(center,forward,s,1.0,-.28,.0)
	var neck:=v(center,forward,s,0.,1.42,.24)
	tri(chest,l,abdomen,.07,seed)
	tri(chest,abdomen,r,-.12,seed)
	tri(chest,r,neck,.01,seed)
	tri(chest,neck,l,.09,seed)
	var nose:=v(center,forward,s,0.,2.55,.18)
	for side in [-1.,1.]:
		var cheek:=v(center,forward,s,side*.66,1.44,.50)
		var ear:=v(center,forward,s,side*.75,1.65,1.58)
		var crown:=v(center,forward,s,0.,1.68,.78)
		tri(neck,crown,nose,.08,seed)
		tri(crown,cheek,nose,.03,seed)
		tri(cheek,ear,crown,.05,seed)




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
