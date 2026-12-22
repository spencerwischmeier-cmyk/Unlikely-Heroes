extends RefCounted
## soak496 (2026-12-21): what was kept in memory for good at each Quit to Title. `--no-soak496` puts it back.
## GDScript counts references and never looks for loops, so two Dictionaries that point at each other are never freed,
## even once nothing else can reach them (no node, object or resource count shows it). Per quit, ~1.3 MB:
##  - life107: each of the 80 crowd people pointed at their movement record and the record pointed back. Only the key's
##    presence is ever asked, so the person now holds `true`.
##  - birds377: each bird and its home perch pointed at each other. Let go when the birds leave the tree.
## soak496_loops.gd (in the soak driver, `--soak258=...`) lists any such loop in script variables.
static var ON := not OS.get_cmdline_user_args().has("--no-soak496")
