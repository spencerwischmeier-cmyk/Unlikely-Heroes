extends RefCounted
## g900 (2026-12-23, PC only, `--no-g900` = off): looks of the Crane Bot fight, judged on pictures of the running fight on Forward+.
##   CRATES  a magnet crate about to be pulled glowed one even red all over (energy 2 to 3.2 on every part) and came out as a flat
##           salmon block. The brass corners and the hazard stripes keep that glow and its pulse; the painted panels and frame take
##           a red cast only, so it still reads as a crate. Same moment, same length.
##   LIDS    those crates' paint looked like wrinkled leather from beside: its bumps are lower.
##   LANES   the rivet fan's stripes on the floor were even, square-ended strips that looked like cream planks lying there. Now a
##           hot middle that softens to the sides and runs out at both ends (shaders/g900_lane.gdshader), with its dark edge.
##           Same place, width, length, colours and timing.
##   ENDS    each aim line's dark edge closed in a black disc that hung in the air near Vesk; the disc is gone, the edge stays.
##   MAGNET  a working yard magnet's face burnt out to a plain white disc; now a strong blue, so its coil rings stay in view. Its floor
##           ring, beam and lamp shine as before.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g900") and preload("res://scripts/device.gd").tier() == "pc"
const PAINT_GLOW := 0.2
const PAINT_BUMP := 0.4

## magnet_crate: one of its materials (a copy that belongs to this crate), glow colour already set
static func crate(m: StandardMaterial3D) -> void:
	if not ON or m.albedo_texture == null or not m.albedo_texture.resource_path.get_file().begins_with("paint_"): return
	m.emission = m.emission * PAINT_GLOW
	m.normal_scale *= PAINT_BUMP

## boss449: the stripe's (or its dark edge's) own material, or null to keep the plain one
static func lane(soft: float, prio: int) -> ShaderMaterial:
	if not ON: return null
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/g900_lane.gdshader")
	m.set_shader_parameter("soft", soft); m.render_priority = prio
	return m

## crane_finale: the face of a yard magnet at work
static func magnet(look: String) -> String: return "glow:#4fb4ff:3" if ON else look
