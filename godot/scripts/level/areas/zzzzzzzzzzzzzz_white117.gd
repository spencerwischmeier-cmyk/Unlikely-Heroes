extends RefCounted
## white117: pure-white / blown-out prop materials (see level/white117/).
##   --white117-scan=x,z,r      headless debug scan near a point
##   --white117-shots=<p>[,only=a,b]  still tour + scan of untextured white surfaces in view
##   (the fix itself is data: the docks glbs embedded a base-colour JPEG Godot could not read, so props and floating islands
##   rendered pure white; the JPEG is now an embedded PNG. No runtime pass, so no --no-white117 flag.)
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--white117-scan"):
			var n := Node.new(); n.name = "White117Scan"
			n.set_script(preload("res://scripts/level/white117/scan.gd"))
			L.add_child(n)
		elif a.begins_with("--white117-shots="):
			var n := Node.new(); n.name = "White117Shots"
			n.set_script(preload("res://scripts/level/white117/white117_shots.gd"))
			n.prefix = a.substr(17)
			L.add_child(n)
