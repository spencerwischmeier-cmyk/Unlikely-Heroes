extends RefCounted
## o954 (PC only, `--no-o954` = off, no credits): far versions for the bought models that stood in full at any distance.
## The import had made one lighter version for most of them, but it reckons that version so far off that the engine would take it from
## 390 m to 4.6 km on: their texture is cut into thousands of islands and the import may not break one up. o893's way (its bake, its loader)
## gives each two versions inside the model's own mesh, in place of the import's; the near version keeps its triangles, normals and textures.
## Bake again: `godot --headless --path . -s res://scripts/level/o893/o893_bake.gd -- --only=<model>`. Report: /mnt/project-files/manager/o954/report.md
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o954")
## model -> faces of the two versions: how many the shape gets, and how many more go into cutting faces along painted stripes and seams
const WANT := { "docks/airship": [2600, 900], "docks/island": [3800, 1300], "docks/freighter": [2800, 1000], "docks/jib_crane": [3500, 1200],
	"yard/smelter": [3600, 1200], "docks/crates": [1300, 450], "docks/forklift": [2600, 1300], "docks/floodlight": [2000, 700],
	"terrace/tea_house": [4000, 1500], "docks/pipes": [2300, 900], "plaza/fountain": [4000, 1500], "docks/fuel_tanks": [2000, 700] }
const PAINT := { "docks/airship": [2200, 1300], "docks/freighter": [2200, 1300], "docks/fuel_tanks": [1000, 800], "docks/crates": [600, 400] }
const PAINT_ELSE := [900, 500]
## model -> how far off each may be, in the model's own units: the engine takes it once that is under a pixel
const OFF := { "docks/airship": [0.030, 0.062], "docks/island": [0.011, 0.034], "docks/freighter": [0.010, 0.027], "docks/jib_crane": [0.012, 0.030],
	"yard/smelter": [0.011, 0.030], "docks/crates": [0.018, 0.065], "docks/forklift": [0.030, 0.080], "docks/floodlight": [0.007, 0.014],
	"terrace/tea_house": [0.026, 0.070], "docks/pipes": [0.021, 0.048], "plaza/fountain": [0.016, 0.050], "docks/fuel_tanks": [0.014, 0.040] }
