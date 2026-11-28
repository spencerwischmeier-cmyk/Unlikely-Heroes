"""The Yard look kit: Grudd's work-site pieces for the Crane Yard look pass (godot/models/yardkit/<name>.glb),
placed by godot/scripts/level/yard/yard_look.gd.

Same builder as the Routes/Docks/Mast kits. Game space: Y up, +Z is the front. Marks: sign (Label3D
lettering), light_* (OmniLights), beam (floodlight aim).

  yd_pad            a work pad 9 x 7 m: steel deck, hazard-striped edge, a navy underside tapering into the clouds
  yd_site_office    two shipping containers stacked into a site office: lit windows, a door, an outside
                    stair and landing, a railing on the roof, an AC box, a sign board
  yd_canteen        the crew canteen: a container with its serving hatch propped open, a striped awning, a
                    counter with mugs, a menu board, a stove pipe
  yd_barrier        a red-and-white striped jersey barrier, 2 m
  yd_flood_tower    a 14 m lattice floodlight tower with a six-lamp bank and a caged ladder
  yd_billboard      the Grudd Works billboard: a 12 x 4.5 m board on lattice legs, a maintenance catwalk and
                    gooseneck lamps (lettering in the game)
  yd_tool_cart      a wheeled tool cart: drawers, a vice, wrenches, an oil can
  yd_warn_sign      a yellow warning board on a post (joke text in the game)
  yd_goliath        a goliath gantry over the lift bridge: lattice legs into the clouds, a striped box girder
                    at 20 m with a sign board, sodium work lamps, an operator cab
  yd_goliath_load   its trolley with a container slung on ropes (travels along the beam in the game)

Run: python3 art/yard_look_kit.py [prop names...]      (pip bpy works headless)
"""
import sys, os, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import skyharbor_kit as sk
from skyharbor_kit import Prop, K, box, cyl, tor, sph, rod, RX, RZ

sk.OUT = os.path.normpath(os.path.join(HERE, '..', 'godot', 'models', 'yardkit'))
os.makedirs(sk.OUT, exist_ok=True)

IRON, STEEL, RUST, YEL, RED, CREAM = 0x2a3036, 0x7d8790, 0x8a4a2a, 0xf2b52e, 0xc8402c, 0xeee2c8
ORANGE, TEAL, NAVY, AMBER, DARK = 0xe0702a, 0x2f8e8b, 0x24405e, 0xffc070, 0x1c2026


def stripes(p, size, at, cols, axis=0, n=6, rot=(0, 0, 0)):
    L = size[axis]
    for k in range(n):
        s = list(size); s[axis] = L / n + 0.002
        c = list(at); c[axis] = at[axis] - L / 2 + (k + 0.5) * L / n
        box(p, tuple(s), K('paint', cols[k % len(cols)]), tuple(c), rot=rot, b=0, seg=1)


def pad():
    p = Prop('yd_pad'); W, D = 9.0, 7.0
    box(p, (W, 0.4, D), K('metal', 0x5d646a), (0, -0.2, 0), b=0.04)
    for k in range(7): box(p, (W - 0.4, 0.03, 0.08), K('metal', 0x4a5056), (0, 0.01, -D / 2 + 0.5 + k * 1.0), b=0, seg=1)
    for sz in (-1, 1): stripes(p, (W, 0.12, 0.3), (0, 0.03, sz * (D / 2 - 0.15)), [YEL, DARK], 0, 18)
    for sx in (-1, 1): stripes(p, (0.3, 0.12, D), (sx * (W / 2 - 0.15), 0.03, 0), [YEL, DARK], 2, 14)
    r = D / math.sqrt(2)
    cyl(p, r, 7.0, K('paint', 0x2b3446), (0, -3.9, 0), (0, math.pi / 4, 0), r2=r * 0.15, seg=4, b=0.04)
    for sx in (-1, 1):
        for sz in (-1, 1):
            rod(p, (sx * (W / 2 - 0.4), -0.4, sz * (D / 2 - 0.4)), (sx * 0.6, -6.5, sz * 0.6), 0.1, K('metal', IRON))
    p.finish()


def container_box(p, at, col, L=6.0, H=2.6, W=2.4):
    c = K('paint', col)
    box(p, (L, H, W), c, at, b=0.04)
    x0, y0, z0 = at
    for k in range(int(L / 0.4)):
        x = x0 - L / 2 + 0.2 + k * 0.4
        for sz in (-1, 1): box(p, (0.14, H - 0.3, 0.06), c, (x, y0, z0 + sz * (W / 2 + 0.02)), b=0, seg=1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1): box(p, (0.2, 0.2, 0.2), K('metal', IRON), (x0 + sx * (L / 2 - 0.08), y0 + sy * (H / 2 - 0.08), z0 + sz * (W / 2 - 0.08)), b=0.01)


def site_office():
    p = Prop('yd_site_office'); ir = K('metal', IRON)
    container_box(p, (0, 1.3, 0), 0x3f7f86)
    container_box(p, (0.6, 3.9, -0.1), ORANGE)
    for (x, y) in ((-1.8, 1.5), (1.6, 1.5), (-0.8, 4.1), (2.2, 4.1)):
        box(p, (1.3, 0.9, 0.08), K('glow', 0xffd9a0), (x, y, 1.25), b=0, seg=1)
        box(p, (1.5, 1.1, 0.1), K('paint', CREAM), (x, y, 1.23), b=0.02)
        box(p, (0.04, 0.9, 0.12), K('paint', CREAM), (x, y, 1.28), b=0, seg=1)
    box(p, (0.95, 2.1, 0.08), K('paint', 0x2d5b60), (0.0, 1.1, 1.24), b=0.02)
    sph(p, 0.05, K('brass'), (0.35, 1.1, 1.32), seg=8, rings=4)
    # outside stair to the upper door
    for k in range(9):
        box(p, (0.3, 0.06, 0.9), K('metal', STEEL), (-3.3 + k * 0.3, 0.25 + k * 0.29, 1.75), b=0, seg=1)
    box(p, (1.6, 0.08, 1.0), K('metal', STEEL), (0.0, 2.65, 1.75), b=0.01)
    for x in (-3.4, 0.8):
        rod(p, (x, 0, 2.2), (x, 3.6, 2.2), 0.03, K('paint', YEL))
    rod(p, (-3.4, 1.0, 2.2), (-0.8, 3.6, 2.2), 0.03, K('paint', YEL))
    rod(p, (-0.8, 3.6, 2.2), (0.8, 3.6, 2.2), 0.03, K('paint', YEL))
    box(p, (0.95, 2.0, 0.08), K('paint', 0x8a3a22), (0.0, 3.75, 1.14), b=0.02)
    # roof railing and AC box
    for x in (-2.4, -0.6, 1.2, 3.0):
        rod(p, (x, 5.2, -1.2), (x, 6.1, -1.2), 0.025, K('paint', YEL))
        rod(p, (x, 5.2, 1.0), (x, 6.1, 1.0), 0.025, K('paint', YEL))
    for z in (-1.2, 1.0): rod(p, (-2.4, 6.1, z), (3.0, 6.1, z), 0.025, K('paint', YEL))
    box(p, (1.0, 0.7, 0.8), K('paint', 0xd8d8d0), (2.6, 5.55, -0.4), b=0.03)
    cyl(p, 0.28, 0.06, K('metal', IRON), (2.6, 5.55, 0.02), RX, seg=14, b=0)
    # the sign board over the lower door
    box(p, (2.8, 0.6, 0.08), K('paint', DARK), (-1.0, 2.35, 1.27), b=0.02)
    p.mark('sign', (-1.0, 2.35, 1.33))
    p.mark('light_0', (0.0, 2.4, 2.2))
    sph(p, 0.09, K('glow', AMBER), (0.6, 2.3, 1.35), seg=8, rings=4)
    p.finish()


def canteen():
    p = Prop('yd_canteen'); ir = K('metal', IRON)
    container_box(p, (0, 1.3, 0), 0x4f8f45)
    # the hatch: a dark opening, the flap propped up as a canopy, a counter
    box(p, (3.0, 1.1, 0.05), K('paint', 0x2a1e18), (0, 1.55, 1.23), b=0, seg=1)
    box(p, (3.2, 0.06, 1.1), K('paint', 0x4f8f45), (0, 2.25, 1.75), rot=(-0.3, 0, 0), b=0.01)
    for x in (-1.5, 1.5): rod(p, (x, 0.95, 1.25), (x, 2.18, 2.25), 0.025, ir)
    box(p, (3.3, 0.08, 0.5), K('wood', 0xa8784a), (0, 0.98, 1.45), b=0.01)
    for k in range(5):
        cyl(p, 0.06, 0.13, K('paint', [CREAM, RED, TEAL][k % 3]), (-1.2 + k * 0.55, 1.08, 1.48), seg=10, b=0)
    box(p, (2.8, 1.0, 0.04), K('glow', 0xffc890), (0, 1.55, 1.2), b=0, seg=1)
    n = 8
    for k in range(n):
        x = -1.8 + (k + 0.5) * 3.6 / n
        box(p, (3.6 / n + 0.01, 0.05, 0.9), K('cloth', RED if k % 2 else CREAM), (x, 2.75, 1.65), rot=(0.4, 0, 0), b=0, seg=1)
    box(p, (1.6, 1.0, 0.06), K('paint', DARK), (2.2, 3.2, 1.25), b=0.02)
    p.mark('sign', (2.2, 3.2, 1.3))
    box(p, (3.0, 0.5, 0.06), K('paint', YEL), (-1.0, 3.0, 1.25), b=0.02)
    p.mark('sign_top', (-1.0, 3.0, 1.3))
    rod(p, (-2.4, 2.6, -0.6), (-2.4, 4.4, -0.6), 0.12, K('metal', 0x5a646e))
    cyl(p, 0.22, 0.2, K('metal', 0x5a646e), (-2.4, 4.5, -0.6), r2=0.1, seg=10, b=0)
    p.mark('light_0', (0, 2.0, 2.0))
    p.finish()


def barrier():
    p = Prop('yd_barrier')
    for k in range(4):
        x = -0.75 + k * 0.5
        col = RED if k % 2 == 0 else 0xf0eee8
        box(p, (0.5, 0.25, 0.6), K('paint', col), (x, 0.125, 0), b=0.01, seg=1)
        box(p, (0.5, 0.55, 0.22), K('paint', col), (x, 0.5, 0), b=0.03)
    box(p, (2.0, 0.06, 0.24), K('paint', 0xf0eee8), (0, 0.8, 0), b=0.01)
    sph(p, 0.06, K('glow', 0xffa040), (0.9, 0.86, 0), seg=8, rings=4)
    p.finish()


def flood_tower():
    p = Prop('yd_flood_tower'); y_ = K('paint', YEL); ir = K('metal', IRON)
    H = 14.0
    box(p, (2.0, 0.3, 2.0), K('metal', 0x4a535c), (0, 0.15, 0), b=0.03)
    for sx in (-1, 1):
        for sz in (-1, 1):
            rod(p, (sx * 0.85, 0.3, sz * 0.85), (sx * 0.45, H, sz * 0.45), 0.06, y_)
    for k in range(7):
        y0 = 0.3 + k * (H - 0.3) / 7; y1 = y0 + (H - 0.3) / 7
        w0 = 0.85 - 0.4 * (y0 / H); w1 = 0.85 - 0.4 * (y1 / H)
        for a, b_ in (((-w0, -w0), (w1, -w1)), ((w0, -w0), (w1, w1)), ((w0, w0), (-w1, w1)), ((-w0, w0), (-w1, -w1))):
            rod(p, (a[0], y0, a[1]), (b_[0], y1, b_[1]), 0.025, ir)
    box(p, (2.2, 0.15, 1.6), K('metal', STEEL), (0, H, 0.2), b=0.02)
    for x in (-1.0, 1.0): rod(p, (x, H, 1.0), (x, H + 0.9, 1.0), 0.025, y_)
    rod(p, (-1.0, H + 0.9, 1.0), (1.0, H + 0.9, 1.0), 0.025, y_)
    # the lamp bank, tilted down toward +Z
    box(p, (2.4, 1.4, 0.3), K('metal', DARK), (0, H + 1.4, 0.6), rot=(0.45, 0, 0), b=0.03)
    for i in range(3):
        for j in range(2):
            x = -0.8 + i * 0.8; y = H + 1.05 + j * 0.65
            cyl(p, 0.28, 0.12, K('glow', 0xfff0c8), (x, y, 0.78 - j * 0.29), (math.pi / 2 - 0.45, 0, 0), seg=12, b=0)
    for k in range(int(H / 0.5)):
        rod(p, (-0.3, 0.6 + k * 0.5, 0.75), (0.3, 0.6 + k * 0.5, 0.75), 0.015, ir)
    p.mark('light_0', (0, H + 1.2, 1.5))
    p.mark('lamp_0', (0, H + 2.4, 0.4))
    p.finish()


def billboard():
    p = Prop('yd_billboard'); y_ = K('paint', YEL); ir = K('metal', IRON)
    W, Hb = 12.0, 4.5
    for x in (-4.0, 4.0):
        for dz in (-0.6, 0.6):
            rod(p, (x, -14.0, dz - 0.4), (x, 5.0, dz - 0.4), 0.12, ir)
        for k in range(10):
            y0 = -14 + k * 1.9
            rod(p, (x, y0, -1.0), (x, y0 + 1.9, 0.2), 0.04, ir)
    box(p, (W + 0.4, Hb + 0.4, 0.3), y_, (0, 5.0 + Hb / 2, -0.3), b=0.04)
    box(p, (W, Hb, 0.1), K('paint', 0x2a2420), (0, 5.0 + Hb / 2, -0.1), b=0.01)
    stripes(p, (W + 0.4, 0.3, 0.06), (0, 5.0 + Hb + 0.3, -0.15), [YEL, DARK], 0, 24)
    # a big gear emblem on the left
    tor(p, 1.3, 0.22, K('paint', ORANGE), (-4.6, 7.25, 0.0), (math.pi / 2, 0, 0), seg=24, tube=6)
    for k in range(10):
        a = k * math.tau / 10
        box(p, (0.36, 0.4, 0.16), K('paint', ORANGE), (-4.6 + math.cos(a) * 1.6, 7.25 + math.sin(a) * 1.6, 0.0), rot=(0, 0, a), b=0.01)
    cyl(p, 0.4, 0.18, K('paint', CREAM), (-4.6, 7.25, 0.0), RX, seg=14, b=0)
    p.mark('sign', (1.1, 7.8, 0.02))
    p.mark('sign_sub', (1.1, 6.2, 0.02))
    # catwalk and gooseneck lamps
    box(p, (W, 0.08, 0.8), K('metal', STEEL), (0, 4.85, 0.35), b=0.01)
    for x in (-5.0, -1.7, 1.7, 5.0):
        rod(p, (x, 4.9, 0.7), (x, 5.8, 0.7), 0.02, y_)
        rod(p, (x, 9.7, -0.2), (x, 10.2, 0.9), 0.03, ir)
        cyl(p, 0.2, 0.15, ir, (x, 10.15, 1.0), r2=0.28, seg=10, b=0)
        sph(p, 0.1, K('glow', 0xfff0c8), (x, 10.05, 1.0), seg=8, rings=4)
    rod(p, (-6.0, 5.8, 0.7), (6.0, 5.8, 0.7), 0.02, y_)
    p.mark('light_0', (0, 9.6, 2.0))
    p.finish()


def tool_cart():
    p = Prop('yd_tool_cart'); r = K('paint', RED); ir = K('metal', IRON)
    box(p, (1.2, 0.8, 0.6), r, (0, 0.6, 0), b=0.03)
    for k in range(4):
        box(p, (1.1, 0.16, 0.03), K('paint', 0xa8301f), (0, 0.32 + k * 0.18, 0.31), b=0.005)
        box(p, (0.3, 0.03, 0.04), K('metal', STEEL), (0, 0.36 + k * 0.18, 0.33), b=0, seg=1)
    box(p, (1.3, 0.05, 0.7), K('metal', STEEL), (0, 1.03, 0), b=0.01)
    for sx in (-1, 1):
        for sz in (-1, 1):
            cyl(p, 0.09, 0.05, K('rubber', 0x22282c), (sx * 0.5, 0.09, sz * 0.24), RX, seg=10, b=0)
    rod(p, (-0.65, 1.0, -0.25), (-0.85, 1.1, -0.25), 0.02, ir)
    rod(p, (-0.85, 1.1, -0.25), (-0.85, 1.1, 0.25), 0.02, ir)
    box(p, (0.25, 0.15, 0.18), ir, (0.4, 1.13, -0.1), b=0.01)
    for k in range(3):
        rod(p, (-0.4 + k * 0.15, 1.07, -0.2), (-0.35 + k * 0.15, 1.07, 0.2), 0.015, K('metal', STEEL))
    cyl(p, 0.08, 0.2, K('paint', 0x3a6a3a), (0.2, 1.15, 0.15), seg=10, b=0)
    rod(p, (0.2, 1.25, 0.15), (0.32, 1.38, 0.15), 0.01, ir)
    p.finish()


def warn_sign():
    p = Prop('yd_warn_sign'); ir = K('metal', IRON)
    rod(p, (0, 0, 0), (0, 2.6, 0), 0.04, K('metal', STEEL))
    box(p, (0.5, 0.1, 0.5), K('metal', 0x4a535c), (0, 0.05, 0), b=0.01)
    box(p, (1.5, 1.0, 0.05), K('paint', YEL), (0, 2.2, 0.05), b=0.02)
    stripes(p, (1.5, 0.1, 0.06), (0, 2.75, 0.05), [YEL, DARK], 0, 10)
    box(p, (1.5, 0.08, 0.06), K('paint', DARK), (0, 1.66, 0.05), b=0, seg=1)
    p.mark('sign', (0, 2.18, 0.09))
    p.finish()


ALL = [pad, site_office, canteen, barrier, flood_tower, billboard, tool_cart, warn_sign]  # (+ the goliath below)


def goliath():
    """a goliath gantry over the lift bridge: two lattice legs 20.5 m apart (x +-10.25) standing on footings deep
    in the clouds, a box-girder beam at 20 m, sodium work lamps under it, red beacons at the ends; the trolley
    and its load are yd_goliath_load (they travel in the game)"""
    p = Prop('yd_goliath'); y_ = K('paint', YEL); ir = K('metal', IRON); hz = K('paint', DARK)
    S = 10.25; TOP = 20.0
    for sx in (-1, 1):
        x = sx * S
        for dz in (-1.2, 1.2):
            for dx in (-0.8, 0.8):
                rod(p, (x + dx * 1.6, -26.0, dz * 1.4), (x + dx, TOP, dz), 0.12, y_)
        for k in range(16):
            y0 = -26.0 + k * (TOP + 26.0) / 16; y1 = y0 + (TOP + 26.0) / 16
            rod(p, (x - 0.9, y0, -1.25), (x + 0.9, y1, -1.25), 0.05, ir)
            rod(p, (x - 0.9, y0, 1.25), (x + 0.9, y1, 1.25), 0.05, ir)
            rod(p, (x - 0.9, y1, -1.2), (x - 0.9, y1, 1.2), 0.04, ir)
            rod(p, (x + 0.9, y1, -1.2), (x + 0.9, y1, 1.2), 0.04, ir)
        # a hazard-striped knee brace up to the beam
        rod(p, (x, TOP - 5.0, 0), (x - sx * 3.5, TOP, 0), 0.16, y_)
    # the beam: a yellow box girder with hazard stripes along the bottom, a walkway on top
    box(p, (2 * S + 4.0, 2.4, 2.2), y_, (0, TOP + 1.2, 0), b=0.06)
    stripes(p, (2 * S + 4.0, 0.35, 0.06), (0, TOP + 0.2, 1.12), [YEL, DARK], 0, 36)
    stripes(p, (2 * S + 4.0, 0.35, 0.06), (0, TOP + 0.2, -1.12), [YEL, DARK], 0, 36)
    box(p, (2 * S + 4.0, 0.08, 1.0), K('metal', STEEL), (0, TOP + 2.45, 0.6), b=0.01)
    for k in range(12):
        x = -S - 1.5 + k * (2 * S + 3.0) / 11
        rod(p, (x, TOP + 2.45, 1.1), (x, TOP + 3.4, 1.1), 0.025, y_)
    rod(p, (-S - 2.0, TOP + 3.4, 1.1), (S + 2.0, TOP + 3.4, 1.1), 0.025, y_)
    # the sign board on the front face (+Z), lettering in the game
    box(p, (12.0, 1.7, 0.12), hz, (0, TOP + 1.2, 1.16), b=0.02)
    p.mark('sign', (0, TOP + 1.2, 1.25))
    # sodium work lamps under the beam
    for i, x in enumerate((-6.0, 0.0, 6.0)):
        box(p, (0.9, 0.3, 0.6), ir, (x, TOP - 0.15, 0.6), b=0.02)
        box(p, (0.75, 0.05, 0.45), K('glow', 0xffa040), (x, TOP - 0.32, 0.6), b=0, seg=1)
        p.mark('light_%d' % i, (x, TOP - 1.0, 0.6))
    p.mark('lamp_l', (-S - 2.0, TOP + 2.6, 0))
    p.mark('lamp_r', (S + 2.0, TOP + 2.6, 0))
    # an operator's cab hung under the east end
    box(p, (2.4, 2.0, 2.0), K('paint', ORANGE), (S - 3.0, TOP - 1.2, 0.2), b=0.05)
    box(p, (2.2, 0.8, 0.05), K('glow', 0xffd9a0), (S - 3.0, TOP - 1.0, 1.22), b=0, seg=1)
    p.finish()


def goliath_load():
    """the gantry's trolley with a container slung under it on four ropes (origin at the trolley, on the beam)"""
    p = Prop('yd_goliath_load'); ir = K('metal', IRON)
    box(p, (3.0, 1.2, 2.8), K('paint', DARK), (0, 0.4, 0), b=0.05)
    for sx in (-1, 1): cyl(p, 0.4, 2.9, K('metal', STEEL), (sx * 0.9, 0.4, 0), RX, seg=12, b=0.01)
    box(p, (2.2, 0.4, 1.4), K('paint', YEL), (0, -8.0, 0), b=0.04)
    for sx in (-1, 1):
        rod(p, (sx * 0.6, -0.2, 0), (sx * 0.6, -7.8, 0), 0.03, ir)
        for sz in (-1, 1): rod(p, (sx * 0.8, -8.2, sz * 0.5), (sx * 2.6, -9.6, sz * 1.0), 0.02, ir)
    container_box(p, (0, -11.0, 0), 0x2f6f9e, L=6.0, H=2.6, W=2.4)
    p.finish()


ALL += [goliath, goliath_load]

if __name__ == '__main__':
    want = [a for a in sys.argv[1:] if not a.startswith('-')]
    for f in ALL:
        if want and f.__name__ not in want: continue
        f()
    print('total tris', sum(sk.TRIS.values()))
