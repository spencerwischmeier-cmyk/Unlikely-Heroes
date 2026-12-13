extends Node
## reticle334: the crosshair is always easy to see (level 1). `--no-reticle334` turns it off.
## Found with reticle334_log.gd and tools/r334_score.py. The reticle is captured alone over black and white, laid exactly
## over the scenes Vesk aims at in every fight, and scored by WCAG contrast (core or outline 3:1 off the scene behind
## it), also for deutan/protan/tritan viewers (Machado 2009):
##  - The plain Arc Lancer cross already held 3:1 everywhere. Its 70% outline carries it on bright sky and glare.
##  - Weak: the kill marker (red-orange strokes, and a burst ring with no outline at all) over dark and
##    mid-tone scenes.
##  - Weak: the other weapons' tinted reticles (Scatter Bloom petals, Lobber bracket, Hive corners). Their thin
##    70% outline lost to mid-tone scenery.
##  - Weak: the near-wall dim (aim297 fades the whole reticle to half), under 3:1 in almost every scene.
##  - An armour glance (a shot the plating stopped) drew exactly the hit marker, so "blocked" read as "hit".
## Fix, with the existing drawing (same shapes and sizes):
##  - INK    the outline under every reticle stroke goes from 70% to INK_A ink;
##  - BURST  the kill burst's ring and shards get the same ink outline as everything else;
##  - KILL   the kill marker's red-orange is lifted to KILL_COL, lighter, so it also reads for protan eyes;
##  - WALL   near a wall the reticle dims to WALL_A instead of half;
##  - GLANCE an armour glance draws the hit marker in steel grey (GLANCE_COL): the same shape, a different state.
##  - HALO   a CanvasGroup around the crosshair grows a soft ink shadow round every stroke (reticle334_halo.gdshader);
##  - BURST  the kill ring is lighter (burst()).
## 59 scenes in 8 fights, under 3:1 before -> after: kill 25 -> 1, hit 6 -> 1, near wall 53 -> 0, other weapons 31 -> 3.
## hud.gd calls ink() at the top of _draw_cross, marker() for the hit/kill colour, burst() for the kill ring, and
## wall_a() in its fade line. Report: /mnt/project-files/manager/reticle334/report.md

static var ON: bool = not OS.get_cmdline_user_args().has("--no-reticle334")
const INK_A := 0.95
const KILL_COL := Color(1.0, 0.62, 0.48)
const GLANCE_COL := Color(0.6, 0.68, 0.78)
const WALL_A := 0.85
static var glance := false          # the last hit marker was an armour glance (cleared by the next one)

## the outline colour for the reticle's strokes; also lays the ink under the kill burst (drawn first, so under it)
static func ink(hud: Node, ci: CanvasItem, c: Vector2) -> Color:
	if not ON: return Color(0.02, 0.035, 0.08, 0.7)
	var kt: float = float(hud.kill_t)
	if kt > 0.0:
		var k := 1.0 - kt
		var rr := 14.0 + k * 34.0
		ci.draw_arc(c, rr, 0, TAU, 32, Color(0.02, 0.035, 0.08, INK_A * kt), 3.0 + 3.0 * kt + 3.0, true)
		for i in 4:
			var a := PI / 4 + i * PI / 2
			var d := Vector2(cos(a), sin(a))
			ci.draw_line(c + d * (rr + 3), c + d * (rr + 15), Color(0.02, 0.035, 0.08, INK_A * kt), 6.0, true)
	return Color(0.02, 0.035, 0.08, INK_A)

## the hit marker's colour: kill, glance or hit
static func marker(kill: bool) -> Color:
	if not ON: return Color(1, 0.4, 0.3) if kill else Color(1, 1, 1)
	if kill: return KILL_COL
	return GLANCE_COL if glance else Color(1, 1, 1)

## the kill burst ring's colour (was a darker red-orange that went muddy as it faded)
static func burst(kt: float) -> Color:
	return Color(1.0, 0.6, 0.45, kt) if ON else Color(1, 0.45, 0.3, kt)

static func wall_a() -> float:
	return WALL_A if ON else 0.5

static func set_glance(on: bool) -> void:
	glance = on

## (the node: tells a glance from a hit as the marker fires)
func _ready() -> void:
	if not ON: return
	await get_tree().process_frame
	_halo()
	var cb: Node = Game.combat
	if cb and cb.has_signal("hit_marker"): cb.hit_marker.connect(_on_marker)

func _on_marker(kill: bool) -> void:
	var f := Engine.get_physics_frames()
	var g := false
	if not kill:
		for b in get_tree().get_nodes_in_group("bots"):
			if "no_number_frame" in b and "armor" in b and int(b.no_number_frame) == f and float(b.armor) > 0.0:
				g = true; break
	glance = g

## HALO: the crosshair Control goes inside a CanvasGroup whose shader grows a soft ink halo around every stroke the
## reticle draws (cross, petals, brackets, markers, kill burst). It is the existing outline, a little wider and soft:
## the thin 1-1.5 px rims under the tinted strokes and the markers lost to mid-tone scenery.
var group: CanvasGroup = null
func _halo() -> void:
	var hud: Node = Game.hud
	for i in 30:
		if hud != null: break
		await get_tree().process_frame
		hud = Game.hud
	if hud == null or not ("cross" in hud): return
	var cross: Control = hud.cross
	var p := cross.get_parent()
	if p == null or p is CanvasGroup: return
	group = CanvasGroup.new(); group.name = "Reticle334Halo"
	group.fit_margin = 8.0; group.clear_margin = 8.0
	var sm := ShaderMaterial.new(); sm.shader = preload("res://scripts/level/reticle334/reticle334_halo.gdshader")
	group.material = sm
	var at := cross.get_index()
	p.add_child(group); p.move_child(group, at)
	var r := Rect2(cross.offset_left, cross.offset_top, cross.offset_right - cross.offset_left, cross.offset_bottom - cross.offset_top)
	cross.reparent(group, false)
	_box = r; _cross = cross; _root = p
	_scale()
	get_viewport().size_changed.connect(_scale)
	if p is Control: (p as Control).resized.connect(_scale)

var _box := Rect2()
var _cross: Control = null
var _root: Control = null
## a Control under a CanvasGroup (a Node2D) anchors to an empty rect, so the crosshair is placed by hand at the centre
func _scale() -> void:
	if group == null: return
	if is_instance_valid(_cross) and is_instance_valid(_root):
		_cross.set_anchors_preset(Control.PRESET_TOP_LEFT)
		var c := _root.size * 0.5
		_cross.position = c + _box.position; _cross.size = _box.size
	var vis := get_viewport().get_visible_rect().size.y
	var f := float(get_window().size.y) / maxf(1.0, vis)
	(group.material as ShaderMaterial).set_shader_parameter("radius", 1.75 * clampf(f, 0.5, 4.0))
