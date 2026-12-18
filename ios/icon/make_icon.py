#!/usr/bin/env python3
"""Generates the Craft World app icon concepts as SVG (1024x1024).

Usage: python3 make_icon.py OUTDIR
Writes concept_a.svg, concept_b.svg, concept_c.svg into OUTDIR, plus AppIcon.svg (= concept A, the chosen icon).
Rasterize AppIcon.svg to a 1024x1024 opaque PNG (e.g. headless Chrome --screenshot --window-size=1024,1024
--force-device-scale-factor=1) and save it as ../KupAda/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png.
Check with: sips -g hasAlpha (must say "no").
Palette comes from the game's own world (index.html: block palettes, BALLOON_LOOK).
"""
import math
import os
import sys

S = 1024
C30 = math.cos(math.radians(30))


def hexrgb(h):
    h = h.lstrip('#')
    return [int(h[i:i + 2], 16) for i in (0, 2, 4)]


def rgbhex(c):
    return '#%02x%02x%02x' % tuple(max(0, min(255, int(round(v)))) for v in c)


def shade(h, f):
    return rgbhex([v * f for v in hexrgb(h)])


def mix(a, b, t):
    a, b = hexrgb(a), hexrgb(b)
    return rgbhex([a[i] + (b[i] - a[i]) * t for i in range(3)])


class Iso:
    """Isometric unit-cube renderer: +x goes right-down, +y left-down, +z up."""

    def __init__(self, cx, cy, s):
        self.cx, self.cy, self.s = cx, cy, s
        self.cubes = {}

    def p(self, x, y, z):
        return (self.cx + (x - y) * self.s * C30, self.cy + (x + y) * self.s * 0.5 - z * self.s)

    def add(self, x, y, z, top, left=None, right=None, h=1.0, lit=(1.06, 0.86, 0.68)):
        self.cubes[(x, y, z)] = (top, left or top, right or left or top, h, lit)

    def poly(self, pts, fill, extra=''):
        d = ' '.join('%.1f,%.1f' % q for q in pts)
        return '<polygon points="%s" fill="%s" stroke="%s" stroke-width="1.5" stroke-linejoin="round"%s/>' % (d, fill, fill, extra)

    def svg(self, deco=None):
        out = []
        occ = self.cubes
        for (x, y, z) in sorted(occ, key=lambda k: (k[0] + k[1] + k[2], k[2])):
            top, left, right, h, lit = occ[(x, y, z)]
            P = self.p
            t = z + h
            if (x, y, z + 1) not in occ:
                out.append(self.poly([P(x, y, t), P(x + 1, y, t), P(x + 1, y + 1, t), P(x, y + 1, t)], shade(top, lit[0])))
            if (x, y + 1, z) not in occ:
                out.append(self.poly([P(x, y + 1, z), P(x + 1, y + 1, z), P(x + 1, y + 1, t), P(x, y + 1, t)], shade(left, lit[1])))
            if (x + 1, y, z) not in occ:
                out.append(self.poly([P(x + 1, y, z), P(x + 1, y + 1, z), P(x + 1, y + 1, t), P(x + 1, y, t)], shade(right, lit[2])))
            if deco and (x, y, z) in deco:
                out.append(deco[(x, y, z)](self, x, y, z))
        return '\n'.join(out)


def face_rect(iso, x, y, z, face, u0, v0, u1, v1, fill):
    """A rectangle painted on a cube face; u along the face, v up (0..1)."""
    P = iso.p
    if face == 'left':   # the +y face, u runs along x
        f = lambda u, v: P(x + u, y + 1, z + v)
    else:                # the +x face, u runs along y
        f = lambda u, v: P(x + 1, y + u, z + v)
    pts = [f(u0, v0), f(u1, v0), f(u1, v1), f(u0, v1)]
    return '<polygon points="%s" fill="%s"/>' % (' '.join('%.1f,%.1f' % q for q in pts), fill)


def balloon(bx, by, R, cols, gid):
    """Smooth hot-air balloon: envelope with vertical gores, ropes and a basket."""
    neck = by + R * 1.22
    env = ('M %.1f %.1f A %.1f %.1f 0 0 1 %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f L %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f Z' % (
        bx - R, by, R, R, bx + R, by,
        bx + R, by + R * 0.62, bx + R * 0.36, by + R * 0.98, bx + R * 0.27, neck,
        bx - R * 0.27, neck,
        bx - R * 0.36, by + R * 0.98, bx - R, by + R * 0.62, bx - R, by))
    o = ['<defs><clipPath id="env%s"><path d="%s"/></clipPath>' % (gid, env),
         '<radialGradient id="shine%s" cx="0.34" cy="0.28" r="0.75">'
         '<stop offset="0" stop-color="#ffffff" stop-opacity="0.45"/>'
         '<stop offset="0.45" stop-color="#ffffff" stop-opacity="0"/>'
         '<stop offset="1" stop-color="#3a1030" stop-opacity="0.32"/></radialGradient></defs>']
    # ropes + basket first (behind nothing; basket under envelope)
    bw, bh, btop = R * 0.42, R * 0.34, neck + R * 0.42
    o.append('<g stroke="#7a4a26" stroke-width="%.1f" stroke-linecap="round">' % (R * 0.045))
    o.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f"/>' % (bx - R * 0.25, neck - 4, bx - bw / 2 + 4, btop))
    o.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f"/></g>' % (bx + R * 0.25, neck - 4, bx + bw / 2 - 4, btop))
    o.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%.1f" fill="#b8823e"/>' % (bx - bw / 2, btop, bw, bh, R * 0.05))
    o.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%.1f" fill="#8a5a30"/>' % (bx - bw / 2 - R * 0.03, btop - R * 0.02, bw + R * 0.06, R * 0.09, R * 0.04))
    o.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#8a5a30" opacity="0.55"/>' % (bx + bw * 0.12, btop + R * 0.07, bw * 0.38 - R * 0.05, bh - R * 0.07))
    # envelope
    o.append('<g clip-path="url(#env%s)">' % gid)
    o.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s"/>' % (bx - R, by - R, 2 * R, 2.3 * R, cols[0]))
    for i, rx in enumerate([0.72, 0.42, 0.14]):
        o.append('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s"/>' % (bx, by + R * 0.12, R * rx, R * 1.5, cols[(i + 1) % len(cols)]))
    o.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="url(#shine%s)"/>' % (bx - R, by - R, 2 * R, 2.3 * R, gid))
    o.append('</g>')
    o.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%.1f" fill="#8a5a30"/>' % (bx - R * 0.3, neck - R * 0.06, R * 0.6, R * 0.1, R * 0.04))
    return '\n'.join(o)


def cloud(x, y, w, fill='#ffffff', op=0.95):
    h = w * 0.28
    return ('<g fill="%s" opacity="%.2f"><rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%.1f"/>'
            '<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%.1f"/></g>' % (
                fill, op, x, y, w, h, h / 2, x + w * 0.2, y - h * 0.55, w * 0.45, h, h / 2))


def sky(id_, stops):
    s = ''.join('<stop offset="%.2f" stop-color="%s"/>' % st for st in stops)
    return ('<defs><linearGradient id="%s" x1="0" y1="0" x2="0" y2="1">%s</linearGradient></defs>'
            '<rect width="%d" height="%d" fill="url(#%s)"/>' % (id_, s, S, S, id_))


def doc(body):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n%s\n</svg>\n' % (S, S, S, S, body))


# game palette
GRASS = '#7cc75a'
SAND = '#f3dcae'
ROCK = '#e6a77c'      # warm sandstone sides (Kapadokya stone family)
ROCK2 = '#c9805f'
WHITE = '#f6f3ea'
BLUE = '#2f6fd0'
PINK = '#f08aa8'
LOG = '#7a5236'
GOLD = '#f2c94c'
WATER = '#2a9ab0'


def sparkle(x, y, r, fill='#ffffff'):
    k = r * 0.22
    return '<path d="M %.1f %.1f Q %.1f %.1f %.1f %.1f Q %.1f %.1f %.1f %.1f Q %.1f %.1f %.1f %.1f Q %.1f %.1f %.1f %.1f Z" fill="%s"/>' % (
        x, y - r, x + k, y - k, x + r, y, x + k, y + k, x, y + r, x - k, y + k, x - r, y, x - k, y - k, x, y - r, fill)


def gold_glint(iso, x, y, z):
    o = [face_rect(iso, x, y, z, 'left', 0.16, 0.16, 0.84, 0.84, '#ffe27a'),
         face_rect(iso, x, y, z, 'right', 0.16, 0.16, 0.84, 0.84, '#f4b52c')]
    px, py = iso.p(x + 1, y + 1, z + 0.75)
    o.append(sparkle(px - iso.s * 0.42, py - iso.s * 0.05, iso.s * 0.32))
    return '\n'.join(o)


def island(iso):
    """Floating island: grass top with a sand beach on the front edges, stepped warm rock underneath.
    Each step down is two cubes tall so it stays visible in true isometric view."""
    for x in range(5):
        for y in range(5):
            top = SAND if (x == 4 or y == 4) else GRASS
            iso.add(x, y, 0, top, ROCK, ROCK)
    for z in (-1, -2):
        for x in range(1, 4):
            for y in range(1, 4):
                iso.add(x, y, z, ROCK, ROCK2, ROCK2)
    for z in (-3, -4):
        iso.add(2, 2, z, ROCK2, shade(ROCK2, 0.88), shade(ROCK2, 0.88))
    # a gold block showing in the rock (gold to dig)
    iso.add(3, 3, -2, '#ffd84a', '#ffc93a', '#e9a21c', lit=(1, 1, 1))
    deco = {(3, 3, -2): gold_glint}
    # white house with a blue flat roof (Aegean village look from the game's first world)
    for x in (0, 1):
        iso.add(x, 3, 1, WHITE)
        iso.add(x, 3, 2, BLUE, h=0.34)
    iso.add(0, 2, 1, WHITE)
    iso.add(0, 2, 2, BLUE, h=0.34)
    iso.add(1, 2, 1, WHITE)
    iso.add(1, 2, 2, BLUE, h=0.34)
    deco[(1, 3, 1)] = lambda i, x, y, z: face_rect(i, x, y, z, 'right', 0.3, 0.0, 0.7, 0.66, '#2a5fb8')
    deco[(0, 3, 1)] = lambda i, x, y, z: face_rect(i, x, y, z, 'left', 0.28, 0.32, 0.72, 0.74, '#6fb0f0')
    deco[(1, 2, 1)] = lambda i, x, y, z: face_rect(i, x, y, z, 'right', 0.28, 0.32, 0.72, 0.74, '#6fb0f0')
    # pink blossom tree on the right
    iso.add(3, 1, 1, LOG)
    iso.add(3, 1, 2, LOG)
    for c in [(3, 1, 3), (4, 1, 3), (3, 2, 3), (2, 1, 3), (3, 0, 3), (3, 1, 4)]:
        iso.add(c[0], c[1], c[2], PINK)
    return deco


def concept_a():
    """Island + big balloon: floating cube island with house and pink tree, striped balloon as the hero."""
    b = [sky('skyA', [(0, '#4ab2f0'), (0.5, '#9fd8f7'), (0.72, '#dfe4f6'), (0.88, '#ffdccb'), (1, '#ffc596')])]
    b.append(cloud(70, 200, 220))
    b.append(cloud(560, 800, 260, op=0.92))
    iso = Iso(398, 392, 72)
    deco = island(iso)
    b.append(iso.svg(deco))
    b.append(balloon(786, 246, 146, ['#e0453a', '#f2c94c'], 'A'))
    return doc('\n'.join(b))


def voxel_balloon(cx, top, u, cols):
    """The game's own stepped balloon: slices of a ball cut into coloured gores, seen from the front."""
    layers = [(1.4, 0.3), (2.6, 0.5), (3.6, 0.7), (4.2, 0.8), (4.2, 0.8), (3.6, 0.7), (2.6, 0.6), (1.5, 0.5)]
    o = []
    y = top
    for k, (w, h) in enumerate(layers):
        w, h = w * u, h * u
        gw = w / 6
        for i in range(6):
            f = 1.12 - 0.06 * i
            o.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s"/>' % (cx - w / 2 + gw * i - 0.5, y - 0.5, gw + 1, h + 1, shade(cols[i % len(cols)], f)))
        o.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#000" opacity="0.10"/>' % (cx - w / 2, y + h * 0.82, w, h * 0.18))
        y += h
    bottom = y
    bw = u * 1.2
    o.append('<g stroke="#8a5a30" stroke-width="%.1f">' % (u * 0.07))
    o.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f"/>' % (cx - 0.7 * u, bottom, cx - bw / 2 + 5, bottom + u * 0.9))
    o.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f"/></g>' % (cx + 0.7 * u, bottom, cx + bw / 2 - 5, bottom + u * 0.9))
    by = bottom + u * 0.9
    o.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#b8823e"/>' % (cx - bw / 2, by, bw, u * 0.7))
    o.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#8a5a30"/>' % (cx, by, bw / 2, u * 0.7))
    return '\n'.join(o)


def concept_b():
    """Balloon-dominant: the game's stepped rainbow balloon, a little island far below."""
    b = [sky('skyB', [(0, '#3aa8e8'), (0.55, '#9fdcf2'), (0.85, '#fde7d6'), (1, '#ffd0a8')])]
    b.append(cloud(70, 560, 200))
    b.append(cloud(790, 250, 180, op=0.9))
    b.append(voxel_balloon(560, 110, 125, ['#e0453a', '#ff9a3a', '#f2c94c', '#2aa85a', '#3a7ae0', '#9a4ad8']))
    iso = Iso(250, 800, 46)
    for x in range(3):
        for y in range(3):
            iso.add(x, y, 0, SAND if (x == 2 or y == 2) else GRASS, ROCK, ROCK)
    for z in (-1, -2):
        for x in range(2):
            for y in range(2):
                iso.add(x, y, z, ROCK2)
    iso.add(0, 1, 1, WHITE)
    iso.add(0, 1, 2, BLUE, h=0.4)
    b.append(iso.svg())
    return doc('\n'.join(b))


def concept_c():
    """No island: a chunky cube sailboat on turquoise sea at golden hour, sun behind."""
    b = [sky('skyC', [(0, '#ff9fb8'), (0.45, '#ffc48a'), (0.62, '#ffe2a0'), (0.62, '#38b8c8'), (1, '#1f7f9a')])]
    b.append('<circle cx="512" cy="560" r="230" fill="#fff1b8" opacity="0.9"/>')
    b.append('<rect x="0" y="635" width="1024" height="389" fill="#38b8c8"/>')
    b.append('<rect x="0" y="635" width="1024" height="389" fill="url(#seaShade)"/>')
    b.append('<defs><linearGradient id="seaShade" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#38b8c8"/><stop offset="1" stop-color="#1f7f9a"/></linearGradient></defs>')
    for i, (x, y, w) in enumerate([(120, 700, 160), (700, 720, 200), (300, 860, 240), (760, 900, 140)]):
        b.append('<rect x="%d" y="%d" width="%d" height="18" rx="9" fill="#ffffff" opacity="0.5"/>' % (x, y, w))
    # hull
    iso = Iso(470, 520, 86)
    for x in range(5):
        iso.add(x, 0, 0, '#c96a3a', '#b8823e', '#8a5a30')
        iso.add(x, 1, 0, '#c96a3a', '#b8823e', '#8a5a30')
    iso.add(2, 0, 1, LOG)
    iso.add(2, 0, 2, LOG)
    iso.add(2, 0, 3, LOG)
    b.append(iso.svg())
    # sails as flat triangles
    m = iso.p(2.5, 0.5, 4.2)
    base = iso.p(2.5, 0.5, 1.1)
    b.append('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="#fafafa"/>' % (m[0] + 8, m[1] - 30, m[0] + 8, base[1] - 10, m[0] + 230, base[1] - 30))
    b.append('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="#e0453a"/>' % (m[0] - 8, m[1] - 10, m[0] - 8, base[1] - 20, m[0] - 170, base[1] - 30))
    b.append(balloon(830, 200, 80, ['#3a7ae0', '#fafafa'], 'C'))
    return doc('\n'.join(b))


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else '.'
    os.makedirs(out, exist_ok=True)
    for name, fn in (('concept_a', concept_a), ('concept_b', concept_b), ('concept_c', concept_c)):
        with open(os.path.join(out, name + '.svg'), 'w') as f:
            f.write(fn())
    with open(os.path.join(out, 'AppIcon.svg'), 'w') as f:
        f.write(concept_a())
