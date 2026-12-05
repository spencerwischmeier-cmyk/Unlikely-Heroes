# pictogram atlas: 8 x 4 cells of 128 px, white glyphs on transparent; drawn in a 100x100 box
I = {}
I['cup'] = '<path d="M22 38 h46 v22 a23 23 0 0 1 -46 0 z" fill="#fff"/><path d="M68 44 a12 12 0 0 1 0 24" stroke="#fff" stroke-width="7" fill="none"/><rect x="16" y="82" width="58" height="7" rx="3" fill="#fff"/><path d="M34 14 q6 8 0 16 M46 12 q6 9 0 18 M58 14 q6 8 0 16" stroke="#fff" stroke-width="5" fill="none" stroke-linecap="round"/>'
def gear(cx=50,cy=50,r=30,teeth=10,tw=11,th=10,hole=12):
  s=''
  for i in range(teeth):
    s+=f'<rect x="{cx-tw/2}" y="{cy-r-th+2}" width="{tw}" height="{th+4}" rx="2" fill="#fff" transform="rotate({i*360/teeth} {cx} {cy})"/>'
  s+=f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="#fff"/><circle cx="{cx}" cy="{cy}" r="{hole}" fill="#000"/>'
  return f'<mask id="m{cx}{cy}{r}"><rect width="100" height="100" fill="#fff"/><circle cx="{cx}" cy="{cy}" r="{hole}" fill="#000"/></mask><g mask="url(#m{cx}{cy}{r})">{s}</g>'
I['gear'] = gear()
I['nut'] = '<mask id="nm"><rect width="100" height="100" fill="#fff"/><circle cx="50" cy="50" r="15" fill="#000"/></mask><polygon mask="url(#nm)" points="50,12 83,31 83,69 50,88 17,69 17,31" fill="#fff"/>'
I['fish'] = '<path d="M12 50 C30 24 62 24 76 50 C62 76 30 76 12 50 Z" fill="#fff"/><path d="M74 50 L94 32 L90 50 L94 68 Z" fill="#fff"/><circle cx="30" cy="46" r="5" fill="#000"/>'
I['bread'] = '<path d="M14 62 C14 34 86 34 86 62 L86 76 L14 76 Z" fill="#fff"/><path d="M34 44 l8 14 M50 41 l8 15 M66 44 l7 13" stroke="#000" stroke-width="5" stroke-linecap="round"/>'
I['dumpling'] = '<path d="M12 66 C12 36 88 36 88 66 Z" fill="#fff"/><path d="M30 44 q4 8 8 0 q4 8 8 0 q4 8 8 0 q4 8 8 0" stroke="#000" stroke-width="4" fill="none"/><rect x="8" y="70" width="84" height="8" rx="4" fill="#fff"/>'
I['hat'] = '<path d="M28 62 C28 30 72 30 72 62 Z" fill="#fff"/><rect x="10" y="62" width="80" height="10" rx="5" fill="#fff"/><rect x="28" y="52" width="44" height="6" fill="#000"/>'
I['lantern'] = '<rect x="40" y="10" width="20" height="8" rx="3" fill="#fff"/><path d="M30 24 h40 l-4 50 h-32 z" fill="#fff"/><rect x="26" y="74" width="48" height="8" rx="3" fill="#fff"/><path d="M50 34 q10 14 0 28 q-10 -14 0 -28 z" fill="#000"/>'
I['kite'] = '<polygon points="50,8 80,42 50,76 20,42" fill="#fff"/><path d="M50 8 V76 M20 42 H80" stroke="#000" stroke-width="4"/><path d="M50 76 q-10 8 0 12 q10 4 0 10" stroke="#fff" stroke-width="5" fill="none"/>'
I['fruit'] = '<circle cx="50" cy="58" r="30" fill="#fff"/><path d="M50 30 q2 -14 12 -18" stroke="#fff" stroke-width="6" fill="none" stroke-linecap="round"/><path d="M54 24 q16 -10 26 2 q-14 8 -26 -2 z" fill="#fff"/>'
I['leaf'] = '<path d="M18 82 C18 34 50 14 86 14 C86 52 64 82 18 82 Z" fill="#fff"/><path d="M22 78 L70 30" stroke="#000" stroke-width="5" stroke-linecap="round"/>'
I['wrench'] = '<g transform="rotate(-45 50 50)"><rect x="43" y="34" width="14" height="58" rx="6" fill="#fff"/><path d="M30 10 h14 v18 h12 v-18 h14 v14 a20 20 0 0 1 -40 0 z" fill="#fff"/></g>'
I['bolt'] = '<polygon points="56,6 22,56 46,56 40,94 78,40 54,40 64,6" fill="#fff"/>'
I['cog_tea'] = I['cup']
I['arrow'] = '<polygon points="10,40 58,40 58,20 92,50 58,80 58,60 10,60" fill="#fff"/>'
I['bot'] = '<rect x="20" y="30" width="60" height="46" rx="12" fill="#fff"/><circle cx="38" cy="52" r="7" fill="#000"/><circle cx="62" cy="52" r="7" fill="#000"/><rect x="47" y="12" width="6" height="18" fill="#fff"/><circle cx="50" cy="12" r="6" fill="#fff"/><rect x="36" y="64" width="28" height="5" rx="2" fill="#000"/>'
I['radio'] = '<circle cx="50" cy="70" r="8" fill="#fff"/><path d="M34 54 a22 22 0 0 1 32 0 M22 42 a38 38 0 0 1 56 0 M10 30 a54 54 0 0 1 80 0" stroke="#fff" stroke-width="7" fill="none" stroke-linecap="round"/><rect x="46" y="74" width="8" height="20" fill="#fff"/>'
I['hook'] = '<circle cx="50" cy="14" r="8" stroke="#fff" stroke-width="6" fill="none"/><path d="M50 22 V62 a18 18 0 1 1 -32 -10" stroke="#fff" stroke-width="10" fill="none" stroke-linecap="round"/><polygon points="12,58 20,40 28,58" fill="#fff"/>'
I['flower'] = ''.join(f'<ellipse cx="50" cy="28" rx="11" ry="18" fill="#fff" transform="rotate({a} 50 50)"/>' for a in range(0,360,60)) + '<circle cx="50" cy="50" r="10" fill="#000"/>'
I['coin'] = gear(50,50,26,12,9,8,9)
I['box'] = '<path d="M50 10 L88 28 L88 72 L50 90 L12 72 L12 28 Z" fill="#fff"/><path d="M12 28 L50 46 L88 28 M50 46 V90" stroke="#000" stroke-width="5" fill="none"/>'
I['clock'] = '<circle cx="50" cy="50" r="38" fill="#fff"/><path d="M50 50 V24 M50 50 L68 60" stroke="#000" stroke-width="7" stroke-linecap="round"/>'
I['bird'] = '<path d="M10 52 q20 -26 40 -4 q20 -22 40 4 q-20 -8 -40 10 q-20 -18 -40 -10 z" fill="#fff"/>'
I['balloon'] = '<ellipse cx="50" cy="38" rx="28" ry="30" fill="#fff"/><path d="M36 66 L42 80 M64 66 L58 80" stroke="#fff" stroke-width="4"/><rect x="40" y="80" width="20" height="12" rx="2" fill="#fff"/>'
I['ticket'] = '<path d="M10 30 h80 v12 a8 8 0 0 0 0 16 v12 h-80 v-12 a8 8 0 0 0 0 -16 z" fill="#fff"/><path d="M64 30 V70" stroke="#000" stroke-width="4" stroke-dasharray="6 5"/>'
I['coffee_bag'] = I['cup']
I['warning'] = '<polygon points="50,8 94,88 6,88" fill="#fff"/><rect x="45" y="34" width="10" height="30" rx="3" fill="#000"/><circle cx="50" cy="75" r="6" fill="#000"/>'
I['crane'] = '<rect x="20" y="20" width="8" height="70" fill="#fff"/><rect x="20" y="16" width="70" height="10" fill="#fff"/><path d="M78 26 V52" stroke="#fff" stroke-width="4"/><path d="M78 52 a8 8 0 1 1 -8 6" stroke="#fff" stroke-width="5" fill="none"/><rect x="10" y="86" width="30" height="8" fill="#fff"/>'
I['vault'] = '<circle cx="50" cy="50" r="38" fill="#fff"/><circle cx="50" cy="50" r="22" fill="#000"/><circle cx="50" cy="50" r="14" fill="#fff"/>'+''.join(f'<rect x="47" y="24" width="6" height="12" fill="#fff" transform="rotate({a} 50 50)"/>' for a in range(0,360,60))
I['music'] = '<circle cx="30" cy="74" r="12" fill="#fff"/><circle cx="72" cy="66" r="12" fill="#fff"/><path d="M40 74 V20 L82 12 V66" stroke="#fff" stroke-width="7" fill="none"/>'
I['sail'] = '<path d="M50 10 V80 M50 14 L84 70 H50 Z M46 24 L18 70 H46 Z" fill="#fff" stroke="#fff" stroke-width="3"/><path d="M14 82 h72 l-8 10 h-56 z" fill="#fff"/>'
names = list(I.keys())
print(names, len(names))
cells = ''
for i,n in enumerate(names):
  x=(i%8)*128; y=(i//8)*128
  cells += f'<g transform="translate({x+14},{y+14}) scale(1.0)">{I[n]}</g>'
svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="512" viewBox="0 0 1024 512">{cells}</svg>'
open('atlas.html','w').write(f'<html><body style="margin:0;background:transparent">{svg}</body></html>')
open('names.txt','w').write('\n'.join(names))
