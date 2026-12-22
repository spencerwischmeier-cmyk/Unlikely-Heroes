extends Object
## save497 (2026-12-22): old saves and the keys added since 12-21 (city_runs, laid, roam495_pa, the side jobs' splits).
## A save from before today simply has none of them, and loads as it did (save497_test.gd, `--save497-test`, plays real ones).
## A save where one of them is there but not as this build writes it (cut short and mended by hand, or made by a build in
## between) stopped the City Runs, the free-roam speakers or a job's card with an error: save207.mend puts those right here.
## What can still be read is kept. `--no-save497` turns it off.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-save497")

static func mend(d: Dictionary) -> void:
	if not ON: return
	if d.has("city_runs"):
		if not d.city_runs is Dictionary: d.erase("city_runs")
		else: for id in d.city_runs.keys(): if not _record(d.city_runs[id]) or float(d.city_runs[id].get("best", 0.0)) <= 0.0: d.city_runs.erase(id)
	if d.get("side_jobs") is Dictionary:
		for id in d.side_jobs: if d.side_jobs[id] is Dictionary: _record(d.side_jobs[id])
	if d.has("laid"):
		if d.laid is Array: d["laid"] = d.laid.filter(func(k): return k is String)
		else: d.erase("laid")
	if d.has("roam495_pa") and not _num(d.roam495_pa): d.erase("roam495_pa")

static func _num(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))

## { best, splits }: each one that isn't a time (or a list of them) goes. false: not a record at all
static func _record(r: Variant) -> bool:
	if not r is Dictionary: return false
	if r.has("best") and not _num(r.best): r.erase("best")
	if r.has("splits") and not (r.splits is Array and r.splits.all(_num)): r.erase("splits")
	return true
