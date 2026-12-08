extends Node3D
## look68: slow amber pulse on the hero masts' beacons (a few shared materials, PC only; no per-frame allocations).
var mats: Array = []
var pos: Array = []           # snd83: beacon positions (same order as mats)
var _t := 0.0
var _k: Array = []            # last pulse count per beacon
var _near := -1               # the beacon nearest to the hero within earshot (only that one blips)
var _chk := 0.0
const S83 := preload("res://scripts/level/snd83/snd83.gd")

func _process(dt: float) -> void:
	_t += dt
	for i in mats.size():
		var m: StandardMaterial3D = mats[i]
		m.emission_energy_multiplier = 2.0 + 2.6 * maxf(0.0, sin(_t * 2.2 + i * 1.7))
	_blip(dt)

## snd83: a soft round blip on the pulse peak of the nearest mast within 14 m (one at a time, nothing from afar)
func _blip(dt: float) -> void:
	if pos.size() != mats.size() or not S83.on(): return
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return
	_chk -= dt
	if _chk <= 0.0:
		_chk = 0.5; _near = -1; var bd := 14.0
		for i in pos.size():
			var d := (pos[i] as Vector3).distance_to(pl.global_position)
			if d < bd: bd = d; _near = i
	if _near < 0: return
	var k := int(floor((_t * 2.2 + _near * 1.7 - PI / 2.0) / TAU))
	if _k.size() != pos.size(): _k.resize(pos.size()); _k.fill(k)
	if k != _k[_near]:
		_k[_near] = k
		S83.at("s83_beacon_blip", pos[_near], -6.0, 14.0, 1.0, 0.03)
