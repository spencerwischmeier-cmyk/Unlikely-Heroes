extends RefCounted
## g1035 (`--no-g1035`, PC only): the Tin Hornet and the Scrap Rollers keep their orange in shade. Their paint is deepened on purpose so
## they stand out in the sun (sil286), but out of the sun, with the PC's bounced light on, that paint turned into a dull brown lump.
## Now their own paint picture glows very faintly while nothing else uses the glow: next to the sun it is nothing, in shade it brings the
## orange back. Dark plates and bare metal are dark in that picture too, so they stay dark and the shape stays clear.
## The rust-orange night shift (apply_variant) glows with its own tinted picture (art/enemies/g1035.py), or its orange would turn yellow.
## The glow slot is already in these materials' shader (hit flashes use it), so there is no new shader, material or draw call.
## enemy.gd turns it on (rest) once a bot isn't flashing; flash503 takes it off (drop) before any flash, warning or death glow, which look
## exactly as before. A bot whose glow colour belongs to someone else (a lit fuse) is left alone until they hand it back white.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1035") and Device.tier() == "pc"
const LIFT := {"hornet": 0.16, "roller": 0.12}      # the Work Crew keep their colour in shade as they are

const NIGHT := {"hornet": 0.24, "roller": 0.18}     # the same light from a darker picture
const PIC := "res://models/citizens/looks/g1035_%s.webp"
static var _pic := {}

## the night shift's pictures, loaded with the level (g645.gd warm)
static func warm() -> void:
	if ON: for k: String in NIGHT: if not _pic.has(k) and ResourceLoader.exists(PIC % k): _pic[k] = load(PIC % k)

static func rest(b: Node) -> void:
	if b.shade_k < 0.0:
		var kind: String = b.kind()
		b.shade_k = LIFT.get(kind, 0.0) if b.variant != 1 else (NIGHT.get(kind, 0.0) if _pic.has(kind) else 0.0)
	var k: float = b.shade_k
	if k <= 0.0: return
	for m: StandardMaterial3D in b.flash_mats: if m.emission != Color.WHITE or m.emission_texture != null: return
	b.shade_lift = true
	var night: Texture2D = _pic[b.kind()] if b.variant == 1 else null
	for m: StandardMaterial3D in b.flash_mats:
		if m.albedo_texture == null or m.uv1_triplanar: continue
		m.emission = Color.BLACK; m.emission_texture = night if night else m.albedo_texture; m.emission_energy_multiplier = k

static func drop(b: Node) -> void:
	b.shade_lift = false
	for m: StandardMaterial3D in b.flash_mats:
		if m.albedo_texture == null or m.uv1_triplanar: continue
		m.emission_texture = null; m.emission = Color.WHITE; m.emission_energy_multiplier = 0.0
