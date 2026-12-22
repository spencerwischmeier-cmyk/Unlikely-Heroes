extends RefCounted
## fix495 (`--no-fix495` = off): three fixes from beta pass 67 (beta495).
##  1. HUD: title416 hides the HUD for the dip out of the title and shows it again later, but steps aside while a cutscene plays.
##     save207 starts a cut-off cutscene (shift, broadcast, outro) inside that dip, so the cutscene remembered "hidden" and put
##     that back at its end: no HUD until a restart. title416 now says when it is the one hiding the HUD (hud_held), and
##     cutscenes.gd remembers "shown" then.
##  2. The crates the arena trolley drops in the Crane Bot fight (yard_life._step_drops; no collider, so no camera ray sees
##     them) could stand between the lens and Vesk. cam269 hides a unit only within ~3 m of the lens; a landed drop is now also
##     hidden while it covers two of three points on his body. A falling one is never hidden: it is a hazard with a ring.
##     The drop is the arena's cargo crate in orange instead of a flat box.
##  3. Magnet crates: with reduced flashing on, their slam glow swells to a steady red instead of pulsing ~5 times a second.
##     With it off they glow exactly as before.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-fix495")

# ---------------------------------------------------------------- 1. HUD
static var _held := false

## title416: it hides a HUD that was showing / it is done with it
static func hold_hud(on: bool) -> void:
	_held = on

## cutscenes._run: was the HUD on, not counting title416's own hide? (from here the cutscene owns it)
static func hud_was(hud: CanvasLayer) -> bool:
	var held := ON and _held
	_held = false
	return hud.visible or held

# ---------------------------------------------------------------- 2. arena drops
const Kit := preload("res://scripts/kit.gd")
const DROP := &"f495_drop"          # meta on a drop's node: true once it has landed
const BODY := [0.5, 1.0, 1.5]       # m over Vesk's feet
const SIDE := 1.3                   # the old box; the hit ring and landing height are built for it
const ORANGE := Color(0.9, 0.65, 0.18)
static var _paint := {}             # kit material id -> its orange copy

## the drop's looks: the kit's cargo crate, centred on the node like the box was. false = build the old box
static func drop_model(n: Node3D) -> bool:
	if not ON: return false
	var s := SIDE / float(Kit.SIZES["crate_large"].y)
	var m := Kit.place(n, "crate_large", Vector3(0, -SIDE * 0.5, 0), 0.0, s, false)
	for x in m.find_children("*", "MeshInstance3D", true, false):
		var mi := x as MeshInstance3D
		if mi.mesh == null: continue
		for i in mi.mesh.get_surface_count():
			var mt := mi.get_active_material(i) as StandardMaterial3D
			# only the teal panels: the frame, corners and stripes keep their own colours
			if mt == null or mt.emission_enabled or mt.albedo_color.g < mt.albedo_color.r + 0.2: continue
			var id := mt.get_instance_id()
			if not _paint.has(id):
				var c := mt.duplicate() as StandardMaterial3D
				c.albedo_color = ORANGE
				_paint[id] = [mt, c]      # (the source is kept too, so its id can't be reused)
			mi.set_surface_override_material(i, _paint[id][1])
	n.set_meta(DROP, false)
	return true

static func landed(n: Node3D) -> void:
	if n.has_meta(DROP): n.set_meta(DROP, true)

## cam269: a landed drop that covers Vesk from the lens
static func covers(k: Object, ms: Array, lens: Vector3) -> bool:
	if not ON or Game.player == null or not k.has_meta(DROP) or not k.get_meta(DROP): return false
	var feet: Vector3 = (Game.player as Node3D).global_position
	var hit := 0
	for y in BODY:
		var p := feet + Vector3(0, y, 0)
		for m in ms:
			if not is_instance_valid(m): continue
			var inv := (m as MeshInstance3D).global_transform.affine_inverse()
			if (m as MeshInstance3D).get_aabb().intersects_segment(inv * lens, inv * p): hit += 1; break
	return hit >= 2

# ---------------------------------------------------------------- 3. magnet crates
const CALM_PEAK := 2.0              # the middle of the old pulse
const CALM_RATE := 5.0              # emission per second, in physics time

## magnet_crate: this tick's glow for one material
static func crate_glow(m: StandardMaterial3D, v: float, charge: float, flash: float, dt: float) -> void:
	if not ON or not Game.calm(): m.emission_energy_multiplier = v; return
	m.emission_energy_multiplier = move_toward(m.emission_energy_multiplier, maxf(charge * CALM_PEAK, flash), CALM_RATE * dt)
