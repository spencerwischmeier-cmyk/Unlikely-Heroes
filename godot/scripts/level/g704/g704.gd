extends RefCounted
## g704 (`--no-g704` = off): more colours that came out too pale on PC, the same fault and fix as true583. Forward+ reads the
## colours painted on corners and copies as linear light; told otherwise it shows them as written. The Compatibility renderer
## (website, phones) shows them as written already: no change there.
##   look46         the Market Terrace's and Roof Gardens' wall dressing and goods (market547's shapes included)
##   terrace_look   glazed tiles, flower heads, parasols (crown577's shapes included)
## Looked at and left alone: lily582 (no visible difference), dome541 (as pale as the towers under it, docks/skyline_look.gd): both in g707, off by default.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g704")

static func std(m: StandardMaterial3D) -> void:
	if ON: m.vertex_color_is_srgb = true
