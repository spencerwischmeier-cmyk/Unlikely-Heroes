extends Node
## g781 (PC, `--no-g781` = off): three things of the panic that nothing ever told the Crane Bot is down. They follow atmos497's
## recovery (k 0..1 over some minutes, 1 at once after a Continue on a finished save):
##  - city fires: x_chaos's seven smoke plumes from "the whole skyline burning somewhere" smoked on for good. They stop one
##    after another; the last two thin to the pale wisp the other dead fires have.
##  - arena embers: arena_look's 260 embers over the stage flew on although every fire there is out. The foundry still runs, so a
##    quarter of them stays.
##  - loudspeakers: the red warning beacons on Grudd's poles (and the one at the plaza) kept turning. They go dark one by one.
static var ON: bool = preload("res://scripts/device.gd").tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g781")
const WISPS := 2            # plumes that stay as a thin wisp
const EMBERS := 0.25
const FROM := 0.05          # k at which the first of each kind goes, and the last
const TO := 0.7

var L: Node3D
var city: Node              # atmos497
var steps := []             # [k, Callable(snapped: bool)], the next one last
var stats := { plumes = 0, embers = 0, beacons = 0 }
var _t := 0.0

func _build() -> void:
	for c in L.get_children():
		if c.name == "Chaos_plumes":
			var all := c.get_children().filter(func(n: Node) -> bool: return n is GPUParticles3D)
			for i in all.size(): _at(i, all.size(), _plume.bind(all[i], i >= all.size() - WISPS))
		elif c.name == "Chaos_arena_fx":
			for n in c.get_children(): if n is GPUParticles3D and n.amount == 260: _at(0, 1, _embers.bind(n))
	var poles := get_tree().get_nodes_in_group("g781_speaker")
	for i in poles.size(): _at(i, poles.size(), _beacon.bind(poles[i]))
	steps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])

func _at(i: int, n: int, what: Callable) -> void:
	steps.append([lerpf(FROM, TO, i / maxf(1.0, n - 1.0)), what])

func _process(dt: float) -> void:
	_t += dt
	if _t < 0.25: return
	_t = 0.0
	if city == null:                      # the last file but a few: everything here is built before it
		city = L.get_node_or_null("Atmos497")
		if city == null: return
		_build()
	var k: float = city.k
	while not steps.is_empty() and k >= steps[-1][0]:
		var s: Array = steps.pop_back()
		(s[1] as Callable).call(k >= 1.0)
	if steps.is_empty(): set_process(false)

func _plume(snapped: bool, p: GPUParticles3D, wisp: bool) -> void:
	if not is_instance_valid(p): return
	stats.plumes += 1
	if wisp: preload("res://scripts/systems/liberation.gd").thin(p); return
	p.emitting = false                    # the smoke already up drifts off
	if snapped: p.visible = false

func _embers(_snapped: bool, p: GPUParticles3D) -> void:
	if is_instance_valid(p): p.amount_ratio = EMBERS; stats.embers += 1

func _beacon(_snapped: bool, pole: Node3D) -> void:
	if not is_instance_valid(pole): return
	stats.beacons += 1
	var lamp: Node3D = pole.get_node("beacon")
	(lamp.get_child(0) as MeshInstance3D).material_override = preload("res://scripts/level/yard/yard_kit.gd").mat("red_off")
	lamp.set_meta("off", true)            # yard_life stops turning it
	for l in pole.get_children(): if l is OmniLight3D: l.light_energy = 0.0; l.visible = false
