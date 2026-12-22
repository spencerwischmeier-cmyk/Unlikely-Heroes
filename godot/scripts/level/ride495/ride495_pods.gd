extends Node
## ride495 PODS (PC): the two hover pods under each ride burn with its speed: dimmer when it rests, brighter and drawn out
## downward as it runs. One copy of the glow material per ride; only rides within REACH of Vesk are updated.
const REACH := 90.0
var L: Node
var rides: Array = []         # { body, mat, e0, pods, last, k, vmax }

var _bound := 0
func _bind() -> void:
	while _bound < L.movers.size():        # (the cargo lift is built after the late files)
		var m: Dictionary = L.movers[_bound]
		_bound += 1
		var pods: Array = []
		var mat: StandardMaterial3D = null
		for c in (m.body as Node).get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh is SphereMesh and (c as MeshInstance3D).material_override is StandardMaterial3D:
				if mat == null: mat = ((c as MeshInstance3D).material_override as StandardMaterial3D).duplicate()
				(c as MeshInstance3D).material_override = mat
				pods.append(c)
		if pods.is_empty(): continue
		rides.append({ body = m.body, mat = mat, e0 = mat.emission_energy_multiplier, pods = pods, y0 = (pods[0] as Node3D).position.y,
			last = (m.body as Node3D).global_position, k = 0.0, vmax = ((m.b as Vector3) - (m.a as Vector3)).length() * PI / float(m.period) })

func _physics_process(dt: float) -> void:
	if Game.player == null or not is_instance_valid(Game.player): return
	if _bound < L.movers.size(): _bind()
	var at: Vector3 = Game.player.global_position
	for r in rides:
		if not is_instance_valid(r.body): continue
		var p: Vector3 = (r.body as Node3D).global_position
		var v := (p - (r.last as Vector3)).length() / dt
		r.last = p
		if p.distance_squared_to(at) > REACH * REACH: continue
		var k: float = lerpf(r.k, clampf(v / float(r.vmax), 0.0, 1.3), 1.0 - exp(-6.0 * dt))
		if absf(k - float(r.k)) < 0.0005: continue
		r.k = k
		(r.mat as StandardMaterial3D).emission_energy_multiplier = float(r.e0) * lerpf(0.6, 1.5, k)
		for q in r.pods:
			(q as Node3D).scale = Vector3(1.0, 1.0 + 0.8 * k, 1.0)
			(q as Node3D).position.y = float(r.y0) - 0.2 * k
