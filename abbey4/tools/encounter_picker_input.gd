extends RefCounted
# Test-only helper for the actual visible picker control. Call after the V
# input has had a layout frame, then allow the ordinary stage transition.
static func click(viewport:Viewport,host,label:="Random encounter")->bool:
	if not is_instance_valid(host.dialog):return false
	for node:Node in host.dialog.find_children("*","Button",true,false):
		if node.text!=label:continue
		var at:Vector2=node.get_global_rect().get_center()
		var press:=InputEventMouseButton.new()
		press.button_index=MOUSE_BUTTON_LEFT
		press.position=at
		press.global_position=at
		press.pressed=true
		viewport.push_input(press,true)
		var release:=press.duplicate()
		release.pressed=false
		viewport.push_input(release,true)
		return true
	return false


# The production picker prepares assets/terrain asynchronously. Tests
# await its real entry gate, rather than assuming a driver-dependent
# count of two/five render frames. Some diagnostics deliberately freeze
# the expedition process; advance only its normal preparation there.
static func wait_for_encounter(host)->bool:
	var deadline:=Time.get_ticks_msec()+30000
	while not host._in_encounter() and is_instance_valid(host.dialog) and Time.get_ticks_msec()<deadline:
		if not host.is_processing():host._advance_encounter_preparation()
		await host.get_tree().process_frame
	return host._in_encounter()
