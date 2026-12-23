extends RefCounted
## f1011 (`--no-f1011` = as before): a save with finds in it is a save with those finds taken. Found by loading a finished save with
## everything found and visiting every area (f1011_test.gd).
##   TAKEN   The level is built behind the title, on blank data; Continue reads the save after that. Finds that looked at the save as they
##           were built never heard about it: the four secret caches, both lookouts, the snack shelf, the busker's hat, Lucky Clank, the
##           steamer, the hedge roller, the crew's card game, Unit Forty-Two and the mast's loose sprockets were all back after every
##           Continue, and paid again. They now look once more when the save has been read (menus.gd calls loaded()). So do the dock
##           turbines' lamp runs, which stayed dark beside turbines with power (sky_zones.gd).
##   PING    In free roam a Ping counted Gizmart's kiosk and the City Run pads as finds ("2 FINDS", "Something shiny nearby!") with
##           nothing left to find. They keep their pins and are named for what they are. With no bot about, Dodger no longer says he
##           has marked some.
##   HINT    No "something shiny under that sign" where cache and washer are both taken.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f1011")
const GROUP := "f1011_saved"      # nodes with a reload_from_save() of their own, inside the level

static func add(n: Node) -> void:
	if ON: n.add_to_group(GROUP)

## Continue has just read the save
static func loaded(tree: SceneTree) -> void:
	if not ON: return
	for n in tree.get_nodes_in_group(GROUP): n.reload_from_save()

static func taken(key: String) -> bool:
	return bool(Game.data.collected.get(key, false))

## a secret with nothing left in it
static func empty(id: String) -> bool:
	return ON and Game.is_collected("cache", "sec_" + id) and Game.is_collected("washer", "sec_" + id)

static func _free_roam() -> bool:
	var r: Node = load("res://scripts/level/roam495/roam495.gd").inst
	return ON and r != null and r.free

## does this pin stand for something to find? (roam495 pins every side job still open itself)
static func counts(n: Node) -> bool:
	return not _free_roam() or not String(n.get_meta("ping_icon", "star")) in ["shop", "flag"] or n.name.begins_with("Roam495Pin")

## what the uncounted pins near `o` are, for the Ping's line
static func places(tree: SceneTree, o: Vector3, r: float) -> Array:
	var out := []
	if not _free_roam(): return out
	for x in tree.get_nodes_in_group("ping_reveal"):
		if not (x is Node3D) or counts(x) or not x.is_visible_in_tree() or x.global_position.distance_to(o) > r: continue
		var w := "GIZMART" if x.get_meta("ping_icon") == "shop" else ("CITY RUN" if x.name.begins_with("CityRun_") else "")
		if w != "" and not w in out: out.append(w)
	out.sort()
	return out

## nothing marked, nothing found, in the calm: his "Got 'em marked" and "Yep. Trouble." would be about nobody
static func quiet_ping(marked: int) -> bool:
	return marked == 0 and _free_roam()
