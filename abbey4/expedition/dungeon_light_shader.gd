extends RefCounted
## Projected, indoor dungeon floors always use the local wall receiver
## model and never use the outdoor grade or daylight term. Derive a cached
## shader from the same authoritative full-resolution lantern source.
## Keep true touch sensing, roof shafts, props, rocks, walls, actors,
## fixtures, wet materials and all diagnostic uniforms dynamic.
static var cached:Shader
const CONSTANTS:={
	"uniform bool perspective = false;":"true",
	"uniform bool local_wall_cover = false;":"true",
	"uniform bool outdoor_scene=false;":"false",
	"uniform float outdoor_daylight = 0.;":"0.",
}
static func specialize(original:Shader)->Shader:
	if cached!=null:return cached
	var code:=original.code
	for declaration:String in CONSTANTS:
		if code.count(declaration)!=1:return original
		# Retain the uniform declaration and parameter interface. Only the
		# controller's proven dungeon invariants become compiler constants.
		var name:=declaration.get_slice("=",0).strip_edges().get_slice(" ",2)
		code=code.replace(declaration,declaration+"\n#define "+name+" "+CONSTANTS[declaration])
	cached=Shader.new()
	cached.code=code
	return cached
