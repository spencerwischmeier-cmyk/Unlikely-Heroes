extends RefCounted
## backs540: the mast's cables, hoses and big pipe were wound inside out (mast_build.tube, mast_look.cable), and one step
## of its spiral stair used a mirrored box: the near side was culled and the far inner wall showed. Now wound the right
## way out. `--no-backs540` = as before.
static var ON := not OS.get_cmdline_user_args().has("--no-backs540")
