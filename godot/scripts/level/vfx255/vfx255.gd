extends Node
## vfx255: effects cleanliness on the PC (Forward+ only; phone, web and gl_compatibility untouched).
## Found with vfx255_probe.gd (`--vfx255-probe`, story-auto and et-bot fights):
##   - no particle effect in level 1 had a soft (proximity) fade, so dust, smoke puffs, steam, mist and fire quads cut
##     a hard straight line wherever they cross the deck or a wall (only chaos's HD smoke shader reads depth);
##   - nothing faded as the camera came close, so a puff or smoke quad drifting into the lens filled the screen;
##   - level smoke columns and vfx76 smoke/steam have GPU visibility boxes smaller than where their particles go
##     (chaos smoke drifts ~15 m sideways in its 7 s life, box +-12 m): when the box leaves the view the whole
##     column vanishes at the screen edge;
##   - level emitters stop drawing at 140 m with a hard cut;
##   - pooled FX smoke puffs (damaged bots' smoke trails and wisps) piled up to 80 emitters at once in a plaza fight;
##   - overlapping see-through puffs in one emitter draw in spawn order, so they flip as the camera turns.
## What it changes (existing settings only, no new effects, no colour changes; `--vfx255-log` prints it all):
##   SOFT   see-through particle materials (FX's shared looks, kick216 dust, level emitters): proximity fade on
##          (FX mix 0.5 m, FX add 0.2 m, level: half a particle, 0.2-2 m); near-camera distance fade (PIXEL_ALPHA,
##          mix 0.3 -> 1.2 m, add 0.15 -> 0.7 m) where the material has no distance fade of its own.
##   SORT   see-through mix emitters draw back to front (DRAW_ORDER_VIEW_DEPTH).
##   BOX    GPU emitters whose visibility box is smaller than their particles' reach get it grown (never shrunk).
##   RANGE  see-through emitters with a draw distance fade out over the last 15 % (FADE_SELF; already in the
##          transparent pass, so no extra cost class) instead of a hard cut.
##   CAP    FX.smoke_trail / FX.wisp skip a new puff while SMOKE_CAP are still alive (hook in fx.gd).
## Reduce-flash (a11y217) is untouched: nothing here brightens or adds flashes.

const Device := preload("res://scripts/device.gd")
const V498 := preload("res://scripts/level/vfx498/vfx498.gd")
const SMOKE_CAP := 24
const SMOKE_LIFE := 1.05            # game seconds a smoke_trail / wisp puff lives (0.9 / 1.0 s)

static var _smoke: PackedFloat64Array = []
static var _clock := 0.0            # game time (slow-mo and a slow headless run both count right)
static var _on := -1
static var skipped := 0

var _a := OS.get_cmdline_user_args()
var log_on := _a.has("--vfx255-log")
var L: Node
var _done_mats := {}
var _done_nodes := {}
var stats := { mats = 0, sorted = 0, boxes = 0, ranges = 0 }

static func wanted() -> bool:
	var a := OS.get_cmdline_user_args()
	if a.has("--no-vfx255"): return false
	if a.has("--vfx255-force"): return true
	return Device.tier() == "pc" and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

## fx.gd hook: true = skip this smoke puff (too many alive already)
static func smoke_full() -> bool:
	if _on == -1: _on = 1 if wanted() else 0
	if _on == 0: return false
	var now := _clock
	var keep: PackedFloat64Array = []
	for e in _smoke: if e > now: keep.append(e)
	_smoke = keep
	if _smoke.size() >= SMOKE_CAP:
		skipped += 1
		return true
	_smoke.append(now + SMOKE_LIFE)
	return false

func _ready() -> void:
	L = get_parent()
	_on = 1
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not is_inside_tree(): return
	_first = true
	await _scan_level()      # (not sliced: no wait)
	_first = false
	if G933: _hazards()
	get_tree().node_added.connect(_added)          # emitters made later (FX's pool, bursts, events): one check each
	for w in [4.0, 12.0]:                          # late builders that set their particles up after adding them
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, w): return
		if not is_inside_tree(): return
		if not await _scan_level(preload("res://scripts/level/load498/load498.gd").ON): return
		if G933: _hazards()
	if log_on: print("[vfx255] %s" % stats)

## g933 (`--no-g933`): the fight-space hazards hang beside the level, not in it, and were built before node_added was watched, so the
## garden's sprinklers and geyser kept hard-edged spray where it meets grass, planters and paving
static var G933: bool = not OS.get_cmdline_user_args().has("--no-g933")
func _hazards() -> void:
	for c in L.get_parent().get_children():
		var s := c.get_script() as Script
		if s == null or s.resource_path.get_file() != "hazards.gd": continue
		var at := c.get("root") as Node      # its pieces hang on a node of their own under Main
		if at == null: continue
		for k in ["CPUParticles3D", "GPUParticles3D"]: for n in at.find_children("*", k, true, false): _node(n, false)

func _process(dt: float) -> void:
	_clock += dt
	_bills()

## FX makes its shared looks on first use; check the cache when it grows (cheap). Runs before any emitter is looked
## at, so a look FX shares with level emitters (kick216 dust) gets FX's fade, not one sized for a level emitter.
func _bills() -> void:
	var fx: Node = get_tree().root.get_node_or_null("FX")
	if fx == null: return
	var bills = fx.get("_bills")
	if bills is Dictionary and (bills as Dictionary).size() != _n_bills:
		_n_bills = (bills as Dictionary).size()
		for m in (bills as Dictionary).values(): _soft(m, true, 0.0)

var _n_bills := -1
var _first := false     # o618: the look at the level as built (look99 sweeps that too)
var _pending: Array = []

func _added(n: Node) -> void:
	if n is CPUParticles3D or n is GPUParticles3D:
		if _pending.is_empty(): _flush.call_deferred()
		_pending.append(n)

func _flush() -> void:
	_bills()
	var fx: Node = get_tree().root.get_node_or_null("FX")
	for n in _pending:
		if is_instance_valid(n) and n.is_inside_tree(): _node(n, fx != null and n.get_parent() == fx)
	_pending.clear()

## sliced (load498, the two late looks): a few ms a frame
func _scan_level(sliced := false) -> bool:
	const L498 := preload("res://scripts/level/load498/load498.gd")
	var ts := Time.get_ticks_usec()
	_bills()
	var fx: Node = get_tree().root.get_node_or_null("FX")
	if fx: for c in fx.get_children(): _node(c, true)
	for k in ["CPUParticles3D", "GPUParticles3D"]:
		if sliced:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return false
			ts = Time.get_ticks_usec()
		var nodes: Variant = await preload("res://scripts/level/load501/load501.gd").all(L, k, self) if sliced else L.find_children("*", k, true, false)
		if nodes == null: return false
		if sliced: ts = Time.get_ticks_usec()
		for n in nodes:
			if sliced and L498.due(ts):
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return false
				ts = Time.get_ticks_usec()
			if is_instance_valid(n) and (not sliced or (n as Node).is_inside_tree()): _node(n, false)
	return true

func _node(n: Node, from_fx: bool) -> void:
	if not (n is CPUParticles3D or n is GPUParticles3D): return
	var g := n as GeometryInstance3D
	var m := _mat(g)
	var size := _size(g)
	if not from_fx:
		if _first and g.material_override != null: preload("res://scripts/level/o618/once618.gd").sharp(g.material_override)   # o618: before its soft look is built
		_soft(m, false, size)
	var id := g.get_instance_id()
	var mix := m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and (m as BaseMaterial3D).blend_mode == BaseMaterial3D.BLEND_MODE_MIX
	if from_fx:
		# pooled: the same node carries different looks; sorting is harmless for additive ones
		if (g as CPUParticles3D).draw_order != CPUParticles3D.DRAW_ORDER_VIEW_DEPTH:
			(g as CPUParticles3D).draw_order = CPUParticles3D.DRAW_ORDER_VIEW_DEPTH; stats.sorted += 1
		return
	if _done_nodes.has(id): return
	_done_nodes[id] = true
	var see := m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	see = see or (m is ShaderMaterial)
	if mix:
		if g is CPUParticles3D and (g as CPUParticles3D).draw_order == CPUParticles3D.DRAW_ORDER_INDEX:
			(g as CPUParticles3D).draw_order = CPUParticles3D.DRAW_ORDER_VIEW_DEPTH; stats.sorted += 1; _log("sort view-depth", g, "")
		elif g is GPUParticles3D and (g as GPUParticles3D).draw_order == GPUParticles3D.DRAW_ORDER_INDEX:
			(g as GPUParticles3D).draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH; stats.sorted += 1; _log("sort view-depth", g, "")
	if g is GPUParticles3D: _box(g as GPUParticles3D, size)
	if m is BaseMaterial3D and see and g.visibility_range_end > 0.0 and g.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED:
		var old_m := g.visibility_range_end_margin
		g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		g.visibility_range_end_margin = maxf(old_m, g.visibility_range_end * 0.15)
		g.visibility_range_end -= g.visibility_range_end_margin * 0.5    # fades over the old cut-off, centred on it
		stats.ranges += 1
		_log("range fade", g, "end %.0f margin %.0f (was hard cut at %.0f)" % [g.visibility_range_end, g.visibility_range_end_margin, g.visibility_range_end + g.visibility_range_end_margin * 0.5])

func _soft(m: Material, fx_look: bool, size: float) -> void:
	if not (m is BaseMaterial3D) or _done_mats.has(m.get_instance_id()): return
	_done_mats[m.get_instance_id()] = true
	var b := m as BaseMaterial3D
	if V498.additive_only(b): b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA   # vfx498: additive but not marked see-through
	if b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED: return
	var add := b.blend_mode == BaseMaterial3D.BLEND_MODE_ADD
	var was := "prox %s dist %d" % [b.proximity_fade_enabled, b.distance_fade_mode]
	if not b.proximity_fade_enabled:
		b.proximity_fade_enabled = true
		b.proximity_fade_distance = (0.2 if add else 0.5) if fx_look else clampf(size * 0.5, 0.2, 2.0)
	if b.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED:
		b.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		b.distance_fade_min_distance = 0.15 if add else 0.3
		b.distance_fade_max_distance = 0.7 if add else 1.2
	stats.mats += 1
	if log_on: print("[vfx255]   soft %s %s %s: %s -> prox %.2f, near fade %.2f-%.2f" % ["FX" if fx_look else "level", "add" if add else "mix", b.albedo_color.to_html(false), was, b.proximity_fade_distance, b.distance_fade_min_distance, b.distance_fade_max_distance])

func _box(g: GPUParticles3D, size: float) -> void:
	var pm := g.process_material as ParticleProcessMaterial
	if pm == null: return
	var life := g.lifetime
	var dir := pm.direction.normalized()
	var v := pm.initial_velocity_max
	var spread := sin(deg_to_rad(minf(pm.spread, 90.0)))
	var reach := Vector3.ONE * (size * 0.5 + _emit_r(pm))
	var drift := dir * v * life + pm.gravity * 0.5 * life * life
	var side := v * life * spread
	var lo := Vector3(minf(0.0, drift.x) - side, minf(0.0, drift.y) - side, minf(0.0, drift.z) - side) - reach
	var hi := Vector3(maxf(0.0, drift.x) + side, maxf(0.0, drift.y) + side, maxf(0.0, drift.z) + side) + reach
	var sc := g.global_transform.basis.get_scale()
	lo /= sc; hi /= sc
	var need := AABB(lo, hi - lo)
	var box := g.visibility_aabb
	if box.encloses(need): return
	var grown := box.merge(need)
	g.visibility_aabb = grown
	stats.boxes += 1
	_log("box", g, "%s -> %s" % [_fmt(box), _fmt(grown)])

func _emit_r(pm: ParticleProcessMaterial) -> float:
	match pm.emission_shape:
		ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE: return pm.emission_sphere_radius
		ParticleProcessMaterial.EMISSION_SHAPE_BOX: return pm.emission_box_extents.length()
		ParticleProcessMaterial.EMISSION_SHAPE_RING: return pm.emission_ring_radius
	return 0.0

func _mat(g: GeometryInstance3D) -> Material:
	if g.material_override: return g.material_override
	var mesh: Mesh = (g as CPUParticles3D).mesh if g is CPUParticles3D else (g as GPUParticles3D).draw_pass_1
	if mesh and mesh.get_surface_count() > 0: return mesh.surface_get_material(0)
	return null

func _size(g: GeometryInstance3D) -> float:
	var mesh: Mesh = (g as CPUParticles3D).mesh if g is CPUParticles3D else (g as GPUParticles3D).draw_pass_1
	var s := mesh.get_aabb().size.length() * 0.7 if mesh else 0.2
	if g is CPUParticles3D: s *= (g as CPUParticles3D).scale_amount_max
	elif (g as GPUParticles3D).process_material is ParticleProcessMaterial: s *= ((g as GPUParticles3D).process_material as ParticleProcessMaterial).scale_max
	return s * g.global_transform.basis.get_scale().x

func _fmt(b: AABB) -> String:
	return "(%.0f,%.0f,%.0f)+(%.0f,%.0f,%.0f)" % [b.position.x, b.position.y, b.position.z, b.size.x, b.size.y, b.size.z]

func _log(what: String, g: Node, extra: String) -> void:
	if log_on: print("[vfx255]   %s %s %s" % [what, String(g.get_path()).replace("/root/Main/", ""), extra])
