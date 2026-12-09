extends Node
## calm172 dev probe (--calm172-probe): parks Vesk at Pier A for ~40 s of play and prints, every 4 s, the crowd people
## standing within 14 m of the pier's middle, their states, and the smallest distance between any two of them.
const Spread := preload("res://scripts/level/layout/spread.gd")
var _f := 0
var _worst := 99.0
func _physics_process(_dt: float) -> void:
	_f += 1
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null or _f < 200: return
	var cr: Node = get_parent().get_node_or_null("Panic/Crowd")
	if cr == null: return
	var pa := Spread.at(Vector3(40, 0, 36))
	if _f == 200:
		game.player.global_position = pa + Vector3(0, 0.2, 0); game.player.velocity = Vector3.ZERO
	game.player.global_position = pa + Vector3(0, 0.2, 0)
	var near := []
	for p in cr.people:
		if p.state == "gone": continue
		if Vector2(p.pos.x - pa.x, p.pos.z - pa.z).length() < 14.0: near.append(p)
	var mn := 99.0; var pair := ""
	for i in near.size():
		for j in range(i + 1, near.size()):
			var dd := Vector2(near[i].pos.x - near[j].pos.x, near[i].pos.z - near[j].pos.z).length()
			if dd < mn: mn = dd; pair = near[i].state + str(Vector2(near[i].pos.x, near[i].pos.z).snapped(Vector2.ONE * 0.1)) + "/" + near[j].state + str(Vector2(near[j].pos.x, near[j].pos.z).snapped(Vector2.ONE * 0.1))
	_worst = minf(_worst, mn)
	if _f % 240 == 0:
		print("[probe] t=", _f / 60, " n=", near.size(), " min_d=", snappedf(mn, 0.01), " worst=", snappedf(_worst, 0.01), " pair ", pair)
	if _f > 3000: get_tree().quit()
