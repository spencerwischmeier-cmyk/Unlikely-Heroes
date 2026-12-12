extends RefCounted
## sil286 (`--no-sil286` leaves it out; off on phones until checked there): enemies stand out from the scenery, through
## their own material values only. The probe (sil286_probe.gd: the real fight camera in every level 1 fight, each frame
## drawn with and without the enemies) found the enemies darker than what is behind them in almost every fight (sunlit
## tiles, pale walls, planting, sky), and the blend cases were where that gap closed: the Tin Hornet against pale sky, the
## orange Scrap Roller against sunlit Market Terrace tiles and Roof Gardens planting, the Work Crew roller against the
## Crane Yard gate's lit steel. So each hornet's and roller's livery copy (enemy.gd _collect, after rim124) gets a
## deeper paint value (albedo tint down, hue kept), which widens the gap the way it already runs. The Junkyard is the
## exception: its rollers stand lighter than the dark scrap behind them, so bots fighting there keep their paint (so do
## the Crane Yard gate's hornets, which cross its dark steel as much as sky). Same textures, meshes and rim; no screen
## texture; no change to Vesk, the grade, tonemap or glow; nothing flashes. The Crane Bot is not an enemy.gd bot and
## never blended: untouched.
static var off: bool = OS.get_cmdline_user_args().has("--no-sil286") or preload("res://scripts/device.gd").phone()
## per kind: albedo tint (value; hue kept). The Work Crew roller is left as it is: it is already the darkest bot, and
## at the yard gate deeper paint closed as many gaps against the dark gate steel as it opened against lit steel. Cutting
## rim124's rim on the rollers was tried too: it cost the bottom outline against the bot's own floor shadow.
const TUNE := {
	"hornet": 0.65,      # against pale sky (all but a few hornet samples)
	"roller": 0.72,      # Scrap / Plated Roller: against sunlit tiles and planting
	"chief": 0.75,
}
## fights whose backdrop is darker than these bots: leave them ("" = every kind)
const KEEP := {"junkyard": [""], "yard_gate": ["hornet"]}
static var _mats: Array = []      # [WeakRef material, tint] (the probe toggles them)
static var live := true

static func tune(bot: Node, m: StandardMaterial3D) -> void:
	if off or m == null: return
	# livery only: not a glow ball, a see-through shell or a billboard
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED: return
	var k: String = bot.kind() if bot.has_method("kind") else ""
	if not TUNE.has(k): return
	var ar := _area(bot)
	if OS.get_cmdline_user_args().has("--sil286-dbg"): print("[sil286] ", k, " area '", ar, "' zone ", bot.get("zone"))
	if KEEP.has(ar) and ("" in KEEP[ar] or k in KEEP[ar]): return
	var t: float = TUNE[k]
	_mats.append([weakref(m), t])
	_apply(m, t)

## the story fight the bot was sent to (its zone rect is that fight's rect)
static func _area(bot: Node) -> String:
	var z = bot.get("zone")
	var st: Node = Game.story
	if not (z is Rect2) or st == null: return ""
	for f in st.get("zones"):
		if f is Dictionary and f.get("rect") == z: return str(f.get("id", ""))
	return ""

static func _apply(m: StandardMaterial3D, t: float, on := true) -> void:
	var v: float = t if on else 1.0 / t
	var c := m.albedo_color
	m.albedo_color = Color(c.r * v, c.g * v, c.b * v, c.a)

## dev: the tuned values or the originals on every bot that has them (sil286_probe's before/after frames)
static func set_live(on: bool) -> void:
	if on == live: return
	live = on
	var keep: Array = []
	for e in _mats:
		var m = e[0].get_ref()
		if m == null: continue
		keep.append(e)
		_apply(m, e[1], on)     # undone / redone in place: a later paint job (enemy.apply_variant) is kept
	_mats = keep
