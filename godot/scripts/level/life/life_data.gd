extends RefCounted
## life43 data: where the ambient life lives, per level (add a level's list here, or call Life.add_spots from a
## later level's area file). Positions are FINAL world coordinates (this runs after the layout spread). Each spot:
##   k      kind: chat, vendor, sweep, ladder, kids, fisher, hoist, ferry, flag, snd (see life.gd)
##   at     where (y = the floor height); free spots slide to the nearest clear floor when Vesk first comes near,
##          `fixed` ones stay put (pier edges); a spot with no clear floor simply stays out
##   zone   the story zone that frees the area (Game.is_complete); calm routines return then
##   calm   true: only in calm times (liberated, or the quiet morning); false/absent: also while the city panics
##          (then the people crouch or carry on in character)
##   r      wake distance: the spot sleeps (and is freed) when Vesk is farther than r
##   lite   false: left out on phones
## kinds read the other keys they need (sp = species, yaw, c = centre, rad, col, every, db, sfx ...).

const SKYHARBOR := [
	# ---- Dock Plaza (floor 0, x -22..22, z 14..46; the fountain is near (0, 27)) ----
	{k = "chat", at = Vector3(-12, 0, 33), zone = "plaza", sp = ["bird", "goat"], r = 48.0},
	{k = "chat", at = Vector3(11, 0, 21), zone = "plaza", sp = ["mole", "frog"], r = 48.0},
	{k = "vendor", at = Vector3(13, 0, 38), zone = "plaza", sp = "mole", yaw = 3.3, r = 48.0},
	{k = "sweep", at = Vector3(-14, 0, 22), zone = "plaza", sp = "frog", calm = true, r = 40.0, lite = false},
	{k = "ladder", at = Vector3(-2, 0, 41), zone = "plaza", sp = "bird", yaw = 3.1, r = 44.0},
	{k = "kids", at = Vector3(0, 0, 27), zone = "plaza", sp = "mole", rad = 7.0, calm = true, r = 40.0, lite = false},
	{k = "flag", at = Vector3(-17, 0, 18), zone = "plaza", col = Color(0.9, 0.32, 0.28), r = 60.0},
	{k = "flag", at = Vector3(17, 0, 19), zone = "plaza", col = Color(0.2, 0.62, 0.78), r = 60.0},
	{k = "flag", at = Vector3(16, 0, 43), zone = "plaza", col = Color(0.95, 0.72, 0.2), r = 60.0},
	{k = "snd", at = Vector3(0, 9, 30), zone = "plaza", sfx = "gull_call", every = [9.0, 20.0], db = -9.0, r = 55.0},
	# ---- Cargo Docks: Pier A, Pier D, the Freight Depot and the berth (floor 0, x 58..168, z 10..50) ----
	{k = "chat", at = Vector3(63, 0, 24), zone = "turbines", sp = ["frog", "frog"], r = 48.0},
	{k = "chat", at = Vector3(97, 0, 22), zone = "turbines", sp = ["goat", "frog"], r = 48.0},
	{k = "fisher", at = Vector3(68, 0, 17.4), zone = "turbines", sp = "goat", yaw = PI, fixed = true, r = 40.0, lite = false},
	{k = "vendor", at = Vector3(104, 0, 20), zone = "turbines", sp = "frog", yaw = 3.0, r = 48.0},
	{k = "sweep", at = Vector3(90, 0, 17), zone = "turbines", sp = "goat", calm = true, r = 40.0, lite = false},
	{k = "hoist", at = Vector3(148, 0, 28), zone = "turbines", sp = "frog", r = 70.0},
	{k = "ladder", at = Vector3(148, 0, 34), zone = "turbines", sp = "frog", yaw = 0.2, r = 44.0},
	{k = "ferry", at = Vector3(100, 0, 50), zone = "turbines", yaw = 0.0, fixed = true, r = 110.0},
	{k = "kids", at = Vector3(70, 0, 30), zone = "turbines", sp = "frog", rad = 5.5, calm = true, r = 40.0, lite = false},
	{k = "flag", at = Vector3(62, 0, 20), zone = "turbines", col = Color(0.95, 0.72, 0.2), r = 60.0},
	{k = "flag", at = Vector3(76, 0, 41), zone = "turbines", col = Color(0.9, 0.32, 0.28), r = 60.0},
	{k = "flag", at = Vector3(147, 0, 22), zone = "turbines", col = Color(0.2, 0.62, 0.78), r = 60.0},
	{k = "flag", at = Vector3(164, 0, 40), zone = "turbines", col = Color(0.95, 0.72, 0.2), r = 60.0},
	{k = "snd", at = Vector3(70, 9, 18), zone = "turbines", sfx = "gull_call", every = [8.0, 18.0], db = -9.0, r = 60.0},
	{k = "snd", at = Vector3(150, 9, 44), zone = "turbines", sfx = "gull_call", every = [10.0, 22.0], db = -9.0, r = 60.0},
]
