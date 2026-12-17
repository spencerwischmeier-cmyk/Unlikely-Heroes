extends RefCounted
## env477 calm: how the level feels in free roam after the Crane Bot (roam245: the evacuees stand down). Built at load but
## hidden until the level is done (env477_air.gd shows this host and wakes its E477_calm_* emitters then): signs of people
## back home and using the space. Washing hung out on lines between short roof posts over the shop row and on the bank's
## back roof (cloth, not on any floor or route), and thin cooking smoke from the shop chimneys (e477_shops). The light
## follow-me dust veil on the hubs is env477_air.gd's. `--no-env477-calm` = off.
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const S := preload("res://scripts/level/env477/areas/e477_shops.gd")
const BK := preload("res://scripts/level/env477/areas/e477_bank.gd")
const A22 := preload("res://scripts/level/env422/env422_air.gd")
const VIS := 100.0
## lines: [x0, x1, z, roof script]
const LINES := [[-17.6, -13.4, 45.0, "shops"], [14.8, 17.6, 44.5, "bank"]]

static func build(L, B, host: Node3D) -> void:
	var log_on := OS.get_cmdline_user_args().has("--env477-log")
	host.visible = false
	var post := Kit.paint("lpost477", Color(0.36, 0.3, 0.24), 0.8)
	var i := 0
	for ln in LINES:
		var x0: float = ln[0]; var x1: float = ln[1]; var z: float = ln[2]
		var y0: float = S.roof(L, x0, z) if ln[3] == "shops" else BK.roof(L, x0, z)
		var y1: float = S.roof(L, x1, z) if ln[3] == "shops" else BK.roof(L, x1, z)
		if y0 == INF or y1 == INF: continue
		var y := maxf(y0, y1)
		for x in [x0, x1]:
			B.add("lpost477", Kit.ucyl(), post, Transform3D(Basis().scaled(Vector3(0.06, 1.7, 0.06)), Vector3(x, y + 0.85, z)))
		# a frame facing the plaza (-z): along runs -x, so a0..a1 spans x1..x0
		var W = Kit.Wall.new(Vector3((x0 + x1) * 0.5, y, z), Vector3(0, 0, -1), absf(x1 - x0), 2.0, 4777 + i)
		Kit.laundry(B, W, -absf(x1 - x0) * 0.5 + 0.1, absf(x1 - x0) * 0.5 - 0.1, 1.62, 4777 + i)
		if log_on: print("[env477] calm washing line ", ln[3], " x ", x0, "..", x1, " z ", z, " y ", y)
		i += 1
	var k := 0
	for t in S.chimney_tops(L):
		var e: CPUParticles3D = A22.stall_steam((t as Vector3) + Vector3(0, 0.12, 0), 470 + k, true)
		e.name = "E477_calm_smoke_%d" % k
		host.add_child(e); k += 1
		if log_on: print("[env477] calm chimney smoke at ", t)
