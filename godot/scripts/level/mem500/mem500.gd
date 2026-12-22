extends RefCounted
## mem500 (2026-12-22): small memory leftovers. `--no-mem500` puts the old way back.
##   impactfx336   a mesh that covers many index cells shares one entry between them (it made a new copy per cell)
##   get_image     `Texture2D.get_image()` hands back the texture's OWN image in a headless run, so decompressing it in place blew
##                 every BC7 colour texture up to RGBA8 for the whole run (about 140 MB). A real renderer returns a fresh
##                 image, so the game on a PC never paid this; test runs do now cost less and memory censuses read true.
static var ON := not OS.get_cmdline_user_args().has("--no-mem500")

## a decompressed image that is safe to change
static func raw(img: Image) -> Image:
	if not img.is_compressed(): return img
	if ON: img = img.duplicate()
	img.decompress()
	return img
