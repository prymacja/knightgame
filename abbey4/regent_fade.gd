extends RefCounted

# A summed area table counts the visible bone pixels within the camera.
# The same mask is sampled under the opaque pixels of the current pose.
const SIDE := 346
const STRIDE := SIDE+1
var mask:=PackedByteArray()
var area:=PackedInt32Array()
var bounds:Rect2
var opacity:=1.
var target:=1.
var sheets:Dictionary={}

func register_sheet(tex:Texture2D) -> void:
	var silhouette:=BitMap.new()
	var pixels:=tex.get_image()
	if pixels.is_compressed():
		pixels.decompress()
	silhouette.create_from_image_alpha(pixels,.42)
	sheets[tex]=silhouette

func prepare(art:Texture2D, foot:Vector2) -> void:
	bounds=Rect2(foot-Vector2(SIDE,SIDE*2),Vector2.ONE*SIDE*2.)
	var image:=art.get_image()
	if image.is_compressed():
		image.decompress()
	image.resize(SIDE,SIDE,Image.INTERPOLATE_BILINEAR)
	mask.resize(SIDE*SIDE)
	area.resize(STRIDE*STRIDE)
	for y in SIDE:
		var row:=0
		for x in SIDE:
			var c:=image.get_pixel(x,y)
			var solid:=c.a>.42 and (y<SIDE*.42 or maxf(c.g,c.r*.57)>.076)
			mask[y*SIDE+x]=int(solid)
			row+=int(solid)
			area[(y+1)*STRIDE+x+1]=row+area[y*STRIDE+x+1]

func sample(view:Rect2, tex:Texture2D, src:Rect2, pose:Transform2D, dest:Rect2) -> void:
	target=1.
	var rect:Rect2=(pose*dest).intersection(bounds)
	if not rect.has_area():
		return
	var inv:=pose.affine_inverse()
	var a:=Vector2i(((rect.position-bounds.position)*.5).floor())
	var b:=Vector2i(((rect.end-bounds.position)*.5).ceil()).min(Vector2i(SIDE,SIDE))
	var silhouette:BitMap=sheets[tex]
	var hits:=0
	for y in range(a.y,b.y):
		for x in range(a.x,b.x):
			if mask[y*SIDE+x]==0:
				continue
			var local:=inv*(bounds.position+Vector2(x*2+1,y*2+1))-dest.position
			if local.x<0. or local.y<0. or local.x>=src.size.x or local.y>=src.size.y:
				continue
			var p:=Vector2i(src.position+local)
			if silhouette.get_bitv(p):
				hits+=1
		if hits>=36:
			break
	if hits==0:
		return
	var clip:=bounds.intersection(view)
	var lo:=Vector2i(((clip.position-bounds.position)*.5).round())
	var hi:=Vector2i(((clip.end-bounds.position)*.5).round())
	var count:=area[hi.y*STRIDE+hi.x]-area[hi.y*STRIDE+lo.x]-area[lo.y*STRIDE+hi.x]+area[lo.y*STRIDE+lo.x]
	var fraction:=4.*count/view.get_area()
	target=1.-smoothstep(0.,36.,float(hits))*(.13+.36*smoothstep(.02,.31,fraction))

func advance(dt:float) -> void:
	opacity=lerpf(opacity,target,1.-exp(-dt*9.))
	if absf(opacity-target)<.002:
		opacity=target
