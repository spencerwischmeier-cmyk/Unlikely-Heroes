extends RefCounted
## norm558: surfaces lit from the wrong side. Three shape makers wound their triangles the wrong way round:
##  - sky171's rock cones under every island, pad and far district (and the spikes on the rims): drawn inside out, so you
##    looked through the near side at the far inner wall, lit as if the sun stood opposite;
##  - plat173's moving decks: the four side faces (two-sided material: the engine turns the light round on a back face);
##  - look47's cables: the same.
## Same points, places and colours, only the order. `--no-norm558` = as before.
static var ON := not OS.get_cmdline_user_args().has("--no-norm558")

## a, b, c in the order Godot draws from the side `n` points to (clockwise)
static func face(a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> bool:
	return (c - a).cross(b - a).dot(n) >= 0.0
