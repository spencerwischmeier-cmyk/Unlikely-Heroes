extends RefCounted
## flash503 (`--no-flash503` leaves it out): a hit still flashes the whole body, but the body keeps its form.
## Before, every hit set a flat white glow of 2.0 on all of a bot's paint (1.5 on the Crane Bot and the barricade) and a
## flat red one of 1.6 on Vesk, so for a few frames each was a blank cut-out: no paint, no shading, no eyes.
## Now the glow is mostly the body's own paint lit up (its albedo texture put in the emission slot, which the engine adds
## to the glow colour) with a smaller flat lift on top, so panels, seams and dark parts still read. Same length, same
## moments, same reduced-flashing rule (a11y217), same warning glows (the roller's fuse, a falling hornet and a killing
## blow own the emission colour, so they clear this first). The emission slot is already in every one of these
## materials' shaders, so no new shader is built and nothing is added to the scene.
const G1035 := preload("res://scripts/level/g1035/g1035.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-flash503")

const BOT_LIFT := Color(0.30, 0.27, 0.22)    # the flat part of a bot's flash (warm white), on top of its own paint
const BOT_PEAK := 1.25                       # was 2.0
const BOSS_PEAK := 1.0                       # was 1.5
const VESK_LIFT := Color(0.62, 0.07, 0.04)   # Vesk's stays red
const VESK_PEAK := 0.75                      # was 1.6

## How bright a full flash is; `was` is the value without this piece.
static func peak(was: float) -> float:
	if not ON: return was
	return BOT_PEAK if was >= 2.0 else BOSS_PEAK

static func vesk_peak(was: float) -> float:
	return VESK_PEAK if ON else was

static func vesk_color(was: Color) -> Color:
	return VESK_LIFT if ON else was

## A hit landed on `b` (anything with flash_mats): put the paint in the glow until clear().
static func hit(b: Object) -> void:
	if b.get(&"shade_lift"): G1035.drop(b)     # g1035
	if not ON or b.has_meta(&"f503"): return
	b.set_meta(&"f503", true)
	for m: StandardMaterial3D in b.flash_mats:
		var c := m.albedo_color
		if m.albedo_texture and not m.uv1_triplanar: m.emission = BOT_LIFT; m.emission_texture = m.albedo_texture
		else: m.emission = Color(BOT_LIFT.r + c.r * 0.8, BOT_LIFT.g + c.g * 0.8, BOT_LIFT.b + c.b * 0.8)

## The flash is over, or a warning or death glow takes the emission colour from here (it sets its own after this).
static func clear(b: Object, back := Color.WHITE) -> void:
	if b.get(&"shade_lift"): G1035.drop(b)     # g1035: whoever clears is about to own the glow
	if not b.has_meta(&"f503"): return
	b.remove_meta(&"f503")
	for m: StandardMaterial3D in b.flash_mats: m.emission_texture = null; m.emission = back
