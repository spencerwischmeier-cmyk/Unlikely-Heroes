extends Node
## vesksnd401 (PC): Vesk's own 2D sounds (steps, shots, wrench, jumps) played dead centre while he stands right of frame
## (shoulder camera: about 0.15 of the half-screen when running, 0.3-0.6 while aiming in fights). They now go through a
## "Vesk401" bus (sent on to the bus they would have used, SFX or space386's Near386) whose panner leans a third of the way
## toward his screen position, capped at 0.3, eased. Centred in cutscenes and with input locked.
const V := preload("res://scripts/level/vesksnd401/vesksnd401.gd")
const BUS := &"Vesk401"
const K := 0.35
const CAP := 0.3
var panner: AudioEffectPanner
var idx := -1
var pan := 0.0

func _ready() -> void:
	idx = AudioServer.get_bus_index(BUS)
	if idx < 0:
		AudioServer.add_bus(); idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, BUS)
		panner = AudioEffectPanner.new()
		AudioServer.add_bus_effect(idx, panner)
	else:
		panner = AudioServer.get_bus_effect(idx, 0) as AudioEffectPanner
	AudioServer.set_bus_send(idx, &"SFX")
	V.pan_node = self

func _exit_tree() -> void:
	if V.pan_node == self: V.pan_node = null

## the bus a Vesk sound plays on: this one, sent to b
func route(b: StringName) -> StringName:
	idx = AudioServer.get_bus_index(BUS)
	if idx < 0 or panner == null: return b
	if AudioServer.get_bus_send(idx) != b: AudioServer.set_bus_send(idx, b)
	return BUS

func _process(dt: float) -> void:
	var want := 0.0
	var cam := get_viewport().get_camera_3d()
	var pl = Game.player
	if cam and pl and is_instance_valid(pl) and not Game.input_locked:
		var vp := get_viewport().get_visible_rect().size
		want = clampf(V.screen_x(cam, pl, vp.x / maxf(vp.y, 1.0)) * K, -CAP, CAP)
	pan = lerpf(pan, want, 1.0 - exp(-6.0 * dt))
	if panner: panner.pan = pan
