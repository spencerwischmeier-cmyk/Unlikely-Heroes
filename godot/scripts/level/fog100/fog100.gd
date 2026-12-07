extends Node
## fog100 live part: far-view depth (--no-fog100 = old look). Runs after area_mood and light75 (priority 101).
## The distance fog used to start late and then lerp to a bright milky colour, so every far layer (islets, far city,
## sea) washed out to the same pale peach. Now:
##  - the fog colour each area ends up with (area_mood / light75 own it) is taken a little darker and cooler on its way
##    to the eye, so far silhouettes sit a notch deeper than the horizon glow instead of dissolving into it,
##  - the depth ramp keeps its start but bends harder (curve 1.6 -> 2.0): near and mid stay crisp, far layers separate in steps,
##  - the thin islet waterfalls get their own boost in shaders/rock95_islet.gdshader.
## Stateless wrt other scripts: the raw colour is remembered, so a mood change is picked up and nothing accumulates.
## Only environment values (no lights, no allocation, no instance uniforms); free on the phone tier, which keeps its
## own fog start and just gets the tint and the curve.

const Device := preload("res://scripts/device.gd")
const TINT := Color(0.82, 0.9, 1.0)    # multiplier on the fog colour: darker, slightly cooler
const CURVE := 2.0
var env: Environment
var raw := Color.BLACK
var out := Color.BLACK
var _f := 0
var _set := false

func setup(_L) -> void:
	process_priority = 101

func _process(_dt: float) -> void:
	if env == null:
		var m: Node = Game.main
		if m != null: env = m.get("env")
		if env == null: return
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	if cs != null and String(cs.get("playing")) != "": return   # cutscenes grade their own shots
	_f += 1
	if not _set and _f > 20:   # after mobile_quality / the skyline config have had their say
		_set = true
		env.fog_depth_curve = CURVE
	var cur := env.fog_light_color
	if cur != out: raw = cur   # somebody else (area_mood / light75) wrote a new value
	out = Color(raw.r * TINT.r, raw.g * TINT.g, raw.b * TINT.b, raw.a)
	env.fog_light_color = out
