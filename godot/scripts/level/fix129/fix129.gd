extends RefCounted
## fix129 shared switches (beta pass 24 fixes). `--no-fix129` restores every old look at once.
##   death flash   fx.gd explosion()/death_burst(): the fire cores and the white pop are dimmer, warmer and smaller, so a bot's
##                 death is a bright short glow (like the Hornet's) instead of a solid cream cloud; enemy122.pop_tell swells
##                 the model to orange, not white
##   fire          chaos.gd HD flames and shaders/fire_particle.gdshader: lower intensity and less white-hot core, so a small
##                 fire is warm, see-through flame and not a white pillar
static var off: bool = OS.get_cmdline_user_args().has("--no-fix129")
## multiplier on the additive energy of explosion cores (1.0 = the old look)
static func heat() -> float: return 1.0 if off else 0.5
## multiplier on the size of the explosion cores
static func size() -> float: return 1.0 if off else 0.72

# ---------------------------------------------------------------- hornets above scrap heaps
## The Tin Hornet hovers a fixed height over Vesk without looking at what is under it, so over a scrap-heap prop (a visual mesh a
## little taller than its collider) its body sank into the pile. This adds a smooth VISUAL lift to its model only (never its
## body, hitbox or AI), so the hornet clears any heap it flies over. Cached boxes: found once per level.
static var _heaps: Array = []
static var _heaps_for: Object = null
static func _find_heaps() -> void:
	_heaps.clear(); _heaps_for = Game.level
	if Game.level == null: return
	var sizes: Dictionary = preload("res://scripts/kit.gd").SIZES
	for c in Game.level.find_children("*", "Node3D", true, false):
		var nm := String(c.name).to_lower()
		var key := "scrap_heap" if nm.begins_with("scrap_heap") else ("junk_pile" if nm.begins_with("junk_pile") else "")
		if key == "" or not sizes.has(key): continue
		var n3 := c as Node3D
		var sz: Vector3 = sizes[key] * n3.global_basis.get_scale()
		var ctr := n3.global_position + Vector3(0, sz.y * 0.5, 0)
		var r := maxf(sz.x, sz.z) * 0.5          # (a square footprint turned by the prop's yaw: use the larger half-side)
		_heaps.append(AABB(ctr - Vector3(r, sz.y * 0.5, r), Vector3(r * 2.0, sz.y, r * 2.0)).grow(0.6))

## How far to raise a hornet's model (metres) this frame; eased, 0 away from any heap.
static func hover_lift(b: Node3D, dt: float) -> float:
	if off or Game.level == null: return 0.0
	if _heaps_for != Game.level: _find_heaps()
	var want := 0.0
	var p := b.global_position
	for box: AABB in _heaps:
		if p.x > box.position.x and p.x < box.end.x and p.z > box.position.z and p.z < box.end.z:
			want = maxf(want, box.end.y + 0.5 - p.y)
	var cur: float = b.get_meta("f129_lift", 0.0)
	cur = lerpf(cur, clampf(want, 0.0, 2.5), 1.0 - exp(-6.0 * dt))
	b.set_meta("f129_lift", cur)
	return cur

# ---------------------------------------------------------------- steam vent columns
## The floor vents' steam column (level/hazards/kinds.gd SteamVent) was 26 near-opaque white puffs in a stack: from the side an
## opaque white pillar as tall as a Roller. Softer card (card94), a thinner ramp and a warm off-white, so it reads as a hot
## plume you can see the junkyard through.
static var _vm: Material
## `base` is the hazards look's soft puff material; this is a copy of it at 40% strength
static func vent_mat(base: Material) -> Material:
	if _vm == null:
		var m := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.albedo_color = Color(0.93, 0.89, 0.82, 0.4)
		_vm = m
	return _vm

static var _st: GradientTexture2D
## a round puff card that is soft to its edge (alpha falls off smoothly, 0 at the rim)
static func soft_tex() -> Texture2D:
	if _st == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0]); g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0.0)])
		_st = GradientTexture2D.new(); _st.gradient = g; _st.fill = GradientTexture2D.FILL_RADIAL
		_st.fill_from = Vector2(0.5, 0.5); _st.fill_to = Vector2(1.0, 0.5); _st.width = 64; _st.height = 64
	return _st
