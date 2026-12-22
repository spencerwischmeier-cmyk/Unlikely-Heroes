extends RefCounted
## s663 (2026-12-22, `--no-s663` turns it off): a gap filler never carries Vesk off sideways in a jump.
## snag320's and stuck497's fillers close gaps he doesn't fit through; nobody can see them. Across two corners a filler stands
## at a slant, so a jump straight at the ledge beside it slid off the slant and left it with 3 to 4 m/s to the side: at the
## Signal Mast's first climbing block (32, 4.9, -46) he came up over the ledge and sailed off its far end.
## In the air, off a filler, he keeps the speed he has along his stick; the part across it that the filler gave him is dropped.
## Speed he brought himself stays, and nothing changes on the ground, off real walls, or with the stick at rest.
const S := preload("res://scripts/level/snag320/snag320.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-s663")

## player.gd, after the tick's move: hv_before = his level speed before it
static func after_slide(p: CharacterBody3D, hv_before: Vector3, wish: Vector3) -> void:
	if not ON or p.grounded or not p.is_on_wall(): return
	var w := Vector3(wish.x, 0, wish.z)
	if w.length() < 2.0: return
	w = w.normalized()
	for i in p.get_slide_collision_count():
		var o := p.get_slide_collision(i).get_collider() as CollisionObject3D
		if o == null or o.collision_layer != S.SLOT_LAYER: continue
		var side := Vector3(-w.z, 0, w.x)
		var now := p.velocity.dot(side)
		var was := hv_before.dot(side)
		# only what the filler added: no more across the stick than before the move
		if absf(now) > absf(was) or now * was < 0.0:
			var d := (was if now * was > 0.0 else 0.0) - now
			p.velocity.x += side.x * d; p.velocity.z += side.z * d
		return
