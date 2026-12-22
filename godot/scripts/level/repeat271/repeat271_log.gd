extends Node
## repeat271 dev logger (`--repeat271-log[=out.tsv]`): everything a player hears or sees that could come round
## too often, one row each, with the game clock and where it happened, for ../art-style parsing in the report
## (/mnt/project-files/manager/repeat271/repeat271_report.py). Rows (tab separated):
##   t  kind  key  variant  x  z  zone  extra
##   voice   a cast line started (Snd.line_started): key = line set (id without its number), variant = line id
##   sfx     a one-shot started on any non-voice, non-music player (Snd's pools and every area's own players):
##           key = the sound's name (Snd meta "n", else the file), variant = the file actually played,
##           extra = how many variants that name has in Snd (0 = not a Snd group)
##   toast   a card came up in the HUD toast column (tips, hints, pickups): key = title, extra = sub line
##   banner  the big centre banner; prompt: the HUD's interaction prompt text
##   dodger  one of Dodger's body beats (Dodger.reacted): key = beat
##   anim    a canned clip started on a person/bot near the camera (wave, hop, shout, cheer, cower...): key = clip
##   sync    3+ people in view playing the same canned clip within SYNC_S of each other: key = clip, extra = count
## Positions are where the sound / clip was (3D) or Vesk (everything else). Light on purpose: one scan of the
## tree for players every 2 s, an anim pass every 0.25 s over the people within 35 m of the camera.

const CANNED := ["wave", "hop", "shout", "cheer", "cower", "flinch", "point", "duck", "clap", "jump", "dance", "celebrate"]
const SYNC_S := 0.12
const NEAR := 35.0
var out := ""
var rows: PackedStringArray = []
var t := 0.0
var _players: Array = []
var _scan_t := 99.0
var _seen := {}        # player id -> [stream rid, pos]
var _toasts := {}      # card id -> true
var _banner := ""
var _prompt := ""
var _anims: Array = []
var _anim_scan := 99.0
var _anim_t := 0.0
var _anim_clip := {}   # ap id -> clip
## small490: `--repeat271-seen` logs only the clip starts the logger saw happen: a person who was not in range (or not
## shown) at the last pass is taken in silently, so a camera that jumps or runs into a crowd doesn't log everyone's
## clip at once as a start together (health487's "3+ start the same clip together" at roam hops and zone arrivals)
var _seen_only := OS.get_cmdline_user_args().has("--repeat271-seen")
var _in_range := {}    # ap id -> true: in range at the last pass
var _in_now := {}
var _sync_last := {}   # clip -> t of last sync row
var _dodger_hooked := false
var _flush_t := 0.0
## `--repeat271-roam=<s>`: free roam after the level (live after the outro, or a Continue of a finished save): Vesk is
## put in each area in turn for AREA_S seconds, hopping to a new floor spot every HOP_S (walking past people), then the
## run quits after <s> seconds of roam.
const AREAS := ["junkyard", "plaza", "docks", "terrace", "gardens", "mast", "yard"]
const AREA_S := 60.0
const HOP_S := 8.0
var roam_s := 0.0
var _roam0 := -1.0
var _hop := 0.0
var _hop_i := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	out = "user://repeat271.tsv"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--repeat271-log="): out = a.substr(16)
		if a.begins_with("--repeat271-roam="): roam_s = float(a.substr(17))
	if OS.get_cmdline_user_args().has("--repeat271-make"): _make.call_deferred(); return
	Snd.line_started.connect(_on_line)
	if roam_s > 0.0:
		Game.cutscene_finished.connect(func(id): if id == "outro": _roam0 = t + 3.0)
		Game.progress_restored.connect(func(_z): if Game.is_complete("yard"): _roam0 = t + 3.0)
		Game.level_complete.connect(func(_id): if OS.get_cmdline_user_args().has("--no-cutscenes"): _roam0 = t + 8.0)
	rows.append("t\tkind\tkey\tvariant\tx\tz\tzone\textra")

## `--repeat271-make` (with --save=X): writes a finished save for `--auto-continue --save=X --repeat271-roam=<s>`, and quits
func _make() -> void:
	await get_tree().create_timer(3.0).timeout
	for z in Game.level.zones: Game.complete(z.id)
	for k in ["hint:dodger_ping", "seen:roller"]: Game.data.collected[k] = true
	Game.save(); print("[repeat271] finished save written"); get_tree().quit()

func _zone() -> String:
	var st = Game.story
	if st == null or not is_instance_valid(st): return "-"
	var i := int(st.get("index"))
	if i < 0 or i >= st.zones.size(): return "-"
	return str(st.zones[i].id)

func _vesk() -> Vector3:
	return Game.player.global_position if Game.player != null and is_instance_valid(Game.player) else Vector3.ZERO

func _row(kind: String, key: String, variant: String, p: Vector3, extra := "") -> void:
	rows.append("%.2f\t%s\t%s\t%s\t%.1f\t%.1f\t%s\t%s" % [t, kind, key.replace("\t", " ").replace("\n", " "),
		variant.replace("\t", " ").replace("\n", " "), p.x, p.z, _zone(), extra.replace("\t", " ").replace("\n", " ")])

func _on_line(id: String, speaker: String, text: String) -> void:
	var re := RegEx.create_from_string("_\\d+$")
	var v := id if Snd.has_voice(id) else "%s|%s" % [id, text.left(60)]    # an unvoiced subtitle: its text tells it apart
	_row("voice", re.sub(id, ""), v, _vesk(), speaker)

func _process(dt: float) -> void:
	if get_tree().paused: return
	t += dt
	_sfx(dt)
	_hud()
	_hook_dodger()
	_anim(dt)
	_roam(dt)
	_looks(dt)
	_flush_t += dt
	if _flush_t > 30.0: _flush_t = 0.0; _write()

var _wav := OS.get_cmdline_user_args().has("--repeat271-wav")
func _sfx(dt: float) -> void:
	_scan_t += dt
	if _scan_t > 2.0:
		_scan_t = 0.0
		_players.clear()
		for n in get_tree().root.find_children("*", "AudioStreamPlayer", true, false): _players.append(n)
		for n in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): _players.append(n)
	for p in _players:
		if not is_instance_valid(p): continue
		var bus := String(p.bus)
		if bus == "Voice" or bus == "Music": continue
		if not p.playing or p.stream == null: continue
		var s: AudioStream = p.stream
		if s is AudioStreamWAV and not _wav: continue      # (mix491: `--repeat271-wav` counts them: sndpcm412 turns some one-shots, mast_relay_click among them, into WAV)
		var id: int = p.get_instance_id()
		var pos: float = p.get_playback_position()
		var prev = _seen.get(id)
		var fresh: bool = prev == null or prev[0] != s.get_instance_id() or pos + 0.05 < float(prev[1])
		_seen[id] = [s.get_instance_id(), pos]
		if not fresh: continue
		if prev == null and pos > 0.3: continue           # was already going when we first saw it
		if s.get("loop") == true: continue                 # beds and held loops
		var file := s.resource_path.get_file().get_basename()
		if file == "": file = s.resource_name.get_basename()   # pop493: prophitch408's decoded WAV has no path, only its file's name (every variant read as the same "")
		var key := str(p.get_meta("n", "")) if p.has_meta("n") else ""
		if key == "":
			var re := RegEx.create_from_string("_\\d+$")
			key = re.sub(file, "")
		var nv: int = (Snd.groups.get(key, []) as Array).size() if "groups" in Snd else 0
		var at: Vector3 = p.global_position if p is AudioStreamPlayer3D else _vesk()
		var cam := get_viewport().get_camera_3d()
		var dist := -1.0
		if p is AudioStreamPlayer3D and cam != null:
			dist = at.distance_to(cam.global_position)
			if p.max_distance > 0.0 and dist > p.max_distance: continue      # out of earshot
		_row("sfx", key, file, at, "%d|%.0f|%s" % [nv, dist, bus])

func _hud() -> void:
	var h = Game.hud
	if h == null or not is_instance_valid(h): return
	var box = h.get("toast_box")
	if box != null:
		for c in box.get_children():
			var id: int = c.get_instance_id()
			if _toasts.has(id): continue
			_toasts[id] = true
			var d: Dictionary = c.get_meta("d", {})
			_row("toast", str(d.get("title", "")), "", _vesk(), str(d.get("sub", "")))
	var b := str(h.get("banner_title"))
	if b != _banner:
		_banner = b
		if b != "" and float(h.get("banner_t")) > 0.0: _row("banner", b, "", _vesk(), str(h.get("banner_sub")))
	var pr := str(h.get("ext_prompt"))
	if pr != _prompt:
		_prompt = pr
		if pr != "": _row("prompt", pr, "", _vesk())

func _hook_dodger() -> void:
	if _dodger_hooked or Game.main == null: return
	var dg: Node = Game.main.get_node_or_null("Dodger")
	if dg == null or not dg.has_signal("reacted"): return
	_dodger_hooked = true
	dg.reacted.connect(func(k, at): _row("dodger", str(k), "", at))

func _anim(dt: float) -> void:
	_anim_scan += dt
	_anim_t += dt
	if _anim_scan > 6.0:
		_anim_scan = 0.0
		_anims = get_tree().root.find_children("*", "AnimationPlayer", true, false)
	if _anim_t < 0.25: return
	_anim_t = 0.0
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var cp := cam.global_position
	var by_clip := {}
	_in_now = {}
	for ap in _anims:
		if not is_instance_valid(ap) or not ap.is_inside_tree(): continue
		var host = ap.get_parent()
		if not (host is Node3D) or not host.is_visible_in_tree(): continue
		var hp: Vector3 = host.global_position
		if hp.distance_to(cp) > NEAR: continue
		var clip := String(ap.current_animation)
		var id: int = ap.get_instance_id()
		_in_now[id] = true
		if clip == "" or not ap.is_playing(): _anim_clip.erase(id); continue
		var base := clip.get_slice("/", clip.get_slice_count("/") - 1).to_lower()
		var canned := false
		for c in CANNED: if base.begins_with(c): canned = true
		if not canned: _anim_clip.erase(id); continue
		if _anim_clip.get(id, "") != clip:
			_anim_clip[id] = clip
			if not _seen_only or _in_range.has(id): _row("anim", base, host.name, hp, _owner_of(ap) if _owner_on else "")
		if not cam.is_position_in_frustum(hp): continue
		var ln: float = maxf(0.01, ap.current_animation_length)
		(by_clip.get_or_add(base, []) as Array).append([fposmod(ap.current_animation_position, ln), ln, hp, _owner_of(ap) if _owner_on else ""])
	_in_range = _in_now
	for clip in by_clip:
		var arr: Array = by_clip[clip]
		if arr.size() < 3: continue
		var best := 0
		var best_p := Vector3.ZERO
		var best_o := ""
		for a in arr:
			var n := 0
			var os_: Array = []
			for b in arr:
				var dd := absf(float(a[0]) - float(b[0]))
				dd = minf(dd, float(a[1]) - dd)
				if dd <= SYNC_S: n += 1; os_.append(b[3])
			if n > best: best = n; best_p = a[2]; best_o = ",".join(os_)
		if best >= 3 and t - float(_sync_last.get(clip, -99.0)) > 3.0:
			_sync_last[clip] = t
			_row("sync", clip, best_o, best_p, "%d of %d" % [best, arr.size()])

## (left492, `--repeat271-owner`) an anim row's last column names the script that owns the person (the first
## ancestor with one), to tell the panic crowd from the life passes
var _owner_on := OS.get_cmdline_user_args().has("--repeat271-owner")
func _owner_of(n: Node) -> String:
	var p := n.get_parent()
	while p != null:
		if p.get_script() != null and not String(p.get_script().resource_path).get_file().begins_with("cit"): return String(p.get_script().resource_path).get_file().get_basename()
		p = p.get_parent()
	return "?"

func _roam(dt: float) -> void:
	if _roam0 < 0.0 or t < _roam0 or Game.player == null: return
	var rt := t - _roam0
	if rt > roam_s:
		_row("roam_end", "", "", _vesk()); _write(); get_tree().quit(); return
	_hop -= dt
	if _hop > 0.0: return
	_hop = HOP_S
	var area: String = AREAS[int(rt / AREA_S) % AREAS.size()]
	var z := {}
	for zz in Game.story.zones: if zz.id == area: z = zz
	if z.is_empty(): return
	var r: Rect2 = z.rect
	var y := float(z.get("y", 0.0))
	var ss := Game.main.get_world_3d().direct_space_state
	_hop_i += 1
	for k in 12:
		var a := (_hop_i * 2.4 + k * 1.3)
		var c := r.get_center() + Vector2(cos(a), sin(a)) * minf(r.size.x, r.size.y) * (0.15 + 0.07 * float((_hop_i + k) % 5))
		var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, y + 8.0, c.y), Vector3(c.x, y - 3.0, c.y)); q.collision_mask = 1
		var hit := ss.intersect_ray(q)
		if hit.is_empty() or hit.normal.y < 0.8: continue
		Game.player.global_position = hit.position + Vector3(0, 0.3, 0); Game.player.velocity = Vector3.ZERO
		_row("roam", area, "", _vesk())
		return

## citlook497: `look` rows, once a second while people are in view: how many are on screen (45 m, nothing solid between), how
## many have an exact double on screen (kind, outfit, what they wear) and how many have one within SIDE_M. extra = on
## screen|with a double|side by side|pairs, key = the look standing side by side. `_print_looks` sums them up on exit.
const LOOK_R := 45.0
const SIDE_M := 6.0
var _look_t := 0.0
var _look_sum := {}     # area -> [views, people, with a double, side by side, pairs side by side]
func _looks(dt: float) -> void:
	_look_t += dt
	if _look_t < 1.0 or (roam_s > 0.0 and (_roam0 < 0.0 or t < _roam0 + 2.0)): return
	_look_t = 0.0
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var sp := cam.get_world_3d().direct_space_state
	var seen: Array = []
	for ap in _anims:
		if not is_instance_valid(ap) or not ap.is_inside_tree(): continue
		var m := ap.get_parent() as Node3D
		if m == null or not m.is_visible_in_tree() or not m.scene_file_path.get_file().begins_with("cit_"): continue
		var p := m.global_position + Vector3(0, 1.1, 0)
		if p.distance_to(cam.global_position) > LOOK_R or not cam.is_position_in_frustum(p): continue
		if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, p, 1)).is_empty(): continue
		var w: Array = m.get_parent().get_meta("citlook495", [m.scene_file_path.get_file().get_basename(), 0, 0])
		seen.append(["%s:%d:%d" % w, p])
	if seen.size() < 2: return
	var tw := 0; var side := 0; var pairs := 0; var who := ""
	for i in seen.size():
		var a := false; var b := false
		for j in seen.size():
			if i == j or seen[i][0] != seen[j][0]: continue
			a = true
			if (seen[i][1] as Vector3).distance_to(seen[j][1]) < SIDE_M:
				b = true; who = seen[i][0]
				if j > i: pairs += 1
		tw += int(a); side += int(b)
	_row("look", who, "", _vesk(), "%d|%d|%d|%d" % [seen.size(), tw, side, pairs])
	var area: String = AREAS[int((t - _roam0) / AREA_S) % AREAS.size()] if roam_s > 0.0 else _zone()
	for k in [area, "ALL"]:
		var q: Array = _look_sum.get_or_add(k, [0, 0, 0, 0, 0])
		q[0] += 1; q[1] += seen.size(); q[2] += tw; q[3] += side; q[4] += pairs

func _print_looks() -> void:
	for k in _look_sum:
		var q: Array = _look_sum[k]
		print("[repeat271] looks %-9s views %4d, people %5.1f a view, with a double in view %4.1f%%, double within %d m %4.1f%%, pairs side by side %d" % [k, q[0], q[1] / float(q[0]), 100.0 * q[2] / q[1], int(SIDE_M), 100.0 * q[3] / q[1], q[4]])

func _write() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")

func _exit_tree() -> void:
	_write()
	_print_looks()
	print("[repeat271] %d rows -> %s" % [rows.size() - 1, out])
