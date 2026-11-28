"""The Docks kit: harbour-in-the-sky pieces for the Cargo Docks look pass (godot/models/dockskit/<name>.glb),
placed by godot/scripts/level/docks/docks_look.gd.

Same builder as the Routes kit (art/route_kit.py / art/skyharbor_kit.py): beveled primitives joined into one
mesh per prop, k_<kind>_<rrggbb> materials (k_stone_* becomes the weathered sandstone in the game). Game space:
Y up, +Z is the front of a prop.

  dk_crane          a dockside jib crane with character: portal legs, a cab with lit windows, striped jib
                    over +X, counter-jib with a weight, a hook block on its rope, a lamp at the jib tip
  dk_wh_front_a/b   a warehouse front 10 m wide (faces +Z), roller door, striped awning, lit windows, a sign
                    board, on a foundation that drops into the clouds
  dk_bollard        an iron bollard with a coil of rope
  dk_mooring_post   an airship mooring post: striped mast, ring head, lamp, mooring line
  dk_fish_stall     a sky-fish stall: counter, a tray of bright fish on ice, a scale, a striped awning
  dk_crates_a/b     stacks of branded crates
  dk_barrels        a cluster of hooped barrels
  dk_net_rack       a net-drying rack with floats
  dk_lantern        a harbour lantern on a bent iron post

Run: python3 art/docks_kit.py [prop names...]      (pip bpy 5.3 works headless)
"""
import sys, os, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import route_kit as rk
import skyharbor_kit as sk
from skyharbor_kit import Prop, K, box, cyl, tor, sph, rod, RX, RZ, TAU

sk.OUT = os.path.normpath(os.path.join(HERE, '..', 'godot', 'models', 'dockskit'))
os.makedirs(sk.OUT, exist_ok=True)
S = rk.S

NAVY, TEAL, RUST, CREAM, SAFFRON, WHITE = 0x24405e, 0x2f9e9b, 0xb8452f, 0xf1e3c6, 0xf2b33d, 0xf1f3f5
IRON, STEEL, BRASS, WOOD, WOOD_DK, PLUM, SKY = 0x2e3a40, 0x8a96a2, 0xd9a441, 0xa8784a, 0x6e4a2e, 0x7d4e8e, 0x5f9fd0
ROPE, GLASS, AMBER = 0xc9a874, 0xf4e0b0, 0xffb455


def stripes_box(p, size, at, cols, axis=0, n=6, b=0.02):
    """a box painted in alternating bands along one axis"""
    L = size[axis]
    for k in range(n):
        s = list(size); s[axis] = L / n + 0.002
        c = list(at); c[axis] = at[axis] - L / 2 + (k + 0.5) * L / n
        box(p, tuple(s), K('paint', cols[k % len(cols)]), tuple(c), b=b, seg=1)


def crane():
    p = Prop('dk_crane'); st = K('metal', STEEL); ir = K('metal', IRON); br = K('brass')
    red, cr = K('paint', RUST), K('paint', CREAM)
    # footing platform (the game stands it on a lattice pylon in the clouds)
    box(p, (4.4, 0.6, 4.4), K('metal', 0x4a535c), (0, -0.3, 0), b=0.04)
    for sx in (-1, 1):
        for sz in (-1, 1):
            # portal legs
            rod(p, (sx * 1.8, 0, sz * 1.8), (sx * 0.9, 5.2, sz * 0.9), 0.14, red)
    for y in (1.6, 3.4):
        w = 1.8 - (1.8 - 0.9) * y / 5.2
        for a, b_ in (((-w, -w), (w, -w)), ((w, -w), (w, w)), ((w, w), (-w, w)), ((-w, w), (-w, -w))):
            rod(p, (a[0], y, a[1]), (b_[0], y, b_[1]), 0.07, red)
    box(p, (2.4, 0.3, 2.4), ir, (0, 5.35, 0), b=0.03)
    cyl(p, 1.1, 0.3, br, (0, 5.65, 0), seg=20, b=0.01)
    # the cab: a cream house with lit windows and a teal roof, a little balcony at the front
    box(p, (2.6, 2.0, 2.4), cr, (0.3, 6.85, 0), b=0.05)
    box(p, (2.8, 0.15, 2.6), K('paint', TEAL), (0.3, 7.95, 0), b=0.03)
    for sz in (-1, 1):
        box(p, (1.6, 0.6, 0.04), K('glow', AMBER), (0.5, 7.1, sz * 1.22), b=0, seg=1)
    box(p, (0.04, 0.7, 1.6), K('glow', AMBER), (1.62, 7.1, 0), b=0, seg=1)
    box(p, (0.5, 0.06, 2.0), ir, (1.9, 6.0, 0), b=0)
    for sz in (-1, 1): rod(p, (2.1, 6.0, sz * 1.0), (2.1, 6.6, sz * 1.0), 0.025, br)
    rod(p, (2.1, 6.6, -1.0), (2.1, 6.6, 1.0), 0.025, br)
    # the A-frame over the cab
    for sz in (-1, 1): rod(p, (-0.6, 7.9, sz * 0.9), (0.0, 11.2, 0), 0.1, red)
    rod(p, (1.0, 7.9, 0), (0.0, 11.2, 0), 0.1, red)
    sph(p, 0.18, br, (0, 11.3, 0), seg=10, rings=6)
    # the jib: a triangular truss along +X, striped red and cream
    L = 14.0
    for sz in (-1, 1):
        rod(p, (0.6, 7.9, sz * 0.5), (L, 8.3, sz * 0.25), 0.07, red)
    rod(p, (0.6, 9.0, 0), (L, 8.6, 0), 0.06, cr)
    for k in range(12):
        x0 = 0.6 + (L - 0.6) * k / 12; x1 = 0.6 + (L - 0.6) * (k + 1) / 12
        for sz in (-1, 1):
            rod(p, (x0, 7.9 + 0.4 * x0 / L, sz * (0.5 - 0.25 * x0 / L)), (x1, 9.0 - 0.4 * x1 / L, 0), 0.03, cr if k % 2 else red)
    # pendant ties from the A-frame to the jib and counter-jib
    rod(p, (0, 11.2, 0), (L * 0.7, 8.7, 0), 0.025, ir)
    rod(p, (0, 11.2, 0), (-5.0, 8.4, 0), 0.025, ir)
    # counter-jib and its weight
    for sz in (-1, 1): rod(p, (-0.6, 7.9, sz * 0.5), (-5.2, 8.1, sz * 0.5), 0.07, red)
    box(p, (1.6, 1.6, 1.4), K('metal', 0x5a646e), (-4.6, 7.5, 0), b=0.05)
    stripes_box(p, (1.62, 0.3, 1.42), (-4.6, 7.0, 0), [SAFFRON, 0x1e2a30], axis=0, n=6, b=0)
    # trolley, rope and hook block
    box(p, (0.8, 0.3, 0.7), ir, (9.0, 7.95, 0), b=0.02)
    for sz in (-0.12, 0.12): rod(p, (9.0, 7.8, sz), (9.0, 3.4, sz), 0.015, ir)
    box(p, (0.5, 0.6, 0.35), K('paint', SAFFRON), (9.0, 3.1, 0), b=0.04)
    tor(p, 0.22, 0.06, ir, (9.0, 2.6, 0), (0, 0, 0), seg=14, tube=6, arc=math.pi * 1.4)
    # name plate on the cab side, lamp at the jib tip
    box(p, (1.6, 0.4, 0.05), K('paint', NAVY), (0.3, 6.15, 1.23), b=0.01)
    p.mark('sign', (0.3, 6.15, 1.27))
    sph(p, 0.16, K('glow', 0xff4030), (L + 0.1, 8.5, 0), seg=8, rings=6)
    sph(p, 0.16, K('glow', 0xff4030), (0, 11.5, 0), seg=8, rings=6)
    p.mark('light_0', (L, 8.0, 0))
    p.finish()


def wh_front(name, wall, trim, awn):
    """a warehouse front 10 m wide along X (faces +Z, front face at z 0), 7.5 m to the eaves"""
    p = Prop(name); w = K('paint', wall); t = K('paint', trim); ir = K('metal', IRON); br = K('brass')
    # foundation into the clouds and a stone plinth
    box(p, (10.4, 12.0, 3.0), S(0xa8927a), (0, -6.0, -1.5), b=0.06)
    box(p, (10.6, 0.5, 3.2), S(0xeadcc2), (0, -0.25, -1.5), b=0.05)
    # the wall, in planks (bands), corner pilasters, a cornice, a pitched gable
    for k in range(9):
        box(p, (10.0, 0.82, 0.3), w if k % 2 else K('paint', [wall, 0][0]), (0, 0.42 + k * 0.82, -0.15), b=0.02, seg=1)
    for sx in (-1, 1):
        box(p, (0.5, 7.6, 0.45), t, (sx * 4.9, 3.8, -0.1), b=0.04)
    box(p, (10.6, 0.35, 0.6), t, (0, 7.6, -0.1), b=0.04)
    for k in range(10):
        y = 7.8 + k * 0.28; half = 5.2 * (1 - k / 10)
        box(p, (2 * half, 0.28, 0.25), w, (0, y, -0.12), b=0.0, seg=1)
    box(p, (0.6, 0.6, 0.1), K('glow', AMBER), (0, 8.8, 0.02), b=0, seg=1)
    tor(p, 0.38, 0.06, t, (0, 8.8, 0.05), (0, 0, 0), seg=16, tube=5)
    # roof behind the gable
    for sx in (-1, 1):
        box(p, (5.8, 0.15, 3.4), K('paint', NAVY), (sx * 2.6, 9.0, -1.6), rot=(0, 0, -sx * 0.47), b=0.03)
    # the roller door (left) and a window + small door (right)
    box(p, (4.0, 4.6, 0.12), K('metal', 0x8a96a2), (-2.2, 2.3, 0.02), b=0.01)
    for k in range(14): box(p, (4.0, 0.04, 0.16), K('metal', 0x5a646e), (-2.2, 0.2 + k * 0.32, 0.03), b=0, seg=1)
    box(p, (4.4, 0.35, 0.3), t, (-2.2, 4.75, 0.05), b=0.02)
    stripes_box(p, (3.6, 0.22, 0.04), (-2.2, 0.15, 0.1), [SAFFRON, 0x1e2a30], axis=0, n=10, b=0)
    for x in (1.6, 3.6):
        box(p, (1.3, 1.5, 0.08), K('glow', 0xffcf80), (x, 3.2, 0.0), b=0, seg=1)
        box(p, (1.5, 1.7, 0.1), t, (x, 3.2, -0.02), b=0.02)
        box(p, (0.06, 1.5, 0.12), t, (x, 3.2, 0.03), b=0, seg=1)
        box(p, (1.6, 0.12, 0.3), t, (x, 2.35, 0.1), b=0.01)
        # flower box under the window
        box(p, (1.3, 0.3, 0.3), K('wood', WOOD_DK), (x, 2.1, 0.25), b=0.02)
        for j in range(6):
            sph(p, 0.12, K('leaf', 0x5aa04e), (x - 0.5 + j * 0.2, 2.3, 0.28), seg=6, rings=4)
            sph(p, 0.05, K('paint', [0xe2457a, 0xf4c232, 0xf2f0e8][j % 3]), (x - 0.45 + j * 0.2, 2.42, 0.32), seg=6, rings=4)
    box(p, (1.1, 2.4, 0.1), K('wood', WOOD_DK), (2.6, 1.2, 0.0), b=0.02)
    # the striped awning over the right side, on brackets
    n = 8
    for k in range(n):
        x = 0.5 + (k + 0.5) * 4.0 / n
        box(p, (4.0 / n + 0.01, 0.06, 1.6), K('cloth', awn if k % 2 else CREAM), (x, 4.6, 0.75), rot=(0.35, 0, 0), b=0, seg=1)
        sph(p, 0.13, K('cloth', awn if k % 2 else CREAM), (x, 4.32, 1.5), (1, 0.6, 0.3), seg=8, rings=4)
    for x in (0.6, 4.4): rod(p, (x, 5.1, 0.05), (x, 4.35, 1.5), 0.03, ir)
    # the sign board over the door (Label3D in the game) and gooseneck lamps
    box(p, (4.4, 0.9, 0.12), K('paint', NAVY), (-2.2, 5.6, 0.1), b=0.03)
    box(p, (4.5, 1.0, 0.06), br, (-2.2, 5.6, 0.05), b=0.01)
    p.mark('sign', (-2.2, 5.6, 0.18))
    for x in (-3.8, -0.6):
        rod(p, (x, 6.4, 0.1), (x, 6.6, 0.55), 0.025, ir)
        cyl(p, 0.15, 0.12, ir, (x, 6.5, 0.6), r2=0.2, seg=10, b=0)
        sph(p, 0.07, K('glow', AMBER), (x, 6.42, 0.6), seg=8, rings=4)
    p.mark('light_0', (-2.2, 6.0, 0.9))
    # drainpipe
    rod(p, (4.6, 7.6, 0.25), (4.6, 0.1, 0.25), 0.06, K('metal', 0x5a646e))
    p.finish()


def bollard():
    p = Prop('dk_bollard'); ir = K('metal', IRON)
    cyl(p, 0.26, 0.1, ir, (0, 0.05, 0), seg=14, b=0.01)
    cyl(p, 0.18, 0.6, ir, (0, 0.4, 0), r2=0.16, seg=14, b=0.01)
    cyl(p, 0.26, 0.12, ir, (0, 0.74, 0), seg=14, b=0.02)
    box(p, (0.62, 0.1, 0.12), K('paint', SAFFRON), (0, 0.62, 0), b=0.01, seg=1)
    for k in range(3):
        tor(p, 0.34 - k * 0.04, 0.045, K('cloth', ROPE), (0.55, 0.06 + k * 0.08, 0.15), RX, seg=16, tube=5)
    rod(p, (0.25, 0.5, 0), (0.42, 0.25, 0.1), 0.04, K('cloth', ROPE))
    p.finish()


def mooring_post():
    p = Prop('dk_mooring_post'); ir = K('metal', IRON); br = K('brass')
    box(p, (0.9, 0.3, 0.9), S(0xeadcc2), (0, 0.15, 0), b=0.04)
    n = 8
    for k in range(n):
        cyl(p, 0.16 - k * 0.006, 6.0 / n, K('paint', RUST if k % 2 else CREAM), (0, 0.3 + (k + 0.5) * 6.0 / n, 0), seg=12, b=0)
    tor(p, 0.42, 0.07, br, (0, 6.5, 0), (0, 0, 0), seg=18, tube=6)
    cyl(p, 0.22, 0.2, ir, (0, 6.3, 0), seg=10, b=0.01)
    rod(p, (0, 6.3, 0), (0, 6.95, 0), 0.04, ir)
    sph(p, 0.14, K('glow', 0xff8040), (0, 7.05, 0), seg=10, rings=6)
    p.mark('light_0', (0, 7.0, 0))
    for y in (1.0, 3.0, 5.0): tor(p, 0.19, 0.03, br, (0, y, 0), RX, seg=12, tube=4)
    # the mooring line, slack, off toward +Z, and a windsock
    rod(p, (0, 6.1, 0.15), (0, 3.5, 2.6), 0.035, K('cloth', ROPE))
    rod(p, (0, 3.5, 2.6), (0, 0.4, 3.4), 0.035, K('cloth', ROPE))
    rod(p, (0.1, 5.6, 0), (0.7, 5.6, 0), 0.025, ir)
    for k in range(4):
        cyl(p, 0.18 - k * 0.03, 0.3, K('cloth', RUST if k % 2 else WHITE), (0.85 + k * 0.3, 5.5 - k * 0.04, 0), RZ, r2=0.15 - k * 0.03, seg=10, b=0, cap=False)
    p.finish()


def fish_stall():
    p = Prop('dk_fish_stall'); wd = K('wood', WOOD); wk = K('wood', WOOD_DK); rnd = random.Random(5)
    box(p, (2.4, 0.9, 1.0), wd, (0, 0.45, 0), b=0.03)
    box(p, (2.5, 0.08, 1.1), wk, (0, 0.92, 0), b=0.02)
    box(p, (2.2, 0.12, 0.8), K('paint', 0xdde8ef), (0, 1.0, 0.05), b=0.02)   # ice tray
    cols = [0xf08a3a, 0x5f9fd0, 0xe2457a, 0xf4c232, 0x58a86a, 0xb05ad0]
    for k in range(14):
        x = -0.95 + (k % 7) * 0.3 + rnd.uniform(-0.04, 0.04); z = -0.18 + (k // 7) * 0.36
        c = cols[k % len(cols)]
        sph(p, 0.13, K('paint', c), (x, 1.1, z), (1.0, 0.45, 0.4), rot=(0, rnd.uniform(-0.3, 0.3), 0), seg=10, rings=6)
        box(p, (0.08, 0.1, 0.02), K('paint', c), (x + 0.15, 1.1, z), rot=(0, 0, 0.7), b=0, seg=1)
    # the posts and striped awning
    for sx in (-1, 1):
        for sz in (-0.45, 0.45):
            cyl(p, 0.04, 2.3 if sz < 0 else 2.0, wk, (sx * 1.15, (2.3 if sz < 0 else 2.0) / 2, sz), seg=8, b=0)
    n = 8
    for k in range(n):
        x = -1.25 + (k + 0.5) * 2.5 / n
        box(p, (2.5 / n + 0.01, 0.05, 1.2), K('cloth', TEAL if k % 2 else CREAM), (x, 2.17, 0.0), rot=(-0.25, 0, 0), b=0, seg=1)
        sph(p, 0.1, K('cloth', TEAL if k % 2 else CREAM), (x, 2.0, 0.6), (1, 0.6, 0.3), seg=8, rings=4)
    # a hanging scale and a price board
    rod(p, (0.8, 2.1, 0.3), (0.8, 1.6, 0.3), 0.01, K('metal', IRON))
    cyl(p, 0.14, 0.03, K('brass'), (0.8, 1.55, 0.3), seg=12, b=0)
    box(p, (0.9, 0.5, 0.04), K('paint', 0x1e2a30), (-0.6, 1.75, 0.46), b=0.01)
    for k in range(3): box(p, (0.6, 0.04, 0.045), K('paint', CREAM), (-0.6, 1.88 - k * 0.12, 0.47), b=0, seg=1)
    # a crate of fish and a barrel beside it
    box(p, (0.6, 0.35, 0.45), wd, (1.6, 0.18, 0.2), b=0.02)
    for k in range(4): sph(p, 0.11, K('paint', cols[k]), (1.45 + k * 0.1, 0.4, 0.2), (1, 0.45, 0.4), seg=8, rings=4)
    p.mark('sign', (-0.6, 1.75, 0.5))
    p.finish()


def crates(name, cols, seed):
    p = Prop(name); rnd = random.Random(seed)
    spots = [(0, 0, 0, 1.0), (1.1, 0, 0.1, 0.9), (0.5, 1.0, 0.0, 0.9), (-0.9, 0, 0.3, 0.7)]
    for i, (x, y, z, s) in enumerate(spots):
        c = cols[i % len(cols)]
        yaw = rnd.uniform(-0.2, 0.2)
        box(p, (s, s, s), K('wood', WOOD), (x, y + s / 2, z), rot=(0, yaw, 0), b=0.03)
        for dy in (0.12, s - 0.12):
            box(p, (s + 0.02, 0.12, s + 0.02), K('paint', c), (x, y + dy, z), rot=(0, yaw, 0), b=0.01, seg=1)
        box(p, (s * 0.5, s * 0.3, 0.02), K('paint', CREAM), (x + math.sin(yaw) * s / 2, y + s / 2, z + math.cos(yaw) * (s / 2 + 0.01)), rot=(0, yaw, 0), b=0, seg=1)
    p.finish()


def barrels():
    p = Prop('dk_barrels')
    for i, (x, z, c, up) in enumerate([(0, 0, RUST, True), (0.65, 0.2, TEAL, True), (0.3, -0.6, SAFFRON, True), (-0.8, 0.3, NAVY, False)]):
        if up:
            cyl(p, 0.3, 0.9, K('paint', c), (x, 0.45, z), r2=0.3, seg=14, b=0.02)
            for y in (0.15, 0.75): tor(p, 0.305, 0.025, K('metal', IRON), (x, y, z), RX, seg=14, tube=4)
            cyl(p, 0.26, 0.02, K('metal', IRON), (x, 0.91, z), seg=14, b=0)
        else:
            cyl(p, 0.3, 0.9, K('paint', c), (x, 0.3, z), RZ, seg=14, b=0.02)
            for dx in (-0.3, 0.3): tor(p, 0.305, 0.025, K('metal', IRON), (x + dx, 0.3, z), (0, 0, math.pi / 2), seg=14, tube=4)
    p.finish()


def net_rack():
    p = Prop('dk_net_rack'); wk = K('wood', WOOD_DK); net = K('cloth', 0x3d5a5a)
    for x in (-1.5, 1.5):
        cyl(p, 0.07, 2.4, wk, (x, 1.2, 0), seg=8, b=0)
    cyl(p, 0.05, 3.2, wk, (0, 2.35, 0), RZ, seg=8, b=0)
    # the draped net: a grid of thin cords sagging between the posts
    for k in range(13):
        x = -1.45 + k * 0.24
        sag = 0.25 * (1 - (x / 1.5) ** 2)
        rod(p, (x, 2.3, 0), (x, 0.7 - sag, 0.05), 0.008, net)
    for j in range(8):
        y = 2.2 - j * 0.2
        for k in range(12):
            x0 = -1.45 + k * 0.24; x1 = x0 + 0.24
            s0 = (1 - (2.3 - y) / 1.6) ; d0 = 0.12 * (1 - (x0 / 1.5) ** 2) * j / 8; d1 = 0.12 * (1 - (x1 / 1.5) ** 2) * j / 8
            rod(p, (x0, y - d0, 0.02), (x1, y - d1, 0.02), 0.008, net)
    for k in range(5):
        sph(p, 0.09, K('paint', [RUST, CREAM][k % 2]), (-1.2 + k * 0.6, 2.25, 0.05), seg=8, rings=6)
    p.finish()


def lantern():
    p = Prop('dk_lantern'); ir = K('metal', IRON); br = K('brass')
    box(p, (0.4, 0.2, 0.4), S(0xeadcc2), (0, 0.1, 0), b=0.03)
    cyl(p, 0.07, 3.0, ir, (0, 1.7, 0), r2=0.05, seg=10, b=0)
    tor(p, 0.35, 0.035, ir, (0.35, 3.2, 0), (0, 0, 0), seg=14, tube=5, arc=math.pi)
    rod(p, (0.7, 3.2, 0), (0.7, 3.05, 0), 0.015, ir)
    cyl(p, 0.16, 0.08, ir, (0.7, 3.0, 0), r2=0.1, seg=8, b=0)
    cyl(p, 0.12, 0.34, K('glass', GLASS), (0.7, 2.78, 0), seg=8, b=0)
    sph(p, 0.07, K('glow', AMBER), (0.7, 2.78, 0), seg=8, rings=6)
    for k in range(4):
        a = TAU * k / 4 + 0.78
        rod(p, (0.7 + math.cos(a) * 0.12, 2.95, math.sin(a) * 0.12), (0.7 + math.cos(a) * 0.12, 2.6, math.sin(a) * 0.12), 0.01, br)
    cyl(p, 0.12, 0.05, br, (0.7, 2.58, 0), seg=8, b=0)
    tor(p, 0.08, 0.02, br, (0, 0.9, 0), RX, seg=10, tube=4)
    # a life ring hung on the post
    tor(p, 0.26, 0.07, K('paint', RUST), (0, 1.6, 0.1), (math.pi / 2, 0, 0) if False else (0, 0, 0), seg=18, tube=6)
    p.mark('light_0', (0.7, 2.78, 0))
    p.finish()


def blimp():
    """a little cargo blimp to moor at the posts (origin at the envelope centre, nose toward -Z): a striped
    spindle, fins, a cab slung under it with lit windows, a prop at the tail, a mooring cone at the nose"""
    p = Prop('dk_blimp'); gd = K('brass'); ir = K('metal', IRON)
    L = 8.0; R = 1.7; n = 10
    for k in range(n):
        z0 = -L / 2 + L * k / n; z1 = z0 + L / n
        r0 = R * math.sqrt(max(0.0, 1 - (2 * z0 / L) ** 2)); r1 = R * math.sqrt(max(0.0, 1 - (2 * z1 / L) ** 2))
        cyl(p, max(r0, 0.04), L / n, K('cloth', [SAFFRON, CREAM][k % 2]), (0, 0, (z0 + z1) / 2), RX, r2=max(r1, 0.04), seg=18, b=0, cap=False)
    cyl(p, 0.25, 0.4, gd, (0, 0, -L / 2), RX, r2=0.04, seg=10, b=0)
    for a in (0, math.pi / 2, math.pi, 3 * math.pi / 2):
        box(p, (0.06, 1.0, 1.2), K('paint', TEAL), (math.cos(a) * 0.75, math.sin(a) * 0.75, L / 2 - 0.5), rot=(0, 0, a + math.pi / 2), b=0.02)
    for sx in (-1, 1): rod(p, (sx * 0.5, -R + 0.1, -1.2), (sx * 0.4, -R - 0.6, -0.8), 0.025, ir)
    box(p, (1.0, 0.7, 2.2), K('paint', NAVY), (0, -R - 0.85, 0), b=0.05)
    for sx in (-1, 1): box(p, (0.04, 0.3, 1.6), K('glow', AMBER), (sx * 0.51, -R - 0.8, 0), b=0, seg=1)
    tor(p, 0.35, 0.04, gd, (0, -R - 0.85, 1.25), RX if False else (0, 0, 0), seg=14, tube=5)
    box(p, (0.6, 0.06, 0.08), K('metal', STEEL), (0, -R - 0.85, 1.3), b=0, seg=1)
    p.mark('nose', (0, 0, -L / 2 - 0.3))
    p.finish()


ALL = [crane, lambda: wh_front('dk_wh_front_a', 0x3f7f86, CREAM, RUST), lambda: wh_front('dk_wh_front_b', 0xb5563a, CREAM, TEAL),
       bollard, mooring_post, fish_stall, lambda: crates('dk_crates_a', [TEAL, SAFFRON], 3), lambda: crates('dk_crates_b', [RUST, NAVY], 9),
       barrels, net_rack, lantern, blimp]

if __name__ == '__main__':
    want = [a for a in sys.argv[1:] if not a.startswith('-')]
    for f in ALL:
        if want and getattr(f, '__name__', '') not in want: continue
        f()
    print('total tris', sum(sk.TRIS.values()))
