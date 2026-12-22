extends RefCounted
## text496: wording pass over the words the 2026-12-21 pieces added (`--no-text496` = the words they shipped with).
## Same house rules as text495.gd. Two more: a card's second line is a sentence, not capitals; a key is only named in a
## form pad496 / pad497 draw as a picture ("Press X", "Hold X", "X: ...").

static var on := not OS.get_cmdline_user_args().has("--no-text496")

static func v(new: String, old: String) -> String:
	return new if on else old

## "1 sprocket", "680 sprockets"
static func nuts(n: int) -> String:
	return "%d sprocket%s" % [n, "" if n == 1 and on else "s"]

## "1 more sprocket", "680 more sprockets"
static func more(n: int) -> String:
	return "%d more sprocket%s" % [n, "" if n == 1 and on else "s"]

## "Dock Plaza is", "Cargo Docks are"
static func is_are(place: String) -> String:
	return "are" if on and place in ["Cargo Docks", "Roof Gardens"] else "is"

# ---------------------------------------------------------------- jobs495
## where the last snoop cam hangs, by landmark (jobs495.gd CAM_WHERE has compass words; same order)
const CAMS := ["Roof by the Lantern Bridge", "Bank roof", "Lantern Bridge gate", "Freight Gangway truss", "Plaza viaduct", "Freight Approach"]

## the second line of a job's result: how far off gold, the long form first
static func off_gold(sub: String, off: float) -> Array:
	var s := "%s%s%.1f s off gold" % [sub, " " if sub.ends_with("!") else ", ", off]
	return [s + " and its washer", s]
