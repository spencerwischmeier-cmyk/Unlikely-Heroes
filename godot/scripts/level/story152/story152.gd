extends RefCounted
## story152: checkpoint / Continue fixes (`--no-story152` turns them all off).
##  - Quit to Title rebuilds the scene (reload_current_scene) but the autoloads stay up, and the old scene's systems had
##    connected lambdas to Game / Snd / FX signals (zone_cleared, player_hurt, line_started ...). Those lambdas outlive the
##    scene: after Continue every hurt / zone clear / voice line printed "Lambda capture ... was freed" errors, and
##    dodger_life.gd read `state` of its freed owner on every hit (SCRIPT ERROR). drop_old_links() unplugs every
##    connection made by a node of the scene that is about to be freed, just before the reload.
##  - (zz_fall2.gd) the Pier C rail along the cargo lift pad's forward edge ([85.4,-35.8,90.6,-35.8]) is gone: it stopped a
##    rider as the Tow Line lift pulled away, so Vesk fell and the sp_lift piece reset for ever.
##  - (story.gd) the boss kill is saved; a set piece that Vesk walks round (the yard gate's west gate lock) now still applies its gates / rails.
static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-story152")

## Disconnect every autoload-signal connection whose owner belongs to the running scene: a node of it, or a helper object
## (RefCounted, e.g. DodgerLife) that holds one. Called before the scene is rebuilt. Returns how many were unplugged.
static func drop_old_links() -> int:
	if not on() or Game.main == null: return 0
	var n := 0
	var verdict := {}      # owner instance id -> bool, so a helper is looked at once
	for src: Object in [Game, Snd, FX]:
		if src == null: continue
		for sig in src.get_signal_list():
			for c in src.get_signal_connection_list(sig.name):
				var cb: Callable = c.callable
				var o := cb.get_object()
				if o == null or o == src: continue
				var id := o.get_instance_id()
				if not verdict.has(id): verdict[id] = _of_scene(o)
				if verdict[id]: src.disconnect(sig.name, cb); n += 1
	n += preload("res://scripts/level/reload410/reload410.gd").drop_script_links(Game.main)   # reload410: lambdas bound to a scene script
	return n

static func _of_scene(o: Object) -> bool:
	if o is Node: return o == Game.main or Game.main.is_ancestor_of(o)
	if o is Resource and not (o is RefCounted): return false
	# a helper object made by a system: it holds a node of the scene (its owner / host)
	for p in o.get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE): continue
		var v = o.get(p.name)
		if typeof(v) == TYPE_OBJECT and not is_instance_valid(v): return true     # save207: holds a node already freed (an old scene's)
		if v is Node and (v == Game.main or Game.main.is_ancestor_of(v)): return true
	return false
