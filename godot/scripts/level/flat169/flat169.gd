extends Node
## flat169: flat, unlit and black surfaces from the audit168 look audit. `--no-flat169` restores every old look.
##   poster backs   yard_kit.poster(): the back and legs of a poster board were near-black full metal (nothing for it to reflect, so a
##                  pure black slab from behind, Container Row); now a lit, rough dark steel that takes the sun and shows its frame.
##   (more items are added below as they are done)
static var off: bool = OS.get_cmdline_user_args().has("--no-flat169")
