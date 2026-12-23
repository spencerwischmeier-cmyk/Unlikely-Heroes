extends Node
## press561: the freeze right after Continue. The title pauses the tree, so every _process and _physics_process of the level
## runs for the first time in the frames after the press, and all their first jobs landed in one or two of them.
## - grass and floor stains (gardens_look.gd, decal358): the same result with fewer comparisons;
## - stains laid by the floor dressing get their boxes a few ms a frame, nearest first (decal358);
## - seven searches through the whole level (below) run while the title is still up, one a frame. They only fill the lists their
##   owners would fill in their first frame, and do nothing twice: pressed sooner than that, the owner does it as before;
## - the crowd's path grids and people are made a few ms a tick instead of all in one (panic/crowd.gd), and the pose smoothers
##   for them a few ms a frame (anim349). Same dice in the same order.
## `--no-press561`: the old way. `--press561-check`: the short cuts are compared with the full comparisons.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-press561")
static var CHECK: bool = OS.get_cmdline_user_args().has("--press561-check")
const O772 := preload("res://scripts/level/o772/o772.gd")      # four more searches
const TITLE_AGE := 1.5      # s the level has been up under the title before the searches run

## true once `ms` have gone since `t0` (ticks usec)
static func due(t0: int, ms := 3.0) -> bool:
	return Time.get_ticks_usec() - t0 > ms * 1000.0

static func start(menus: Node) -> void:
	if not ON or menus.has_node(^"Press561"): return
	var n: Node = new(); n.name = "Press561"; n.process_mode = Node.PROCESS_MODE_ALWAYS
	menus.add_child(n)

var _age := 0.0
var _i := 0
func _process(dt: float) -> void:
	var L: Node = Game.level
	if L == null or not is_instance_valid(L) or not get_tree().paused or str(get_parent().get("state")) != "title":
		queue_free(); return
	_age += dt
	if _age < TITLE_AGE: return
	_i += 1
	match _i:
		1: preload("res://scripts/level/fix371/fix371_lip.gd").title()
		2: _call(L, "cam187/cam187.gd", func(n): n._refresh())
		3: _call(L, "cam467/cam467.gd", func(n): if n._tries == 0: n._tries = 1; n._t = 2.0; n._find())      # (looks up cam187's units)
		4: _call(L, "pa428/pa428.gd", func(n): if n.pas.size() < 2: n._find_t = 1.0; n._find())
		5: preload("res://scripts/level/grab400/grab400.gd").owner_of("DocksAnim")      # (one walk finds all four)
		6: _call(L, "water351/water351.gd", func(n): if n._crowd == null: n._crowd = n._find_crowd())
		7: _call(L, "emit347/emit347.gd", func(n): if not n._ae_found: n._find_aes())
		8 when O772.ON: _call(L, "inter101/inter101.gd", func(n): if n._crates.is_empty(): n._find_crates())
		9 when O772.ON: _call(L, "inter101/inter101.gd", func(n): if n._gulls.is_empty(): n._find_gulls())
		10 when O772.ON: _call(L, "react167/react167.gd", func(n): if n._koi_src == null: n._find_koi())
		11 when O772.ON: _call(L, "stuck496/stuck496.gd", func(n): if n._topiary.is_empty(): n.find_topiary())
		_: queue_free()

func _call(L: Node, script: String, fn: Callable) -> void:
	for n in L.get_children() + Game.main.get_children():
		var s: Script = n.get_script()
		if s != null and s.resource_path.ends_with(script): fn.call(n); return
	if CHECK: print("[press561] not found: ", script)
