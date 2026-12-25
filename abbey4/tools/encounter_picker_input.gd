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
