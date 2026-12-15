# Le quattro proposte di icona per l'app Casa, come SVG 1024x1024 a tutta superficie (iOS e Android applicano da
# soli la maschera), con i colori dell'app (casa_app/lib/theme.dart, Sistem). La A è l'icona dell'app.
# python gen_icons.py <cartella> [scala]: 1.1 per iOS (il disegno occupa circa il 57% del lato), 0.9 per le maskable.
import math, pathlib, sys

OUT = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else '.')
OUT.mkdir(parents=True, exist_ok=True)

N000, N050, N100, N150, N200 = '#FBFAF8', '#F1EEE9', '#E7E2D9', '#D9D2C6', '#C8C1B4'
N300, N400, N500, N600, N700 = '#B3ADA2', '#948E83', '#7A756D', '#5F5A52', '#463F38'
N800, N850, N900 = '#2B2A28', '#1F1D1B', '#141311'
MOSS, MOSS_STRONG, MOSS_DARK, MOSS_LIGHT = '#3F7D57', '#2A5E3E', '#6FBE90', '#95D6AF'
AMBER, AMBER_LIGHT, AMBER_PALE = '#E0A94B', '#EDC073', '#FFE3A8'

HEAD = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">'
SCALE = float(sys.argv[2]) if len(sys.argv) > 2 else 1.1


def group(markup, s=None):
    s = SCALE if s is None else s
    return f'<g transform="translate(512 512) scale({s}) translate(-512 -512)">{markup}</g>'


def pts(ps):
    return ' '.join(f'{x:.1f},{y:.1f}' for x, y in ps)


# La casa: pentagono con angoli arrotondati (tetto a 44 gradi), centrata nella zona sicura.
WALL_L, WALL_R, EAVE, BASE, APEX = 252, 772, 480, 780, 230


def house_inset(d):
    """Il pentagono rientrato di d: con un tratto largo 2d e giunti tondi ridà la casa con angoli di raggio d."""
    dx, dy = 512 - WALL_L, EAVE - APEX
    ln = math.hypot(dx, dy)
    ux, uy = dx / ln, -dy / ln          # direzione del tetto (sinistra -> colmo)
    nx, ny = dy / ln, dx / ln           # normale verso l'interno
    px, py = WALL_L + nx * d, EAVE + ny * d
    t = (WALL_L + d - px) / ux
    eave_y = py + uy * t
    apex_y = APEX + d / math.sin(math.atan2(dx, dy))
    return [(WALL_L + d, BASE - d), (WALL_L + d, eave_y), (512, apex_y), (WALL_R - d, eave_y), (WALL_R - d, BASE - d)]


HOUSE = f'M{WALL_L} {BASE}V{EAVE}L512 {APEX} {WALL_R} {EAVE}V{BASE}Z'


def icon_a():
    """A · Finestra accesa: la casa d'inchiostro sul fondo dell'app, una finestra accesa."""
    inner = house_inset(30)
    wx, wy, ws = 512, 610, 152
    return f'''{HEAD}
<defs>
<radialGradient id="halo" cx="{wx}" cy="{wy}" r="330" gradientUnits="userSpaceOnUse">
<stop offset="0" stop-color="{AMBER}" stop-opacity=".58"/><stop offset=".38" stop-color="{AMBER}" stop-opacity=".2"/><stop offset="1" stop-color="{AMBER}" stop-opacity="0"/>
</radialGradient>
<radialGradient id="pane" cx="{wx}" cy="{wy - 18}" r="{ws * 0.78:.0f}" gradientUnits="userSpaceOnUse">
<stop offset="0" stop-color="{AMBER_PALE}"/><stop offset="1" stop-color="{AMBER}"/>
</radialGradient>
<clipPath id="house"><path d="{HOUSE}"/></clipPath>
</defs>
<rect width="1024" height="1024" fill="{N050}"/>
{group(f'''<polygon points="{pts(inner)}" fill="{N900}" stroke="{N900}" stroke-width="60" stroke-linejoin="round"/>
<g clip-path="url(#house)"><circle cx="{wx}" cy="{wy}" r="330" fill="url(#halo)"/></g>
<rect x="{wx - ws / 2}" y="{wy - ws / 2}" width="{ws}" height="{ws}" rx="15" fill="url(#pane)"/>
<path d="M{wx} {wy - ws / 2}V{wy + ws / 2}M{wx - ws / 2} {wy}H{wx + ws / 2}" stroke="{N900}" stroke-width="12"/>''')}
</svg>'''


def iso(x, y, z, cx, top, k):
    return (cx + (x - y) * 0.8660254 * k, top + (x + y) * 0.5 * k - z * k)


def icon_b():
    """B · Tre piani: la casa in assonometria, i tre piani staccati come nel modello 3D, il primo acceso."""
    A, B, H, G, R = 330, 224, 84, 17, 112
    k = 0.98
    floors = 3
    zr = floors * H + floors * G           # base del tetto
    xs = [iso(x, y, 0, 0, 0, k)[0] for x in (0, A) for y in (0, B)]
    cx = 512 - (min(xs) + max(xs)) / 2
    ys = [iso(0, B / 2, zr + R, 0, 0, k)[1], iso(A, B, 0, 0, 0, k)[1]]
    top = 512 - (min(ys) + max(ys)) / 2 + 8
    P = lambda x, y, z: iso(x, y, z, cx, top, k)
    out = []
    for i in range(floors):
        z0 = i * (H + G)
        z1 = z0 + H
        lit = i == 1
        topc, leftc, rightc = (MOSS_LIGHT, MOSS_DARK, MOSS) if lit else (N050, N150, N400)
        out.append(f'<polygon points="{pts([P(0, 0, z1), P(A, 0, z1), P(A, B, z1), P(0, B, z1)])}" fill="{topc}"/>')
        out.append(f'<polygon points="{pts([P(0, B, z0), P(A, B, z0), P(A, B, z1), P(0, B, z1)])}" fill="{leftc}"/>')
        out.append(f'<polygon points="{pts([P(A, 0, z0), P(A, B, z0), P(A, B, z1), P(A, 0, z1)])}" fill="{rightc}"/>')
    # tetto a capanna, colmo lungo x
    out.append(f'<polygon points="{pts([P(0, 0, zr), P(A, 0, zr), P(A, B / 2, zr + R), P(0, B / 2, zr + R)])}" fill="{N300}"/>')
    out.append(f'<polygon points="{pts([P(0, B, zr), P(A, B, zr), P(A, B / 2, zr + R), P(0, B / 2, zr + R)])}" fill="{N000}"/>')
    out.append(f'<polygon points="{pts([P(A, 0, zr), P(A, B, zr), P(A, B / 2, zr + R)])}" fill="{N300}"/>')
    return f'{HEAD}\n<rect width="1024" height="1024" fill="{N900}"/>\n' + group('\n'.join(out)) + '\n</svg>'


def icon_c():
    """C · Interruttore: il contorno della casa e dentro l'interruttore acceso, verde muschio come nell'app."""
    tw, th = 300, 158
    tcx, tcy = 512, 628
    r = th / 2
    kr = r - 15
    return f'''{HEAD}
<rect width="1024" height="1024" fill="{N050}"/>
{group(f'''<polygon points="{pts(house_inset(26))}" fill="{N000}" stroke="{N900}" stroke-width="52" stroke-linejoin="round"/>
<rect x="{tcx - tw / 2}" y="{tcy - th / 2}" width="{tw}" height="{th}" rx="{r}" fill="{MOSS}"/>
<circle cx="{tcx + tw / 2 - r}" cy="{tcy + 5}" r="{kr}" fill="{N900}" opacity=".18"/>
<circle cx="{tcx + tw / 2 - r}" cy="{tcy}" r="{kr}" fill="{N000}"/>''')}
</svg>'''


def icon_d():
    """D · Striscia LED: il contorno della casa disegnato da una striscia di luce, aperta sulla porta."""
    d = f'M424 {BASE}H{WALL_L}V{EAVE}L512 {APEX} {WALL_R} {EAVE}V{BASE}H600'
    return f'''{HEAD}
<defs>
<linearGradient id="led" x1="252" y1="780" x2="772" y2="230" gradientUnits="userSpaceOnUse">
<stop offset="0" stop-color="{AMBER}"/><stop offset=".55" stop-color="{AMBER_LIGHT}"/><stop offset="1" stop-color="{AMBER_PALE}"/>
</linearGradient>
<filter id="wide" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="46"/></filter>
<filter id="near" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="16"/></filter>
</defs>
<rect width="1024" height="1024" fill="{N900}"/>
{group(f'''<path d="{HOUSE}" fill="{AMBER}" opacity=".08"/>
<path d="{d}" fill="none" stroke="{AMBER}" stroke-width="64" stroke-linecap="round" stroke-linejoin="round" opacity=".62" filter="url(#wide)"/>
<path d="{d}" fill="none" stroke="{AMBER_LIGHT}" stroke-width="48" stroke-linecap="round" stroke-linejoin="round" opacity=".85" filter="url(#near)"/>
<path d="{d}" fill="none" stroke="url(#led)" stroke-width="44" stroke-linecap="round" stroke-linejoin="round"/>
<path d="{d}" fill="none" stroke="#FFF6E2" stroke-width="12" stroke-linecap="round" stroke-dasharray="0 38" opacity=".9"/>''')}
</svg>'''


for name, fn in (('a', icon_a), ('b', icon_b), ('c', icon_c), ('d', icon_d)):
    (OUT / f'{name}.svg').write_text(fn(), encoding='utf-8')
