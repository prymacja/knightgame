extends RefCounted

# Detached Studio and Test use only body and hand gear. These keys come
# from the accessory inventory projection (not integral garment art).
# Never call this on a live actor or inventory-owned Dictionary.
const ACCESSORY_KEYS:=["cross_pendant","gem_pendant","accessories","lantern_mounted"]

static func strip_look(look:Dictionary)->void:
	for key:String in ACCESSORY_KEYS:look.erase(key)

static func copy_look(look:Dictionary)->Dictionary:
	var detached:=look.duplicate(true)
	strip_look(detached)
	return detached

static func strip_model(model:RefCounted)->void:
	strip_look(model.look)
	model.lantern_mounted=false
