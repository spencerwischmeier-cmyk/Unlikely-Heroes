"""The Mast kit: broadcast-station pieces for the Signal Mast look pass (godot/models/mastkit/<name>.glb),
placed by godot/scripts/level/mast/mast_look.gd.

Same builder as the Routes and Docks kits (art/route_kit.py / art/skyharbor_kit.py). Game space: Y up, +Z is
the front of a prop. Marks named lamp_* are where the game hangs its blinking signal lamps, sign / call_* where
it puts the Label3D lettering, light_* where it hangs an OmniLight.

  ms_office         the station office: a two-storey radio house 9 m wide (faces +Z), studio windows, a
                    porch with a striped awning, flower boxes, a roof frame for the neon call letters, an
                    ON AIR box, on a foundation that drops into the clouds
  ms_yagi           an antenna mast with three yagi arrays, red and white bands, a signal lamp on top
  ms_dipole_tower   a 12 m lattice antenna tower with dipole cross-arms and two lamp levels
  ms_transformer    a transformer with cooling fins, porcelain bushings and a hazard plate
  ms_yard_pad       a transformer-yard pad 9 x 7 m: a concrete slab on a foundation, a mesh fence on three
                    sides, warning boards
  ms_insulator_pole a cable pole with a cross-arm and glass insulators (marks cable_l / cable_r)
  ms_kiosk          a technicians' kiosk: a booth with a counter window, a radio set, clipboards, a little
                    striped awning, a lamp, a sign board
  ms_junction       a cable junction cabinet with conduits and a lamp
  ms_cable_drum     a wooden cable drum with cable wound on it

Run: python3 art/mast_kit.py [prop names...]      (pip bpy works headless)
"""
import sys, os, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import route_kit as rk
import skyharbor_kit as sk
from skyharbor_kit import Prop, K, box, cyl, tor, sph, rod, RX, RZ, TAU

sk.OUT = os.path.normpath(os.path.join(HERE, '..', 'godot', 'models', 'mastkit'))
os.makedirs(sk.OUT, exist_ok=True)
S = rk.S

NAVY, TEAL, RUST, CREAM, SAFFRON, WHITE = 0x24405e, 0x2f9e9b, 0xb8452f, 0xf1e3c6, 0xf2b33d, 0xf1f3f5
IRON, STEEL, BRASS, WOOD, WOOD_DK, PLUM = 0x2e3a40, 0x8a96a2, 0xd9a441, 0xa8784a, 0x6e4a2e, 0x7d4e8e
SIGRED, MINT, AMBER, CYAN, PORC = 0xd8402c, 0x8fd6c4, 0xffb455, 0x6ff0ff, 0xe9e4d6
FLOWERS = [0xe2457a, 0xf4c232, 0xf2f0e8, 0xf08a3a, 0xb05ad0]


def underside(p, cx, cz, side, depth, y0=-0.4):
    """the mast district's island underside: a navy square frustum tapering into the clouds, a glowing rim"""
    r = side / math.sqrt(2)
    cyl(p, r, depth, K('paint', 0x22314f), (cx, y0 - depth / 2, cz), (0, math.pi / 4, 0), r2=r * 0.18, seg=4, b=0.04)


def rim(p, w, d, y=-0.42):
    for sz in (-1, 1): box(p, (w, 0.1, 0.06), K('glow', 0x5ff0e0), (0, y, sz * d / 2), b=0, seg=1)
    for sx in (-1, 1): box(p, (0.06, 0.1, d), K('glow', 0x5ff0e0), (sx * w / 2, y, 0), b=0, seg=1)


def flowers(p, x0, x1, y, z, seed):
    rnd = random.Random(seed)
    box(p, (x1 - x0, 0.3, 0.32), K('wood', WOOD_DK), ((x0 + x1) / 2, y, z), b=0.02)
    n = int((x1 - x0) / 0.2)
    for j in range(n):
        x = x0 + 0.1 + j * (x1 - x0 - 0.2) / max(1, n - 1)
        sph(p, rnd.uniform(0.1, 0.14), K('leaf', 0x5aa04e if j % 2 else 0x3f7f3a), (x, y + 0.2, z + rnd.uniform(-0.05, 0.05)), seg=6, rings=4)
        if j % 2 == 0:
            sph(p, 0.05, K('paint', FLOWERS[(j // 2 + seed) % len(FLOWERS)]), (x, y + 0.33, z + 0.06), seg=6, rings=4)
    for k in range(3):
        x = rnd.uniform(x0 + 0.1, x1 - 0.1)
        for j in range(3):
            sph(p, 0.05, K('leaf', 0x3f7f3a), (x, y - 0.15 - j * 0.15, z + 0.17), (1, 1.3, 0.7), seg=6, rings=4)


def office():
    p = Prop('ms_office'); w = K('paint', CREAM); t = K('paint', TEAL); ir = K('metal', IRON); br = K('brass')
    W = 9.0
    box(p, (W + 0.6, 0.5, 5.2), K('paint', 0x2a3a58), (0, -0.25, -2.5), b=0.05)
    for cx in (-2.3, 2.3): underside(p, cx, -2.5, 5.0, 7.0, -0.5)
    for sx in (-1, 1): box(p, (0.06, 0.1, 5.2), K('glow', 0x5ff0e0), (sx * (W / 2 + 0.31), -0.42, -2.5), b=0, seg=1)
    box(p, (W + 0.6, 0.1, 0.06), K('glow', 0x5ff0e0), (0, -0.42, 0.11), b=0, seg=1)
    # the back wall: windows too (the dish rail passes behind it)
    for x in (-3.0, 0.0, 3.0):
        box(p, (1.4, 1.2, 0.08), K('glow', 0xffd49a), (x, 5.2, -4.72), b=0, seg=1)
        box(p, (1.6, 1.4, 0.1), K('paint', TEAL), (x, 5.2, -4.69), b=0.02)
        box(p, (1.4, 1.0, 0.08), K('glow', 0xffd49a), (x, 1.9, -4.72), b=0, seg=1)
    # two storeys: a teal ground floor, a cream upper floor, a cornice between
    box(p, (W, 3.4, 4.6), t, (0, 1.7, -2.4), b=0.05)
    box(p, (W + 0.3, 0.3, 4.9), w, (0, 3.5, -2.4), b=0.04)
    box(p, (W, 3.0, 4.6), w, (0, 5.15, -2.4), b=0.05)
    box(p, (W + 0.4, 0.35, 5.0), t, (0, 6.8, -2.4), b=0.04)
    for sx in (-1, 1):
        box(p, (0.45, 6.9, 0.4), K('paint', NAVY), (sx * (W / 2 - 0.1), 3.45, -0.05), b=0.04)
    # ground floor: double door in the middle, studio windows either side, the porch awning
    box(p, (1.8, 2.5, 0.1), K('wood', WOOD_DK), (0, 1.25, 0.02), b=0.02)
    box(p, (0.06, 2.4, 0.12), br, (0, 1.25, 0.08), b=0, seg=1)
    for sx in (-1, 1): sph(p, 0.06, br, (sx * 0.2, 1.2, 0.12), seg=8, rings=4)
    for x in (-3.0, 3.0):
        box(p, (2.4, 1.5, 0.08), K('glow', 0xffd49a), (x, 1.9, 0.0), b=0, seg=1)
        box(p, (2.6, 1.7, 0.1), K('paint', NAVY), (x, 1.9, -0.03), b=0.02)
        for k in (-0.6, 0.6): box(p, (0.06, 1.5, 0.12), K('paint', NAVY), (x + k, 1.9, 0.03), b=0, seg=1)
        flowers(p, x - 1.2, x + 1.2, 0.95, 0.25, int(x + 5))
    n = 10
    for k in range(n):
        x = -2.0 + (k + 0.5) * 4.0 / n
        box(p, (4.0 / n + 0.01, 0.06, 1.5), K('cloth', SIGRED if k % 2 else CREAM), (x, 2.95, 0.7), rot=(0.3, 0, 0), b=0, seg=1)
        sph(p, 0.12, K('cloth', SIGRED if k % 2 else CREAM), (x, 2.72, 1.42), (1, 0.6, 0.3), seg=8, rings=4)
    for x in (-1.95, 1.95): rod(p, (x, 3.3, 0.05), (x, 2.7, 1.42), 0.03, ir)
    # upper floor: a row of four windows with flower boxes, the studio clock
    for x in (-3.3, -1.6, 1.6, 3.3):
        box(p, (1.1, 1.3, 0.08), K('glow', 0xffd49a), (x, 5.2, 0.0), b=0, seg=1)
        box(p, (1.3, 1.5, 0.1), t, (x, 5.2, -0.03), b=0.02)
        box(p, (1.3, 0.1, 0.25), t, (x, 4.45, 0.08), b=0.01)
        flowers(p, x - 0.6, x + 0.6, 4.3, 0.22, int(x * 3 + 11))
    cyl(p, 0.55, 0.12, br, (0, 5.2, 0.03), RX, seg=24, b=0.01)
    cyl(p, 0.47, 0.13, K('paint', WHITE), (0, 5.2, 0.05), RX, seg=24, b=0)
    box(p, (0.05, 0.36, 0.03), ir, (0, 5.32, 0.13), b=0, seg=1)
    box(p, (0.28, 0.05, 0.03), ir, (0.12, 5.2, 0.13), b=0, seg=1)
    p.mark('clock', (0, 5.2, 0.15))
    # the ON AIR box over the door
    box(p, (1.6, 0.5, 0.25), K('paint', NAVY), (0, 3.95, 0.1), b=0.03)
    box(p, (1.4, 0.36, 0.05), K('glow', 0xff3a3a), (0, 3.95, 0.24), b=0, seg=1)
    p.mark('onair', (0, 3.95, 0.3))
    # roof: a flat roof with a parapet, a rooftop frame for the neon call letters (Label3D in the game)
    box(p, (W, 0.2, 4.4), K('paint', 0x5a646e), (0, 7.05, -2.4), b=0.02)
    for x in (-3.8, -1.3, 1.3, 3.8):
        rod(p, (x, 7.0, -0.4), (x, 9.9, -0.4), 0.07, ir)
        rod(p, (x, 7.0, -2.4), (x, 9.6, -0.5), 0.05, ir)
    rod(p, (-4.2, 8.0, -0.4), (4.2, 8.0, -0.4), 0.05, ir)
    rod(p, (-4.2, 9.9, -0.4), (4.2, 9.9, -0.4), 0.05, ir)
    box(p, (8.6, 1.9, 0.08), K('paint', 0x1b2733), (0, 8.95, -0.48), b=0.01)
    p.mark('call', (0, 9.05, -0.3))
    for k in range(9):
        sph(p, 0.07, K('glow', AMBER), (-4.0 + k, 10.0, -0.35), seg=8, rings=4)
    # a little roof mast with a whip antenna
    rod(p, (3.6, 7.1, -3.6), (3.6, 12.0, -3.6), 0.06, K('paint', WHITE))
    for y in (8.0, 9.5, 11.0): rod(p, (3.0, y, -3.6), (4.2, y, -3.6), 0.025, ir)
    p.mark('lamp_0', (3.6, 12.15, -3.6))
    p.mark('light_0', (0, 3.4, 1.4))
    # a drainpipe and a cable conduit up the side
    rod(p, (-4.6, 6.9, 0.2), (-4.6, 0.1, 0.2), 0.06, K('metal', 0x5a646e))
    rod(p, (4.65, 0.4, -1.0), (4.65, 6.8, -1.0), 0.09, K('rubber', 0x22282c))
    p.finish()


def bands(p, a, b_, r, n, cols=(SIGRED, WHITE)):
    for k in range(n):
        y0 = a + (b_ - a) * k / n; y1 = a + (b_ - a) * (k + 1) / n
        cyl(p, r, y1 - y0 + 0.002, K('paint', cols[k % 2]), (0, (y0 + y1) / 2, 0), seg=12, b=0)


def yagi():
    p = Prop('ms_yagi'); ir = K('metal', IRON); st = K('metal', STEEL)
    cyl(p, 0.35, 0.15, K('metal', 0x4a535c), (0, 0.07, 0), seg=12, b=0.01)
    bands(p, 0.15, 7.0, 0.09, 7)
    for k, (y, yaw) in enumerate(((3.4, 0.3), (4.9, -0.5), (6.3, 1.1))):
        c, s = math.cos(yaw), math.sin(yaw)
        a = (-c * 1.4, y, s * 1.4); b_ = (c * 1.6, y, -s * 1.6)
        rod(p, a, b_, 0.03, st)
        for j in range(6):
            f = j / 5.0
            x = a[0] + (b_[0] - a[0]) * f; z = a[2] + (b_[2] - a[2]) * f
            ln = 0.75 - j * 0.07
            rod(p, (x - s * ln, y, z - c * ln), (x + s * ln, y, z + c * ln), 0.015, st if j else K('brass'))
        box(p, (0.16, 0.25, 0.16), ir, (0, y, 0), b=0.02)
    # guy wires
    for a in (0.4, 2.5, 4.6):
        rod(p, (0, 5.5, 0), (math.cos(a) * 2.2, 0.05, math.sin(a) * 2.2), 0.012, ir)
    cyl(p, 0.12, 0.12, ir, (0, 7.05, 0), seg=10, b=0)
    p.mark('lamp_0', (0, 7.25, 0))
    p.finish()


def dipole_tower():
    p = Prop('ms_dipole_tower'); red, wh = K('paint', SIGRED), K('paint', WHITE); ir = K('metal', IRON)
    H = 12.0
    box(p, (2.2, 0.3, 2.2), K('metal', 0x4a535c), (0, 0.15, 0), b=0.03)
    for sx in (-1, 1):
        for sz in (-1, 1):
            for k in range(6):
                y0 = 0.3 + k * (H - 0.3) / 6; y1 = y0 + (H - 0.3) / 6
                w0 = 0.9 - 0.6 * (y0 / H); w1 = 0.9 - 0.6 * (y1 / H)
                rod(p, (sx * w0, y0, sz * w0), (sx * w1, y1, sz * w1), 0.05, red if k % 2 == 0 else wh)
    for k in range(6):
        y = 0.3 + (k + 1) * (H - 0.3) / 6; w = 0.9 - 0.6 * (y / H)
        for a, b_ in (((-w, -w), (w, w)), ((w, -w), (-w, w))):
            rod(p, (a[0], y - (H - 0.3) / 6, a[1]), (b_[0], y, b_[1]), 0.025, ir)
        for a, b_ in (((-w, -w), (w, -w)), ((w, -w), (w, w)), ((w, w), (-w, w)), ((-w, w), (-w, -w))):
            rod(p, (a[0], y, a[1]), (b_[0], y, b_[1]), 0.03, red if k % 2 else wh)
    # dipole cross-arms with little insulators at the ends
    for y, ln in ((7.0, 2.6), (9.2, 2.0), (11.0, 1.5)):
        rod(p, (-ln, y, 0), (ln, y, 0), 0.04, K('metal', STEEL))
        for sx in (-1, 1):
            cyl(p, 0.07, 0.3, K('glass', 0x9fe6d8), (sx * ln, y - 0.15, 0), seg=8, b=0)
            rod(p, (sx * ln, y - 0.3, 0), (sx * ln, y - 1.4, 0), 0.015, K('brass'))
    rod(p, (0, H, 0), (0, H + 2.0, 0), 0.05, wh)
    p.mark('lamp_0', (0, H + 2.15, 0))
    p.mark('lamp_1', (0.35, 6.2, 0.35))
    p.mark('lamp_2', (-0.35, 6.2, -0.35))
    p.finish()


def transformer():
    p = Prop('ms_transformer'); g = K('paint', 0x6f8a7a); ir = K('metal', IRON)
    box(p, (2.0, 0.2, 1.4), K('metal', 0x4a535c), (0, 0.1, 0), b=0.02)
    box(p, (1.6, 1.8, 1.0), g, (0, 1.1, 0), b=0.05)
    for k in range(9):
        x = -0.72 + k * 0.18
        for sz in (-1, 1): box(p, (0.05, 1.4, 0.3), g, (x, 1.05, sz * 0.62), b=0, seg=1)
    box(p, (1.7, 0.12, 1.1), g, (0, 2.06, 0), b=0.02)
    for x in (-0.5, 0, 0.5):
        for k in range(4):
            cyl(p, 0.11 - k * 0.005, 0.1, K('paint', PORC), (x, 2.2 + k * 0.13, 0), seg=10, b=0.01)
        cyl(p, 0.04, 0.3, K('brass'), (x, 2.8, 0), seg=8, b=0)
    box(p, (0.5, 0.4, 0.03), K('paint', SAFFRON), (0, 1.2, 0.52), b=0, seg=1)
    box(p, (0.1, 0.25, 0.04), ir, (0, 1.2, 0.53), rot=(0, 0, 0.5), b=0, seg=1)
    cyl(p, 0.2, 0.5, K('paint', 0x5d7466), (0.95, 1.5, 0), RZ, seg=12, b=0.01)
    p.finish()


def yard_pad():
    p = Prop('ms_yard_pad'); ir = K('metal', IRON)
    W, D = 9.0, 7.0
    box(p, (W + 0.3, 0.4, D + 0.3), K('paint', 0x2a3a58), (0, -0.2, 0), b=0.05)
    underside(p, 0, 0, D, 6.0, -0.4)
    rim(p, W + 0.32, D + 0.32)
    box(p, (W - 0.6, 0.04, D - 0.6), K('paint', 0x8a8f8a), (0, 0.02, 0), b=0)
    # yellow hazard edge
    for sz in (-1, 1): box(p, (W, 0.05, 0.25), K('paint', SAFFRON), (0, 0.03, sz * (D / 2 - 0.15)), b=0, seg=1)
    # fence on the back and the sides (open at the front, +Z)
    def fence(a, b_):
        a, b_ = list(a), list(b_)
        ln = math.hypot(b_[0] - a[0], b_[2] - a[2]); n = max(1, int(ln / 1.5))
        for k in range(n + 1):
            f = k / n; x = a[0] + (b_[0] - a[0]) * f; z = a[2] + (b_[2] - a[2]) * f
            rod(p, (x, 0, z), (x, 1.9, z), 0.04, ir)
        for y in (0.15, 1.85): rod(p, (a[0], y, a[2]), (b_[0], y, b_[2]), 0.025, ir)
        for k in range(int(ln / 0.3)):
            f = (k + 0.5) / int(ln / 0.3); x = a[0] + (b_[0] - a[0]) * f; z = a[2] + (b_[2] - a[2]) * f
            rod(p, (x, 0.15, z), (x, 1.85, z), 0.008, K('metal', STEEL))
    fence((-W / 2 + 0.2, 0, -D / 2 + 0.2), (W / 2 - 0.2, 0, -D / 2 + 0.2))
    fence((-W / 2 + 0.2, 0, -D / 2 + 0.2), (-W / 2 + 0.2, 0, D / 2 - 0.2))
    fence((W / 2 - 0.2, 0, -D / 2 + 0.2), (W / 2 - 0.2, 0, D / 2 - 0.2))
    for x in (-2.5, 2.5):
        box(p, (0.8, 0.6, 0.04), K('paint', SAFFRON), (x, 1.2, -D / 2 + 0.25), b=0, seg=1)
        box(p, (0.12, 0.36, 0.05), K('paint', 0x1e2a30), (x, 1.2, -D / 2 + 0.27), rot=(0, 0, 0.5), b=0, seg=1)
    p.finish()


def insulator_pole():
    p = Prop('ms_insulator_pole'); ir = K('metal', IRON)
    cyl(p, 0.14, 5.5, K('wood', WOOD_DK), (0, 2.75, 0), r2=0.11, seg=10, b=0)
    box(p, (2.0, 0.14, 0.14), K('wood', WOOD), (0, 5.0, 0), b=0.02)
    for x in (-0.8, 0.8):
        rod(p, (x, 5.07, 0), (x, 5.25, 0), 0.02, ir)
        cyl(p, 0.09, 0.18, K('glass', 0x9fe6d8), (x, 5.32, 0), r2=0.06, seg=10, b=0)
    for k in range(5): rod(p, (0, 0.8 + k * 0.6, 0.12), (0, 0.8 + k * 0.6, 0.3), 0.02, ir)
    p.mark('cable_l', (-0.8, 5.42, 0))
    p.mark('cable_r', (0.8, 5.42, 0))
    p.finish()


def kiosk():
    p = Prop('ms_kiosk'); t = K('paint', MINT); n = K('paint', NAVY); ir = K('metal', IRON); br = K('brass')
    box(p, (2.2, 0.15, 1.8), K('metal', 0x4a535c), (0, 0.07, 0), b=0.02)
    box(p, (2.0, 2.4, 1.6), t, (0, 1.35, 0), b=0.05)
    box(p, (2.3, 0.18, 1.9), n, (0, 2.62, 0), b=0.04)
    box(p, (1.4, 0.8, 0.06), K('glow', 0xffe2b0), (0, 1.7, 0.79), b=0, seg=1)
    box(p, (1.6, 0.1, 0.35), K('wood', WOOD), (0, 1.25, 0.9), b=0.02)
    box(p, (0.5, 0.3, 0.3), K('paint', 0x8a5a3a), (-0.4, 1.45, 0.88), b=0.03)
    for k in range(3): cyl(p, 0.035, 0.03, br, (-0.55 + k * 0.12, 1.5, 1.04), RX, seg=8, b=0)
    rod(p, (-0.25, 1.6, 0.88), (-0.1, 2.0, 0.8), 0.01, ir)
    box(p, (0.22, 0.3, 0.02), K('paint', WHITE), (0.45, 1.35, 1.06), rot=(-0.5, 0, 0), b=0, seg=1)
    box(p, (0.24, 0.05, 0.03), K('wood', WOOD_DK), (0.45, 1.48, 1.07), rot=(-0.5, 0, 0), b=0, seg=1)
    n_ = 6
    for k in range(n_):
        x = -1.0 + (k + 0.5) * 2.0 / n_
        box(p, (2.0 / n_ + 0.01, 0.05, 0.7), K('cloth', SIGRED if k % 2 else CREAM), (x, 2.35, 1.12), rot=(0.4, 0, 0), b=0, seg=1)
    box(p, (1.8, 0.45, 0.08), n, (0, 2.95, 0.6), b=0.02)
    p.mark('sign', (0, 2.95, 0.66))
    rod(p, (0.95, 2.7, 0.8), (0.95, 2.6, 1.2), 0.02, ir)
    sph(p, 0.08, K('glow', AMBER), (0.95, 2.5, 1.2), seg=8, rings=4)
    p.mark('light_0', (0, 2.2, 1.4))
    # a whip antenna on the roof, a cable down the back
    rod(p, (-0.8, 2.7, -0.6), (-0.8, 4.6, -0.6), 0.02, K('paint', WHITE))
    p.mark('lamp_0', (-0.8, 4.68, -0.6))
    rod(p, (0.9, 2.6, -0.82), (0.9, 0.1, -0.82), 0.04, K('rubber', 0x22282c))
    p.finish()


def junction():
    p = Prop('ms_junction'); g = K('paint', 0x6f8a7a); ir = K('metal', IRON)
    box(p, (1.2, 1.5, 0.6), g, (0, 0.85, 0), b=0.04)
    box(p, (1.3, 0.08, 0.7), g, (0, 1.64, 0), b=0.02)
    for x in (-0.28, 0.28): box(p, (0.5, 1.2, 0.03), K('paint', 0x5d7466), (x, 0.85, 0.31), b=0.01)
    box(p, (0.4, 0.3, 0.03), K('paint', SAFFRON), (-0.28, 1.2, 0.33), b=0, seg=1)
    for x in (-0.35, 0, 0.35): rod(p, (x, 0.1, -0.2), (x, 0.0, -0.9), 0.06, K('rubber', 0x22282c))
    rod(p, (0.5, 1.7, 0), (0.5, 2.1, 0), 0.02, ir)
    sph(p, 0.07, K('glow', 0x7dff9a), (0.5, 2.16, 0), seg=8, rings=4)
    p.finish()


def cable_drum():
    p = Prop('ms_cable_drum')
    for sz in (-0.45, 0.45): cyl(p, 0.75, 0.08, K('wood', WOOD), (0, 0.75, sz), RX, seg=20, b=0.01)
    cyl(p, 0.55, 0.82, K('rubber', 0x22282c), (0, 0.75, 0), RX, seg=18, b=0.02)
    cyl(p, 0.2, 1.05, K('wood', WOOD_DK), (0, 0.75, 0), RX, seg=10, b=0)
    rod(p, (0.4, 0.4, 0.3), (1.2, 0.05, 0.6), 0.05, K('rubber', 0x22282c))
    p.finish()


ALL = [office, yagi, dipole_tower, transformer, yard_pad, insulator_pole, kiosk, junction, cable_drum]

if __name__ == '__main__':
    want = [a for a in sys.argv[1:] if not a.startswith('-')]
    for f in ALL:
        if want and f.__name__ not in want: continue
        f()
    print('total tris', sum(sk.TRIS.values()))
