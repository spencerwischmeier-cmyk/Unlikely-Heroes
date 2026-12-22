extends Node
## light75 live part. Every frame (after systems/area_mood.gd) eases a second set of per-area values:
##  - ambient light colour/sky share and the key light's strength (the shadows' colour and the sun's punch),
##  - the sky's horizon band, matched to each area's haze,
##  - for the areas area_mood has no entry for (Dock Plaza, Terrace Tiers) a full grade blend on top of the defaults,
##  - a few shadowless omni accents (PC tier only, distance-faded) at points of interest and route exits.
## Blends use the same rect+fade scheme as area_mood and ease at the same speed, so nothing pops; paused in cutscenes.
## No instance uniforms, no per-frame allocation; the phone tier gets the cheap value blends only (no lights).

const Device := preload("res://scripts/device.gd")
const P506 := preload("res://scripts/level/perf506/perf506.gd")
const Stray := preload("res://scripts/level/stray510/stray510.gd")
const SKY_KEYS := ["horizon", "haze_band"]
const SKY_DEFAULT := { "horizon": Color(0.98, 0.84, 0.62), "haze_band": Color(1.0, 0.9, 0.74) }

## name -> rect (final xz, set in setup for island-based ones), fade, ambient colour, sky share, key-light multiplier,
## sky horizon colour (matches the area's fog_light_color), optional full grade for the uncovered areas
var AREAS := {}
var env: Environment
var sun: DirectionalLight3D
var mood: Node
var sky_mat: ShaderMaterial
var base_amb := Color.WHITE
var base_share := 0.85
var base_amb_e := 1.0
var base_sky := {}
var weight := {}
var _sky_set := {}           # perf506: the sky colours as last set
var mult := 1.0              # key-light multiplier currently applied to sun.light_energy
var last_p := Vector3.INF
var lights: Array = []
var _lamp_rows := []

func setup(L) -> void:
	process_priority = 100
	var isl: Dictionary = L.islands
	var pl: Rect2 = isl.plaza
	var tiers := _union([isl.tier2, isl.tier3, isl.tier4])
	# gentle by default: ambient colour is only 15-30% of the shadow tint, so values lean on the sky share too
	AREAS = {
		"plaza": { rect = pl, fade = 9.0, amb = Color(0.78, 0.74, 0.86), share = 0.74, key = 1.04,
			sky = Color(1.0, 0.86, 0.68), grade = {
				"tonemap_exposure": 0.86, "adjustment_contrast": 1.16, "adjustment_saturation": 1.12,
				"volumetric_fog_albedo": Color(1.0, 0.9, 0.76), "fog_light_color": Color(0.99, 0.82, 0.62),
				"ssao_intensity": 2.6, "glow_bloom": 0.14 }, sun = Color(1.0, 0.83, 0.6) },
		"tiers": { rect = tiers.grow(2.0), fade = 8.0, amb = Color(0.74, 0.8, 0.78), share = 0.72, key = 1.0,
			sky = Color(1.0, 0.86, 0.66) },
		"junkyard": { rect = Rect2(-54, 84, 108, 124), fade = 10.0, amb = Color(0.84, 0.7, 0.58), share = 0.7, key = 1.02,
			sky = Color(0.98, 0.76, 0.54) },
		"yard_site": { rect = Rect2(-62, -116, 92, 46), fade = 8.0, amb = Color(0.82, 0.7, 0.6), share = 0.7, key = 0.98,
			sky = Color(0.94, 0.78, 0.6) },
		"arena": { rect = Rect2(-30, -190, 60, 74), fade = 12.0, amb = Color(0.64, 0.42, 0.42), share = 0.52, key = 0.84,
			sky = Color(0.9, 0.58, 0.4) },
		"market": { rect = Rect2(-111, 20, 54, 35), fade = 9.0, amb = Color(0.86, 0.68, 0.66), share = 0.7, key = 1.0,
			sky = Color(1.0, 0.76, 0.56) },
		"gardens": { rect = Rect2(-96, -74, 52, 80), fade = 8.0, amb = Color(0.6, 0.82, 0.68), share = 0.72, key = 1.06,
			sky = Color(1.0, 0.84, 0.6) },
		"docks": { rect = Rect2(57, -48, 51, 94), fade = 8.0, amb = Color(0.56, 0.76, 0.94), share = 0.78, key = 1.02,
			sky = Color(0.82, 0.9, 0.98) },
		"mast": { rect = Rect2(0, -74, 56, 40), fade = 7.0, amb = Color(0.52, 0.64, 0.95), share = 0.74, key = 0.96,
			sky = Color(0.74, 0.84, 0.98) },
		"cableway": { rect = Rect2(-31, -57, 37, 21), fade = 6.0, amb = Color(0.6, 0.78, 0.96), share = 0.8, key = 1.04,
			sky = Color(0.82, 0.9, 0.98) },
		"balloon": { rect = Rect2(35, -49, 28, 22), fade = 6.0, amb = Color(0.88, 0.7, 0.8), share = 0.76, key = 1.0,
			sky = Color(1.0, 0.78, 0.7) },
		"viaduct": { rect = Rect2(-7, 46, 14, 47), fade = 8.0, amb = Color(0.8, 0.7, 0.64), share = 0.74, key = 1.0,
			sky = Color(0.98, 0.78, 0.58) },
		"freight": { rect = Rect2(-11, -97, 10, 105), fade = 7.0, amb = Color(0.58, 0.66, 0.84), share = 0.76, key = 0.98,
			sky = Color(0.78, 0.84, 0.95) },
	}
	for k in AREAS: weight[k] = 0.0
	if OS.get_cmdline_user_args().has("--light75-dump"):
		for n in isl: print("[l75isl] ", n, " ", isl[n], " y=", L.heights[n], " th=", L.thicks.get(n, 1.2))
	if Device.tier() == "pc":   # PC tier only: the web and phone tiers get no new lights (plaza is over its light budget)
		_build_lights(L)

static func _union(rs: Array) -> Rect2:
	var u: Rect2 = rs[0]
	for r in rs: u = u.merge(r)
	return u

func _grab() -> bool:
	if env and sun and mood: return true
	var m: Node = Game.main
	if m == null: return false
	env = m.get("env"); sun = m.get("sun")
	mood = m.get_node_or_null("AreaMood")
	if mood == null:
		for c in m.get_children():
			if c.get("MOODS") != null: mood = c
	if env == null or sun == null: return false
	if mood == null: mood = self        # no area_mood (--no-mood): still do the ambient layer
	base_amb = env.ambient_light_color; base_share = env.ambient_light_sky_contribution; base_amb_e = env.ambient_light_energy
	if env.sky and env.sky.sky_material is ShaderMaterial:
		sky_mat = env.sky.sky_material
		for k in SKY_KEYS:   # unset uniforms read back null: fall back to the shader's own defaults
			var v = sky_mat.get_shader_parameter(k)
			base_sky[k] = v if v is Color else SKY_DEFAULT[k]
	return true

func _cutscene_on() -> bool:
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	return cs != null and String(cs.get("playing")) != ""

func _process(dt: float) -> void:
	if not _grab() or Game.player == null: return
	if _cutscene_on():
		if mult != 1.0: sun.light_energy /= mult; mult = 1.0   # the cutscene grades the shot itself
		return
	var p: Vector3 = Game.player.global_position
	var q := Vector2(p.x, p.z)
	var snap := last_p == Vector3.INF or p.distance_to(last_p) > 20.0
	last_p = p
	var mood_on: bool = mood != self and not OS.get_cmdline_user_args().has("--no-mood")
	var amb := base_amb; var share := base_share; var key := 1.0
	var sky := {}
	for k in SKY_KEYS: sky[k] = base_sky.get(k, Color.WHITE)
	for k in AREAS:
		var a: Dictionary = AREAS[k]
		var r: Rect2 = a.rect
		var dx := maxf(maxf(r.position.x - q.x, q.x - r.end.x), 0.0)
		var dz := maxf(maxf(r.position.y - q.y, q.y - r.end.y), 0.0)
		var target := 1.0 - clampf(Vector2(dx, dz).length() / float(a.fade), 0.0, 1.0)
		var w: float = target if snap else move_toward(weight[k], target, dt * 0.6)
		weight[k] = w
		if w <= 0.0: continue
		amb = amb.lerp(a.amb, w); share = lerpf(share, a.share, w); key = lerpf(key, a.key, w)
		for s in SKY_KEYS:
			sky[s] = sky[s].lerp(a.sky if s == "horizon" else a.sky.lerp(Color.WHITE, 0.35), w)
		# uncovered areas: blend the grade over whatever area_mood left in the environment
		if a.has("grade") and mood_on:
			for pn in a.grade:
				var cur = env.get(pn); var b = a.grade[pn]
				env.set(pn, cur.lerp(b, w) if cur is Color else lerpf(cur, b, w))
			sun.light_color = sun.light_color.lerp(a.sun, w)
	env.ambient_light_color = amb
	env.ambient_light_sky_contribution = share
	var set_now := false
	if sky_mat:
		for s in SKY_KEYS:
			if P506.ON and _sky_set.get(s) == sky[s]: continue      # perf506: any set redraws the sky's reflection map
			sky_mat.set_shader_parameter(s, sky[s]); _sky_set[s] = sky[s]; set_now = true
	# key light: undo last frame's multiplier, apply this one (cutscenes and other scripts set the raw value)
	if not P506.ON or key != mult: sun.light_energy = sun.light_energy / mult * key
	mult = key
	if P506.LOG: P506.log_frame(set_now, Game.main.find_children("*", "DirectionalLight3D", true, false))

# ---------------------------------------------------------------- warm accent lights (PC tier)
## [position, colour, energy, range, name]: few, shadowless, faded out with distance
const LAMPS := [
	[Vector3(-17.0, 2.6, 32.0), Color(1.0, 0.78, 0.46), 1.3, 7.0],      # plaza west gap: toward the lantern bridge
	[Vector3(18.0, 2.4, 21.0), Color(1.0, 0.78, 0.46), 1.3, 7.0],       # plaza east landing: toward the docks
	[Vector3(-57.0, 4.6, 27.0), Color(1.0, 0.74, 0.42), 1.3, 7.0, true],   # (original position) over tier 2, the double-jump step up from the terrace
	[Vector3(-56.0, 6.6, 5.0), Color(1.0, 0.76, 0.44), 1.2, 7.0, true],   # (original position) over tier 3, the glide launch
	[Vector3(-26.0, 10.6, -36.0), Color(1.0, 0.8, 0.5), 1.2, 7.0],      # the promenade (look88: was over empty air west of the gardens)
	[Vector3(0.0, 4.0, -140.0), Color(1.0, 0.36, 0.16), 2.2, 12.0],     # the arena: a low forge-red kick behind the stage
]

func _build_lights(L: Node) -> void:
	var root := Node3D.new(); root.name = "Light75Lamps"; L.add_child(root)
	for d in LAMPS:
		var l := OmniLight3D.new()
		l.position = d[0] + (Stray.typed(d[0]) if d.size() > 4 else Vector3.ZERO); l.light_color = d[1]; l.light_energy = d[2]; l.omni_range = d[3]
		l.shadow_enabled = false; l.light_specular = 0.3; l.omni_attenuation = 1.4
		l.distance_fade_enabled = true; l.distance_fade_begin = 38.0; l.distance_fade_length = 10.0
		root.add_child(l); lights.append(l)
