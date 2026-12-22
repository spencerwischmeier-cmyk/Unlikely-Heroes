extends Node
## Web build: music, ambience, voice lines and long loops play as streams instead of Web Audio "samples".
##
## On the web Godot plays every sound as a sample by default: the first play of a stream decodes all of
## it to float32 stereo inside the wasm heap and hands that to a Web Audio buffer that stays for the rest
## of the session (and each play, or resume after a pause, copies it again). That is fine for short
## effects but a music track is 1.5-2.5 minutes: ~35-50 MB of wasm heap at once (wasm memory never
## shrinks, so the title theme alone grew the phone heap by a step) and as much again in the page for
## every track, area theme and voice line ever played. As streams they decode a little at a time in
## Godot's own mixer (and the bus effects, such as the music duck, work as they do on PC).
## Streamed: players on the Music, Amb and Voice buses, and any player whose sound is LONG seconds or
## more when it joins the tree (area ambience emitters, long loops). Short effects stay samples: lowest
## latency, and they keep playing through a long frame.
## `--no-web-stream-audio` keeps the engine default (everything a sample).
## phone498: LONG was 8 s. A first play needs about 0.7 MB of wasm heap for each second of the sound while it is
## decoded, so a 7 s take-off or an 11 s PA line first heard late in a fight pushed the peak up by 4 MB. The 45 sounds of
## 4-8 s are beds, engines, sirens and jingles, so they stream too, and so do two kinds that got past the rule:
## players that join the tree with no sound yet (panic PA, citizen barks, take-offs: one voice or machine each)
## and long sounds from Snd's shared pools (set at each play). Shots, hits and steps are still samples.
## `--no-phone498` puts it all back.

const BUSES := [&"Music", &"Amb", &"Voice"]
static var ON498: bool = not OS.get_cmdline_user_args().has("--no-phone498")
static var LONG: float = 4.0 if ON498 else 8.0
static var CHECK: bool = OS.get_cmdline_user_args().has("--phone498-check")   # dev: runs the web path anywhere and names each long sound still played whole
static var POOLS: bool = ON498 and (OS.has_feature("web") or CHECK) and not OS.get_cmdline_user_args().has("--no-web-stream-audio")
var _seen := {}      # check: "sound @ player path" -> true

func _ready() -> void:
	set_process(CHECK)
	if not (OS.has_feature("web") or CHECK) or OS.get_cmdline_user_args().has("--no-web-stream-audio"): return
	get_tree().node_added.connect(_on_node_added)
	for n in get_tree().root.find_children("*", "AudioStreamPlayer", true, false): _late(n)
	for n in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): _late(n)

func _on_node_added(n: Node) -> void:
	if not (n is AudioStreamPlayer or n is AudioStreamPlayer3D): return
	_apply(n)               # players made for these buses or sounds (Snd's music and voice, the director's beds)
	_late.call_deferred(n)  # players the director routes from Master to Amb/Voice a moment later

func _late(n) -> void:
	if not is_instance_valid(n): return
	if ON498 and n.stream == null and n.playback_type != AudioServer.PLAYBACK_TYPE_STREAM and not Snd.is_ancestor_of(n):
		if CHECK: print("[phone498] no sound yet: ", n.get_path(), " bus ", n.bus)
		n.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		return
	_apply(n)

## Snd's shared pool players, just before each play
static func pool_play(p: Node) -> void:
	p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM if p.stream != null and p.stream.get_length() >= LONG else AudioServer.PLAYBACK_TYPE_DEFAULT

func _apply(n: Node) -> void:
	if not is_instance_valid(n) or n.playback_type == AudioServer.PLAYBACK_TYPE_STREAM: return
	var s: AudioStream = n.stream
	if not (BUSES.has(n.bus) or (s != null and s.get_length() >= LONG)): return
	var was: bool = n.playing
	var at: float = n.get_playback_position() if was else 0.0
	n.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	if was: n.play(at)   # the type applies from the next play

func _process(_d: float) -> void:   # only with --phone498-check
	for c in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for n in get_tree().root.find_children("*", c, true, false):
			if n.playback_type == AudioServer.PLAYBACK_TYPE_STREAM or not n.playing or n.stream == null or n.stream.get_length() < LONG: continue
			var k := "%s %.1f s @ %s bus %s" % [n.stream.resource_path.get_file(), n.stream.get_length(), n.get_path(), n.bus]
			if not _seen.has(k): _seen[k] = true; print("[phone498] whole: ", k)
