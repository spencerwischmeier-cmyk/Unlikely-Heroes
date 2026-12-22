extends Node
## faint517 check (`--faint517-test`, headless, with `--no-title --no-bots --no-cutscenes`): on PC every puff and spark
## emitter of vfx76 has its new look, off and on phones none has; what air150 and air496 borrow from vfx76 is untouched.
const F := preload("res://scripts/level/faint517/faint517.gd")
const Vfx := preload("res://scripts/level/vfx76/vfx76.gd")
var fails := 0

func _ok(good: bool, what: String) -> void:
	if not good: fails += 1
	print("[faint517-test] %s %s" % ["ok  " if good else "FAIL", what])

func _ready() -> void:
	for i in 3: await get_tree().process_frame
	var h: Node = Game.level.get_node("Vfx76")
	var n := 0; var bad := []
	for e in h.em:
		if not (F.PUFFS.has(e.kind) or e.kind == "spark"): continue
		n += 1
		var p: GPUParticles3D = e.p
		var m := (p.draw_pass_1 as QuadMesh).material as StandardMaterial3D
		var new_look: bool = p.transform_align == GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY if e.kind == "spark" \
			else m.particles_anim_h_frames == 2 and m.albedo_texture != Vfx.soft()
		if new_look != F.wanted(): bad.append(e.kind)
	_ok(n >= 6 and bad.is_empty(), "%d emitters, wrong look: %s" % [n, bad])
	_ok(Vfx._mat("steam").albedo_texture == Vfx.soft() and Vfx._mat("steam").particles_anim_h_frames <= 1, "the shared steam material is as it was")
	print("[faint517-test] %s (on=%s)" % ["ALL PASS" if fails == 0 else "%d FAILED" % fails, F.wanted()])
	get_tree().quit(0 if fails == 0 else 1)
