extends Node
## step204: footsteps that match the floor (level 1). `--no-step204` turns it off; `--step204-log` prints every footstep /
## landing surface pick with the time (machine-gun check); `--step204-audit` (step204_audit.gd) maps every floor.
##
## The audio director picked a footstep set from the floor collider's own material or parent mesh, then the collider's name,
## then the island / area. Many floors carry their look on a SIBLING mesh (ground-pass cobble on raised plaza / pier decks,
## painted steel decks in the junkyard works): those fell through to the island name or to "metal" (Vesk more than 2.5 m above
## the island floor), so cobble rang as metal or wood, plank decks as metal and steel decks as gravel. Now the floor under
## Vesk is looked at the way the audit does (parent, children, siblings; ground-pass style, texture set) and a known look
## picks its set first (EXPECT); unknown looks fall back to the director's old rules.
## Timing (this node, each physics frame): footsteps kept ticking while Vesk slid (a tap-tap under the scrape loop), and the
## first step after a landing fired on the same frame as the landing's own footfall (a flam on 1 landing in 3). While he is
## sliding or in the air the step clock is held full, so the next footstep comes a stride after he is back on his feet.
## Hook (one line in audio_director.surface()): Step204.surface_at(player).

const I830 := preload("res://scripts/level/i830/i830.gd")   # i830: worn steel is still steel
const GroundPass := preload("res://scripts/level/ground/ground.gd")
## what a look should sound like (anything not listed: no opinion)
const EXPECT := {
	"ground:deck": "metal", "ground:junk": "gravel", "ground:cobble": "stone", "ground:terracotta": "tile", "ground:flagstone": "stone",
	"ground:planks": "wood", "ground:tread": "metal", "ground:concrete": "concrete", "ground:side": "stone", "ground:sandstone": "stone",
	"ground:timber": "wood", "ground:curb": "stone", "tex:wood": "wood", "tex:deck": "metal", "tex:paint": "metal", "tex:rubber": "metal", "tex:brass": "metal",
	"tex:hazard": "metal", "tex:planks": "wood", "tex:cobble": "stone", "tex:concrete": "concrete", "tex:flagstone": "stone",
	"tex:junk": "gravel", "tex:tread": "metal", "tex:terracotta": "tile", "tex:sandstone": "stone", "tex:plaster": "stone", "tex:limestone": "stone", "tex:grass": "grass", "tex:leaf": "grass",
}


static var _on := -1
static var _log := -1
static var style_of := {}
static var _styles_level: Object = null

static func on() -> bool:
	if _on < 0: _on = 0 if OS.get_cmdline_user_args().has("--no-step204") else 1
	return _on == 1

static func logging() -> bool:
	if _log < 0: _log = 1 if OS.get_cmdline_user_args().has("--step204-log") else 0
	return _log == 1

static func styles() -> void:
	var L = Game.level
	if L == null or L == _styles_level: return
	var g: Node = L.get_node_or_null("Ground")
	if g == null or g.get("mats") == null or (g.mats as Dictionary).is_empty(): return
	_styles_level = L; style_of.clear()
	for k in g.mats: style_of[g.mats[k]] = GroundPass.STYLE_NAMES[k] if k < GroundPass.STYLE_NAMES.size() else "curb"

## The footstep set for the floor under `pl`, or "" when its look is not one we know.
static func surface_at(pl: Node3D) -> String:
	if pl == null or (not on() and not logging()): return ""
	styles()
	var from: Vector3 = pl.global_position + Vector3(0, 0.4, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 1.6, 0), 1, [pl.get_rid()])
	var hit := pl.get_world_3d().direct_space_state.intersect_ray(q)
	var look := look_of(hit.collider) if not hit.is_empty() and hit.collider else ""
	var set: String = EXPECT.get(look, "")
	if set != "" and not Snd.has_sound("step_" + set): set = "stone" if set in ["tile", "concrete"] else "metal"
	if logging():
		var src := "query"
		for f in get_stack():
			var fl := String(f.source).get_file()
			if fl == "audio_director.gd" and String(f.function) == "landed": src = "LAND"; break
			if fl == "snd.gd" and String(f.function) == "play": src = "STEP"
		if src == "query": return set if on() else ""
		print("[step204] %s t=%.3f look %s set %s grounded %s vy %.1f hs %.1f at %s" % [src, Time.get_ticks_msec() / 1000.0, look, set if set != "" else "(old rule)",
		pl.get("grounded"), pl.velocity.y, Vector2(pl.velocity.x, pl.velocity.z).length(), pl.global_position.snapped(Vector3(0.1, 0.1, 0.1))])
	return set if on() else ""

## What the floor looks like: the material of the mesh this collider belongs to (its parent, itself or a child).
static func look_of(col: Object) -> String:
	var cands: Array = []
	var n := col as Node
	if n == null: return "?"
	if H241.ON: return _look_lazy(n)
	if n.get_parent() is GeometryInstance3D: cands.append(n.get_parent())
	for c in n.get_children(): if c is GeometryInstance3D: cands.append(c)
	if n.get_parent():
		for c in n.get_parent().get_children(): if c is GeometryInstance3D and not cands.has(c): cands.append(c)
	if n.has_meta("mesh") and n.get_meta("mesh") is GeometryInstance3D: cands.push_front(n.get_meta("mesh"))
	for gi in cands:
		var m: Material = _mat(gi)
		if m == null: continue
		return _key(m)
	return "nomesh:" + String(n.name).left(18)

## hitch241: the same answer as above, without first listing every sibling. A collider straight under the level has thousands
## of them, and the old list (with its has() de-dup) took 7-35 ms per footstep. Same order: the first candidate with a material.
const H241 := preload("res://scripts/level/hitch241/hitch241.gd")
static func _look_lazy(n: Node) -> String:
	var m: Material = null
	if n.has_meta("mesh") and n.get_meta("mesh") is GeometryInstance3D: m = _mat(n.get_meta("mesh"))
	var par := n.get_parent()
	if m == null and par is GeometryInstance3D: m = _mat(par)
	if m == null:
		for c in n.get_children():
			if c is GeometryInstance3D:
				m = _mat(c)
				if m: break
	if m == null and par:
		for c in par.get_children():
			if c is GeometryInstance3D:
				m = _mat(c)
				if m: break
	return _key(m) if m else "nomesh:" + String(n.name).left(18)

static func _mat(gi: GeometryInstance3D) -> Material:
	if gi.material_override: return gi.material_override
	if gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
		var mi := gi as MeshInstance3D
		if mi.get_surface_override_material_count() > 0 and mi.get_surface_override_material(0): return mi.get_surface_override_material(0)
		if mi.mesh.get_surface_count() > 0: return mi.mesh.surface_get_material(0)
	return null

static func _key(m: Material) -> String:
	if style_of.has(m): return "ground:" + style_of[m]
	if m is BaseMaterial3D:
		var t: Texture2D = (m as BaseMaterial3D).albedo_texture
		if t and t.resource_path != "": return "tex:" + I830.name(t.resource_path.get_file().get_basename().replace("_albedo", ""))
		return "plain"
	if m is ShaderMaterial:
		var sh: Shader = (m as ShaderMaterial).shader
		for p in ["albedo_tex", "tex", "albedo", "base_tex"]:
			var v = (m as ShaderMaterial).get_shader_parameter(p)
			if v is Texture2D and v.resource_path != "": return "tex:" + v.resource_path.get_file().get_basename().replace("_albedo", "")
		var sn := sh.resource_path.get_file().get_basename() if sh and sh.resource_path != "" else ""
		if sn == "ground":     # a ground-pass floor that isn't one of the shared style materials (its own tint): read its layer
			var ly = (m as ShaderMaterial).get_shader_parameter("layer")
			if ly != null and int(ly) >= 0 and int(ly) < GroundPass.STYLE_NAMES.size(): return "ground:" + GroundPass.STYLE_NAMES[int(ly)]
		return "shader:" + (sh.resource_path.get_file().get_basename() if sh and sh.resource_path != "" else "inline")
	return "?"

# ---------------------------------------------------------------- step timing (node)
const STRIDE := 0.3     # player.gd's step clock at a full stride

func _ready() -> void:
	if not on(): set_physics_process(false)

func _physics_process(_dt: float) -> void:
	var pl: CharacterBody3D = Game.player
	if pl == null or not ("step_t" in pl): return
	if pl.get("sliding") == true or pl.get("grounded") == false:
		if float(pl.step_t) < STRIDE: pl.step_t = STRIDE
