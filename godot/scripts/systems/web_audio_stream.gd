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

const BUSES := [&"Music", &"Amb", &"Voice"]
const LONG := 8.0

func _ready() -> void:
	if not OS.has_feature("web") or OS.get_cmdline_user_args().has("--no-web-stream-audio"): return
	get_tree().node_added.connect(_on_node_added)
	for n in get_tree().root.find_children("*", "AudioStreamPlayer", true, false): _apply(n)
	for n in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): _apply(n)

func _on_node_added(n: Node) -> void:
	if not (n is AudioStreamPlayer or n is AudioStreamPlayer3D): return
	_apply(n)               # players made for these buses or sounds (Snd's music and voice, the director's beds)
	_apply.call_deferred(n) # players the director routes from Master to Amb/Voice a moment later

func _apply(n: Node) -> void:
	if not is_instance_valid(n) or n.playback_type == AudioServer.PLAYBACK_TYPE_STREAM: return
	var s: AudioStream = n.stream
	if not (BUSES.has(n.bus) or (s != null and s.get_length() >= LONG)): return
	var was: bool = n.playing
	var at: float = n.get_playback_position() if was else 0.0
	n.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	if was: n.play(at)   # the type applies from the next play
