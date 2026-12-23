extends RefCounted
## f792 (`--no-f792` = as before): what Vesk bought at Gizmart is there again after Continue. Found by buying the shelf empty and leaving in
## every way (f792_test.gd). Three things went missing:
##   statue   the Bronze Vesk was put up 1 s after the level was built. That is while the title waits, before Continue has read the save, so
##            it was gone for good after the first Quit to Title (fixit_fund.gd).
##   bench    a save from the old flat bench can own parts on two paths. Paying the closed one back ran 0.5 s after the build, on the title's
##            blank data, so it never happened (tuneup.gd).
##   level    a weapon's level-up saves the game, but before its own XP was put in the data: closing the game right after lost it (combat.gd).
## The first two now run when the save is read (menus.gd calls reload_from_save()).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f792")
