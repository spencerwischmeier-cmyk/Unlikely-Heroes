# Audio mix (mix53, 2026-12-05)

Measured with `python3 art/mix53_measure.py out.csv` (ffmpeg loudnorm, integrated LUFS and true peak, 1,074 files:
33 music, 474 sfx, 567 voice). Mix code: `godot/scripts/mix53.gd` (hooks in snd.gd). Off switch: `--no-mix53`.

## Levels by category (file level, LUFS integrated)
| category | n | median | p10..p90 | max true peak |
|---|---|---|---|---|
| music area / calm | 7 / 7 | -15.6 / -16.1 | within 0.1 | -1.6 |
| music combat / boss | 3 / 3 | -14.6 / -14.7 | within 0.1 | -2.4 |
| music cutscene cues | 5 | -16.1 | -16.2..-14.5 | -1.1 |
| stings | 5 | -17.1 | -17.5..-16.1 | -2.7 |
| voice Dodger | 122 | -17.5 | -18.3..-16.7 | -0.3 |
| voice Vesk | 37 | -18.7 | -19.9..-17.5 | -1.0 |
| voice Chief / Gizmart / Mabbet | 12/15/9 | -16.6 / -16.4 / -17.5 | | -0.1 |
| voice cutscene (cs_*) | 43 | -16.9 | -18.9..-16.0 | +0.3 |
| voice other (story, areas, yard, sky) | 271 | -17.4 | -19..-16.4 | -0.4 |
| voice crowd panic barks | 58 | was -15.5, now about -17 | | 0.1 |
| combat SFX | 145 | -17.0 | -22.1..-12.5 | +4.3 (bosses' roars) |
| hero movement SFX | 65 | -20.2 | -30.2..-14.6 | +0.4 |
| ambience beds and spots | 30 | -20.4 | -22.8..-20.0 | -1.2 |
| panic sirens / horns | 18 | -15.0 | -23.8..-5.4 | +4.0 |
| UI | 4 | -18.7 | | -0.8 |

Outliers: crowd panic barks panic_frog_3/5/6, bird_2/6, goat_6, mole_6 (-9..-13 LUFS, 4-8 dB over the cast and
their own set): re-levelled to -16 (mono, vorbis q5, soft limiter, as the other generators). Hot loud SFX
(crane roar -3, Grudd steam -4, siren klaxon -5, skycar honks -5..-7, yard siren -4) are already trimmed in code
(snd.gd FILE_TRIM, per-caller db) and are 3D / distant. Quiet files (impact_stone/wood -28, step_concrete -31,
docks_birds -42, terrace_chimes -33) are layered or heavily trimmed up in code (STEP_TRIM etc.): left alone.
Music is already within 2.5 dB over all 33 files; only the generic `cutscene` bed (-14.5, trimmed -1.5) and `shop`
(-17.1, +1) were off.

## Targets (what plays on top of what)
Dialogue loudest and clearest (cast about -17.5 LUFS plus the Voice bus compressor +2.5 dB makeup); music about 6 dB
under it in play (music_db -6 on -15.5 files = about -21.5) and dipping 4 dB under a bark, 6.5 dB under a cutscene
line; combat SFX peak around the voice but short; ambience -7 under that (beds about -27) and dipping hardest.

## Bus structure (default_bus_layout.tres, set up again in Snd._setup_buses)
Master (hard limiter, ceiling -0.8 dB, +2.5 pre-gain) <- Music (amp, low-pass) / SFX (amp + glue compressor -14 dB
2.5:1) / Voice (high-pass 95, compressor -20 dB 3:1 +2.5). SFX <- Amb (amp), World (amp + reverb, 3D one-shots).
Existing: voice ducks Music 4 dB (6.5 in a cutscene), SFX 2.5, Amb 3.5; stings duck music; explosions "impact" dip
the music; MAX_INST caps copies of a sound (blaster 3, bolt_hit 3, steps 2 ...), pools of 20 2D / 32 3D, bark gaps.
Added by mix53:
- Under a line SFX/World dip 1 dB more in play and 3 dB more in a cutscene; Amb (beds, sirens, crowd walla) 3 dB
  and 5 dB more. Sirens (panic.gd, bus Amb) and crowd beds no longer compete with voices.
- Burst sidechain: music dips up to 2.5 dB when the SFX bus peaks over -9 dBFS (attack 30 dB/s, release 2.5 dB/s),
  not while a line plays. Keeps fight bursts and combat music from stacking into the limiter.
- Per-track music trims (MUSIC_TRIM), master limiter ensured.
Sirens and panic music: panic themes are the same level as the calm ones (-15.5), so with the Amb dip the voices
stay on top. Cutscenes: input_locked lines use the deeper duck; cutscene music cues sit at -16.

## Verified in context
See the table the report gives (headless `--audio-mix=` capture of the Master bus: plaza stroll, 3 bots fight with
blaster bursts and a big explosion, a dock_intro voice line; before vs after).

## For new ambience (snd50 emitters)
2D beds: bus `Amb`, volume_db about -8 (file at -20 LUFS gives about -28 LUFS), fade by distance. Spot one-shots:
`Amb` at about -12, or 3D on `World` at -6..-12 (world gets the area reverb). Props with action sounds: `World`,
-6..-12, one copy at a time (cap via Snd.MAX_INST prefix). Anything routed on Master, SFX or World is already
moved by audio_director (Master 3D -> World, Master 2D -> Amb/Voice), but set the bus yourself. Do not duck them
yourself: Amb dips under dialogue automatically.

## mix63 (2026-12-06): re-balance after snd50 ambience and lines61 dialogue
Files: all s50_* (16, -21..-27 LUFS) and l61_* (96, median -18.5, p10..p90 -19.4..-17.8) already sit on their category targets; nothing re-levelled.
In context (`--mix63-cap=<moment>=out.wav`, systems/mix63_capture.gd, headless Master recording, seed fixed, Voice-muted twin run
gives the bed under each line) the problem was stacking: panic sirens, crowd walla, area beds, snd50 emitters and prop loops
added to a non-music floor near -17 LUFS (the cast speaks at -17.5), so lines cleared it by only 2.5 dB. `scripts/mix63.gd`
(hooked from mix53.gd, `--no-mix63` off): Amb bus -9 dB, World bus -6 dB, 3 dB more dip of each under a line in play, SFX 2.5 dB
more under a line (was 1.0), master limiter ceiling -1.0 dB. (The SFX bus compressor flattens trims, so about -7 dB of trim bought -3 dB.)
| moment | before I / LRA / TP | after I / LRA / TP | dialogue over bed before -> after |
|---|---|---|---|
| plaza stroll | -16.9 / 3.0 / -0.7 | -18.0 / 2.6 / -3.0 | |
| densest crowd bed | -17.2 / 2.1 / -3.5 | -19.7 / 2.1 / -3.1 | |
| market stroll + line | -15.7 / 2.9 / -0.7 | -18.3 / 1.9 / -4.0 | +2.7 -> +4.4 dB |
| docks stroll + line | -15.7 / 1.7 / -0.7 | -17.4 / 2.5 / -3.5 | +2.5 -> +4.8 |
| fight (bursts, blasts) + line | -16.2 / 3.2 / -2.9 | -17.9 / 2.9 / -3.1 | +2.7 -> +4.0 |
| idle banter over ambience | -16.2 / 2.0 / -2.0 | -18.6 / 3.6 / -2.2 | +2.0..+5.0 -> +4.2..+5.7 |
| cutscene line over music | -18.3 / 1.6 / -1.6 | -19.6 / 1.2 / -1.6 | +4.0 -> +6.3 |
Single runs vary about 2 dB with the random one-shots. Peaks all under the ceiling.
Update 2026-12-06 (Spencer listened: the -9 dB bed lost the panic): Amb trim back to 0 dB, World -3 dB, deeper dips under a line in play (Amb +6, World +4 dB). Plaza stroll capture -17.1 LUFS (pre-mix63 -16.6, mix63 -18.0..-18.7).
