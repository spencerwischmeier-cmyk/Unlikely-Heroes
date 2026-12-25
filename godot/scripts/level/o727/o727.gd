extends RefCounted
## o727 (2026-12-23, PC only, `--no-o727` = off): the looks that were still first drawn after New Game, drawn behind the title like
## warm500's and o631's. Spencer's play on the real PC stuttered and stopped: each new look holds the picture until it is compiled.
## The earlier checks missed these because warm500_log.gd starts 6 s after Vesk has the controls and ran without cutscenes, so whatever
## the intro's first seconds brought counted as already there. Found with `--title --auto-new --warm500-log-all` and with story runs
## with the cutscenes on (manager/o727/report.md). Used by o631.gd (so `--no-o631` leaves this out too):
##   LIST     "<look> @<layout>" as the log has them, taken as o631's LIST is
##   piece()  look183's paper lanterns, made from the wind shader each one hangs in
##   last()   shaders written in code (through once618, so the piece that uses one later finds the very same shader), and three 2D
##            ones: the loading screen's frame, the hit direction and the boss card
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o727")
const ONCE := preload("res://scripts/level/o618/once618.gd")
const LOOK := preload("res://scripts/level/look183/look183.gd")
const GRUDD := preload("res://scripts/cutscene/grudd_actor.gd")
const F690 := preload("res://scripts/level/flag690/flag690.gd")
const SKINNED := "34359745559/3"       # the characters' bodies
const LIST := """
shader res://scripts/level/img495/img495_line.gdshader @34359738375/3
shader res://scripts/level/rock608/rock608.gdshader @34359738391/3
std shading_mode=1 texture_filter=3 texture_repeat @34359742465/3
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled ao_enabled texture_filter=3 texture_repeat roughness_texture_channel=1 @34896613399/3
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled ao_enabled texture_filter=3 texture_repeat roughness_texture_channel=1 @prim
shader res://scripts/level/sharp182/deck_fill.gdshader @prim
shader res://shaders/deck518.gdshader @prim
shader res://shaders/grass_tuft.gdshader @34359738391/3
shader res://shaders/tell508.gdshader @prim
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled rim_enabled ao_enabled texture_filter=3 texture_repeat distance_fade_mode=2 roughness_texture_channel=1 @34896613399/3
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled rim_enabled ao_enabled texture_filter=3 texture_repeat roughness_texture_channel=1 @34896613399/3
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled rim_enabled ao_enabled texture_filter=5 texture_repeat roughness_texture_channel=1 @34896613399/3
std cull_mode=2 shading_mode=1 emission_enabled texture_filter=3 texture_repeat @34359738375/3
std cull_mode=2 shading_mode=1 normal_enabled ao_enabled texture_filter=3 texture_repeat distance_fade_mode=2 roughness_texture_channel=1 @34359738375/3
std cull_mode=2 shading_mode=1 normal_enabled ao_enabled texture_filter=3 texture_repeat roughness_texture_channel=1 @34359742471/3
std cull_mode=2 shading_mode=1 normal_enabled ao_enabled texture_filter=3 texture_repeat roughness_texture_channel=1 @34359745559/3
std cull_mode=2 shading_mode=1 normal_enabled ao_enabled texture_filter=3 texture_repeat roughness_texture_channel=1 @34896613383/3
std cull_mode=2 shading_mode=1 normal_enabled ao_enabled texture_filter=3 texture_repeat roughness_texture_channel=1 @34896613399/3
std cull_mode=2 shading_mode=1 normal_enabled ao_enabled texture_filter=3 texture_repeat roughness_texture_channel=1 @prim
std cull_mode=2 shading_mode=1 normal_enabled ao_enabled texture_filter=5 texture_repeat distance_fade_mode=2 roughness_texture_channel=1 @34359738375/3
std cull_mode=2 shading_mode=1 normal_enabled ao_enabled texture_filter=5 texture_repeat distance_fade_mode=2 roughness_texture_channel=1 @prim
std cull_mode=2 shading_mode=1 normal_enabled texture_filter=3 texture_repeat roughness_texture_channel=1 @34359742471/3
std cull_mode=2 shading_mode=1 normal_enabled texture_filter=3 texture_repeat roughness_texture_channel=1 @34359745559/3
std cull_mode=2 shading_mode=1 normal_enabled texture_filter=3 texture_repeat roughness_texture_channel=1 @34896613383/3
std cull_mode=2 shading_mode=1 normal_enabled uv1_triplanar texture_filter=5 texture_repeat @34359742471/3
std cull_mode=2 shading_mode=1 normal_enabled uv1_triplanar texture_filter=5 texture_repeat @34896613383/3
std cull_mode=2 shading_mode=1 texture_filter=3 texture_repeat @34359738375/3
std cull_mode=2 shading_mode=1 texture_filter=5 texture_repeat @prim
std cull_mode=2 shading_mode=1 vertex_color_use_as_albedo backlight_enabled texture_filter=3 texture_repeat @34359738383/3
std cull_mode=2 shading_mode=1 vertex_color_use_as_albedo backlight_enabled texture_filter=3 texture_repeat @34359742479/3
std cull_mode=2 shading_mode=1 vertex_color_use_as_albedo vertex_color_is_srgb backlight_enabled texture_filter=3 texture_repeat distance_fade_mode=2 @34359738383/3
std emission_enabled emission_operator=1 texture_filter=5 texture_repeat @prim
std shading_mode=1 emission_enabled emission_operator=1 normal_enabled uv1_triplanar uv1_world_triplanar texture_filter=5 texture_repeat @prim
std shading_mode=1 emission_enabled emission_operator=1 uv1_triplanar texture_filter=5 texture_repeat @prim
std shading_mode=1 emission_enabled normal_enabled clearcoat_enabled detail_enabled detail_blend_mode=3 uv1_triplanar texture_filter=5 texture_repeat distance_fade_mode=2 @34359738375/3
std shading_mode=1 emission_enabled texture_filter=3 texture_repeat distance_fade_mode=2 @34359738375/3
std shading_mode=1 emission_enabled texture_filter=3 texture_repeat distance_fade_mode=2 @prim
std shading_mode=1 normal_enabled clearcoat_enabled detail_enabled detail_blend_mode=3 uv1_triplanar texture_filter=5 texture_repeat @34359767111/3
std shading_mode=1 normal_enabled detail_enabled detail_blend_mode=3 uv1_triplanar texture_filter=5 texture_repeat @34359767111/3
std shading_mode=1 normal_enabled rim_enabled backlight_enabled uv1_triplanar uv1_world_triplanar texture_filter=5 texture_repeat @34359742471/3
std shading_mode=1 normal_enabled uv1_triplanar texture_filter=3 texture_repeat @34359742471/3
std shading_mode=1 normal_enabled uv1_triplanar texture_filter=5 texture_repeat @34359767111/3
std shading_mode=1 normal_enabled uv1_triplanar uv1_world_triplanar texture_filter=5 texture_repeat @34359738383/3
std shading_mode=1 texture_filter=3 texture_repeat @34896613383/3
std shading_mode=1 vertex_color_use_as_albedo texture_filter=3 texture_repeat @34359742479/3
std shading_mode=1 vertex_color_use_as_albedo texture_filter=5 texture_repeat @prim
std transparency=1 blend_mode=1 cull_mode=2 depth_draw_mode=2 vertex_color_use_as_albedo texture_filter=5 texture_repeat @prim
std transparency=1 blend_mode=1 cull_mode=2 disable_fog vertex_color_use_as_albedo texture_filter=3 texture_repeat billboard_mode=3 billboard_keep_scale @prim
std transparency=1 blend_mode=1 cull_mode=2 disable_fog vertex_color_use_as_albedo texture_filter=3 texture_repeat billboard_mode=3 billboard_keep_scale proximity_fade_enabled distance_fade_mode=1 @prim
std transparency=1 blend_mode=1 cull_mode=2 vertex_color_use_as_albedo texture_filter=5 texture_repeat @34359742489/3
std transparency=1 blend_mode=1 depth_draw_mode=2 texture_filter=5 texture_repeat @prim
std transparency=1 blend_mode=1 depth_draw_mode=2 texture_filter=5 texture_repeat billboard_mode=1 distance_fade_mode=1 @prim
std transparency=1 blend_mode=1 disable_fog texture_filter=5 texture_repeat billboard_mode=1 @prim
std transparency=1 blend_mode=1 texture_filter=5 texture_repeat @prim
std transparency=1 blend_mode=1 vertex_color_use_as_albedo texture_filter=3 texture_repeat billboard_mode=3 billboard_keep_scale distance_fade_mode=1 @prim
std transparency=1 cull_mode=2 depth_draw_mode=2 shading_mode=1 vertex_color_use_as_albedo texture_filter=5 texture_repeat @prim
std transparency=1 depth_draw_mode=2 shading_mode=1 vertex_color_use_as_albedo vertex_color_is_srgb normal_enabled texture_filter=5 texture_repeat @prim
std transparency=1 depth_draw_mode=2 shading_mode=1 vertex_color_use_as_albedo texture_filter=5 texture_repeat @34359738399/3
std cull_mode=2 shading_mode=1 texture_filter=3 texture_repeat distance_fade_mode=2 @prim
std transparency=1 cull_mode=2 vertex_color_use_as_albedo texture_filter=5 texture_repeat billboard_keep_scale proximity_fade_enabled distance_fade_mode=1 @prim
std transparency=1 shading_mode=1 normal_enabled texture_filter=3 @prim
std transparency=1 vertex_color_use_as_albedo texture_filter=3 texture_repeat billboard_mode=3 billboard_keep_scale distance_fade_mode=1 @prim
std transparency=2 cull_mode=2 shading_mode=1 texture_filter=3 texture_repeat @prim
std transparency=2 cull_mode=2 shading_mode=1 texture_filter=5 texture_repeat alpha_antialiasing_mode=1 @prim
std transparency=2 vertex_color_use_as_albedo texture_filter=5 texture_repeat billboard_mode=3 billboard_keep_scale proximity_fade_enabled distance_fade_mode=1 @prim
std vertex_color_use_as_albedo texture_filter=3 texture_repeat @34359738369/3
"""

func piece(w, g: GeometryInstance3D, me: Mesh) -> void:
	if not me is SphereMesh or not g.material_override is ShaderMaterial: return
	var sh := (g.material_override as ShaderMaterial).shader
	if sh == null or not sh.code.contains("uniform float hang") or sh.code.contains("l183_pat"): return
	var c := ShaderMaterial.new(); c.shader = LOOK.paper_shader(sh)
	w._want(c, null, w.PRIM)

func last(w) -> void:
	LOOK.ring_mats()
	for m: Material in [LOOK._ring_mat, LOOK._bulb_mat, _mat(preload("res://scripts/level/air496/air496.gd").HEAT)]: w._want(m, null, w.PRIM)
	w._want(_mat(GRUDD.HOLO_SHADER), null, SKINNED)
	if F690.ON:
		var fl := F690.flag(Color.WHITE)
		w._want(fl.material_override, null, w.PRIM); fl.free()
	var i496: Node = w.L.get_node_or_null("Img496")
	if i496 != null:       # what the batcher merges out of object-mapped paint
		for d: String in ["TRI", "TRI FADE"]:
			var c := ShaderMaterial.new(); c.shader = i496._shader(d); w._want(c, null, w.PRIM)
	const G1086 := preload("res://scripts/level/g1086/g1086.gd")
	if G1086.ON:           # g1114: Vesk's wrench is out of sight until his first swing, the arc between its teeth until his first finisher
		for part: Array in G1086.looks(): w._want(part[2], null, w.layout(part[1], 0))
	const G1146 := preload("res://scripts/level/g1146/g1146.gd")
	if G1146.sign_mesh() != null: w._want(G1146.paint(), null, w.layout(G1146.sign_mesh(), 0))       # g1146: the name on the Crew Chief's helmet
	const KEEL := preload("res://scripts/level/keel544/keel544.gd")
	if KEEL.F821 and w.L.get_node_or_null("Keel544") != null:      # f821: the rock under the islands, swapped 2.5 s after the build: in play, when a press came at once
		var rock := KEEL.shader(load("res://shaders/sky171_rock.gdshader"))
		if rock != null:
			var c := ShaderMaterial.new(); c.shader = rock
			for lay: String in [w.PRIM, "34359738391/3", "34359742495/3"]: w._want(c, null, lay)
	for code: String in [preload("res://scripts/cinema/loading_screen.gd").FRAME, preload("res://scripts/level/hurt495/hurt495.gd").EDGE_CODE, preload("res://scripts/cutscene/boss_card.gd").FREEZE_SHADER]: _flat(w, _mat(code))

## warm500 keeps the level's own material for a look. Where a pass has since switched that very material to another look (a roller's
## paint gets pop222's fade), nothing holds the first one any more: let it be made again
func moved_on(w, look: String, lay: String) -> void:
	var k := look + "@" + preload("res://scripts/level/o1021/o1021.gd").same(lay)
	if w._held.has(k) and w._held[k] is BaseMaterial3D and w.LOG.key(w._held[k]) != look: w._held.erase(k); w._seen.erase(k)

static func _mat(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = ONCE.of(code)
	return m

## a 2D look: warm500 draws it on a small card
func _flat(w, m: ShaderMaterial) -> void:
	var k := "2d %d" % m.shader.get_instance_id()
	if w._held.has(k): return
	w._held[k] = m
	w._found += 1
	w._todo.append([m, null, "2d"])
