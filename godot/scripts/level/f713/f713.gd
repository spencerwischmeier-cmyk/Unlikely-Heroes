extends RefCounted
## f713 (2026-12-22, `--no-f713` = off): a crate cam187 hid no longer flickers back in front of a still lens.
## cam187 keeps what it hides under the unit's key, but its rays asked "did we hide this?" by the unit's first piece. For a
## unit with a `key` of its own that was never so: once hidden it answered no rays, came back when the hold (0.6 s) ran out,
## and was hidden again in the next frame. `--f713-probe` holds the lens still behind each such unit and counts that.
static var ON := not OS.get_cmdline_user_args().has("--no-f713")

## does the piece `m` (layers 0) of a unit still answer the rays? Only if cam187 itself took it out of the picture.
## `plain`: hidden under its first piece, as before
static func answers(m: MeshInstance3D, plain: bool, keyed: bool) -> bool:
	return plain or (keyed and int(m.get_meta(&"c146_lay", 0)) != 0)

## is the unit hidden under a key of its own?
static func keyed(c: Node, u: Dictionary) -> bool:
	return ON and u.has("key") and c.hid.has(u.key)
