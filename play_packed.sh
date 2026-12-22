#!/usr/bin/env bash
# load599: the Linux twin of play_packed.bat (same steps), used for the gates on a Linux pack.
# Pull; when the godot/ folder changed since the last pack (or there is none) rebuild build/game.pck, then play from it.
# When the pack cannot be built, play from the project folder. GODOT, PACK_PRESET and NO_PULL work as in the .bat.
# Anything after play_packed.sh is passed on to the game.
cd "$(dirname "$0")" || exit 1
GODOT="${GODOT:-$( [ -f build/godot_path.txt ] && head -n1 build/godot_path.txt )}"
GODOT="${GODOT:-godot}"
PACK_PRESET="${PACK_PRESET:-Linux Pack}"
PCK="$PWD/build/game.pck"; NEW="$PWD/build/game.new.pck"
# a pull stopped by untracked .uid files (caches the export writes) removes only those and pulls again
[ -n "$NO_PULL" ] || git pull --ff-only || { git clean -fq -- "*.uid"; git pull --ff-only; }
# o626: the key is the godot/ folder's own hash, so an update that leaves the game alone (site/, tools) builds nothing
HEAD="$(git rev-parse --verify -q HEAD:godot)"
LAST="$( [ -f build/game.pck.head ] && head -n1 build/game.pck.head )"
if [ -f "$PCK" ] && [ -n "$HEAD" ] && [ "$HEAD" = "$LAST" ]; then exec $GODOT --main-pack "$PCK" "$@"; fi
echo "Building the game pack for $HEAD ..."
mkdir -p build; rm -f build/game.pck.head "$NEW"
if $GODOT --headless --path godot --export-pack "$PACK_PRESET" "$NEW" > build/export.log 2>&1 \
		&& [ -f "$NEW" ] && [ "$(stat -c %s "$NEW")" -ge 1000000 ] && mv -f "$NEW" "$PCK"; then
	[ -n "$HEAD" ] && echo "$HEAD" > build/game.pck.head
	exec $GODOT --main-pack "$PCK" "$@"
fi
echo "The pack could not be built (see build/export.log). Starting from the project folder instead."
rm -f "$NEW"
exec $GODOT --path godot "$@"
