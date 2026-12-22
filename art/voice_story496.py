# story496 (2026-12-21): five new lines for Vesk and Dodger's talk on quiet walks (scripts/level/story496/story496.gd).
# Recorded and levelled with art/voice_voice495.py (same voices, eleven_v3, -17 LUFS): Dodger's go in godot/audio/voice/,
# the hero's in godot/audio/voice_pilot/. Subtitles: audio/voice/script.json "story496" (keep the words the same).
#   python3 art/voice_story496.py take <k> [ids]    record take k (cached in V495_TMP, credits in its ledger.tsv)
#   python3 art/voice_story496.py put <k> <id>...   level and install that take
import concurrent.futures as cf, os, sys
os.environ.setdefault('V495_TMP', '/tmp/v496s')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voice_voice495 as V
V.CAP = 600
V.LINES = {
    'sky_walk_toaster_1': ('dodger', "[puzzled] The toaster clocked in. The coffee maker clocked in. [lower, curious] Who gives a toaster a shift?"),
    'sky_walk_toaster_2': ('vesk', "[gruff, thinking it over] Somebody with a big job. [low] And no crew."),
    'sky_walk_quiet_1': ('dodger', "[gentle, careful] You went quiet when that Foreman came on."),
    'sky_walk_quiet_2': ('vesk', "[gruff, too quick] I'm always quiet."),
    'sky_walk_quiet_3': ('dodger', "[soft, fond, a little worried] You're never quiet. You grumble."),
}

if __name__ == '__main__':
    os.makedirs(V.TMP, exist_ok=True)
    cmd, k, ids = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
    if cmd == 'take':
        with cf.ThreadPoolExecutor(3) as ex:
            for r in ex.map(lambda i: V.take(i, k), ids or list(V.LINES)): print(*r)
        print('spent', V.spent())
    else:
        for i in ids: print(i, V.put(i, k, f"{V.ROOT}/godot/audio/{'voice_pilot' if V.LINES[i][0] == 'vesk' else 'voice'}"))
