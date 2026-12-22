extends RefCounted
## mem616 (2026-12-22): memory that a normal game kept for nothing. `--no-mem616` = the old way for the parts marked (*).
##   dev scripts   o614 (load614.gd) stopped loading most test, probe and logger scripts in a plain launch, to start faster;
##                 mem616 does the ones it left. Each cost 5-10 times its file in memory for the whole session. New code: load()
##                 a dev script inside the check for its flag, never preload() it.
##   ping273 (*)   the Ping's route search kept 6 MB of working arrays between searches.
##   clip231 (*)   the crowd grid's pass held a collision copy of every mesh near the crowd at once, about 150 MB for the first
##                 two minutes; phone495's tiles (40 m at a time) now do it on PC too.
##   zfight240, look47 and mast cables (*)   lists and mesh makers that only the build reads.
## `--mem616-census=<s>` shows what script variables hold (mem616_census.gd).
static var ON := not OS.get_cmdline_user_args().has("--no-mem616")
