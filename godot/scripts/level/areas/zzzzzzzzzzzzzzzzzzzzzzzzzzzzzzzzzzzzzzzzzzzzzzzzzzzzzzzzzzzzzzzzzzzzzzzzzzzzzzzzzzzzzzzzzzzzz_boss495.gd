extends RefCounted
## boss495 (how the Crane Bot fight plays: attack variety, the double slam, Overtime), `--no-boss495`; stills `--boss495-stills=<dir>`.
static func build(L) -> void:
	var M := preload("res://scripts/level/boss495/boss495.gd")
	if M.ON:
		var m := Node.new(); m.set_script(M); m.name = "Boss495"; L.add_child.call_deferred(m)
	var S = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/boss495/boss495_stills.gd")
	if S and S.wanted():
		var s := Node.new(); s.set_script(S); s.name = "Boss495Stills"; L.add_child.call_deferred(s)
