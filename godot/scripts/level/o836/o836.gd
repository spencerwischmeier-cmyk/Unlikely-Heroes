extends RefCounted
## o836 (2026-12-23, `--no-o836` = off): two of the costliest always-on scripts on the join of the 12-23 night, for less
## (ranking, timings and what was tried without gain: /mnt/project-files/manager/o836/report.md). The picture is unchanged.
##   far airships   craft452 places 19 of them every physics tick (lane, roofs below, lean, heading). Those that are outside
##                  the picture, shadow included, take turns now, one every 3rd tick; each is back in place in the tick it can
##                  be seen, with the heading it would have had (group836.gd).
##   life107        asked every one of its ~110 people every 4th to 7th frame whether they had come into its reach. It asks
##                  again after the shortest time they could take to get there, 0.3 s at most.
## `--o836-check` runs the old sums beside the new ones and prints the differences every 10 s.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o836")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--o836-check")

# ------------------------------------------------------------------ life107
const RUN := 50.0          # m/s Vesk and a person may close in on each other (a fall and a sprint)
const LONGEST := 0.3       # s (someone who comes back into the level elsewhere is noticed by then)

## the clock time at which someone `gap` m outside life107's reach has to be looked at again
static func again(t: float, gap: float) -> float:
	return t + minf(gap / RUN, LONGEST)
