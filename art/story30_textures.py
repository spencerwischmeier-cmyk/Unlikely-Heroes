# Textures for the story30 beats (scripts/level/areas/y_story30.gd, scripts/cutscene/scene_haul.gd): the work-site
# notices pasted over Skyharbor's own posters, the tea house sign the haulers carry off, and the OUTBOUND tag on
# the packed-up city in the Crane Yard. Drawn here with Pillow (no Label3D), small (256 px wide) for the phone build.
#   python3 art/story30_textures.py      -> godot/textures/story30/*.png
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{ROOT}/godot/textures/story30'
FONTS = f'{ROOT}/godot/fonts'
os.makedirs(OUT, exist_ok=True)

def font(name, size): return ImageFont.truetype(f'{FONTS}/{name}', size)
BEBAS = lambda s: font('BebasNeue-Regular.ttf', s)
STENCIL = lambda s: font('SairaStencilOne-Regular.ttf', s)
SLAB = lambda s: font('ZillaSlab-Bold.ttf', s)
LILITA = lambda s: font('LilitaOne-Regular.ttf', s)

PAPER = (238, 228, 200, 255)
INK = (52, 38, 30, 255)
RED = (190, 62, 36, 255)

def centred(d, y, text, f, fill, w):
    tw = d.textlength(text, font=f)
    d.text(((w - tw) / 2, y), text, font=f, fill=fill)

def hard_hat(d, cx, cy, s, fill=(242, 176, 40, 255), line=INK):
    # dome, brim and a ridge: the work-site mark (no logo)
    d.pieslice([cx - s, cy - s, cx + s, cy + s], 180, 360, fill=fill, outline=line, width=4)
    d.rounded_rectangle([cx - s * 1.35, cy - 4, cx + s * 1.35, cy + s * 0.22], radius=6, fill=fill, outline=line, width=4)
    d.rectangle([cx - s * 0.14, cy - s * 0.98, cx + s * 0.14, cy - 4], fill=line)

def notice(name, head, lines, sign, old=None, tilt=-2.5):
    """a work-site notice (256 x 360) pasted over an older city poster (old: (colour, name)), a corner of it peeking out"""
    W, H = 256, 360
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    if old:
        # the city's own poster underneath, mostly covered: a coloured corner and part of a word peek out
        under = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        u = ImageDraw.Draw(under)
        u.rectangle([0, 0, W - 26, H - 40], fill=old[0])
        img.alpha_composite(under.rotate(4, resample=Image.BICUBIC, center=(W / 2, H / 2)))
    sheet = Image.new('RGBA', (W - 30, H - 34), PAPER)
    d = ImageDraw.Draw(sheet)
    w, h = sheet.size
    d.rectangle([0, 0, w - 1, h - 1], outline=(200, 186, 150, 255), width=2)
    d.rectangle([10, 10, w - 11, 64], fill=RED)
    centred(d, 12, head, BEBAS(54), (255, 240, 214, 255), w)
    hard_hat(d, w // 2, 116, 34)
    y = 150
    for ln in lines:
        f = SLAB(23) if len(ln) < 18 else SLAB(19)
        centred(d, y, ln, f, INK, w); y += 30
    d.line([30, h - 46, w - 30, h - 46], fill=(120, 96, 70, 255), width=2)
    centred(d, h - 40, sign, BEBAS(30), RED, w)
    sheet = sheet.rotate(tilt, resample=Image.BICUBIC, expand=True)
    img.alpha_composite(sheet, ((W - sheet.size[0]) // 2 + 4, (H - sheet.size[1]) // 2 + 6))
    # strips of tape at the top corners
    t = ImageDraw.Draw(img)
    for x in (30, W - 66):
        t.polygon([(x, 14), (x + 38, 8), (x + 41, 24), (x + 3, 30)], fill=(250, 244, 205, 190))
    img.save(f'{OUT}/{name}.png')

notice('notice_site', 'NOTICE', ['THIS HARBOUR', 'IS NOW A', 'WORK SITE.', 'Report for your shift.'], '- THE FOREMAN',
       old=((64, 128, 176, 255), 'REGATTA'))
notice('notice_shift', 'SHIFT TWO', ['ALL CREWS', 'TO THE MAST.', 'Bring your own tools.', 'And everyone else\'s.'],
       '- THE FOREMAN', old=((80, 150, 96, 255), 'KITE DAY'), tilt=2.0)
notice('notice_chairs', 'WORK SITE', ['NO LOITERING.', 'NO NAPPING.', 'NO CHAIRS.', 'Chairs are being collected.'],
       '- THE FOREMAN', old=((170, 92, 150, 255), 'JAZZ'), tilt=-1.5)

# the tea house's hanging sign (the haulers carry it off; it turns up again in the OUTBOUND pile)
W, H = 256, 128
img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.rounded_rectangle([2, 2, W - 3, H - 3], radius=18, fill=(122, 54, 40, 255), outline=(222, 172, 74, 255), width=6)
centred(d, 12, 'RUSTY KETTLE', LILITA(36), (250, 228, 170, 255), W)
centred(d, 62, 'TEA HOUSE', SLAB(26), (236, 196, 120, 255), W)
for x in (22, W - 22):
    d.ellipse([x - 7, H // 2 - 7, x + 7, H // 2 + 7], fill=(222, 172, 74, 255))
centred(d, 94, 'est. long ago', SLAB(16), (200, 150, 96, 255), W)
img.save(f'{OUT}/tea_sign.png')

# the shipping tag on the packed-up city
W, H = 256, 160
img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.polygon([(30, 4), (W - 4, 4), (W - 4, H - 4), (30, H - 4), (4, H / 2)], fill=(236, 214, 150, 255), outline=INK)
d.ellipse([16, H / 2 - 8, 32, H / 2 + 8], fill=(60, 50, 40, 255))
d.text((46, 12), 'OUTBOUND', font=STENCIL(34), fill=RED)
d.text((46, 60), 'FROM: SKYHARBOR', font=BEBAS(30), fill=INK)
d.text((46, 92), 'TO: OFF-WORLD', font=BEBAS(30), fill=INK)
d.text((46, 124), 'HANDLE WITH QUOTA', font=BEBAS(22), fill=(120, 96, 70, 255))
img.save(f'{OUT}/outbound_tag.png')
print('ok', sorted(os.listdir(OUT)))
