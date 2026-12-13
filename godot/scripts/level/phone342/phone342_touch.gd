extends Node
## phone342 touch test (`--phone342-touch`, headless, with `--touch --no-title --no-cutscenes --no-bots`): on a phone
## the browser sends each new first finger twice: as a screen touch and as an emulated left mouse click (device
## InputEvent.DEVICE_ID_EMULATION) dispatched just before it. This plays those pairs into the game the same way:
##   hold  finger 0 on the stick, finger 1 holds FIRE, finger 0 lifts and comes back on the stick
##         (the new first finger brings an emulated click): is FIRE still held?
##   jump  a tap on JUMP: does jump333's press clock see the press and the release?
## The mouse reads "not captured" on a phone (browsers can't lock it), which headless can't show, so the test sets
## focus329's headless stand-in for that (`freed`).
const J := preload("res://scripts/level/jump333/jump333.gd")
var t := 0.0
var step := 0
var tc: Node = null
var res := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _find_tc() -> Node:
	for n in get_tree().root.find_children("*", "Node", true, false):
		var s: Script = n.get_script()
		if s and s.resource_path.ends_with("systems/touch_controls.gd"): return n
	return null

func _pair(i: int, at_pad: Vector2, down: bool, first: bool) -> void:
	var at: Vector2 = (tc.pad as Control).get_global_transform_with_canvas() * at_pad
	if first:
		var m := InputEventMouseButton.new(); m.device = InputEvent.DEVICE_ID_EMULATION
		m.button_index = MOUSE_BUTTON_LEFT; m.pressed = down; m.position = at; m.global_position = at
		get_viewport().push_input(m)
	tc._fake_touch(i, at, down)

func _process(dt: float) -> void:
	if Game.player == null or Game.level == null: return
	t += dt
	if t < 4.0: return
	if tc == null: tc = _find_tc()
	if tc == null: print("[phone342-touch] no touch controls"); get_tree().quit(); return
	var F: Node = Game.level.find_child("Focus329", true, false)
	if F: F.set("freed", true)
	var s: Vector2 = (tc.pad as Control).size
	var stick := Vector2(s.x * 0.2, s.y * 0.7)
	var fire: Vector2 = tc._btn_pos(tc.buttons["fire"])
	var jump: Vector2 = tc._btn_pos(tc.buttons["jump"])
	step += 1
	match step:
		1: _pair(0, stick, true, true)
		2: _pair(1, fire, true, false)
		3: res.fire_held_before = Input.is_action_pressed("fire"); _pair(0, stick, false, true)
		4: _pair(0, stick + Vector2(10, 0), true, true)
		5: res.fire_held_after_stick_retouch = Input.is_action_pressed("fire")
		6: _pair(1, fire, false, false); _pair(0, stick, false, true)
		8:
			res.j0 = [J._down_us, J._up_us]
			_pair(0, jump, true, true)
		9: _pair(0, jump, false, true)
		10:
			res.jump333_saw_press = J._down_us != int(res.j0[0]) and J._up_us != 0
			res.ok = res.fire_held_before and res.fire_held_after_stick_retouch and res.jump333_saw_press
			print("[phone342-touch] %s %s" % ["PASS" if res.ok else "FAIL", JSON.stringify(res)])
			get_tree().quit()
