extends RefCounted
## o739 (2026-12-23): launch to the title, third pass. `--no-o739` turns it off. Same level, same shapes, less waiting:
##  - FACES   zfight240 sorts every box face of the level by facing and plane before the title, with a compare written in
##            script (1.7 million calls). Here the same rows go through the engine's own sort (faces()); what rides along is a
##            type the engine can't order, so rows that tie stay ties and end up in exactly the same places.
##  - SHAPES  jobs500's Shapes500 (and plot532's Kit532, which some 25 pieces draw with) writes down what it is asked to draw
##            and draws nothing yet. meshes() looks the list up in load614's file of kept shapes; only a new list is drawn.
##            g656's stair treads and rope583's tarps are kept there too.
##  - LIST    load495's list of scripts was glued together one line at a time, copying all of it for each.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o739")

## `keys`: [facing, plane, Rect2i(what, 0, 0, 0)]. Same order as sort_custom(facing, then plane) gives, ties included:
## the engine runs the same algorithm for both, and a Rect2i is neither smaller nor bigger than another.
static func faces(keys: Array) -> void: keys.sort()

## rows sorted by their first number, ties where sort_custom(a[0] < b[0]) would leave them
static func by_first(rows: Array) -> Array:
	var keys: Array = []; keys.resize(rows.size())
	for i in rows.size(): keys[i] = [rows[i][0], Rect2i(i, 0, 0, 0)]
	keys.sort()
	for i in keys.size(): keys[i] = rows[(keys[i][1] as Rect2i).position.x]
	return keys
