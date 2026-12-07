extends RefCounted
## rim124: Vesk and level 1's bots read cleanly against the busy, colourful level. Dark rollers on dark ground and orange
## rollers on orange crates used to melt into the background, so the bots' own livery materials (the per-bot copies
## enemy.gd makes in _collect, and Vesk's fur) get a soft light-catching edge: Godot's built-in rim term, no new meshes,
## textures, lights, render targets or instance uniforms. Dark bodies get a stronger rim, light ones less (a pale roller
## needs no help); the rim colour is mostly the light's, a little of the paint, so no design or colour changes.
## Dodger is never touched (his eye colour is a story beat). `--no-rim124` turns it all off.
## `--rim124-shots=<prefix>` (with `--enemy-test=zone --story-from=<zone> --et-bot`) saves up to 3 fight stills.
static var _args := OS.get_cmdline_user_args()
static var off: bool = _args.has("--no-rim124")

## Rim strength for an albedo: darker paint, stronger rim.
static func strength(c: Color) -> float:
	var l := c.get_luminance()
	return lerpf(0.75, 0.3, clampf(l / 0.55, 0.0, 1.0))

## A bot's livery material (already its own copy): add the soft edge.
static func bot(m: StandardMaterial3D) -> void:
	if off or m.rim_enabled: return
	m.rim_enabled = true
	m.rim = strength(m.albedo_color)
	m.rim_tint = 0.3

## Vesk's fur material copy (it already has a rim from player._fur): lift the dark patches.
static func vesk(m: StandardMaterial3D) -> void:
	if off: return
	m.rim = maxf(m.rim, strength(m.albedo_color) * 0.9)
