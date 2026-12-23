extends Node
## hurt495 (H338): how it feels when Vesk gets hurt. `--no-hurt495` = off. Logger / drive: hurt495_log.gd, hurt495_drive.gd.
## On top of hurt298 (grazes, masking, low warning), vhit448 (body reaction), shake430 and rumble424. Presentation only: damage,
## i-frames, knockback, the knockout's length and the respawn are untouched. No new art, sounds or HUD parts.
##   SIZE       every hit looked, shook and rumbled the same whatever it took. Now by tier: light (1 cell from range), medium (1 cell
##              within 3 m), heavy (2+ cells, or the one that knocks him out): red edge 0.62 / 0.75 / 0.95 (heavy holds a moment),
##              shake 0.75 / 1.0 / 1.35, arrow size 0.9 / 1 / 1.3, a thump under the hurt sound and a longer rumble on heavy.
##              A graze's rumble is light again (hurt298's was dropped by rumble424 under the full one).
##   DIRECTION  a shot gave its own spot, 0.6-0.9 m from Vesk's middle, as the source: one step (or the knockback) later the arrow
##              swung round to anywhere, and every shot counted as a bump for vhit448's body reaction. It now points at where the
##              shot was fired from (knockback unchanged). The HUD arrow's angle used the tilted camera's axes, so a source above or below Vesk (a hornet, a slam) bent it
##              toward the top or bottom of the ring. It is worked out flat now. The red edge leans to the side the hit came from (never past 72% solid, so the fight stays in view).
##              A new arrow replaces an older one pointing the same way (within 20 deg).
##   LOW HULL   the last cell looked and sounded like two cells: the edge pulse is deeper and the heartbeat louder and faster on it.
##   KNOCKOUT   the music opened back up the moment the hull hit 0; it now goes under with him and comes back with the picture.
##              A hit-stop or slow-mo running at that moment ended the knockout's slow motion early; it can't now. Vesk buckles away
##              from the last hit, the lens closes in 7 deg and one low thump lands. Same fade, same time to control.
## FLASHING LIGHTS REDUCED: the edge peaks at 0.55 (heavy holds longer instead) and the low pulse is a steady tint.
## SCREEN SHAKE: shake follows it as before, and at 0 the lens doesn't move on a knockout.
const Pad := preload("res://scripts/pad.gd")
const LAYERS := ["land_heavy"]
const TIERS := ["light", "medium", "heavy"]
const EDGE := [0.62, 0.75, 0.95]
const SHAKE := [0.75, 1.0, 1.35]
const ARROW := [0.9, 1.0, 1.3]
const EDGE_CALM := 0.55
const HOLD := 0.3            # s: a heavy hit's edge stays up
const NEAR := 3.0            # m: vhit448's bump range
const MERGE := 20.0          # deg
const PUSH := 7.0            # deg of lens on a knockout
const BUCKLE := 38.0         # deg
const KO_IN := 0.45          # real s to the full buckle / push
const KO_MAX := 3.0          # real s: a knockout that never put him back lets go of the lens anyway

static var ON: bool = not OS.get_cmdline_user_args().has("--no-hurt495")
static var live: Node = null
static var launch := Vector3.INF     # combat.gd, while a bot's shot is hitting Vesk: where it was fired from
static var _tier := 0
static var _graze := false
static var _ko_t := -1.0      # real s since the knockout began (-1: none)

const EDGE_CODE := "shader_type canvas_item;\nuniform vec2 dir = vec2(0.0);\nvoid fragment() {\n\tvec2 d = (UV - 0.5) * 2.0;\n\tCOLOR.a = min(COLOR.a * clamp(1.0 + 0.45 * dot(d, dir), 0.35, 1.5), 0.72);\n}\n"
var _taken := 0
var _from = null
var _pend := false
var _hold := 0.0
var _bias := 0.0
var _push := 0.0
var _mat: ShaderMaterial

func _ready() -> void:
	process_priority = -200    # before main.gd reads FX.hitstop / slow_t, and before the HUD draws
	process_mode = Node.PROCESS_MODE_PAUSABLE
	live = self
	_ko_t = -1.0
	_taken = int(Game.combat.dmg_taken) if Game.combat else 0
	Game.player_hurt.connect(_on_hurt)
	Game.player_hit_from.connect(func(p): _from = p)
	Game.player_downed.connect(_on_down)
	Game.player_respawned.connect(func(_p): _ko_t = -1.0)

func _exit_tree() -> void:
	if live == self: live = null; _ko_t = -1.0

static func tier_name() -> String:
	return "graze" if _graze else TIERS[_tier]

## combat.hurt_player: the source the HUD arrow and the body reaction get (the knockback keeps the shot's own spot)
static func where(from: Vector3) -> Vector3:
	return launch if ON and launch != Vector3.INF else from

# ---------------------------------------------------------------- a hit
func _on_hurt(_hull: int) -> void:
	_from = null
	if not _pend: _pend = true; _resolve.call_deferred()     # (after combat has sent the source point and asked for the shake)

func _resolve() -> void:
	_pend = false
	var c = Game.combat; var h = Game.hud; var pl = Game.player
	if c == null or h == null or pl == null: return
	var lost := int(c.dmg_taken) - _taken
	_taken = int(c.dmg_taken)
	_graze = lost <= 0
	_tier = 0
	var at = _from
	if not _graze:
		var near := true
		if at is Vector3: near = Vector2(at.x - pl.global_position.x, at.z - pl.global_position.z).length() < NEAR
		_tier = 2 if lost >= 2 or int(c.hull) <= 0 else (1 if near else 0)
		h.vig_a = minf(EDGE[_tier], EDGE_CALM) if Game.reduce_flash else EDGE[_tier]
		_hold = (HOLD * (2.0 if Game.reduce_flash else 1.0)) if _tier == 2 else 0.0
		var k := float(Game.shake_scale)
		if _tier == 0 and FX.shake_request <= k + 0.001: FX.shake_request = SHAKE[0] * k     # (a bigger shake in the same moment stays)
		else: FX.shake_request = maxf(FX.shake_request, SHAKE[_tier] * k)
		if _tier == 2:
			Snd.play("land_heavy", -3.0, 0.0, 0.0, 0.62 if int(c.hull) > 0 else 0.5)
			Pad.rumble(0.85, 1.0, 0.42)
		else: Pad.rumble(0.55, 0.8, 0.28)
	_bias = 1.0 if at is Vector3 else 0.0
	if at is Vector3 and not h.dmg_arrows.is_empty():
		var cam := get_viewport().get_camera_3d()
		var nw: Dictionary = h.dmg_arrows[-1]
		nw.k = 0.75 if _graze else ARROW[_tier]
		if cam:
			var a := angle(cam, pl, nw.pos)
			h.dmg_arrows = h.dmg_arrows.filter(func(d): return is_same(d, nw) or absf(angle_difference(angle(cam, pl, d.pos), a)) > deg_to_rad(MERGE))

func _process(dt: float) -> void:
	var h = Game.hud
	if h == null: return
	if _hold > 0.0: _hold -= dt; h.vig_a = maxf(h.vig_a, minf(EDGE[2], EDGE_CALM) if Game.reduce_flash else EDGE[2])
	_lean_edge(h)
	_knockout(dt)

## the red edge leans to the side the hit came from, while it is up
func _lean_edge(h) -> void:
	if _mat == null:
		_mat = ShaderMaterial.new(); _mat.shader = preload("res://scripts/level/o618/once618.gd").of(EDGE_CODE)      # (o727 has drawn it behind the title)
		h.vignette.material = _mat
	var d := Vector2.ZERO
	var cam := get_viewport().get_camera_3d()
	if _bias > 0.0 and float(h.vig_a) > 0.02 and _from is Vector3 and cam and Game.player:
		var a := angle(cam, Game.player, _from)
		d = Vector2(sin(a), -cos(a))
	elif float(h.vig_a) <= 0.02: _bias = 0.0
	if d != (_mat.get_shader_parameter("dir") if _mat.get_shader_parameter("dir") != null else Vector2.ZERO): _mat.set_shader_parameter("dir", d)

## hud.gd: the damage arrow's angle round the crosshair (0 = ahead, clockwise), from the flat bearing
static func angle(cam: Camera3D, pl: Node3D, pos: Vector3) -> float:
	var to: Vector3 = pos - pl.global_position
	var b := cam.global_basis
	if not ON:
		var loc: Vector3 = b.inverse() * to
		return atan2(loc.x, -loc.z)
	var r := Vector2(b.x.x, b.x.z).normalized()     # the lens' right, flat; ahead is a quarter turn from it
	var v := Vector2(to.x, to.z)
	return atan2(v.dot(r), v.dot(Vector2(r.y, -r.x)))

# ---------------------------------------------------------------- low hull
## hud.gd: the edge pulse while the hull is low (`was` = its old value)
static func low_edge(was: float, hull: int, t: float) -> float:
	if not ON: return was
	if Game.reduce_flash: return 0.34 if hull <= 1 else 0.24
	return 0.32 + 0.14 * sin(t * 6.5) if hull <= 1 else was

## audio_director: the heartbeat's level, and its speed on the last cell
static func beat_db(hull: int) -> float:
	if not ON: return -12.0
	var p = Snd.loops.get("lowhp_beat")
	var want := 1.18 if hull <= 1 else 1.0
	if p and p.pitch_scale != want: p.pitch_scale = want
	return -9.0 if hull <= 1 else -12.0

## audio_director: the music's low-pass when nothing else holds it down
static func music_open(hz: float) -> float:
	return 420.0 if ko() else hz

# ---------------------------------------------------------------- knockout
static func ko() -> bool:
	return ON and _ko_t >= 0.0

static func ko_k() -> float:
	if not ko(): return 0.0
	return ease(clampf(_ko_t / KO_IN, 0.0, 1.0), 0.45)

func _on_down() -> void:
	_ko_t = 0.0
	FX.hitstop = 0.0; FX.slow_t = 0.0

func _knockout(dt: float) -> void:
	if _ko_t >= 0.0:
		FX.hitstop = 0.0; FX.slow_t = 0.0     # (main.gd puts time back to full speed when one of these runs out)
		_ko_t += dt / maxf(Engine.time_scale, 0.05)
		if _ko_t > KO_MAX: _ko_t = -1.0
	var want := -PUSH * ko_k() * clampf(float(Game.shake_scale), 0.0, 1.0)
	var cam = Game.cam
	if want == _push or cam == null or not ("extra_fov" in cam): return
	cam.extra_fov += want - _push; cam.camera.fov += want - _push     # (both: the rig only writes the lens on its own tick, 18 a second in the slow-mo)
	_push = want
