extends Node
## music496: the music around the 12-21 story and fight moments (`--no-music496`; PC only). Existing tracks only.
##   skirmish  a couple of bots on the way somewhere (route skirmishes, leftovers, a guard) used to swap the area theme for a
##             fight theme that was gone again in seconds. The alert sting still plays and the area theme comes up to its full
##             mix and level; the fight theme only comes in once it has lasted SKIRMISH_S s with 2+ bots still up (LAST_S s with one:
##             it's nearly over), or 4+ bots are near. Story fights
##             and set pieces start their theme at once, as before.
##   beat      while a story beat is being talked through (the plaza notice, the OUTBOUND crates before the gate fight...) the
##             area theme isn't swapped for the next area's (BEAT_CAP s at most), and it plays without its drums. Both last BEAT_TAIL s
##             past the last word: the fight usually starts then, and the next area's theme would get a second or two.
##   sting     the victory jingle (the Crane Bot's fall, SKYHARBOR COMPLETE in free roam) is a tune of its own in the effects
##             mix: the music dips under it as it does under the other stings.
## Hooks (one line each): music239.gd pick (hold), music495.gd _want (mix).

const Device := preload("res://scripts/device.gd")
const M495 := preload("res://scripts/level/music495/music495.gd")
const SKIRMISH_S := 8.0
const LAST_S := 20.0
const BIG := 4
const BEAT_CAP := 40.0
const BEAT_TAIL := 10.0
const JINGLE := "victory_sting"
const JINGLE_DUCK := 8.0

static var ON := not OS.get_cmdline_user_args().has("--no-music496")
static var inst: Node = null

var fight_t := 0.0          # s this fight has lasted
var held := false           # and its theme has been held back all along
var beat_t := 0.0           # s this beat has been talked through (0 = none on)
var tail := 0.0             # s left of the hold after it
var last := ""              # the fight theme before this fight (music495's rotation)
var jingle := -9.0
var beats: Node = null
var pieces: Node = null

static func usable() -> bool:
	return ON and not Device.phone()

static func _up() -> bool:
	return inst != null and is_instance_valid(inst)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	inst = self
	jingle = float(Snd.last.get(JINGLE, -9.0))

func _exit_tree() -> void:
	if inst == self: inst = null

## music239.pick: true = the playing theme stays for now
static func hold(d: Node, cur: String, t: String) -> bool:
	if not _up() or not cur.begins_with("area_"): return false
	if t.begins_with("combat_"): return inst.held and inst._small(d)
	return t.begins_with("area_") and t.trim_suffix("_calm") != cur.trim_suffix("_calm") and inst.beat_t > 0.0 and inst.beat_t < BEAT_CAP

## music495._want: the mix an area theme should be in right now ("" = no opinion)
static func mix() -> String:
	if not _up(): return ""
	if inst.held and Snd.director != null and Snd.director.combat: return "F"
	return "M" if inst.beat_t > 0.0 else ""

func _small(d: Node) -> bool:
	var st = Game.story
	if st == null or bool(st.get("active")): return false
	if pieces == null or not is_instance_valid(pieces): pieces = Game.main.get_node_or_null("Setpieces") if Game.main else null
	if pieces != null and pieces.has_method("running") and pieces.running(): return false
	return int(d._bots_near(Game.player.global_position)) < BIG

func _long(d: Node) -> bool:
	return fight_t > SKIRMISH_S and (fight_t > LAST_S or int(d._bots_near(Game.player.global_position)) >= 2)

func _process(dt: float) -> void:
	var d = Snd.director
	if d == null or not is_instance_valid(d) or Game.player == null or not is_instance_valid(Game.player): return
	if not d.combat:
		if held and fight_t > 0.0: M495.last = last; M495.fight = last     # its theme was never heard
		fight_t = 0.0; held = true; last = M495.last
	else:
		fight_t += dt
		if held and (_long(d) or not Snd.track.begins_with("area_") or not _small(d)): held = false
	if beats == null or not is_instance_valid(beats): beats = Game.main.get_node_or_null("StoryBeats") if Game.main else null
	tail = BEAT_TAIL if beats != null and beats.get("busy") == true else tail - dt
	beat_t = beat_t + dt if tail > 0.0 and not d.combat else 0.0
	var j := float(Snd.last.get(JINGLE, -9.0))
	if j != jingle:
		jingle = j
		if Snd.stream(JINGLE) != null: Snd.sting_t = maxf(Snd.sting_t, Snd.stream(JINGLE).get_length() - 0.8); Snd.sting_depth = JINGLE_DUCK
