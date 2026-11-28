"""The Hub kit: the Dock Plaza's district fingerposts (godot/models/hubkit/<name>.glb), placed by
godot/scripts/level/plaza/plaza_hub.gd.

  hb_post            a cast-iron fingerpost: fluted shaft, a collar, a lamp finial (light_0), a little plinth
  hb_arrow_<colour>  an arrow board 1.9 m long pointing along +X (origin at the post end), painted rim, brass
                     tip; the game writes the district name on both faces (marks sign / sign_back)

Run: python3 art/hub_kit.py      (pip bpy works headless)
"""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import skyharbor_kit as sk
from skyharbor_kit import Prop, K, box, cyl, sph, rod, RX, RZ

sk.OUT = os.path.normpath(os.path.join(HERE, '..', 'godot', 'models', 'hubkit'))
os.makedirs(sk.OUT, exist_ok=True)

IRON, CREAM, AMBER = 0x24303a, 0xf1e3c6, 0xffb455
COLOURS = {'teal': 0x2f9e9b, 'saffron': 0xe0a22e, 'rust': 0xb8452f, 'plum': 0x7d4e8e, 'navy': 0x24405e, 'leaf': 0x4f8f45}


def post():
    p = Prop('hb_post'); ir = K('metal', IRON); br = K('brass')
    cyl(p, 0.42, 0.3, K('paint', 0x5a646e), (0, 0.15, 0), seg=8, b=0.03)
    cyl(p, 0.2, 0.3, ir, (0, 0.45, 0), r2=0.14, seg=12, b=0.02)
    for k in range(8):
        a = k * math.tau / 8
        rod(p, (math.cos(a) * 0.1, 0.6, math.sin(a) * 0.1), (math.cos(a) * 0.075, 4.3, math.sin(a) * 0.075), 0.03, ir)
    cyl(p, 0.1, 3.8, ir, (0, 2.45, 0), r2=0.08, seg=10, b=0)
    for y in (1.2, 4.35): cyl(p, 0.14, 0.12, br, (0, y, 0), seg=12, b=0.01)
    cyl(p, 0.06, 0.4, ir, (0, 4.6, 0), seg=8, b=0)
    cyl(p, 0.22, 0.12, ir, (0, 4.85, 0), r2=0.12, seg=10, b=0)
    sph(p, 0.17, K('glow', AMBER), (0, 5.02, 0), seg=10, rings=6)
    cyl(p, 0.24, 0.1, ir, (0, 5.2, 0), r2=0.05, seg=10, b=0)
    sph(p, 0.05, br, (0, 5.3, 0), seg=8, rings=4)
    p.mark('light_0', (0, 5.0, 0))
    p.finish()


def arrow(name, col):
    p = Prop('hb_arrow_' + name); c = K('paint', col); cr = K('paint', CREAM); br = K('brass')
    L, H = 1.6, 0.34
    box(p, (L, H, 0.07), c, (0.12 + L / 2, 0, 0), b=0.015)
    box(p, (L - 0.08, H - 0.1, 0.08), cr, (0.12 + L / 2, 0, 0), b=0.005, seg=1)
    # the point: two slanted halves
    for s in (-1, 1):
        box(p, (0.3, 0.07, 0.072), c, (0.12 + L + 0.11, s * H * 0.25, 0), rot=(0, 0, -s * 0.85), b=0.01)
    box(p, (0.2, 0.2, 0.072), c, (0.12 + L + 0.05, 0, 0), rot=(0, 0, math.pi / 4), b=0.01)
    box(p, (0.14, H + 0.06, 0.12), K('metal', IRON), (0.08, 0, 0), b=0.02)
    sph(p, 0.04, br, (0.12 + L + 0.28, 0, 0), seg=8, rings=4)
    p.mark('sign', (0.12 + L / 2, 0, 0.05))
    p.mark('sign_back', (0.12 + L / 2, 0, -0.05))
    p.finish()


if __name__ == '__main__':
    post()
    for n, c in COLOURS.items(): arrow(n, c)
    print('total tris', sum(sk.TRIS.values()))
