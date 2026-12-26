extends RefCounted
## citlook496: how citizens move. Same people and clips, re-baked once offline (tools/bake_gaits.gd -> models/citizens/gaits/).
##   FEET    the planted foot of the original clips speeds up and slows down inside one step, so even a clip played at exactly
##           the right average speed slid. The baked walks are re-timed so it moves back at one steady speed. Each person's stride
##           is their own (gait, height, girth); crowd256, farlife360 and crowd145 ask stride() for it.
##   CARRY   people with luggage glided: the carry clip has almost no steps. They walk in carrywalk now and hold the old
##           carry clip only while they stand. Anyone kept standing in a walk clip eases into idle (step()).
##   GAITS   four ways of walking per species (plain, brisk, heavy, long strides), and everyone joins a walk at a point of their own in the stride.
##   ARMS    hands sank into coats and aprons: each clip's upper arms are turned out by the few degrees that needs.
##   KIDS    life43's children were adults at 62 %: they get a bigger head, hands and feet, shorter arms and legs, a bouncier run.
## No new nodes, materials, draw calls or per-frame bone work: a person plays one clip as before. Nothing here draws from the
## shared RNG. PC only: phones keep the plain clips, and so does the website, because web/build.sh leaves the gaits out.
## Flag `--no-citlook496`; look-in-step count `--citlook496-probe=<tsv>` (works with the flag too).
const Device := preload("res://scripts/device.gd")
const PATH := "res://models/citizens/gaits/%s.res"
static var ON: bool = not OS.get_cmdline_user_args().has("--no-citlook496") and not Device.phone() and ResourceLoader.exists(PATH % "cit_frog")
const GAITS := 4
const WALKS := ["run", "run2", "sneak", "carrywalk"]
## children: bone scales (a bone's scale also scales what hangs from it)
const KID := {
	"Head": 1.32,
	"LeftUpLeg": 0.86, "RightUpLeg": 0.86, "LeftFoot": 1.3, "RightFoot": 1.3,
	"LeftArm": 0.9, "RightArm": 0.9, "LeftHand": 1.25, "RightHand": 1.25,
}
const V_STOP := 0.2             # m/s: slower than this for T_STOP is standing
const V_GO := 0.45
const T_STOP := 0.35
const HOLD := 0.5
static var _libs := {}          # "<species>:<gait>" -> [AnimationLibrary, strides, offsets, [middle of the hands in carrywalk, metres between them]]

static func _lib(species: String, gait: String) -> Array:
	var key := species + ":" + gait
	if _libs.has(key): return _libs[key]
	if not ResourceLoader.exists(PATH % species): return []
	var src: AnimationLibrary = load(PATH % species)
	var lib := AnimationLibrary.new(); var st := {}; var of := {}
	for n: String in src.get_animation_list():
		var c := n.get_slice("@", 0)
		if n.contains("@"):
			if n.get_slice("@", 1) != gait: continue
			if (src.get_meta("stride") as Dictionary).has(n): st[c] = src.get_meta("stride")[n]; of[c] = src.get_meta("offset")[n]
		elif src.has_animation(n + "@" + gait): continue
		elif (src.get_meta("offset") as Dictionary).has(n): of[c] = src.get_meta("offset")[n]
		lib.add_animation(c, src.get_animation(n))
	load("res://scripts/level/g652/g652.gd").clips(species, gait, lib, of)      # g652: standing clips with planted feet
	load("res://scripts/level/g1150/g1150.gd").clips(lib, st, of)      # g1150: backing off, upright
	_libs[key] = [lib, st, of, (src.get_meta("hold") as Dictionary).get(gait, [])]
	return _libs[key]

## made while the level loads, so nobody met later costs a hitch
static func warm() -> void:
	if not ON: return
	for sp in ["cit_frog", "cit_bird", "cit_mole", "cit_goat"]:
		for g in GAITS: _lib(sp, str(g))

static func _dress(holder: Node3D, species: String, gait: String) -> bool:
	if not ON or holder == null or holder.get_child_count() == 0: return false
	if not species.begins_with("cit_"): species = "cit_" + species
	var ap: AnimationPlayer = holder.find_child("AnimationPlayer", true, false)
	var l := _lib(species, gait)
	if ap == null or l.is_empty() or not ap.has_animation_library(""): return false
	ap.remove_animation_library(""); ap.add_animation_library("", l[0])
	# the length of a step follows the body: girth is on the model inside the holder
	var k: float = (holder.get_child(0) as Node3D).scale.z
	var st := {}
	for c in l[1]: st[c] = float(l[1][c]) * k
	holder.set_meta("citlook496", {st = st, of = l[2], hands = l[3], ph = 0.0, gait = gait, t = 0.0, stood = false, hold = 0.0})
	return true

## a crowd person, just made (crowd.gd _spawn). Neighbours are made one after another, so they get different gaits
static func crowd(p: Dictionary, idx: int) -> void:
	if _dress(p.node, p.species, str((idx + idx / 4) % GAITS)):
		p.g496 = p.node.get_meta("citlook496")
		p.g496.ph = fposmod(idx * 0.618034, 1.0)

## an evacuee's bag goes between their own hands (it was at one height for everyone: over the mole's nose, under the bird's hands)
static func bag(p: Dictionary, b: Node3D) -> void:
	if not p.has("g496") or b == null or (p.g496.hands as Array).is_empty(): return
	var h: Vector3 = p.g496.hands[0]
	b.position = Vector3(h.x, h.y - 0.06, maxf(h.z + 0.08, 0.38))
	b.scale = Vector3(clampf((float(p.g496.hands[1]) - 0.08) / 0.62, 0.9, 1.3), 1.0, 1.0)

## a person at a fixed spot (life43, life48)
static func spot(holder: Node3D, species: String, pos: Vector3) -> void:
	var h := hash("%d:%d" % [roundi(pos.x * 2.0), roundi(pos.z * 2.0)])
	if _dress(holder, species, str(posmod(h, GAITS))): holder.get_meta("citlook496").ph = float((h >> 8) & 255) / 256.0

static func kid(holder: Node3D, species: String) -> void:
	if not _dress(holder, species, "k"): return
	var sk: Skeleton3D = holder.find_children("*", "Skeleton3D", true, false)[0]
	for b: String in KID: sk.set_bone_pose_scale(sk.find_bone(b), Vector3.ONE * float(KID[b]))

## the walk clip crowd._play starts for them
static func clip(p: Dictionary, c: String) -> String:
	return "carrywalk" if c == "carry" and p.has("g496") else c

## right after a walk clip starts: at their own point in the stride. Going from one walk to another keeps the foot that is down.
static func phase(p: Dictionary, c: String, was: String, was_at: float) -> void:
	if not p.has("g496") or not (c in WALKS): return
	var ap: AnimationPlayer = p.ap
	ap.seek((was_at if was in WALKS else float(p.g496.ph)) * ap.current_animation_length, false)

## true while they are in a walk phase() has placed (life107 leaves it alone)
static func own_phase(p: Dictionary) -> bool:
	return p.has("g496") and String((p.ap as AnimationPlayer).current_animation) in WALKS

static func at(p: Dictionary) -> float:
	var ap: AnimationPlayer = p.ap
	if not p.has("g496") or ap.current_animation == "" or ap.current_animation_length <= 0.0: return 0.0
	return ap.current_animation_position / ap.current_animation_length

## clip -> ground speed at which it plays at speed 1 (person scale 1); `def`: the species table
static func strides(p: Dictionary, def: Dictionary) -> Dictionary: return p.g496.st if p.has("g496") else def
static func offsets(p: Dictionary, def: Dictionary) -> Dictionary: return p.g496.of if p.has("g496") else def
static func ref(holder: Node3D, c: String, def: float) -> float:
	return float(holder.get_meta("citlook496").st.get(c, def)) if holder.has_meta("citlook496") else def

## a person in a walking state, once a frame (crowd256 near, farlife360 past it): the clip whose feet to match, or "" while
## they stand still, when they hold carry or idle instead of stepping on the spot
static func step(p: Dictionary, v: float, dt: float) -> String:
	var c := clip(p, p.anim)
	if not p.has("g496") or not (c in WALKS): return c
	var g: Dictionary = p.g496
	var ap: AnimationPlayer = p.ap
	var cur := String(ap.current_animation)
	var rest := "carry" if c == "carrywalk" else "idle"
	g.hold = maxf(g.hold - dt, 0.0)
	if g.stood:
		if cur != rest: g.stood = false; g.t = 0.0            # someone else started a clip
		elif v > V_GO and g.hold <= 0.0:
			g.stood = false; g.t = 0.0
			ap.play(c, 0.2); phase(p, c, rest, 0.0)
		else:
			ap.speed_scale = 1.0
			return ""
	elif cur == c and v < V_STOP:
		g.t += dt
		if g.t > T_STOP:
			g.stood = true; g.hold = HOLD
			ap.play(rest, 0.3); ap.speed_scale = 1.0
			return ""
	else: g.t = 0.0
	return c
