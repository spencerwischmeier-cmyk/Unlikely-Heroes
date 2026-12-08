extends RefCounted
## seat109: floating / sunk props audit + settle pass (late file). Live part in scripts/level/seat109/seat109_scan.gd.
##   --no-seat109     leave out the settle pass
##   --seat109-scan   print floating / sunk props grouped by builder script (before and after the settle), then quit
const S := preload("res://scripts/level/seat109/seat109_scan.gd")

static func build(L) -> void:
	S.install(L)
