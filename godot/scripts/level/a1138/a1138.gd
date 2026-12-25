extends RefCounted
## a1138 (`--no-a1138` = off, PC only): more room for Dodger and Vesk in fights. duck284 takes music, then effects, down under a cast line
## until the line stands TARGET dB over them, but its caps (music 6 dB, effects 3) were set on 2026-12-11. In a big fight today the full
## theme needs more: it ran at the cap for whole lines, and 3 in 10 lines of a Crew Chief fight stood less than 3 dB over the mix.
## Same rule and same speeds, only higher caps. Lines that already stand clear get no deeper dip.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-a1138") and Device.tier() == "pc"
const MUSIC := 11.0
const SFX := 5.0
