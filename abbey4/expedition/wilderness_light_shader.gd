extends RefCounted
## Compile an outdoor-only derivative from the authoritative lantern
## source. The dungeon/flat arena Resource and source never change. All
## live actor, prop, rock, light and wet material math remains shared.
static var cached:Shader
const CONSTANTS:={
	"uniform bool outdoor_scene=false;":"true",
	"uniform bool perspective = false;":"true",
	"uniform bool local_wall_cover = false;":"true",
	"uniform bool dungeon_touch_enabled=false;":"false",
	"uniform int roof_count=0;":"0",
	"uniform int roof_puddle_count=0;":"0",
	"uniform float roof_daylight=0.;":"0.",
}
static func specialize(original:Shader)->Shader:
	if cached!=null:return cached
	var code:=original.code
	var header:="render_mode unshaded;"
	if not code.contains(header):return original
	code=code.replace(header,header+"\n#define LANTERN_OUTDOOR_ONLY")
	for declaration:String in CONSTANTS:
		if code.count(declaration)!=1:return original
		# Retain the declared uniform interface so the controller can still
		# synchronize common state and all comparison tests use one ledger.
		var name:=declaration.get_slice("=",0).strip_edges().get_slice(" ",2)
		code=code.replace(declaration,declaration+"\n#define "+name+" "+CONSTANTS[declaration])
	cached=Shader.new()
	cached.code=code
	return cached
