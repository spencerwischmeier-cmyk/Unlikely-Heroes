extends RefCounted
## o611 (2026-12-22): small scripts that ran for the whole Crane Bot fight, cut without changing what they do. Found with the
## per-node profiler and timed line by line (report: /mnt/project-files/manager/o611/). `--no-o611` turns every cut off;
## `--o611-check` works out the old answer next to the new one (printed with o610's: "[o610-check] N checks, M differences").
##   PADS    roam496: roam495's script was looked up by its path every tick until the City Runs open, which is after the level.
##   FINDS   collect324: only the washers and pages near Vesk are swept against his path each tick.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o611")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--o611-check")
