extends CharacterBody3D
## Shared bot behaviour: health, a white hit flash, a squash "pop", a lean away from the hit, knockback,
## a short stagger, and a death burst with sprockets when destroyed.
## Subclasses override _death_fx() for a custom death (the hornet falls in flames first) and may
## override center(), knock() and damage().
##
## Group tactics (`--no-bot-tactics` turns these off): a bot near Vesk's dash line flinches aside, a
## close call flusters the bots nearby, and subclasses back off briefly after a hit (see each bot).
## Patch Drone (enemy_patch.gd): `patch_by` is set while a drone is tethered to this bot; patch_guard()
## soaks light hits while it holds and lets a heavy hit through (which snaps the tether).
##
## Dying: die() marks the bot dead at once (the story counts it), takes it out of the "targets" and
## "bots" groups, drops sprockets and emits `died` and Game.bot_killed, then plays _death_fx().
## Hit reactions, wear and death variants live in chars/hit_react.gd (`--no-hit-react` turns them off):
## a directional flinch scaled by the hit, heavy-hit staggers and ledge-aware knockback, a loose panel and
## a shudder as a bot gets low, and several deaths per type (_break_up()).
##
## Unstick (`--no-unstick` turns it off, with the safety net in systems/unstick.gd): wall_steer() is for ground
## bots that steer straight at a goal (Work Crew rollers, Scrap Hoarders). One that pushes into a container,
## stall or wall without getting anywhere slides along it for a moment, toward the side that looks open (a
## couple of rays when it starts), and tries the other way if that is blocked too, instead of grinding there.
## can_relocate() says when the safety net may move a bot that is stuck out of sight anyway.
## foes21 (chars/foes21.gd, `--no-foes21` / `--no-heavy-stop`): a heavy hit that doesn't kill gets a short hit-stop.

signal died(bot)

const O696 := preload("res://scripts/level/o696/o696.gd")   # o696: helpers that can do nothing this tick are not called
const X135 := preload("res://scripts/level/fix135/fix135.gd")
const ScrapBurst := preload("res://scripts/chars/scrap_burst.gd")
const Device := preload("res://scripts/device.gd")
const HitReact := preload("res://scripts/chars/hit_react.gd")
const F403 := preload("res://scripts/level/flinch403/flinch403.gd")   # flinch403: readable, varied hit reactions
const D407 := preload("res://scripts/level/death407/death407.gd")   # death407: deaths read as deaths
const Foes21 := preload("res://scripts/chars/foes21.gd")
const E122 := preload("res://scripts/chars/enemy122.gd")
const G1035 := preload("res://scripts/level/g1035/g1035.gd")   # g1035: no brown lumps in shade (`--no-g1035`)
const Rim124 := preload("res://scripts/level/rim124/rim124.gd")   # rim124: soft rim on the bots (`--no-rim124`)
const A35 := preload("res://scripts/audio35.gd")   # audio35: sound for the recent features
const _G38Curve := preload("res://scripts/level/difficulty_curve.gd")   # gentle38: per-level difficulty curve

var combat: Node3D
var player: CharacterBody3D
var hp := 2.0
var max_hp := 2.0
var nuts := 4
var dead := false
var flash := 0.0
var pop := 0.0
var pop_drawn := 0.0              # eanim495: the pop this tick's model scale was made with
var stun := 0.0
var t := 0.0
var zone: Rect2 = Rect2()
var hang_t := 0.0         # f914: how long, where and how often it has hung on something narrow
var stood := 0.0          # f943: s it has stood without a break; the way it hops, while it is in the air
var hop_go := Vector3.ZERO
var hang_at := Vector3.ZERO
var hang_n := 0
var model: Node3D
var flash_mats: Array = []
var coats := {}      # spawn521: the model's material -> this bot's copy of it
var chunk_mats: Array = []
var lean := Vector3.ZERO          # hit lean (model rotation, eases back to zero)
var stagger_time := 0.22          # how long a hit stops the bot's steering
var burst_color := Color(1, 0.55, 0.2)
var burst_scale := 1.0
var eyes: Array = []              # glowing eye overlays: { node, mat, color, energy } (blink, flare, flash)
var eye_open := 1.0               # 0..1, squashes the eyes shut (blinks, waking up)
var blink_t := 2.0
var break_parts: Array = []       # model nodes ripped off and thrown when the bot breaks apart
var scrap_count := 9
var lean_v := Vector3.ZERO        # the lean is a spring: it overshoots and wobbles back after a hit
var model_scale := 1.0            # base size of the model (variants are a little bigger or smaller)
var variant := 0                  # 0 = standard paint, 1 = second paint job + accessory (set by apply_variant)
var cable: Node3D                 # drop-in hook and cable while the bot is lowered in
var cable_on := false             # subclasses set this in _ready to arrive on a crane cable
var ticks := 0
var idle_look := 0.0              # while bots are held still (cutscenes) they glance around instead of freezing
var look_phase := randf() * TAU
var wear_t := 0.0                 # damaged bots smoke and crackle (a "one more hit" cue without health bars)
var startle_cd := 0.0
var shade_lift := false           # g1035: the paint's small glow in shade is on (flash503 and warnings take it off first)
var shade_k := -1.0               # g1035: how strong; 0 = this kind has none, -1 = not asked yet
var glow_rest := false            # o696: the hit glow is all the way down
var bob_a := 0.0                  # o696: eanim495's head bob angle (was a meta)
var no_number_frame := -1         # combat skips the damage number on this physics frame (glances, armour cracks)
static var _no_wear := OS.get_cmdline_user_args().has("--no-bot-wear")
static var _no_react := OS.get_cmdline_user_args().has("--no-bot-react")
static var _no_weight := OS.get_cmdline_user_args().has("--no-hit-weight")
static var no_tells := OS.get_cmdline_user_args().has("--no-tells")   # extra audio cues before attacks
static var no_tactics := OS.get_cmdline_user_args().has("--no-bot-tactics")
var patch_by: Node3D = null       # a Patch Drone tethered to this bot (it repairs and shields it)
var guard_frame := -1
var guard_out := -1.0
var last_dash := 9.0              # Vesk's since_dash last tick (a drop means he just dashed)
var last_hit := 1.0               # size of the last hit (a heavy finishing blow freezes the frame longer)
# hit reactions (chars/hit_react.gd)
var flier := false                # hover/flying bots: no ledge falls, they sputter down when scrapped
var react_mass := 1.0             # heavier bots flinch less; 2+ (the Chief) skips staggers, wear and ledge falls
var hull_r := 0.55                # rough body radius (where a loose panel hangs)
var flinch := Vector3.ZERO        # model jolted back along the hit (springs home)
var flinch_v := Vector3.ZERO
var twist := 0.0                  # off-centre hits twist the body round a little
var twist_v := 0.0
var last_push := Vector3.FORWARD
var knocked_t := 0.0              # just took a heavy knock (a fall off a ledge in this window breaks it up)
var ledge_pos := Vector3.INF
var tumble := 0.0
var wear_stage := 0               # 1: a panel off and one hanging, 2: shuddering and sparking
var loose: Node3D
var loose_a := 0.0
var loose_v := 0.0
var hic_t := 0.0
var shudder := 0.0
var death_mode := ""              # forces a death variant ("pop" after a ledge fall)
# unstick: wall slide (wall_steer)
static var no_unstick: bool = OS.get_cmdline_user_args().has("--no-unstick")
var wall_t := 0.0                 # time spent pushing into something without moving
var slide_t := 0.0                # sliding along it while > 0
var slide_dir := Vector3.ZERO
var slide_n := 0                  # slides in a row (the side flips when one is blocked too)

## True for roughly `chance` of spawns. Previews force it with Engine meta "bot_variant" (0 or 1).
func roll_variant(chance := 0.4) -> bool:
	if Engine.has_meta("bot_variant"): return int(Engine.get_meta("bot_variant")) == 1
	return randf() < chance

func _init() -> void:
	collision_layer = 4
	collision_mask = 1
	add_to_group("targets")
	add_to_group("bots")
	if not _no_react: Game.bot_killed.connect(_on_peer_down)
	if not no_tactics: Game.close_call.connect(_on_close_call)

## Vesk dashed through a shot: the bots close by are rattled ("?!" over one of them, a flinch).
func _on_close_call() -> void:
	if dead or paused() or not is_inside_tree() or not can_startle() or startle_cd > 0.0: return
	var away := global_position - player.global_position; away.y = 0
	var d := away.length()
	if d > 9.0: return
	startle_cd = 1.5
	_startle(away.normalized() if d > 0.05 else Vector3.FORWARD, 0.4)
	_flustered()
	if combat and randf() < 0.5: combat.float_text(center() + Vector3(0, 0.9, 0), "?!", Color(0.6, 0.9, 1.0), 48)

## Subclass hook: a close call just happened near this bot (hornets lose their rhythm).
func _flustered() -> void:
	pass

## Vesk dashes at this bot: if it is in his path and a few metres off, it flinches aside (not every time).
func _dash_check() -> void:
	var sd = player.get("since_dash")
	if sd == null: return
	var now := float(sd)
	var started := now < last_dash - 0.05
	last_dash = now
	if not started or startle_cd > 0.0 or not can_startle(): return
	var to := global_position - player.global_position; to.y = 0
	var d := to.length()
	if d < 2.2 or d > 6.5 or absf(global_position.y - player.global_position.y) > 3.0: return
	var dv: Vector3 = player.velocity; dv.y = 0
	if dv.length() < 2.0 or dv.normalized().dot(to / d) < 0.8 or randf() > 0.55: return
	startle_cd = 1.2
	var side := Vector3(-dv.z, 0, dv.x).normalized()
	if side.dot(to) < 0.0: side = -side
	_startle(side, 0.35)

## A crewmate blows up close by: the bot flinches with a little hop and a "!" (enemies react to each other).
func _on_peer_down(bot: Node, pos: Vector3, _kind: String) -> void:
	if dead or bot == self or paused() or startle_cd > 0.0 or not is_inside_tree() or not can_startle(): return
	var d := center().distance_to(pos)
	if d > 5.0: return
	startle_cd = 2.5
	var away := global_position - pos; away.y = 0
	away = away.normalized() if away.length() > 0.05 else Vector3.FORWARD
	_startle(away, 1.0 - d / 5.0)
	if combat and combat.has_method("float_text") and randf() < 0.7:
		combat.float_text(center() + Vector3(0, 0.9, 0), "!", Color(1, 0.9, 0.35), 56)

## True when the bot is free to flinch (subclasses say no mid-attack).
func can_startle() -> bool:
	return true

## Default flinch for ground bots: hop back, swell, squint for a beat.
func _startle(away: Vector3, k: float) -> void:
	if is_on_floor(): velocity.y = 3.0 + k * 1.5
	velocity += away * (2.0 + k * 3.0)
	pop = maxf(pop, 0.6); stun = maxf(stun, 0.3 + k * 0.2)
	lean = Vector3(away.z, 0, -away.x) * 0.3; lean_v = lean * 5.0

func setup_model(path: String) -> void:
	model = preload("res://scripts/level/spawn304/spawn304.gd").scene(Model54.path(path)).instantiate()   # spawn304: the model file stays loaded between waves
	add_child(model)
	_collect(model)

func _collect(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s)
			if coats.has(m):     # spawn521: already copied for another piece of this bot
				mi.set_surface_override_material(s, coats[m])
				if chunk_mats.size() < 3: chunk_mats.append(m)
			elif m is StandardMaterial3D and not (m as StandardMaterial3D).emission_enabled:
				var c := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				c.emission_enabled = true; c.emission = Color.WHITE; c.emission_energy_multiplier = 0.0
				preload("res://scripts/level/metal507/metal507.gd").wear(c, 2.6)     # metal507: untextured parts (the riveter arm) get worn paint
				Rim124.bot(c)
				preload("res://scripts/level/sil286/sil286.gd").tune(self, c)     # sil286: deeper paint so the bot reads against the scenery (`--no-sil286`)
				mi.set_surface_override_material(s, c)
				flash_mats.append(c)
				if preload("res://scripts/level/spawn521/spawn521.gd").ON: coats[m] = c     # spawn521
				if chunk_mats.size() < 3: chunk_mats.append(m)
	for c in n.get_children(): _collect(c)

## A glowing eye overlay (a flattened emissive sphere facing +Z) on `parent` at `pos`. Blinks and flashes
## with the bot; returns its material so subclasses can flare it as a telegraph.
func add_eye(parent: Node3D, pos: Vector3, r: float, color: Color, energy := 4.0, flat := 0.45) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color * 0.3; m.emission_enabled = true; m.emission = color; m.emission_energy_multiplier = energy
	m.roughness = 0.2
	var sm := SphereMesh.new(); sm.radius = r; sm.height = r * 2.0; sm.radial_segments = 16; sm.rings = 8
	preload("res://scripts/level/eye509/eye509.gd").lens(m, sm)     # eye509: a lamp behind a lens, not a flat ball
	var mi := MeshInstance3D.new(); mi.mesh = sm; mi.material_override = m; mi.position = pos
	mi.scale = Vector3(1, 1, flat); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	eyes.append({ node = mi, mat = m, color = color, energy = energy })
	blink_t = randf_range(1.0, 4.0)
	return m

func center() -> Vector3:
	return global_position + Vector3(0, 0.55, 0)

## The kind name reported in Game.bot_killed: "roller", "hornet", "crew_roller"...
func kind() -> String:
	return get_script().resource_path.get_file().get_basename().trim_prefix("enemy_")

## returns true if this hit destroyed the bot
func damage(amount: float, point: Vector3, dir: Vector3) -> bool:
	if dead: return false
	amount = patch_guard(amount, point)
	Game.bot_hit.emit(self, amount)
	hp -= amount; flash = 1.0; pop = 1.0; last_hit = amount
	F403.before(self)   # flinch403
	var push := dir; push.y = 0
	if push.length() < 0.01: push = (global_position - point); push.y = 0
	push = push.normalized()
	last_push = push
	knock(push * minf(2.5, 0.8 + amount * 0.6))
	# lean away from the hit: rotate about the axis perpendicular to the push
	lean = Vector3(push.z, 0, -push.x) * minf(0.6, 0.25 + amount * 0.12)
	lean_v = lean * 6.0
	FX.hit_sparks(point, dir if dir.length() > 0.01 else -push, burst_color.lerp(Color.WHITE, 0.4), 6 + int(amount * 3))
	var fv0 := flinch_v
	if not HitReact.off: HitReact.on_hit(self, amount, point, push)
	F403.on_hit(self, amount, push, fv0)   # flinch403: lean sized to the hit, eased, stacked, varied; light flinch halved
	if hp > 0.0: preload("res://scripts/level/flash503/flash503.gd").hit(self)     # flash503: the flash lights the bot's own paint instead of blanking it white
	else: preload("res://scripts/level/flash503/flash503.gd").clear(self)
	if hp <= 0.0:
		if not X135.off:        # fix135: the killing blow flashed the whole bot white-cream for ~3 frames; it is a short warm flash now
			flash = 0.3
			for fm in flash_mats: (fm as StandardMaterial3D).emission = Color(0.95, 0.4, 0.14)
		die()
		return true
	Foes21.heavy_hit(amount, react_mass)     # a heavy blow that didn't finish it still lands with a beat (foes21)
	return false

## Patch Drone shield. Light hits are mostly soaked (a teal ping and "PATCHED" instead of a number);
## a heavy hit (wrench, stomp, slam, lobber) breaks through in full and snaps the drone's tether.
## Safe to call twice for one hit (a subclass that guards before calling super.damage()).
func patch_guard(amount: float, point: Vector3) -> float:
	var f := Engine.get_physics_frames()
	if f == guard_frame and is_equal_approx(amount, guard_out): return amount
	if patch_by == null or not is_instance_valid(patch_by) or not patch_by.call("shielding", self): return amount
	guard_frame = f
	if amount >= 1.5:
		patch_by.call("snap", true)
		guard_out = amount
		return amount
	no_number_frame = f
	patch_by.call("soak", point)
	guard_out = amount * 0.35
	return guard_out

## Patch Drone repair (hp per call; plated rollers get their plating topped up too).
func patch_heal(n: float) -> void:
	hp = minf(max_hp, hp + n)

func knock(v: Vector3) -> void:
	velocity += v * 2.6
	# a heavier hit staggers longer (a bolt is a tap, a wrench finisher rocks it)
	stun = maxf(stun, stagger_time if _no_weight else stagger_time * clampf(0.75 + last_hit * 0.2, 0.8, 1.6))

func die(self_destruct := false) -> void:
	if dead: return
	dead = true
	remove_from_group("targets"); remove_from_group("bots")
	collision_layer = 0
	if cable: _cable_release()
	D407.on_die(self)     # death407: fuse ring/glow off, the eyes go out
	var c := center()
	if not self_destruct and combat:
		combat.drop_nuts(c, preload("res://scripts/level/f888/f888.gd").pay(nuts))
		if randf() < 0.15 * _G38Curve.cells(): combat.drop_cell(c + Vector3(0, 0.3, 0))   # gentle38: per-zone repair cells
	died.emit(self)
	if self_destruct: set_meta(&"self_destruct", true)     # rate305: Dodger doesn't count a self-destruct / clean-up as Vesk's kill
	Game.bot_killed.emit(self, c, kind())
	_death_fx(self_destruct)

## Default death: one of the type's death variants, ending in a burst. Override for a custom death.
func _death_fx(self_destruct: bool) -> void:
	_break_up(self_destruct)

## Break up with a death variant (topple, spin out, launched, sputter or pop; chars/hit_react.gd), or
## burst at once for a self-destruct or with `--no-hit-react`.
func _break_up(self_destruct := false) -> void:
	if self_destruct or HitReact.off or not is_inside_tree():
		_burst(); queue_free(); return
	HitReact.death(self)

## The hit-stop for a kill: a heavier finishing blow freezes the frame a touch longer.
func kill_stop() -> float:
	return 0.045 if _no_weight else clampf(0.035 + last_hit * 0.015, 0.045, 0.09)

## `late`: the end of a death variant (the hit-stop already played when the kill landed).
func _burst(late := false) -> void:
	var c := center()
	FX.death_burst(c, burst_scale, chunk_mats, burst_color)
	# break apart: the head pops off, bolts, sprockets and panels fly
	var parts := break_parts.filter(func(n): return is_instance_valid(n))
	for e in eyes: if is_instance_valid(e.node): (e.mat as StandardMaterial3D).emission_energy_multiplier = 0.4
	ScrapBurst.burst(get_parent(), c, burst_scale, chunk_mats, scrap_count, parts, true)
	Snd.at("chars_bot_break", c, -3, 0.12, 0.05)
	FX.shake((0.45 if late else 0.6) * burst_scale)
	Snd.at("explode_small", c, 0.0)
	if not late: FX.stop(kill_stop())

func tick_common(dt: float) -> void:
	t += dt
	ticks += 1
	if ticks == 1: E122.attach(self)     # enemy122: weight, anticipation and squash layer on the mesh
	if ticks == 1 and cable_on and not is_on_floor(): _cable_attach()
	if cable and is_on_floor(): _cable_release()
	if cable: _cable_tick()
	flash = maxf(0.0, flash - dt * 8.0)
	pop = maxf(0.0, pop - dt * 7.0)
	stun = maxf(0.0, stun - dt)
	startle_cd = maxf(0.0, startle_cd - dt)
	if not O696.ON:
		if not no_tactics and not dead and player and not paused(): _dash_check()
	elif not no_tactics and not dead and player and not Game.input_locked:      # o696: called only as a dash starts
		var sd = player.get("since_dash")
		if sd != null:
			if float(sd) < last_dash - 0.05: _dash_check()
			else: last_dash = float(sd)
	if hp <= max_hp * 0.5 and hp < max_hp and not _no_wear and not dead and not paused(): _wear(dt)
	# springy lean: a hit knocks the bot back and it wobbles upright again (overshoots once or twice)
	lean_v += (-lean * 170.0 - lean_v * 11.0) * dt
	lean += lean_v * dt
	# (only written when it changes: each write re-uploads the material, and most ticks nothing flashes)
	var fe := 0.0
	if not O696.ON or flash > 0.0 or not glow_rest: fe = preload("res://scripts/level/a11y217/a11y217.gd").hit_glow(self, flash * (preload("res://scripts/level/flash503/flash503.gd").peak(2.0) if hp > 0.0 else 2.0), dt)   # a11y217: soft under reduced flashing
	elif O696.CHECK: O696.note("glow", preload("res://scripts/level/a11y217/a11y217.gd").hit_glow(self, 0.0, dt) == 0.0)
	glow_rest = flash <= 0.0 and fe <= 0.0 and float(get_meta(&"a217_g", 0.0)) == 0.0 if not glow_rest else flash <= 0.0
	if shade_lift and fe > 0.0: G1035.drop(self)
	if not shade_lift: for m: StandardMaterial3D in flash_mats:
		if m.emission_energy_multiplier != fe: m.emission_energy_multiplier = fe
	if fe <= 0.0 and has_meta(&"f503"): preload("res://scripts/level/flash503/flash503.gd").clear(self)     # flash503
	if fe <= 0.0 and not shade_lift and shade_k != 0.0 and not dead and G1035.ON: G1035.rest(self)     # g1035: the paint keeps its colour in shade
	if model:
		model.scale = Vector3(1.0 + pop * 0.28, 1.0 - pop * 0.18, 1.0 + pop * 0.28) * model_scale; pop_drawn = pop
		var held := paused() and not dead
		var want := (sin(t * 0.9 + look_phase) * 0.45 + sin(t * 2.3 + look_phase * 2.0) * 0.12) if held else 0.0
		idle_look = lerpf(idle_look, want, 1.0 - exp(-3.0 * dt))
		model.rotation = lean + Vector3(0, idle_look, 0)
		# o696: nothing to spring back (the same test as the top of HitReact.tick)
		if O696.ON and flinch == Vector3.ZERO and flinch_v == Vector3.ZERO and twist == 0.0 and twist_v == 0.0 and loose == null and wear_stage < 2 and shudder <= 0.0 and knocked_t <= 0.0 and tumble == 0.0:
			if O696.CHECK: O696.note("flinch", HitReact.off or not HitReact.tick(self, dt))
		elif not HitReact.off and HitReact.tick(self, dt): HitReact.pose(self)
	_tick_eyes(dt)

## Badly damaged: a thin smoke wisp and the odd crackle of sparks, so "one more hit" reads at a glance.
func _wear(dt: float) -> void:
	wear_t -= dt
	if wear_t > 0.0: return
	wear_t = randf_range(0.28, 0.45) * (2.0 if Device.tier() == "phone" else 1.0)
	var top := center() + Vector3(randf_range(-0.2, 0.2), 0.45, randf_range(-0.2, 0.2))
	FX.wisp(top, 0.55 * burst_scale)
	if randf() < 0.3: FX.sparks(top, Color(1, 0.75, 0.35), 4, 2.5)

## Eyes: blink now and then, squint shut while staggered, flash white when hit.
func _tick_eyes(dt: float) -> void:
	if eyes.is_empty(): return
	blink_t -= dt
	var open := eye_open
	if blink_t < 0.12: open *= absf(blink_t - 0.06) / 0.06
	if blink_t <= 0.0: blink_t = randf_range(1.8, 4.5)
	if stun > 0.0: open *= 0.25
	if shudder > 0.0: open *= HitReact.eye_k(self)
	for e in eyes:
		var n: MeshInstance3D = e.node
		if not is_instance_valid(n): continue
		var sy := maxf(0.08, open)
		if n.scale.y != sy: n.scale.y = sy
		var m: StandardMaterial3D = e.mat
		var em: Color = e.color if O696.ON and flash <= 0.0 else (e.color as Color).lerp(Color.WHITE, preload("res://scripts/level/a11y217/a11y217.gd").eye_k(flash))
		if O696.CHECK: O696.note("eyes", em == (e.color as Color).lerp(Color.WHITE, preload("res://scripts/level/a11y217/a11y217.gd").eye_k(flash)))
		if m.emission != em: m.emission = em

## Second paint job: tints every livery material (Grudd Works runs two crews: the mustard regulars and
## the rust-orange night shift) and scales the model. Accessories are added by the subclass.
func apply_variant(tint: Color, size := 1.0) -> void:
	variant = 1; model_scale = size
	for m in flash_mats: (m as StandardMaterial3D).albedo_color = (m as StandardMaterial3D).albedo_color * tint
	var tinted: Array = []
	for m in chunk_mats:
		var c := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
		c.albedo_color = c.albedo_color * tint; tinted.append(c)
	chunk_mats = tinted

## A small accessory (antenna, toolbox...) on `parent`, in a plain material that flashes with the bot.
func add_prop(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3, rot := Vector3.ZERO, metal := 0.4, glow := 0.0) -> MeshInstance3D:
	var m := StandardMaterial3D.new(); m.albedo_color = color; m.metallic = metal; m.roughness = 0.45
	m.emission_enabled = true; m.emission = Color.WHITE if glow <= 0.0 else color; m.emission_energy_multiplier = glow
	if glow <= 0.0: flash_mats.append(m)
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = m; mi.position = pos; mi.rotation = rot
	parent.add_child(mi)
	if preload("res://scripts/level/kit511/kit511.gd").ON: preload("res://scripts/level/kit511/kit511.gd").wear(mi)     # kit511: worn paint
	return mi

static func cyl(r: float, h: float, r2 := -1.0) -> Mesh:
	if preload("res://scripts/level/kit511/kit511.gd").ON: return preload("res://scripts/level/kit511/kit511.gd").tube(r, r if r2 < 0.0 else r2, h)     # kit511: round, with a lip
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r if r2 < 0.0 else r2; c.height = h; c.radial_segments = 10
	return c

static func ball_mesh(r: float) -> SphereMesh:
	var sm := SphereMesh.new(); sm.radius = r; sm.height = r * 2.0; sm.radial_segments = 12; sm.rings = 6
	if preload("res://scripts/level/kit511/kit511.gd").ON: sm.radial_segments = 24; sm.rings = 12     # kit511
	return sm

static func box(sz: Vector3) -> Mesh:
	if preload("res://scripts/level/debris505/debris505.gd").ON: return preload("res://scripts/level/debris505/debris505.gd").box(sz)     # debris505: rounded edges
	var b := BoxMesh.new(); b.size = sz
	return b

## Drop-in on a crane cable: a livery hook block on a long cable rides down with the bot, lets go when
## it lands and reels back up into the sky. Purely visual.
func _cable_attach() -> void:
	var top := center().y - global_position.y + 0.75
	cable = Node3D.new(); cable.name = "DropCable"; cable.top_level = true
	add_child(cable); cable.global_position = global_position + Vector3(0, top, 0)
	if preload("res://scripts/level/drop536/drop536.gd").ON: preload("res://scripts/level/drop536/drop536.gd").cable(cable); return     # drop536
	var steel := StandardMaterial3D.new(); steel.albedo_color = Color(0.22, 0.23, 0.25); steel.metallic = 0.8; steel.roughness = 0.4
	var yellow := StandardMaterial3D.new(); yellow.albedo_color = Color(0.85, 0.6, 0.13); yellow.metallic = 0.3; yellow.roughness = 0.5
	var black := StandardMaterial3D.new(); black.albedo_color = Color(0.08, 0.08, 0.09); black.roughness = 0.6
	var line := CylinderMesh.new(); line.top_radius = 0.025; line.bottom_radius = 0.025; line.height = 30.0; line.radial_segments = 6
	_cable_part(line, steel, Vector3(0, 15.55, 0), Vector3.ZERO)
	var blk := BoxMesh.new(); blk.size = Vector3(0.36, 0.3, 0.2)
	_cable_part(preload("res://scripts/level/debris505/debris505.gd").block(blk.size) if preload("res://scripts/level/debris505/debris505.gd").ON else blk, yellow, Vector3(0, 0.45, 0), Vector3.ZERO)     # debris505: cheek plates and bolts
	var stripe := BoxMesh.new(); stripe.size = Vector3(0.37, 0.07, 0.21)
	_cable_part(stripe, black, Vector3(0, 0.45, 0), Vector3.ZERO)
	var hook := TorusMesh.new(); hook.inner_radius = 0.09; hook.outer_radius = 0.14; hook.rings = 16; hook.ring_segments = 8
	_cable_part(hook, steel, Vector3(0, 0.17, 0), Vector3(0, 0, PI / 2))

func _cable_part(mesh: Mesh, m: Material, at: Vector3, rot: Vector3) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = m; mi.position = at; mi.rotation = rot
	cable.add_child(mi)

func _cable_tick() -> void:
	if cable and is_instance_valid(cable) and not cable.has_meta("free"):
		var top := center().y - global_position.y + 0.75
		cable.global_position = global_position + Vector3(0, top, 0)
		cable.rotation.z = sin(t * 5.0) * 0.04

func _cable_release() -> void:
	var c := cable; cable = null
	if not is_instance_valid(c): return
	c.set_meta("free", true)
	var gp := c.global_position
	if get_parent(): c.reparent(get_parent()); c.top_level = false; c.global_position = gp
	Snd.at("chars_roller_hop", c.global_position, -14, 0.1, 0.25)
	var tw := c.create_tween().set_parallel(true)
	tw.tween_property(c, "global_position:y", c.global_position.y + 0.35, 0.12)
	tw.tween_property(c, "rotation:z", 0.25, 0.3)
	tw.chain().tween_property(c, "global_position:y", c.global_position.y + 26.0, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.chain().tween_callback(c.queue_free)

## Unstick: `want` is the bot's wished-for flat velocity this tick. Pushing into a wall without moving for
## 0.4 s starts a slide along it (about a second, longer each time in a row); returns the velocity to use.
## Call it before move_and_slide() (is_on_wall() is from the last move).
func wall_steer(want: Vector3, dt: float) -> Vector3:
	if no_unstick: return want
	var spd := Vector2(want.x, want.z).length()
	if spd < 0.3:
		wall_t = maxf(0.0, wall_t - dt); slide_t = 0.0
		return want
	var dirn := Vector3(want.x, 0, want.z) / spd
	var flat := Vector2(velocity.x, velocity.z).length()
	if slide_t > 0.0:
		slide_t -= dt
		if is_on_wall() and flat < 0.6 and slide_t < 0.6:     # that way is blocked too: the other way
			slide_n += 1; _pick_slide(dirn, true)
		var sv := (slide_dir + dirn * 0.25).normalized() * maxf(spd, 2.2)
		return Vector3(sv.x, want.y, sv.z)
	if is_on_wall() and flat < maxf(0.5, spd * 0.35): wall_t += dt
	else:
		wall_t = maxf(0.0, wall_t - dt * 0.5)
		if wall_t <= 0.0: slide_n = 0; slide_dir = Vector3.ZERO
	if wall_t > 0.4:
		wall_t = 0.0; slide_n += 1; _pick_slide(dirn)
	return want

## The slide: along the wall. The first one goes to the side that looks open past the obstacle (two rays),
## else the side nearer the way it wants to go; blocked mid-slide (`flip`) it turns round; stuck again after a
## slide that got somewhere it keeps going the same way, for longer.
func _pick_slide(dirn: Vector3, flip := false) -> void:
	var n := get_wall_normal() if is_on_wall() else -dirn
	n.y = 0
	if n.length() < 0.1: n = -dirn
	n = n.normalized()
	var tg := Vector3(-n.z, 0, n.x)
	var s := signf(tg.dot(dirn))
	if s == 0.0: s = 1.0 if randf() < 0.5 else -1.0
	if slide_n > 1 and slide_dir != Vector3.ZERO:
		var prev := signf(tg.dot(slide_dir))
		if prev != 0.0: s = -prev if flip else prev
	elif is_inside_tree():
		var space := get_world_3d().direct_space_state
		var o := global_position + Vector3(0, 0.6, 0)
		var open := []
		for side in [s, -s]:
			var tip: Vector3 = o + tg * side * 2.6
			var q := PhysicsRayQueryParameters3D.create(o, tip); q.collision_mask = 1; q.exclude = [get_rid()]
			var q2 := PhysicsRayQueryParameters3D.create(tip, tip + dirn * 1.6); q2.collision_mask = 1; q2.exclude = [get_rid()]
			open.append(space.intersect_ray(q).is_empty() and space.intersect_ray(q2).is_empty())
		if open[1] and not open[0]: s = -s
	slide_dir = (tg * s + n * 0.3).normalized()
	slide_t = randf_range(0.8, 1.2) * (1.0 + 0.5 * minf(3.0, float(slide_n - 1)))

## May the unstick safety net (systems/unstick.gd) move this bot now? Not mid-attack, stagger or drop-in.
func can_relocate() -> bool:
	return not dead and stun <= 0.0 and can_startle() and is_on_floor() and cable == null

## Keep a ground bot inside its zone rect.
func clamp_to_zone() -> void:
	if zone.size.x > 0.0:
		global_position.x = clampf(global_position.x, zone.position.x + 0.6, zone.end.x - 0.6)
		global_position.z = clampf(global_position.z, zone.position.y + 0.6, zone.end.y - 0.6)

## o696: is it well inside its zone (nothing for clamp_to_zone to do)?
func in_zone() -> bool:
	return zone.size.x > 1.2 and zone.size.y > 1.2 and zone.grow(-0.6).has_point(Vector2(global_position.x, global_position.z))

## Input lock (cutscenes, menus): bots hold still.
func paused() -> bool:
	return Game.input_locked or player == null
