extends RefCounted
# Physical gameplay bindings shared by all demos, independent of OS layout
# and the native UI's left-click/right-click convention. JSON-safe pairs
# are [physical key code (negative for mouse button), modifier key location].
const ACTIONS: Array = [
	["move_up","Move north",[[KEY_W,0],[KEY_UP,0]],"both"],
	["move_down","Move south",[[KEY_S,0],[KEY_DOWN,0]],"both"],
	["move_left","Move west",[[KEY_A,0],[KEY_LEFT,0]],"both"],
	["move_right","Move east",[[KEY_D,0],[KEY_RIGHT,0]],"both"],
	["attack","Attack / double-tap special",[[-MOUSE_BUTTON_LEFT,0],[]],"floor"],
	["guard","Guard / double-tap bash",[[-MOUSE_BUTTON_RIGHT,0],[]],"floor"],
	["dodge","Dodge / jump",[[KEY_SPACE,0],[]],"floor"],
	["sneak","Sneak",[[KEY_SHIFT,0],[]],"floor"],
	["interact","Interact / pick up all / enter",[[KEY_CTRL,KEY_LOCATION_LEFT],[]],"floor"],
	["pickup","Quick pickup / enter",[[KEY_F,0],[KEY_Q,0]],"floor"],
	["dismount","Dismount / remount horse",[[KEY_Q,0],[]],"floor"],
	["loot_pointer","Pick up individual slot",[[-MOUSE_BUTTON_LEFT,0],[]],"floor"],
	["surface_interact","Enter nearby location",[[KEY_SPACE,0],[KEY_ENTER,0]],"surface"],
	["surface_point","Click location / map edit",[[-MOUSE_BUTTON_LEFT,0],[]],"surface"],
	["camp","Camp",[[KEY_C,0],[]],"both"],
	["encounter","Wilderness encounter",[[KEY_V,0],[]],"surface"],
	["survey","Dungeon survey",[[KEY_M,0],[]],"floor"],
	["inventory","Equipment",[[KEY_E,0],[]],"all"],
	["pause","Pause / back",[[KEY_ESCAPE,0],[]],"all"],
	["zoom_in","Zoom in",[[-MOUSE_BUTTON_WHEEL_UP,0],[]],"both"],
	["zoom_out","Zoom out",[[-MOUSE_BUTTON_WHEEL_DOWN,0],[]],"both"],
	["crt","CRT effect",[[KEY_F2,0],[]],"floor"],
	["fullscreen","Fullscreen",[[KEY_F11,0],[]],"all"],
	["explore","Dungeon explore mode",[[KEY_T,0],[]],"floor"],
	["throw","Aim / release throwable",[[KEY_R,0],[]],"floor"],
	["restart","Restart / reroll knight",[[KEY_F5,0],[]],"floor"],
	["debug","Readouts / dragon duel",[[KEY_F3,0],[]],"both"],
	["lighting","Directional lighting preview",[[KEY_F4,0],[]],"floor"],
	["place_light","Admin light placer",[[KEY_L,0],[]],"floor"],
]
static var current:Dictionary={}

static func defaults()->Dictionary:
	var result:Dictionary={}
	for row in ACTIONS: result[row[0]]=row[2].duplicate(true)
	return result

static func bindings()->Dictionary:
	if current.is_empty(): current=defaults()
	return current

static func row_for(action:String)->Array:
	for row in ACTIONS:
		if row[0]==action: return row
	return []

static func name_for(action:String)->String:
	var row:=row_for(action)
	return String(row[1]) if not row.is_empty() else action

static func normalize(pair)->Array:
	if not pair is Array or pair.size()!=2: return []
	if not (pair[0] is int or pair[0] is float) or not (pair[1] is int or pair[1] is float): return []
	var code:=int(pair[0])
	var location:=int(pair[1])
	if code==0 or code<-9 or location<0 or location>KEY_LOCATION_RIGHT: return []
	if code<0: location=0
	if code==KEY_KP_ENTER: code=KEY_ENTER
	return [code,location]

static func token(event:InputEvent)->Array:
	if event is InputEventKey:
		var code:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		var loc:int=event.location if code in [KEY_SHIFT,KEY_CTRL,KEY_ALT,KEY_META] else 0
		return normalize([code,loc])
	if event is InputEventMouseButton: return normalize([-int(event.button_index),0])
	return []

static func collides(a:Array,b:Array)->bool:
	return not a.is_empty() and not b.is_empty() and int(a[0])==int(b[0]) and (int(a[1])==0 or int(b[1])==0 or int(a[1])==int(b[1]))

static func context_conflict(a:String,b:String)->bool:
	if a==b: return true
	# Pointed pickup deliberately outranks an attack on the same button.
	if (a=="attack" and b=="loot_pointer") or (b=="attack" and a=="loot_pointer"): return false
	if (a=="dismount" and b=="pickup") or (b=="dismount" and a=="pickup"):return false
	var ca:String=row_for(a)[3]
	var cb:String=row_for(b)[3]
	return ca in ["all","both"] or cb in ["all","both"] or ca==cb

static func supported(action:String,pair:Array)->bool:
	if pair.is_empty(): return true
	var code:=int(pair[0])
	if code in [-MOUSE_BUTTON_LEFT,-MOUSE_BUTTON_RIGHT] and action in ["pause","inventory","fullscreen","debug"]: return false
	if code in [-MOUSE_BUTTON_WHEEL_UP,-MOUSE_BUTTON_WHEEL_DOWN,-MOUSE_BUTTON_WHEEL_LEFT,-MOUSE_BUTTON_WHEEL_RIGHT]:
		return action in ["zoom_in","zoom_out"]
	return true

static func conflict(action:String,slot:int,pair:Array,table:Dictionary={})->String:
	if pair.is_empty(): return ""
	if not supported(action,pair):
		if int(pair[0]) in [-MOUSE_BUTTON_LEFT,-MOUSE_BUTTON_RIGHT]: return "Left and right mouse are reserved for ordinary menu clicks."
		return "Mouse wheel is reserved for zoom."
	var source:=bindings() if table.is_empty() else table
	for other:String in source:
		if not context_conflict(action,other): continue
		var slots:Array=source[other]
		for index in slots.size():
			if other==action and index==slot: continue
			if collides(pair,slots[index]): return "Already bound to "+name_for(other)+"."
	return ""

static func set_slot(action:String,slot:int,pair:Array)->String:
	if not bindings().has(action) or slot not in [0,1]: return "Invalid control."
	var next:=normalize(pair)
	if next.is_empty() and bindings()[action][1-slot].is_empty() and action not in ["pickup","loot_pointer","surface_point","encounter","dismount","throw"]:
		return "Keep at least one binding for "+name_for(action)+"."
	var issue:=conflict(action,slot,next)
	if not issue.is_empty(): return issue
	bindings()[action][slot]=next
	return ""

static func load_saved(saved)->void:
	var result:=defaults()
	if saved is Dictionary:
		for action:String in result:
			var slots=saved.get(action)
			if not slots is Array or slots.size()!=2: continue
			var pair:=[normalize(slots[0]),normalize(slots[1])]
			if pair[0].is_empty() and pair[1].is_empty() and action not in ["pickup","loot_pointer","surface_point","encounter","dismount","throw"]: continue
			if not supported(action,pair[0]) or not supported(action,pair[1]): continue
			result[action]=pair
		# Adding a new optional action must not discard an old player's
		# remapped V. Unbind only the newly introduced default on collision.
		if not saved.has("encounter") and not conflict("encounter",0,result.encounter[0],result).is_empty():
			result.encounter=[[],[]]
		if not saved.has("dismount") and not conflict("dismount",0,result.dismount[0],result).is_empty():
			result.dismount=[[],[]]
		if not saved.has("throw"):
			if result.restart==[[KEY_R,0],[]]:
				for key in [KEY_F5,KEY_F6,KEY_F7,KEY_F8]:
					if conflict("restart",0,[key,0],result).is_empty():
						result.restart=[[key,0],[]];break
			if not conflict("throw",0,result.throw[0],result).is_empty():result.throw=[[],[]]
		for action:String in result:
			for slot in 2:
				if not conflict(action,slot,result[action][slot],result).is_empty():
					current=defaults()
					return
	current=result

static func reset()->void:
	current=defaults()

static func matches(event:InputEvent,action:String)->bool:
	var candidate:=token(event)
	if candidate.is_empty(): return false
	for binding:Array in bindings().get(action,[]):
		if collides(candidate,binding): return true
	return false

static func pressed(event:InputEvent,action:String)->bool:
	return event.is_pressed() and not event.is_echo() and matches(event,action)

# Existing floor interaction keys also serve as surface alternatives.
# Explicit surface remaps always take priority over these shared aliases;
# a remapped floor key must not hijack movement, camp, zoom or menus.
static func surface_alias(event:InputEvent,action:String)->bool:
	if not matches(event,action):return false
	return action_for(event,["surface_interact","surface_point","camp","encounter","move_up","move_down","move_left","move_right","zoom_in","zoom_out","inventory","pause","fullscreen","debug"]).is_empty()

static func held(action:String)->bool:
	for binding:Array in bindings().get(action,[]):
		if binding.is_empty(): continue
		var code:=int(binding[0])
		if code<0 and Input.is_mouse_button_pressed(-code): return true
		if code>0 and Input.is_physical_key_pressed(code): return true
	return false

static func action_for(event:InputEvent,actions:Array)->String:
	for action:String in actions:
		if matches(event,action): return action
	return ""

static func describe(pair:Array)->String:
	if pair.is_empty(): return "Unbound"
	var code:=int(pair[0])
	if code<0:
		match -code:
			MOUSE_BUTTON_LEFT: return "Left mouse"
			MOUSE_BUTTON_RIGHT: return "Right mouse"
			MOUSE_BUTTON_MIDDLE: return "Middle mouse"
			MOUSE_BUTTON_WHEEL_UP: return "Wheel up"
			MOUSE_BUTTON_WHEEL_DOWN: return "Wheel down"
			_: return "Mouse "+str(-code)
	var label:=OS.get_keycode_string(code)
	if int(pair[1])==KEY_LOCATION_LEFT: label="Left "+label
	elif int(pair[1])==KEY_LOCATION_RIGHT: label="Right "+label
	return label

static func hint(action:String)->String:
	for pair:Array in bindings().get(action,[]):
		if not pair.is_empty():
			if int(pair[0])==KEY_CTRL and int(pair[1])==KEY_LOCATION_LEFT: return "Ctrl"
			return describe(pair)
	return "Unbound"
