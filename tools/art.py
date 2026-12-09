"""Juice Ronin pixel art generator (own art). One style for every sprite:
- 1px outline in OUTLINE color around every shape (outside), light from top-left,
- hue-shifted 5-step ramps (shadows cooler/purpler, lights warmer), crisp bands, no AA, no dithering inside sprites.
python tools/art.py -> src/ReplicatedStorage/JuiceRonin/Sprites.luau + tools/out/sheet.png
"""
import colorsys, math, os, random
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTLINE = (34, 22, 32)
ALPHABET = ".0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz!#$%&()*+,-/:;<=>?@^_{|}~"
SPRITES = {}


def hx(h):
    return ((h >> 16) & 255, (h >> 8) & 255, h & 255)


def ramp(base, n=5):
    """dark2, dark, base, light, highlight (hue shifted)."""
    r, g, b = [c / 255 for c in (hx(base) if isinstance(base, int) else base)]
    h, s, v = colorsys.rgb_to_hsv(r, g, b)

    def shift(dh, ds, dv):
        hh = (h + dh) % 1
        return tuple(int(round(c * 255)) for c in colorsys.hsv_to_rgb(hh, min(1, max(0, s + ds)), min(1, max(0, v * dv))))

    # shadows rotate toward purple/blue, lights toward yellow
    toward = lambda target, amt: ((target - h + 0.5) % 1 - 0.5) * amt
    return [
        shift(toward(0.75, 0.12), 0.12, 0.55),
        shift(toward(0.75, 0.06), 0.06, 0.78),
        tuple(int(c * 255) for c in (r, g, b)),
        shift(toward(0.15, 0.06), -0.08, 1.15),
        shift(toward(0.15, 0.10), -0.35, 1.35),
    ]


class Spr:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.p = [[None] * w for _ in range(h)]

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.p[y][x]
        return None

    def set(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.p[y][x] = c

    # ---- shapes
    def ball(self, cx, cy, rx, ry, rp, light=(-0.55, -0.7), spec=True, bands=(-0.25, 0.3, 0.72)):
        lx, ly = light
        lz = math.sqrt(max(0, 1 - lx * lx - ly * ly))
        for y in range(self.h):
            for x in range(self.w):
                u, v = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
                d = u * u + v * v
                if d <= 1:
                    nz = math.sqrt(1 - d)
                    i = u * lx + v * ly + nz * lz
                    if d > 0.82 and u + v > 0.3:
                        c = rp[0]
                    elif i < bands[0]:
                        c = rp[1]
                    elif i < bands[1]:
                        c = rp[2]
                    elif i < bands[2] or not spec:
                        c = rp[3]
                    else:
                        c = rp[4]
                    self.p[y][x] = c

    def ellipse(self, cx, cy, rx, ry, c):
        for y in range(self.h):
            for x in range(self.w):
                if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1:
                    self.p[y][x] = c

    def poly(self, pts, c):
        for y in range(self.h):
            for x in range(self.w):
                if inside(pts, x + 0.5, y + 0.5):
                    self.p[y][x] = c

    def line(self, x0, y0, x1, y1, c, t=1):
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
        for i in range(n + 1):
            x = x0 + (x1 - x0) * i / n
            y = y0 + (y1 - y0) * i / n
            for dy in range(t):
                for dx in range(t):
                    self.set(round(x - (t - 1) / 2 + dx - 0.01), round(y - (t - 1) / 2 + dy - 0.01), c)

    def rect(self, x, y, w, h, c):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.set(xx, yy, c)

    def shade_flat(self, rp_map):
        """auto-shade flat colored areas: top edge lighter, bottom/right edge darker. rp_map: base color -> ramp"""
        src = [row[:] for row in self.p]
        for y in range(self.h):
            for x in range(self.w):
                c = src[y][x]
                if c is None or c not in rp_map:
                    continue
                rp = rp_map[c]
                up = src[y - 1][x] if y > 0 else None
                dn = src[y + 1][x] if y < self.h - 1 else None
                rt = src[y][x + 1] if x < self.w - 1 else None
                lf = src[y][x - 1] if x > 0 else None
                if up != c and up not in (None,) and False:
                    pass
                if up is None or (up not in rp_map and up != c):
                    self.p[y][x] = rp[3]
                elif dn is None or (dn not in rp_map and dn != c):
                    self.p[y][x] = rp[1]
                elif rt is None or (rt not in rp_map and rt != c):
                    self.p[y][x] = rp[1]
                elif lf is None:
                    self.p[y][x] = rp[3]

    def outline(self, c=OUTLINE, diag=False):
        src = [row[:] for row in self.p]
        for y in range(self.h):
            for x in range(self.w):
                if src[y][x] is None:
                    nb = [(1, 0), (-1, 0), (0, 1), (0, -1)]
                    if diag:
                        nb += [(1, 1), (-1, 1), (1, -1), (-1, -1)]
                    for dx, dy in nb:
                        xx, yy = x + dx, y + dy
                        if 0 <= xx < self.w and 0 <= yy < self.h and src[yy][xx] is not None and src[yy][xx] != c:
                            self.p[y][x] = c
                            break

    def paste(self, other, ox, oy):
        for y in range(other.h):
            for x in range(other.w):
                if other.p[y][x] is not None:
                    self.set(ox + x, oy + y, other.p[y][x])

    def ascii(self, rows, pal, ox=0, oy=0):
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch != "." and ch != " ":
                    self.set(ox + x, oy + y, pal[ch])


def inside(pts, x, y):
    n, c = len(pts), False
    j = n - 1
    for i in range(n):
        xi, yi = pts[i]
        xj, yj = pts[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi + 1e-9) + xi:
            c = not c
        j = i
    return c


def star_pts(cx, cy, r1, r2, n=5, rot=-math.pi / 2):
    pts = []
    for i in range(n * 2):
        r = r1 if i % 2 == 0 else r2
        a = rot + i * math.pi / n
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def add(name, s):
    SPRITES[name] = s
    return s


# ------------------------------------------------------------------ palettes
LEAF = ramp(0x5CB83A)
STEM = ramp(0x7A4A2A)
WHITE = (255, 255, 255)


def leaf(s, x, y, flip=False, size=1):
    d = -1 if flip else 1
    pts = [(x, y), (x + d * 3 * size, y - 2 * size), (x + d * 5 * size, y - 1 * size), (x + d * 3 * size, y + 1 * size)]
    s.poly(pts, LEAF[2])
    s.set(x + d * 2 * size, y - 1 * size, LEAF[3])
    s.set(x + d * 3 * size, y, LEAF[1])


# ------------------------------------------------------------------ fruits (16x16 unless noted)
def fruit_apple(sz=16, rp=None):
    s = Spr(sz, sz)
    k = sz / 16
    rp = rp or ramp(0xE0383A)
    s.ball(8 * k, 9.5 * k, 6.6 * k, 6 * k, rp)
    s.set(int(8 * k), int(3.6 * k), rp[1])  # dimple
    s.line(8 * k, 4 * k, 9 * k, 1.5 * k, STEM[1], 1)
    if sz >= 14:
        leaf(s, int(9 * k), int(3 * k))
    s.outline()
    return s


def fruit_cherry(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0xC8203A)
    s.line(5 * k, 9 * k, 9 * k, 2 * k, LEAF[1])
    s.line(11 * k, 9 * k, 9 * k, 2 * k, LEAF[1])
    s.ball(5 * k, 11 * k, 3.6 * k, 3.6 * k, rp)
    s.ball(11 * k, 11.5 * k, 3.6 * k, 3.6 * k, rp)
    if sz >= 14:
        leaf(s, int(9 * k), int(2 * k))
    s.outline()
    return s


def fruit_grapes(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0x8A48C8)
    pos = [(5, 6), (8, 6), (11, 6), (6.5, 9), (9.5, 9), (8, 12), (4, 9), (12, 9)]
    if sz < 14:
        pos = [(5, 6), (8, 6), (11, 6), (6.5, 9), (9.5, 9), (8, 12)]
    for (x, y) in pos:
        s.ball(x * k, (y + 0.5) * k, 2.3 * k, 2.3 * k, rp, spec=True, bands=(-0.3, 0.2, 0.6))
    s.line(8 * k, 4 * k, 9 * k, 1 * k, STEM[1])
    if sz >= 14:
        leaf(s, int(9 * k), int(2.5 * k))
    s.outline()
    return s


def fruit_lemon(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0xF0D030)
    s.ball(8 * k, 9 * k, 6.4 * k, 5 * k, rp)
    s.set(int(1.3 * k), int(9 * k), rp[2]); s.set(int(14.6 * k), int(9 * k), rp[1])
    if sz >= 14:
        leaf(s, int(9 * k), int(4 * k))
    s.outline()
    return s


def fruit_banana(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0xF5D84A)
    for y in range(sz):
        for x in range(sz):
            u, v = (x + 0.5) / k, (y + 0.5) / k
            d1 = ((u - 7) / 8.5) ** 2 + ((v - 2) / 11) ** 2
            d2 = ((u - 6) / 8.5) ** 2 + ((v + 0.5) / 10) ** 2
            if d1 <= 1 and d2 > 1 and v > 4.5:
                # shade by distance into the crescent
                t = d1
                c = rp[3] if t < 0.78 else (rp[2] if t < 0.92 else rp[1])
                s.p[y][x] = c
    # tips
    s.set(int(1.5 * k), int(6 * k), STEM[1]); s.set(int(13.5 * k), int(5 * k), STEM[1])
    s.set(int(14 * k), int(4.5 * k), STEM[1])
    s.outline()
    return s


def fruit_melon(w=20, h=18):
    s = Spr(w, h)
    rp = ramp(0x3E9A3A)
    s.ball(10, 9.5, 8.6, 7.6, rp, bands=(-0.3, 0.25, 0.8))
    dark = ramp(0x2A6E2A)
    for y in range(h):
        for x in range(w):
            if s.p[y][x] is not None:
                u = (x + 0.5 - 10) / 8.6
                stripe = math.sin((u * 2.6 + ((y - 9.5) / 7.6) ** 2 * 0.25) * math.pi * 1.6)
                if stripe > 0.55:
                    s.p[y][x] = dark[1] if s.p[y][x] in (rp[1], rp[0]) else dark[2]
    s.set(13, 6, rp[4]); s.set(14, 6, rp[4]); s.set(13, 5, rp[4])
    s.set(10, 1, STEM[1]); s.set(10, 2, STEM[1])
    s.outline()
    return s


def fruit_pear(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0xA8DC8A)
    s.ball(8 * k, 10.5 * k, 5.6 * k, 4.8 * k, rp)
    s.ball(8 * k, 6 * k, 3.4 * k, 3.4 * k, rp, spec=False)
    s.line(8 * k, 3 * k, 9 * k, 1 * k, STEM[1])
    for (x, y) in [(5, 9), (10, 12), (7, 13), (11, 8)]:
        s.set(int(x * k), int(y * k), WHITE)
    s.outline()
    return s


def fruit_blueberry(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0x4060D8)
    s.ball(8 * k, 9 * k, 6.2 * k, 6 * k, rp)
    c = ramp(0x2A3A90)
    for (x, y) in [(7, 4), (8, 4), (9, 4), (8, 5), (6, 3), (10, 3), (8, 3)]:
        s.set(int(x * k), int(y * k), c[1])
    s.set(int(5 * k), int(7 * k), WHITE)
    s.outline()
    return s


def fruit_kiwi(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0x8A6034)
    g = ramp(0x8CC63E)
    s.ellipse(8 * k, 8.5 * k, 6.6 * k, 6.2 * k, rp[2])
    s.ellipse(8 * k, 8.5 * k, 5.4 * k, 5.0 * k, g[2])
    s.ellipse(7.4 * k, 7.8 * k, 3.6 * k, 3.4 * k, g[3])
    s.ellipse(8 * k, 8.5 * k, 1.6 * k, 1.4 * k, (240, 244, 220))
    for t in range(10):
        a = t / 10 * math.pi * 2
        s.set(round(8 * k + math.cos(a) * 3 * k - 0.5), round(8.5 * k + math.sin(a) * 2.8 * k - 0.5), OUTLINE)
    for y in range(sz):
        for x in range(sz):
            if s.p[y][x] == rp[2] and (x + y) > 15 * k:
                s.p[y][x] = rp[1]
    s.outline()
    return s


def fruit_pepper(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0xE0381C)
    pts = [(4, 5), (9, 4), (12, 6), (13, 10), (11, 14), (7, 15), (5, 12), (6, 9)]
    s.poly([(x * k, y * k) for x, y in pts], rp[2])
    for y in range(sz):
        for x in range(sz):
            if s.p[y][x] == rp[2]:
                if x < 7 * k and y < 9 * k or (s.get(x - 1, y) is None):
                    s.p[y][x] = rp[3]
                if s.get(x + 1, y) is None or s.get(x, y + 1) is None:
                    s.p[y][x] = rp[1]
    s.set(int(7 * k), int(6 * k), rp[4]); s.set(int(7 * k), int(7 * k), rp[4])
    s.rect(int(3 * k), int(4 * k), max(1, int(3 * k)), max(1, int(2 * k)), LEAF[1])
    s.line(3 * k, 4 * k, 2 * k, 1 * k, LEAF[2])
    s.outline()
    return s


def fruit_coconut(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0x5E3A22)
    s.ball(8 * k, 9 * k, 6.6 * k, 6.2 * k, rp, spec=False)
    for t in range(int(18 * k)):
        a = t * 2.4
        x, y = 8 * k + math.cos(a) * 5 * k, 9 * k + math.sin(a) * 4.6 * k
        s.set(int(x), int(y), rp[3] if t % 2 else rp[1])
    for (x, y) in [(6, 6), (9, 6), (7.5, 8.5)]:
        s.set(int(x * k), int(y * k), OUTLINE)
    r = random.Random(5)
    for _ in range(int(10 * k)):
        x, y = r.randint(3, 12), r.randint(9, 14)
        if s.get(int(x * k), int(y * k)) is not None:
            s.set(int(x * k), int(y * k), rp[3])
    s.outline()
    return s


def fruit_dragon(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0xE0389A)
    s.ball(8 * k, 9 * k, 5.8 * k, 6.2 * k, rp)
    g = ramp(0x6CCB4A)
    for (x, y, d) in [(3, 7, -1), (13, 8, 1), (5, 13, -1), (11, 13, 1), (8, 3, 0), (4, 10, -1), (12, 11, 1)]:
        s.set(int(x * k), int(y * k), g[2])
        s.set(int((x + d) * k), int((y - 1) * k), g[3])
    s.outline()
    return s


def fruit_peach(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0xFF9A7A)
    s.ball(8 * k, 9.5 * k, 6.5 * k, 6 * k, rp)
    for y in range(int(5 * k), int(14 * k)):
        x = int((8 + math.sin(y / 3) * 0.6) * k)
        if s.get(x, y) is not None:
            s.set(x, y, rp[1])
    leaf(s, int(8 * k), int(3.5 * k))
    s.outline()
    return s


def fruit_moon(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0xC0C8F0)
    s.ball(8 * k, 8.5 * k, 6.5 * k, 6.5 * k, rp)
    cr = ramp(0x8A90C0)
    for (x, y, r) in [(6, 10, 1.6), (10, 7, 1.2), (10.5, 11.5, 1)]:
        s.ellipse(x * k, y * k, r * k, r * k, cr[2])
        s.set(int((x - r * 0.6) * k), int((y - r * 0.6) * k), cr[1])
    s.outline()
    return s


def fruit_star(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0xFFD83A)
    pts = star_pts(8 * k, 8.8 * k, 7.2 * k, 3.2 * k)
    s.poly(pts, rp[2])
    for y in range(sz):
        for x in range(sz):
            if s.p[y][x] is not None:
                u, v = x - 8 * k, y - 8.8 * k
                if u + v < -3 * k:
                    s.p[y][x] = rp[3]
                elif u + v > 3.5 * k:
                    s.p[y][x] = rp[1]
    s.set(int(6 * k), int(6 * k), rp[4])
    s.outline()
    return s


def fruit_prism(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    pts = [(8, 1.5), (14, 6), (12, 14), (4, 14), (2, 6)]
    s.poly([(x * k, y * k) for x, y in pts], (255, 255, 255))
    cols = [0xFF5A7A, 0xFFB03A, 0xFFE84A, 0x6CE06A, 0x4AB8F0, 0x9A6AF0]
    for y in range(sz):
        for x in range(sz):
            if s.p[y][x] is not None:
                band = int(((x + y * 0.6) / (sz * 1.6)) * len(cols) * 1.3) % len(cols)
                rp = ramp(cols[band])
                facet = 3 if (x < 8 * k and y < 7 * k) else (1 if x > 9 * k and y > 8 * k else 2)
                s.p[y][x] = rp[facet]
    s.set(int(6 * k), int(4 * k), WHITE); s.set(int(5 * k), int(5 * k), WHITE)
    s.outline()
    return s


FRUITS = {
    "apple": fruit_apple, "cherry": fruit_cherry, "grapes": fruit_grapes, "lemon": fruit_lemon,
    "banana": fruit_banana, "pear": fruit_pear, "blueberry": fruit_blueberry, "kiwi": fruit_kiwi,
    "pepper": fruit_pepper, "coconut": fruit_coconut, "dragonfruit": fruit_dragon, "peach": fruit_peach,
    "moonfruit": fruit_moon, "starfruit": fruit_star, "prismfruit": fruit_prism,
}
for name, fn in FRUITS.items():
    add(name, fn(16))
add("melon", fruit_melon())

# ------------------------------------------------------------------ samurai (32x26, body centered, faces right)
SPAL = {
    "o": OUTLINE,
    "h": (240, 200, 120), "H": (214, 166, 88), "d": (150, 104, 54),
    "s": (244, 196, 156), "S": (206, 148, 112),
    "k": (58, 88, 168), "K": (40, 58, 116), "l": (92, 128, 204),
    "r": (216, 56, 58), "R": (150, 32, 48),
    "g": (236, 176, 48), "G": (180, 120, 30),
    "p": (62, 58, 76), "P": (92, 86, 108),
    "f": (120, 80, 48),
    "e": (34, 22, 32),
}
BODY = [
    "........oooooo......",
    "......oohhhhhhoo....",
    "....oohhhhhhhhhhoo..",
    "..oohhhhhhhhhhhhhhoo",
    ".oHHHHHHHHHHHHHHHHHo",
    "..ooddddddddddddooo.",
    ".....oSSSSSSSSo.....",
    ".....osssssesso.....",
    ".....ossssssssso....",
    "....orrrrrrrrRRo....",
    "...okkkkkrrRRkkko...",
    "..oklkkkkkkRRkkkko..",
    "..okllkkkkkkkkkkko..",
    "..okkkkkkkkkkkkKko..",
    "..ogggggggggggggo...",
    "...oKkkkkkkkkkkKo...",
]
LEGS = {
    "stand": [
        "...okkkkkoKkkkKo....",
        "...opppppoopppppo...",
        "...oppppo..opppo....",
        "...oPppo....oPpo....",
        "...offfo....offfo...",
        "...oooo.....oooo....",
    ],
    "run1": [
        "...okkkkkoKkkkKo....",
        "..opppppo.opppppo...",
        ".oppppo....oppppo...",
        "oPppo........oPpo...",
        "offfo.........offo..",
        "oooo..........ooo...",
    ],
    "run2": [
        "...okkkkkoKkkkKo....",
        "....opppppppppo.....",
        ".....opppoopppo.....",
        ".....oPpo.oPpo......",
        ".....offo.offo......",
        ".....ooo..ooo.......",
    ],
}


def samurai(legs="stand", sword_angle=None, slash=False, bob=0, skin=None):
    W, H = 32, 26
    s = Spr(W, H)
    ox, oy = 6, 3 + bob
    body = BODY + LEGS[legs]
    pal = SPAL
    if skin:  # premium skins (section "premium cosmetics" below): new head, palette, extra parts
        body, pal = SKIN_BODY[skin](body)
        SKIN_PRE[skin](s, ox, oy, legs)
    # sword first (behind the body when resting)
    hand = (ox + 16, oy + 13)
    blade = ramp(0xC8D8E8)

    def sword(angle, length=12, behind=False):
        a = math.radians(angle)
        hx_, hy_ = hand
        # handle (3px) then guard then blade
        for i in range(-3, length + 1):
            x = hx_ + math.cos(a) * i
            y = hy_ + math.sin(a) * i
            if i < 0:
                s.set(round(x), round(y), (106, 58, 42))
            elif i == 0:
                s.set(round(x), round(y), SPAL["g"])
            else:
                s.set(round(x), round(y), blade[3] if i < length else WHITE)
                # blade width 2 on the lit side
                s.set(round(x - math.sin(a) * 1), round(y + math.cos(a) * 1) if False else round(y - math.cos(a) * 0.0), blade[3])
        # edge highlight line
        for i in range(2, length):
            x = hx_ + math.cos(a) * i - math.sin(a)
            y = hy_ + math.sin(a) * i + math.cos(a)
            s.set(round(x), round(y), blade[2])

    s.ascii(body, pal, ox, oy)
    if skin:
        SKIN_POST[skin](s, ox, oy, legs)
    if sword_angle is not None and sword_angle < -100:
        hand = (ox + 13, oy + 9)  # arm raised to the shoulder, blade over the hat
        sword(sword_angle, 13)
    elif sword_angle is not None:
        sword(sword_angle, 12 if not slash else 13)
    elif sword_angle is None:
        # sheathed: saya along the hip, pointing back-down
        s.line(ox + 3, oy + 15, ox - 2, oy + 18, (70, 46, 58), 1)
        s.line(ox + 3, oy + 16, ox - 2, oy + 19, (110, 76, 92), 1)
        s.line(ox + 4, oy + 14, ox + 6, oy + 13, (106, 58, 42))
    # hand on top
    s.set(hand[0], hand[1], pal["s"])
    s.outline()
    return s


add("samurai_idle", samurai("stand", None))
add("samurai_run1", samurai("run1", 30, bob=-1))
add("samurai_run2", samurai("run2", 30))
add("samurai_slash1", samurai("stand", -120))
add("samurai_slash2", samurai("run1", 5, slash=True))

# ------------------------------------------------------------------ items
def shuriken():
    s = Spr(9, 9)
    rp = ramp(0x9AA4B8)
    s.poly(star_pts(4.5, 4.5, 4.6, 1.6, 4, -math.pi / 4), rp[2])
    s.shade_flat({rp[2]: rp})
    s.set(4, 4, OUTLINE)
    s.outline()
    return s


def windbomb():
    s = Spr(13, 13)
    rp = ramp(0x4AB8D8)
    s.ball(6.5, 7.5, 5, 5, rp)
    sw = ramp(0xE8F8FF)
    for t in range(12):
        a = t * 0.55
        r = 1 + t * 0.28
        s.set(round(6.5 + math.cos(a) * r), round(7.5 + math.sin(a) * r), sw[3])
    s.line(8, 2, 10, 0, (106, 58, 42))
    s.set(11, 0, (255, 210, 58))
    s.outline()
    return s


def magnet():
    s = Spr(13, 13)
    rp = ramp(0xE0383A)
    for y in range(13):
        for x in range(13):
            u, v = x + 0.5 - 6.5, y + 0.5 - 5.5
            d = math.sqrt(u * u + v * v)
            if (3 <= d <= 5.6 and v <= 0.5) or (3 <= abs(u) <= 5.6 and 0 < v < 5):
                s.p[y][x] = rp[2]
    for y in range(9, 12):
        for x in range(13):
            if s.get(x, y - 1) is not None:
                s.set(x, y, (210, 220, 230))
    s.shade_flat({rp[2]: rp, (210, 220, 230): ramp(0xD2DCE6)})
    s.outline()
    return s


def scroll():
    s = Spr(13, 13)
    pp = ramp(0xF0E0B8)
    s.rect(2, 3, 9, 7, pp[2])
    s.rect(1, 2, 2, 9, pp[1])
    s.rect(10, 2, 2, 9, pp[1])
    s.shade_flat({pp[2]: pp})
    for x in range(3, 10, 2):
        s.set(x, 5, (150, 104, 54))
        s.set(x + 1, 7, (150, 104, 54))
    rb = ramp(0xD8383A)
    s.rect(6, 2, 1, 9, rb[2])
    s.set(5, 11, rb[2]); s.set(7, 11, rb[1])
    s.outline()
    return s


def powerstar():
    s = Spr(15, 15)
    rp = ramp(0xFFD23A)
    s.poly(star_pts(7.5, 8, 7.4, 3.4), rp[2])
    for y in range(15):
        for x in range(15):
            if s.p[y][x] is not None:
                u, v = x - 7.5, y - 8
                if u + v < -2.5:
                    s.p[y][x] = rp[3]
                elif u + v > 3:
                    s.p[y][x] = rp[1]
    s.set(6, 5, WHITE); s.set(5, 6, WHITE); s.set(6, 6, rp[4])
    s.set(6, 8, OUTLINE); s.set(9, 8, OUTLINE)  # cute eyes
    s.outline()
    return s


def seed(base=0xFFC83A):
    s = Spr(7, 9)
    rp = ramp(base)
    s.ellipse(3.5, 5.5, 2.8, 3.2, rp[2])
    s.poly([(3.5, 0.5), (5.5, 4), (1.5, 4)], rp[2])
    for y in range(9):
        for x in range(7):
            if s.p[y][x] is not None:
                if x <= 2 and y <= 5:
                    s.p[y][x] = rp[3]
                if x >= 5 or y >= 7:
                    s.p[y][x] = rp[1]
    s.set(2, 3, rp[4])
    s.outline()
    return s


def dragon_head():
    s = Spr(16, 14)
    rp = ramp(0x3EB86A)
    s.ball(7, 7.5, 5.5, 4.8, rp)
    s.poly([(9, 5), (15.5, 6.5), (15.5, 10), (9, 11)], rp[2])
    for y in range(14):
        for x in range(10, 16):
            if s.p[y][x] == rp[2]:
                s.p[y][x] = rp[3] if y < 8 else rp[1]
    s.set(9, 6, WHITE); s.set(10, 6, OUTLINE)
    s.line(4, 3, 1, 0, (240, 200, 120))
    s.line(7, 3, 6, 0, (240, 200, 120))
    s.set(14, 9, OUTLINE); s.set(13, 9, OUTLINE)
    whisk = (255, 230, 150)
    s.line(13, 10, 15, 13, whisk)
    s.outline()
    return s


def dragon_body():
    s = Spr(10, 10)
    rp = ramp(0x3EB86A)
    s.ball(5, 5.5, 4, 3.8, rp)
    s.set(5, 1, (240, 200, 120)); s.set(4, 0, (240, 200, 120))
    s.set(3, 7, ramp(0xF0E0A0)[3]); s.set(4, 8, ramp(0xF0E0A0)[3]); s.set(6, 8, ramp(0xF0E0A0)[3])
    s.outline()
    return s


add("shuriken", shuriken())
add("windbomb", windbomb())
add("magnet", magnet())
add("scroll", scroll())
add("powerstar", powerstar())
add("seed", seed())
add("seed_diamond", seed(0x5AC8F0))
add("dragon_head", dragon_head())
add("dragon_body", dragon_body())

# ------------------------------------------------------------------ pachinko
PEG_COLORS = [0x9A6438, 0xC8D0DC, 0xFFC83A, 0xE8304A, None]


def peg(tier):
    s = Spr(5, 5)
    if tier < 4:
        rp = ramp(PEG_COLORS[tier])
        s.ball(2.5, 2.5, 2.3, 2.3, rp, bands=(-0.4, 0.2, 0.6))
        s.p[0][0] = s.p[0][4] = s.p[4][0] = s.p[4][4] = None
    else:
        cols = [0xFF5A7A, 0xFFE84A, 0x6CE06A, 0x4AB8F0, 0x9A6AF0]
        for y in range(5):
            for x in range(5):
                if not ((x in (0, 4)) and (y in (0, 4))):
                    s.p[y][x] = ramp(cols[(x + y) % 5])[3]
        s.p[1][1] = WHITE
    return s  # pegs get their outline from the board (drawn small); add 1px outline here too


for t in range(5):
    p = peg(t)
    big = Spr(7, 7)
    big.paste(p, 1, 1)
    big.outline()
    add(f"peg{t}", big)


def special_peg(base, mark):
    s = Spr(7, 7)
    rp = ramp(base)
    s.ball(3.5, 3.5, 3.2, 3.2, rp, bands=(-0.4, 0.2, 0.7))
    for (x, y) in mark:
        s.set(x, y, WHITE)
    s.outline()
    return s


add("peg_dup", special_peg(0x3A8AE0, [(3, 2), (2, 3), (3, 3), (4, 3), (3, 4)]))
add("peg_ref", special_peg(0x9A4AE0, [(3, 2), (2, 3), (4, 3), (3, 3), (3, 4)]))
bp = Spr(7, 7)
bp.ball(3.5, 4, 3, 2.8, ramp(0x3A3448))
bp.set(5, 1, (255, 210, 58)); bp.set(4, 1, (106, 58, 42))
bp.outline()
add("peg_bomb", bp)


def bottle():
    s = Spr(7, 10)
    glass = (220, 236, 240)
    # neck + cork
    s.rect(2, 0, 3, 2, (176, 120, 72))
    s.rect(2, 2, 3, 1, glass)
    s.rect(1, 3, 5, 6, glass)
    s.rect(2, 9, 3, 1, glass)
    # juice (magenta keys recolored at runtime)
    s.rect(1, 5, 5, 4, (255, 0, 255))
    s.rect(2, 9, 3, 1, (192, 0, 192))
    s.rect(5, 5, 1, 4, (192, 0, 192))
    s.set(1, 5, (255, 128, 255)); s.set(2, 5, (255, 128, 255))
    s.set(2, 3, WHITE); s.set(2, 4, WHITE)
    s.outline()
    return s


add("bottle", bottle())


def coin():
    s = Spr(7, 7)
    rp = ramp(0xFFC83A)
    s.ball(3.5, 3.5, 3.4, 3.4, rp, bands=(-0.3, 0.3, 0.75))
    s.set(3, 2, rp[1]); s.set(3, 3, rp[1]); s.set(3, 4, rp[1])
    s.outline()
    return s


add("coin", coin())

# ------------------------------------------------------------------ juice machine (104x170)
def machine():
    W, H = 104, 170
    s = Spr(W, H)
    cu = ramp(0xD8823A)  # copper/orange body
    wd = ramp(0x8A5A34)  # wood hopper
    mt = ramp(0x9AA4B8)  # metal
    gl = ramp(0x3A4A5A)  # dark glass
    # hopper: bowl (wide top, narrows)
    hop = [(8, 4), (96, 4), (90, 20), (72, 40), (32, 40), (14, 20)]
    s.poly(hop, wd[2])
    for y in range(H):
        for x in range(W):
            if s.p[y][x] == wd[2]:
                t = (y - 4) / 36.0
                half = 44 - 24 * t  # half width at this row
                u = (x + 0.5 - 52) / half  # -1..1 across the bowl
                plank = int((u + 1) * 5.5)
                edge = abs(((u + 1) * 5.5) - round((u + 1) * 5.5)) < 0.09
                tone = [wd[3], wd[2], wd[3], wd[2], wd[2], wd[1], wd[2], wd[1], wd[1], wd[1], wd[0], wd[0]][max(0, min(11, plank))]
                s.p[y][x] = wd[0] if edge else tone
    s.rect(6, 2, 92, 4, wd[3])  # rim
    s.rect(6, 5, 92, 1, wd[1])
    # body
    s.rect(18, 40, 68, 118, cu[2])
    for y in range(40, 158):
        s.set(18, y, cu[3]); s.set(19, y, cu[3]); s.set(84, y, cu[1]); s.set(85, y, cu[1])
    s.rect(18, 40, 68, 3, cu[3])
    s.rect(18, 152, 68, 6, cu[1])
    # rivets
    for y in range(46, 152, 12):
        s.set(22, y, cu[4]); s.set(81, y, cu[1])
    # counter window (Shop draws the text centered at (52, 58))
    s.rect(26, 49, 52, 17, OUTLINE)
    s.rect(27, 50, 50, 15, (40, 30, 44))
    s.rect(28, 51, 48, 1, (70, 56, 76))
    # two bottle windows (arched)
    for wy in (72, 108):
        for y in range(wy, wy + 30):
            for x in range(32, 72):
                u = (x + 0.5 - 52) / 20
                top = wy + 8 - math.sqrt(max(0, 1 - u * u)) * 8
                if y >= top:
                    s.p[y][x] = OUTLINE
        for y in range(wy + 1, wy + 29):
            for x in range(33, 71):
                u = (x + 0.5 - 52) / 19
                top = wy + 9 - math.sqrt(max(0, 1 - u * u)) * 8
                if y >= top:
                    s.p[y][x] = gl[2] if (x - y) % 13 > 2 else gl[3]
        # bottle silhouette inside (juice-colored by the shop if it wants; keep neutral glass here)
        bx, by = 47, wy + 8
        s.rect(bx + 3, by, 4, 4, (176, 120, 72))
        s.rect(bx + 2, by + 4, 6, 3, (200, 220, 228))
        s.rect(bx, by + 7, 10, 12, (200, 220, 228))
        s.rect(bx + 1, by + 11, 8, 7, (232, 72, 58) if wy == 72 else (246, 200, 64))
        s.set(bx + 1, by + 8, WHITE); s.set(bx + 1, by + 9, WHITE)
    # spout pipe on the left (bottles come out at about (2, 52))
    s.rect(2, 44, 18, 8, mt[2])
    s.rect(2, 44, 18, 2, mt[3])
    s.rect(2, 50, 18, 2, mt[1])
    s.rect(0, 42, 5, 14, mt[2])
    s.rect(0, 42, 5, 2, mt[3])
    s.rect(0, 54, 5, 2, mt[1])
    # gear on the right side
    gr = ramp(0xB8B0A0)
    for y in range(H):
        for x in range(W):
            u, v = x + 0.5 - 92, y + 0.5 - 70
            d = math.sqrt(u * u + v * v)
            a = math.atan2(v, u)
            rr = 9 + (2 if math.cos(a * 8) > 0.3 else 0)
            if d <= rr and x >= 86:
                s.p[y][x] = gr[1] if d < 3 else (gr[3] if v < -2 else gr[2])
    # feet
    s.rect(22, 158, 12, 10, wd[1])
    s.rect(70, 158, 12, 10, wd[1])
    s.rect(22, 158, 12, 2, wd[2])
    s.rect(70, 158, 12, 2, wd[2])
    s.outline()
    return s


add("machine", machine())


def vending():
    s = Spr(34, 52)
    rd = ramp(0xD8383A)
    s.rect(1, 2, 32, 48, rd[2])
    s.rect(1, 2, 32, 2, rd[3])
    s.rect(1, 46, 32, 4, rd[1])
    s.rect(31, 2, 2, 48, rd[1])
    s.rect(0, 0, 34, 3, rd[3])
    # glass with goods
    s.rect(4, 6, 20, 28, OUTLINE)
    s.rect(5, 7, 18, 26, (60, 80, 96))
    cols = [0xFFC83A, 0x5AC8F0, 0x6CE06A, 0xE86AB8]
    for row in range(3):
        for col in range(3):
            c = ramp(cols[(row + col) % 4])
            x, y = 6 + col * 6, 9 + row * 8
            s.rect(x, y, 4, 5, c[2])
            s.set(x, y, c[4])
        s.rect(5, 15 + row * 8, 18, 1, (120, 140, 156))
    s.set(6, 8, WHITE); s.set(7, 8, WHITE); s.set(6, 9, WHITE)
    # coin slot & buttons
    s.rect(26, 8, 4, 18, (60, 40, 50))
    for y in range(10, 25, 4):
        s.rect(27, y, 2, 2, (255, 210, 58))
    s.rect(6, 38, 22, 6, OUTLINE)
    s.rect(7, 39, 20, 4, (30, 22, 34))
    s.outline()
    return s


add("vending", vending())


def mapicon():
    # 36x30 folded treasure map (enlarged 2026-12-08: user asked for a bigger map icon)
    W, H = 36, 30
    s = Spr(W, H)
    pp = ramp(0xF0DCA8)
    # three panels with zig-zag folds: top/bottom edges dip at the fold lines
    s.poly([(1, 4), (12, 1), (24, 4), (34, 1), (34, 26), (24, 29), (12, 26), (1, 29)], pp[2])
    for y in range(H):
        for x in range(W):
            if s.p[y][x] is not None:
                if 12 <= x < 24:
                    s.p[y][x] = pp[1]  # middle panel in shade
                elif x in (11, 23):
                    s.p[y][x] = pp[0]  # fold crease
    # land: green island patch + blue water corner
    s.ellipse(9, 18, 6, 4, (122, 178, 82))
    s.ellipse(9, 17, 4, 2, (150, 202, 100))
    s.ellipse(29, 8, 4, 3, (110, 160, 210))
    # two tiny mountains
    for mx, my in ((26, 20), (30, 21)):
        s.poly([(mx - 3, my + 2), (mx, my - 2), (mx + 3, my + 2)], (150, 120, 92))
        s.set(mx, my - 1, (240, 240, 240))
    # dashed route from the island to the X
    pts = [(6, 22), (10, 20), (14, 18), (17, 15), (20, 13), (23, 11), (26, 10)]
    for i in range(len(pts) - 1):
        if i % 2 == 0:
            s.line(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], (150, 96, 50))
    # red X target
    s.line(25, 6, 29, 10, (216, 56, 58), 2)
    s.line(29, 6, 25, 10, (216, 56, 58), 2)
    s.outline()
    return s


add("mapicon", mapicon())


def shelf():
    s = Spr(60, 14)
    wd = ramp(0x8A5A34)
    s.rect(0, 10, 60, 4, wd[2])
    s.rect(0, 10, 60, 1, wd[3])
    s.rect(0, 13, 60, 1, wd[1])
    for i, base in enumerate([0xE8483A, 0xF2D640, 0x8B4FC8, 0x6CCB4A, 0xF58A3A]):
        x = 3 + i * 11
        jar = ramp(base)
        s.rect(x, 3, 8, 7, (220, 236, 240))
        s.rect(x + 1, 5, 6, 5, jar[2])
        s.rect(x + 1, 5, 6, 1, jar[3])
        s.rect(x + 1, 1, 6, 2, (176, 120, 72))
        s.set(x + 1, 6, WHITE)
    s.outline()
    return s


add("shelf", shelf())

# ------------------------------------------------------------------ ui bits
CUR = [
    "o........",
    "oo.......",
    "owo......",
    "owwo.....",
    "owwwo....",
    "owwwwo...",
    "owwoo....",
    "oo.wo....",
    "...oo....",
]
c = Spr(9, 9)
c.ascii(CUR, {"o": OUTLINE, "w": WHITE})
add("cursor", c)


def small_star(sz=11, base=0xFFC83A):
    s = Spr(sz, sz)
    rp = ramp(base)
    s.poly(star_pts(sz / 2, sz / 2 + 0.4, sz / 2 - 0.3, sz / 4.4), rp[2])
    s.shade_flat({rp[2]: rp})
    s.outline()
    return s


add("star_icon", small_star())

LOCK = [
    "..ooooo..",
    ".oMMMMMo.",
    ".oM...Mo.",
    "ooooooooo",
    "oGGGGGGGo",
    "oGGgoGGGo",
    "oGGGoGGGo",
    "oDDDDDDDo",
    "ooooooooo",
]
lk = Spr(9, 9)
lk.ascii(LOCK, {"o": OUTLINE, "M": (184, 190, 204), "G": (255, 200, 58), "g": (255, 240, 160), "D": (200, 140, 30)})
add("lock", lk)

HEART = [
    ".oo...oo.",
    "orro.orro",
    "orwrrrrro",
    "orrrrrrRo",
    ".orrrrRo.",
    "..orrRo..",
    "...oRo...",
    "....o....",
]
ht = Spr(9, 8)
ht.ascii(HEART, {"o": OUTLINE, "r": (232, 72, 58), "R": (160, 36, 48), "w": WHITE})
add("heart", ht)

ARR = [
    "...o...",
    "...oo..",
    "ooowwo.",
    "owwwwwo",
    "ooowwo.",
    "...oo..",
    "...o...",
]
ar = Spr(7, 7)
ar.ascii(ARR, {"o": OUTLINE, "w": WHITE})
add("arrow_right", ar)

# ------------------------------------------------------------------ icons 12x12 (one look: flat shapes, auto-shade, outline)
def icon(draw):
    s = Spr(12, 12)
    draw(s)
    s.outline()
    return s


def flat(s, shapes):
    """shapes: list of (fn, args, base) drawn with base color, then auto-shaded by ramp"""
    m = {}
    for fn, args, base in shapes:
        rp = ramp(base)
        m[rp[2]] = rp
        getattr(s, fn)(*args, rp[2])
    s.shade_flat(m)


def ic_sword(s, angle=-45, ox=0, oy=0):
    blade = ramp(0xC8D8E8)
    a = math.radians(angle)
    cx, cy = 3 + ox, 9 + oy
    for i in range(0, 10):
        x, y = cx + math.cos(a) * i, cy + math.sin(a) * i
        s.set(round(x), round(y), blade[3] if i > 2 else (106, 58, 42))
        if i > 2:
            s.set(round(x + 1), round(y), blade[2])
    s.set(cx + 2, cy - 1, (236, 176, 48)); s.set(cx + 1, cy - 2, (236, 176, 48)); s.set(cx + 3, cy, (236, 176, 48))


ICONS = {}
ICONS["sword"] = icon(lambda s: ic_sword(s))


def _sword2(s):
    ic_sword(s)
    t = Spr(12, 12)
    ic_sword(t)
    for y in range(12):
        for x in range(12):
            if t.p[y][x] is not None:
                s.set(11 - x, y, t.p[y][x])


ICONS["sword2"] = icon(_sword2)


def _clock(s):
    s.ball(6, 6, 5, 5, ramp(0xF0F0F0), spec=False)
    s.line(6, 6, 6, 3, OUTLINE); s.line(6, 6, 8, 7, OUTLINE)


ICONS["clock"] = icon(_clock)


def _area(s):
    w = WHITE
    for (x, y, dx, dy) in [(1, 1, 1, 1), (10, 1, -1, 1), (1, 10, 1, -1), (10, 10, -1, -1)]:
        s.set(x, y, w); s.set(x + dx, y, w); s.set(x + 2 * dx, y, w); s.set(x, y + dy, w); s.set(x, y + 2 * dy, w)
    s.ellipse(6, 6, 1.6, 1.6, (232, 72, 58))


ICONS["area"] = icon(_area)


def _heart(s):
    s.ascii([
        "............",
        "..rr....rr..",
        ".rwrr..rrrr.",
        ".rwrrrrrrrr.",
        ".rrrrrrrrrR.",
        "..rrrrrrrR..",
        "...rrrrrR...",
        "....rrrR....",
        ".....rR.....",
    ], {"r": (232, 72, 58), "R": (160, 36, 48), "w": WHITE}, 0, 1)


ICONS["heart"] = icon(_heart)
ICONS["star"] = icon(lambda s: s.paste(small_star(12), 0, 0))


def _cards(s):
    flat(s, [("rect", (1, 2, 6, 8), 0x4AA8F0), ("rect", (5, 1, 6, 8), 0xF5C030)])
    s.set(7, 4, WHITE); s.set(8, 4, WHITE)


ICONS["cards"] = icon(_cards)


def _skull(s):
    s.ball(6, 5, 4.5, 4, ramp(0xF0EAD8), spec=False)
    s.rect(4, 8, 5, 3, ramp(0xF0EAD8)[2])
    s.set(4, 5, OUTLINE); s.set(4, 4, OUTLINE); s.set(8, 5, OUTLINE); s.set(8, 4, OUTLINE)
    s.set(6, 7, OUTLINE); s.set(5, 10, OUTLINE); s.set(7, 10, OUTLINE)


ICONS["skull"] = icon(_skull)


def _clone(s):
    for ox, oy, col in [(4, 0, 0x6A5AB0), (0, 2, 0x34306A)]:
        rp = ramp(col)
        s.poly([(0.5 + ox, 4.5 + oy), (4 + ox, 1 + oy), (7.5 + ox, 4.5 + oy)], rp[3])
        s.rect(2 + ox, 5 + oy, 4, 2, rp[2])
        s.rect(1 + ox, 7 + oy, 6, 3, rp[1])
        s.set(4 + ox, 5 + oy, WHITE)


ICONS["clone"] = icon(_clone)


def _tree(s):
    s.rect(5, 7, 2, 4, STEM[2])
    s.ball(6, 5, 5, 4.5, LEAF, spec=False)
    s.set(4, 4, (232, 72, 58)); s.set(8, 6, (232, 72, 58))


ICONS["tree"] = icon(_tree)
for nm, fn in [("cherry", fruit_cherry), ("grapes", fruit_grapes), ("lemon", fruit_lemon), ("banana", fruit_banana)]:
    small = fn(12)
    t = Spr(12, 12)
    t.paste(small, 0, 0)
    ICONS[nm] = t


def _melon(s):
    s.ball(6, 6.5, 5.2, 4.6, ramp(0x3E9A3A), spec=False)
    for x in range(2, 11, 3):
        for y in range(3, 11):
            if s.get(x, y) is not None:
                s.set(x, y, ramp(0x2A6E2A)[2])


ICONS["melon"] = icon(_melon)


def _basket(s):
    flat(s, [("poly", ([(1, 5), (11, 5), (9, 11), (3, 11)],), 0xB07A44)])
    for x in range(2, 11, 2):
        s.set(x, 7, ramp(0xB07A44)[1]); s.set(x + 1, 9, ramp(0xB07A44)[1])
    s.ball(4, 4, 2, 2, ramp(0xE0383A), spec=False)
    s.ball(8, 4, 2, 2, ramp(0xF0D030), spec=False)


ICONS["basket"] = icon(_basket)


def _coin(s):
    s.ball(6, 6, 5, 5, ramp(0xFFC83A))
    for y in range(3, 9):
        s.set(6, y, ramp(0xFFC83A)[1])


ICONS["coin"] = icon(_coin)


def _gear(s):
    gr = ramp(0xB8B0A0)
    for y in range(12):
        for x in range(12):
            u, v = x + 0.5 - 6, y + 0.5 - 6
            d = math.sqrt(u * u + v * v)
            a = math.atan2(v, u)
            rr = 4 + (1.6 if math.cos(a * 6) > 0.2 else 0)
            if 1.6 < d <= rr:
                s.p[y][x] = gr[3] if u + v < -1 else (gr[1] if u + v > 2 else gr[2])


ICONS["gear"] = icon(_gear)


def _bottle(s):
    b = bottle()
    for y in range(b.h):
        for x in range(b.w):
            c = b.p[y][x]
            if c == (255, 0, 255):
                c = (246, 200, 64)
            elif c == (192, 0, 192):
                c = (200, 150, 40)
            elif c == (255, 128, 255):
                c = (255, 240, 160)
            if c is not None and c != OUTLINE:
                s.set(x + 2, y + 1, c)


ICONS["bottle"] = icon(_bottle)


def _moon(s):
    s.ball(6, 6, 5, 5, ramp(0xF0E08A), spec=False)
    s.ellipse(8.5, 4.5, 4, 4, None)


ICONS["moon"] = icon(_moon)
ICONS["seed"] = icon(lambda s: s.paste(seed(), 2, 1))


def _peg(s):
    s.ball(6, 6, 4, 4, ramp(0xC8D0DC))


ICONS["peg"] = icon(_peg)


def _bin(s):
    flat(s, [("poly", ([(1, 3), (11, 3), (10, 11), (2, 11)],), 0xF58A3A)])
    s.ball(6, 2.5, 2.4, 2.2, ramp(0xFFC83A), spec=False)
    s.rect(3, 6, 6, 1, ramp(0xF58A3A)[1])


ICONS["bin"] = icon(_bin)


def _recycle(s):
    g = ramp(0x5CC84A)
    for t in range(40):
        a = t / 40 * math.pi * 2
        if (t % 13) < 10:
            s.set(round(6 + math.cos(a) * 4), round(6 + math.sin(a) * 4), g[2])
            s.set(round(6 + math.cos(a) * 3.2), round(6 + math.sin(a) * 3.2), g[3])
    for a in (0, 2.1, 4.2):
        x, y = round(6 + math.cos(a) * 4), round(6 + math.sin(a) * 4)
        s.set(x + 1, y, g[1]); s.set(x, y + 1, g[1])


ICONS["recycle"] = icon(_recycle)


def _bomb(s):
    s.ball(5.5, 7, 4.5, 4.5, ramp(0x4AB8D8))
    s.line(7, 3, 9, 1, (106, 58, 42)); s.set(10, 1, (255, 210, 58)); s.set(10, 0, (255, 140, 40))


ICONS["bomb"] = icon(_bomb)
ICONS["shuriken"] = icon(lambda s: s.paste(shuriken(), 1, 1))
ICONS["magnet"] = icon(lambda s: s.paste(magnet(), -1, -1))


def _dragon(s):
    rp = ramp(0x3EB86A)
    s.ball(5, 6, 4, 3.6, rp)
    s.poly([(7, 4), (11.5, 5), (11.5, 8.5), (7, 9)], rp[2])
    s.set(6, 5, WHITE); s.set(7, 5, OUTLINE)
    s.line(3, 3, 1, 0, (240, 200, 120))


ICONS["dragon"] = icon(_dragon)


def _shield(s):
    flat(s, [("poly", ([(1, 1), (11, 1), (11, 6), (6, 11), (1, 6)],), 0x4AA8F0)])
    s.line(6, 2, 6, 9, WHITE)


ICONS["shield"] = icon(_shield)
ICONS["arrow"] = icon(lambda s: s.paste(Spr(1, 1), 0, 0) or s.ascii([
    "............",
    "......w.....",
    "......ww....",
    ".wwwwwwww...",
    ".wwwwwwwww..",
    ".wwwwwwww...",
    "......ww....",
    "......w.....",
], {"w": WHITE}, 0, 2))


def _dup(s):
    for ox, base in [(0, 0x3A8AE0), (4, 0x6AB4F0)]:
        rp = ramp(base)
        s.rect(1 + ox, 3, 5, 7, rp[2]); s.rect(2 + ox, 1, 3, 2, (176, 120, 72))
        s.set(1 + ox, 3, rp[4])


ICONS["dup"] = icon(_dup)


def _ref(s):
    rp = ramp(0x9A4AE0)
    s.rect(1, 4, 5, 7, rp[2]); s.rect(2, 2, 3, 2, (176, 120, 72))
    s.line(9, 10, 9, 2, (255, 210, 58)); s.set(8, 3, (255, 210, 58)); s.set(10, 3, (255, 210, 58))


ICONS["ref"] = icon(_ref)


# device icons 12x12 (settings rows: which device a control choice is for)
def _pc(s):
    flat(s, [("rect", (1, 1, 10, 7), 0x6A6A84)])
    s.rect(2, 2, 8, 5, (90, 170, 230))
    s.rect(2, 2, 8, 1, (150, 210, 250))
    s.rect(5, 8, 2, 2, (106, 106, 132))
    s.rect(3, 10, 6, 1, (140, 140, 164))


ICONS["pc"] = icon(_pc)


def _phone(s):
    flat(s, [("rect", (3, 0, 6, 12), 0x5A5A74)])
    s.rect(4, 1, 4, 8, (90, 170, 230))
    s.rect(4, 1, 4, 1, (150, 210, 250))
    s.set(5, 10, (200, 200, 220)); s.set(6, 10, (200, 200, 220))


ICONS["phone"] = icon(_phone)


def pad_body(s, ox, oy, base=0x5A5A74):
    """gamepad 16x10 at ox, oy: body, d-pad left, two buttons right"""
    rp = ramp(base)
    s.poly([(ox + 2, oy + 1), (ox + 14, oy + 1), (ox + 16, oy + 7), (ox + 15, oy + 10), (ox + 12, oy + 10), (ox + 10, oy + 7),
            (ox + 6, oy + 7), (ox + 4, oy + 10), (ox + 1, oy + 10), (ox + 0, oy + 7)], rp[2])
    s.shade_flat({rp[2]: rp})
    dk = rp[0]
    s.rect(ox + 3, oy + 4, 3, 1, dk); s.rect(ox + 4, oy + 3, 1, 3, dk)
    s.set(ox + 11, oy + 3, (232, 72, 58)); s.set(ox + 13, oy + 4, (92, 200, 74))


def _pad(s):
    # 12x12 version of pad_body (the 16 wide body does not fit)
    rp = ramp(0x5A5A74)
    s.poly([(1, 3), (11, 3), (12, 8), (11, 10), (9, 10), (8, 8), (4, 8), (3, 10), (1, 10), (0, 8)], rp[2])
    s.shade_flat({rp[2]: rp})
    s.rect(2, 5, 3, 1, rp[0]); s.rect(3, 4, 1, 3, rp[0])
    s.set(8, 5, (232, 72, 58)); s.set(10, 5, (92, 200, 74))


ICONS["pad"] = icon(_pad)

for nm, sp in ICONS.items():
    add("icon_" + nm, sp)


# ------------------------------------------------------------------ menu buttons 16x16 (daily, leaderboard, settings)
def ui_gift():
    s = Spr(16, 16)
    box, lid, rib = ramp(0xE0483A), ramp(0xF0584A), ramp(0xFFC83A)
    s.rect(2, 7, 12, 8, box[2])
    s.rect(1, 4, 14, 4, lid[2])
    s.shade_flat({box[2]: box, lid[2]: lid})
    s.rect(1, 7, 14, 1, box[0])  # lid shadow
    s.rect(7, 4, 2, 11, rib[2])
    s.rect(7, 4, 1, 11, rib[3])
    # bow
    s.poly([(8, 4), (3, 0.5), (3, 4)], rib[2])
    s.poly([(8, 4), (13, 0.5), (13, 4)], rib[2])
    s.set(4, 2, rib[3]); s.set(3, 2, rib[3]); s.set(12, 3, rib[1]); s.set(11, 3, rib[1])
    s.set(7, 3, rib[1]); s.set(8, 3, rib[1])
    s.set(3, 9, box[4]); s.set(3, 10, box[3])
    s.outline()
    return s


def ui_trophy():
    s = Spr(16, 16)
    g = ramp(0xFFC83A)
    # cup
    s.poly([(3, 1), (13, 1), (12.5, 6), (10, 9), (6, 9), (3.5, 6)], g[2])
    # handles
    for x, y in [(1, 2), (1, 3), (1, 4), (2, 5), (3, 6), (14, 2), (14, 3), (14, 4), (13, 5), (12, 6)]:
        s.set(x, y, g[1])
    s.set(2, 2, g[1]); s.set(13, 2, g[1])
    # stem + base
    s.rect(7, 9, 2, 3, g[1])
    s.rect(5, 12, 6, 1, g[2])
    br = ramp(0x8A5A34)
    s.rect(4, 13, 8, 2, br[2])
    s.rect(4, 13, 8, 1, br[3])
    for y in range(16):
        for x in range(16):
            if s.p[y][x] == g[2] and y < 10:
                u = x - 8
                s.p[y][x] = g[3] if u < -1 else (g[1] if u > 2 else g[2])
    s.set(5, 2, g[4]); s.set(5, 3, g[4]); s.set(6, 2, g[4])
    s.rect(3, 1, 10, 1, g[3])
    s.outline()
    return s


def ui_gear():
    s = Spr(16, 16)
    gr = ramp(0xB8B0A0)
    for y in range(16):
        for x in range(16):
            u, v = x + 0.5 - 8, y + 0.5 - 8
            d = math.sqrt(u * u + v * v)
            a = math.atan2(v, u) + 0.26
            rr = 5.4 + (2.2 if math.cos(a * 8) > 0.15 else 0)
            if 2.3 < d <= rr:
                s.p[y][x] = gr[3] if u + v < -2 else (gr[1] if u + v > 3 else gr[2])
    s.outline()
    return s


def check():
    s = Spr(9, 8)
    g = ramp(0x5CC84A)
    s.line(1, 4, 3, 6, g[2], 2)
    s.line(3, 6, 7, 1, g[2], 2)
    s.set(1, 4, g[3]); s.set(6, 1, g[3]); s.set(7, 1, g[3])
    s.outline()
    return s


add("ui_gift", ui_gift())
add("ui_trophy", ui_trophy())
add("ui_gear", ui_gear())
add("check", check())


# ------------------------------------------------------------------ control scheme pictures (settings, drawn at scale 2)
def ctl_mouse():
    s = Spr(20, 16)
    body = ramp(0xE8E4EC)
    s.ellipse(10, 9, 5, 6.6, body[2])
    s.shade_flat({body[2]: body})
    s.line(10, 3, 10, 8, body[0])
    s.rect(6, 7, 9, 1, body[0])
    # left button pressed: highlighted
    for y in range(3, 7):
        for x in range(5, 10):
            if s.p[y][x] is not None:
                s.p[y][x] = (255, 200, 58)
    s.set(6, 4, (255, 240, 160)); s.set(7, 3, (255, 240, 160))
    s.line(10, 2, 12, 0, (120, 110, 130))
    s.outline()
    return s


def keycap(s, x, y, letter):
    k = ramp(0xE8E4EC)
    s.rect(x, y, 7, 7, k[2])
    s.rect(x, y, 7, 1, k[4])
    s.rect(x, y + 5, 7, 2, k[0])
    s.rect(x + 6, y, 1, 7, k[1])
    s.rect(x, y + 6, 7, 1, (110, 100, 120))
    rows = {
        "W": ["x...x", "x.x.x", "x.x.x", ".x.x."],
        "A": [".x.", "x.x", "xxx", "x.x"],
        "S": ["xxx", "xx.", "..x", "xxx"],
        "D": ["xx.", "x.x", "x.x", "xx."],
    }[letter]
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch == "x":
                s.set(x + (1 if len(r) == 5 else 2) + i, y + 1 + j, OUTLINE)


def ctl_wasd():
    s = Spr(25, 17)
    keycap(s, 9, 1, "W")
    keycap(s, 1, 9, "A")
    keycap(s, 9, 9, "S")
    keycap(s, 17, 9, "D")
    s.outline()
    return s


def ctl_finger():
    s = Spr(20, 16)
    sk = ramp(0xF2B88A)
    # tap ripple
    for t in range(48):
        a = t / 48 * math.pi * 2
        if math.sin(a) < -0.1:
            s.set(round(7 + math.cos(a) * 6), round(5 + math.sin(a) * 4), (150, 220, 255))
    # finger + fist
    s.rect(5, 3, 4, 8, sk[2])
    s.ellipse(9.5, 12, 5.5, 3.6, sk[2])
    s.rect(9, 7, 3, 4, sk[2])
    s.rect(12, 8, 3, 3, sk[2])
    s.shade_flat({sk[2]: sk})
    s.rect(6, 3, 2, 2, (255, 230, 220))  # nail
    s.rect(9, 7, 1, 3, sk[1]); s.rect(12, 8, 1, 2, sk[1])
    s.outline()
    return s


def ctl_joystick():
    s = Spr(20, 16)
    base = (70, 60, 90)
    s.ellipse(10, 8, 8, 7, base)
    s.ellipse(10, 8, 6.8, 5.8, (100, 90, 124))
    s.ellipse(10, 8, 6, 5, base)
    kn = ramp(0xE8E4EC)
    s.ball(13, 6, 3.6, 3.6, kn)
    # direction ticks
    for x, y in [(10, 2), (10, 14), (3, 8), (17, 8)]:
        s.set(x, y, (200, 190, 220))
    s.outline()
    return s


def ctl_padcursor():
    s = Spr(24, 16)
    pad_body(s, 0, 5)
    # stick highlighted
    s.set(4, 9, (255, 200, 58))
    # cursor arrow to the upper right
    for j, row in enumerate(CUR):
        for i, ch in enumerate(row):
            if ch == "w":
                s.set(15 + i, j, WHITE)
            elif ch == "o":
                s.set(15 + i, j, OUTLINE)
    s.outline()
    return s


def ctl_padstick():
    s = Spr(24, 16)
    pad_body(s, 0, 5)
    s.set(4, 9, (255, 200, 58))
    y = ramp(0xFFC83A)
    # four-way arrows (walk)
    cx, cy = 19, 6
    for dx, dy in [(0, -1), (0, 1), (-1, 0), (1, 0)]:
        for k in range(2, 5):
            s.set(cx + dx * k, cy + dy * k, y[2])
        s.set(cx + dx * 4 + dy, cy + dy * 4 + dx, y[2]); s.set(cx + dx * 4 - dy, cy + dy * 4 - dx, y[2])
    s.set(cx, cy, y[3])
    s.outline()
    return s


add("ctl_mouse", ctl_mouse())
add("ctl_wasd", ctl_wasd())
add("ctl_finger", ctl_finger())
add("ctl_joystick", ctl_joystick())
add("ctl_padcursor", ctl_padcursor())
add("ctl_padstick", ctl_padstick())


# ------------------------------------------------------------------ premium cosmetics + store icons (2026-12-08)
# Everything in this section is NEW; the sprites above stay byte-identical.
# Samurai skins: full frames "samurai_<frame>_<skin>" built by samurai(..., skin=) with a new head, palette and
# extra parts (tail, cape, scarf tails, crown) so every skin reads as its own character at 1x.
SKIN_RED = ramp((226, 52, 58))


def _pal(**kw):
    p = dict(SPAL)
    p.update(kw)
    return p


SKIN_PALS = {
    "ninja": _pal(k=(58, 64, 108), K=(36, 38, 72), l=(94, 106, 156), r=(226, 52, 58), R=(150, 28, 46),
                  g=(226, 52, 58), G=(150, 28, 46), p=(46, 46, 70), P=(74, 74, 104), f=(92, 92, 122), s=(74, 80, 126)),
    "knight": _pal(k=(160, 170, 192), K=(100, 108, 136), l=(214, 222, 236), r=(122, 130, 156), R=(86, 92, 120),
                   p=(98, 104, 130), P=(140, 148, 170), f=(78, 82, 108), s=(180, 190, 208)),
    "cat": _pal(k=(66, 150, 104), K=(40, 98, 82), l=(112, 196, 128), s=(240, 150, 62), S=(200, 106, 46)),
    "gold": _pal(h=(255, 216, 64), H=(226, 140, 26), d=(140, 70, 20), k=(228, 152, 32), K=(162, 90, 24), l=(255, 214, 80),
                 r=(252, 248, 236), R=(214, 204, 186), g=(252, 248, 236), G=(214, 204, 186), p=(126, 70, 28),
                 P=(176, 104, 34), f=(108, 60, 22)),
}


def _no_head(body):
    return ["." * 20 if i < 9 else row for i, row in enumerate(body)]


SKIN_BODY = {
    "ninja": lambda b: (_no_head(b), SKIN_PALS["ninja"]),
    "knight": lambda b: (_no_head(b), SKIN_PALS["knight"]),
    "cat": lambda b: (_no_head(b), SKIN_PALS["cat"]),
    "gold": lambda b: (b, SKIN_PALS["gold"]),
}


def _blobs(s, pts, r, c):
    for (x, y) in pts:
        s.ellipse(x, y, r, r, c)


def _pre_ninja(s, ox, oy, legs):
    # hood knot tails flying back (behind the head)
    c = SKIN_RED[2]
    if legs == "stand":
        s.line(ox + 5, oy + 4, ox + 2, oy + 5, c); s.line(ox + 2, oy + 5, ox + 1, oy + 8, c)
        s.line(ox + 5, oy + 5, ox + 3, oy + 8, SKIN_RED[1])
    else:
        s.line(ox + 5, oy + 4, ox + 1, oy + 3, c); s.line(ox + 1, oy + 3, ox - 2, oy + 4, c)
        s.line(ox + 5, oy + 5, ox + 1, oy + 6, SKIN_RED[1])


def _post_ninja(s, ox, oy, legs):
    rp = ramp((58, 64, 108))
    s.ball(ox + 9.5, oy + 4.9, 5.3, 4.4, rp, spec=False)
    skin = ramp((244, 196, 156))
    for y in (oy + 6, oy + 7):
        for x in range(ox + 8, ox + 16):
            if s.get(x, y) is not None:
                s.set(x, y, skin[3] if y == oy + 6 else skin[2])
    s.set(ox + 11, oy + 7, OUTLINE)
    s.set(ox + 6, oy + 2, rp[4]); s.set(ox + 7, oy + 1, rp[4])


def _pre_knight(s, ox, oy, legs):
    cape = ramp(0xC8303A)
    if legs == "stand":
        pts = [(ox + 5, oy + 9), (ox + 9, oy + 9), (ox + 5, oy + 20), (ox + 1, oy + 20.5)]
    else:
        pts = [(ox + 5, oy + 9), (ox + 9, oy + 9), (ox + 3, oy + 18.5), (ox - 2.5, oy + 17)]
    s.poly(pts, cape[2])
    s.shade_flat({cape[2]: cape})


def _post_knight(s, ox, oy, legs):
    pl = ramp(0xE8403A)
    _blobs(s, [(ox + 9.5, oy + 0.4), (ox + 8, oy - 0.3), (ox + 6.4, oy - 0.2), (ox + 5, oy + 0.6), (ox + 3.9, oy + 2),
               (ox + 3.2, oy + 3.6)], 1.5, pl[2])
    s.shade_flat({pl[2]: pl})
    st = ramp(0xA8B4CC)
    s.ball(ox + 9.5, oy + 5, 5.3, 4.5, st)
    for x in range(ox + 10, ox + 16):
        if s.get(x, oy + 5) is not None:
            s.set(x, oy + 5, OUTLINE)
    s.set(ox + 12, oy + 7, st[0]); s.set(ox + 14, oy + 7, st[0])
    for y in range(oy + 1, oy + 9):  # center ridge
        if s.get(ox + 9, y) not in (None, OUTLINE):
            s.set(ox + 9, y, st[3] if y < oy + 5 else st[2])


CAT_FUR = ramp(0xF0963E)


def _pre_cat(s, ox, oy, legs):
    sway = 0 if legs == "stand" else (1 if legs == "run1" else -1)
    pts = [(ox + 3, oy + 16), (ox + 1, oy + 15.5), (ox - 0.6, oy + 14), (ox - 1.4, oy + 12), (ox - 1.2 + sway, oy + 10),
           (ox - 0.2 + sway, oy + 8.6), (ox + 1 + sway, oy + 8.2)]
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        for k in range(6):
            t = k / 6
            col = CAT_FUR[1] if i in (2, 4) else CAT_FUR[2]
            if i == len(pts) - 2:
                col = (255, 236, 206)
            s.ellipse(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, 1.1, 1.1, col)


def _post_cat(s, ox, oy, legs):
    f = CAT_FUR
    for ex in (ox + 6, ox + 13):
        s.poly([(ex - 2.4, oy + 3), (ex - 0.4, oy - 1.4), (ex + 2.1, oy + 2.4)], f[2])
    s.ball(ox + 9.5, oy + 5.2, 5.7, 4.3, f, spec=False)
    for ex in (ox + 6, ox + 13):  # ear inner
        s.set(int(ex) - 1 + (1 if ex > ox + 10 else 0), oy + 1, (240, 130, 150))
        s.set(int(ex) - 1, oy + 0, f[3]) if ex < ox + 10 else s.set(int(ex), oy + 0, f[3])
    for (x, y) in [(ox + 9, oy + 2), (ox + 10, oy + 1), (ox + 11, oy + 2)]:  # tabby marks
        s.set(x, y, f[1])
    mz = (255, 236, 206)
    s.ellipse(ox + 12.5, oy + 7.3, 2.6, 1.5, mz)
    s.set(ox + 10, oy + 5, OUTLINE); s.set(ox + 13, oy + 5, OUTLINE)
    s.set(ox + 12, oy + 6, (240, 110, 130)); s.set(ox + 12, oy + 7, (200, 150, 140))
    s.set(ox + 6, oy + 3, f[4])


def _post_gold(s, ox, oy, legs):
    cg = ramp(0xFFE070)
    # crown on the hat: band one row above the hat top, three spikes above it, ruby in the middle
    for x in range(ox + 8, ox + 14):
        s.set(x, oy - 1, cg[3])
    for x in (ox + 8, ox + 10, ox + 11, ox + 13):
        s.set(x, oy - 2, cg[4] if x != ox + 13 else cg[2])
    s.set(ox + 10, oy - 1, (232, 56, 70)); s.set(ox + 11, oy - 1, (176, 32, 56))
    # shine on the hat and kimono
    s.set(ox + 6, oy + 2, WHITE); s.set(ox + 7, oy + 2, WHITE); s.set(ox + 8, oy + 1, WHITE)
    s.set(ox + 4, oy + 11, WHITE); s.set(ox + 4, oy + 12, (255, 244, 180))


def _none(s, ox, oy, legs):
    pass


SKIN_PRE = {"ninja": _pre_ninja, "knight": _pre_knight, "cat": _pre_cat, "gold": _none}
SKIN_POST = {"ninja": _post_ninja, "knight": _post_knight, "cat": _post_cat, "gold": _post_gold}

for _sk in ("ninja", "knight", "cat", "gold"):
    add("samurai_idle_" + _sk, samurai("stand", None, skin=_sk))
    add("samurai_run1_" + _sk, samurai("run1", 30, bob=-1, skin=_sk))
    add("samurai_run2_" + _sk, samurai("run2", 30, skin=_sk))
    add("samurai_slash1_" + _sk, samurai("stand", -120, skin=_sk))
    add("samurai_slash2_" + _sk, samurai("run1", 5, slash=True, skin=_sk))

# ------------------------------------------------------------------ bottle skins (7x10, same magenta juice keys)
JK, JKD, JKL = (255, 0, 255), (192, 0, 192), (255, 128, 255)


def bottle_glass():
    """round clear flask: glass stopper, thin neck, round body, juice fills the bowl"""
    s = Spr(7, 10)
    glass = (206, 238, 246)
    s.rect(2, 0, 3, 1, (150, 214, 236))  # glass stopper
    s.rect(3, 1, 1, 2, glass)
    s.ellipse(3.5, 6.6, 3.5, 3.4, glass)
    s.ellipse(3.5, 7.0, 3.0, 2.6, JK)
    for x in range(7):
        if s.get(x, 9) == JK:
            s.set(x, 9, JKD)
    for y in range(10):
        xs = [x for x in range(7) if s.get(x, y) == JK]
        if xs:
            s.set(xs[-1], y, JKD)
    s.set(2, 5, JKL); s.set(3, 5, JKL)
    s.set(1, 5, WHITE); s.set(1, 6, WHITE); s.set(1, 7, WHITE)  # thin highlight
    s.outline()
    return s


def bottle_gold():
    """default bottle shape, gold body with a juice window"""
    s = Spr(7, 10)
    g = ramp(0xFFC83A)
    s.rect(2, 0, 3, 2, g[1])  # cap
    s.set(2, 0, g[3])
    s.rect(2, 2, 3, 1, g[2])
    s.rect(1, 3, 5, 6, g[2])
    s.rect(2, 9, 3, 1, g[1])
    s.rect(1, 3, 1, 6, g[3]); s.rect(5, 3, 1, 6, g[1])
    s.rect(2, 5, 3, 3, JK)  # window
    s.set(4, 7, JKD); s.set(4, 6, JKD); s.set(2, 5, JKL)
    s.set(2, 3, WHITE); s.set(1, 4, WHITE)
    s.outline()
    return s


add("bottle_glass", bottle_glass())
add("bottle_gold", bottle_gold())


def juice_splash():
    """20x18 juice splat for store previews (magenta keys, recolored at runtime): puddle + lumps + loose drops"""
    s = Spr(20, 18)
    s.ellipse(10, 10.5, 6.2, 4.6, JK)
    _blobs(s, [(4.6, 9.2), (15.4, 11.6), (8.2, 14.6), (12.8, 6.6), (6.4, 6.8)], 2.1, JK)
    _blobs(s, [(2.2, 3.6), (17.2, 5.2), (16.4, 16), (2.6, 15.2)], 1.2, JK)
    _blobs(s, [(9.4, 2.2)], 0.8, JK)
    src = [row[:] for row in s.p]
    for y in range(18):
        for x in range(20):
            if src[y][x] is not None:
                up = src[y - 1][x] if y > 0 else None
                dn = src[y + 1][x] if y < 17 else None
                rt = src[y][x + 1] if x < 19 else None
                if up is None:
                    s.p[y][x] = JKL
                elif dn is None or rt is None:
                    s.p[y][x] = JKD
    s.set(7, 8, WHITE); s.set(8, 8, WHITE); s.set(6, 9, WHITE)
    s.outline()
    return s


add("juice_splash", juice_splash())

# ------------------------------------------------------------------ store icons 16x16 (products / passes)
TINY = {
    "x": ["...", "...", "x.x", ".x.", "x.x"],
    "2": ["xx.", "..x", ".x.", "x..", "xxx"],
    "5": ["xxx", "x..", "xx.", "..x", "xx."],
    "1": [".x.", "xx.", ".x.", ".x.", "xxx"],
    "+": ["...", ".x.", "xxx", ".x.", "..."],
}
BIG = {
    "x": [".....", ".....", "xx.xx", ".xxx.", "..x..", ".xxx.", "xx.xx"],
    "2": [".xxx.", "xx.xx", "...xx", "..xx.", ".xx..", "xx...", "xxxxx"],
    "5": ["xxxxx", "xx...", "xxxx.", "...xx", "...xx", "xx.xx", ".xxx."],
    "1": ["..xx.", ".xxx.", "..xx.", "..xx.", "..xx.", "..xx.", ".xxxx"],
    "+": [".....", "..x..", "..x..", "xxxxx", "..x..", "..x..", "....."],
}


def text_px(s, txt, x, y, col=WHITE, font=None, shade=None):
    """glyphs with their own outline ring, so text stays readable on top of shapes"""
    font = font or TINY
    pts = set()
    cx = x
    for ch in txt:
        g = font[ch]
        for j, row in enumerate(g):
            for i, c in enumerate(row):
                if c == "x":
                    pts.add((cx + i, y + j))
        cx += len(g[0]) + 1
    for (px, py) in pts:
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, -1), (-1, 1), (1, 1)):
            if (px + dx, py + dy) not in pts:
                s.set(px + dx, py + dy, OUTLINE)
    for (px, py) in pts:
        s.set(px, py, shade if (shade and (px, py + 1) not in pts) else col)


def part(w, h, draw):
    """separately outlined part to stamp onto an icon (keeps overlapping shapes readable)"""
    p = Spr(w, h)
    draw(p)
    p.outline()
    return p


def icon16(draw, w=16, h=16):
    s = Spr(w, h)
    draw(s)
    s.outline()
    return s


def coin_part(r=4.5):
    n = int(r * 2 + 3)
    def d(p):
        g = ramp(0xFFC83A)
        p.ball(n / 2, n / 2, r, r, g, bands=(-0.3, 0.3, 0.75))
        for y in range(int(n / 2 - r / 2), int(n / 2 + r / 2) + 1):
            p.set(int(n / 2), y, g[1])
    return part(n, n, d)


def seed_part():
    return seed()


def big_bottle(juice=0xF2D640, cork=(176, 120, 72)):
    """9x14 bottle for icons"""
    def d(p):
        jr = ramp(juice)
        glass = (220, 236, 240)
        p.rect(3, 0, 3, 2, cork)
        p.rect(3, 2, 3, 2, glass)
        p.rect(1, 4, 7, 9, glass)
        p.rect(2, 13, 5, 1, glass)
        p.rect(1, 7, 7, 6, jr[2])
        p.rect(2, 13, 5, 1, jr[1])
        p.rect(7, 7, 1, 6, jr[1])
        p.rect(1, 7, 3, 1, jr[3])
        p.set(2, 4, WHITE); p.set(2, 5, WHITE); p.set(2, 8, jr[4])
        p.set(3, 0, (214, 160, 104))
    return part(9, 15, d)


def crown_part(w=11, h=7, gems=((232, 56, 70),)):
    def d(p):
        g = ramp(0xFFC83A)
        p.poly([(0.5, h - 0.5), (0.5, 1.5), (w * 0.27, h * 0.55), (w / 2, 0.2), (w * 0.73, h * 0.55), (w - 0.5, 1.5),
                (w - 0.5, h - 0.5)], g[2])
        p.shade_flat({g[2]: g})
        p.rect(1, h - 2, w - 2, 1, g[1])
        for i, gc in enumerate(gems):
            gx = int(w / 2) + (i - (len(gems) - 1) / 2) * 3
            p.set(int(gx), h - 3, gc)
        p.set(1, 2, g[4]); p.set(int(w / 2), 1, g[4])
    return part(w + 2, h + 2, lambda p: (d(p),))


def ic_continue(s):
    s.ascii([
        "..rrr...rrr..",
        ".rwwrr.rrrrr.",
        "rrwrrrrrrrrrr",
        "rrrrrrrrrrrrR",
        "rrrrrrrrrrrrR",
        ".rrrrrrrrrrR.",
        "..rrrrrrrrR..",
        "...rrrrrrR...",
        "....rrrrR....",
        ".....rrR.....",
        "......R......",
    ], {"r": (232, 72, 58), "R": (160, 36, 48), "w": WHITE}, 0, 1)
    g = ramp(0x5CC84A)
    s.ellipse(12, 12, 3.9, 3.9, OUTLINE)
    s.ball(12, 12, 3.1, 3.1, g, spec=False)
    s.rect(11, 10, 1, 3, WHITE); s.rect(10, 11, 3, 1, WHITE)


def ic_armor(s):
    gd = ramp(0xECB030)
    st = ramp(0x8AA6D0)
    s.poly([(1, 1), (15, 1), (15, 7.5), (8, 15.5), (1, 7.5)], gd[2])
    s.poly([(2.5, 2.5), (13.5, 2.5), (13.5, 7.2), (8, 13.6), (2.5, 7.2)], st[2])
    for y in range(16):
        for x in range(16):
            if s.p[y][x] == st[2]:
                s.p[y][x] = st[3] if x < 8 else st[1]
            elif s.p[y][x] == gd[2] and (x >= 12 or y >= 10):
                s.p[y][x] = gd[1]
    s.rect(2, 1, 12, 1, gd[3])
    s.rect(7, 5, 2, 4, gd[3]); s.rect(6, 6, 4, 2, gd[3]); s.set(7, 5, gd[4])
    s.set(4, 4, st[4]); s.set(4, 5, st[4])


def _card(w, h, base, sym):
    def d(p):
        rp = ramp(base)
        p.rect(0, 0, w, h, rp[2])
        p.shade_flat({rp[2]: rp})
        p.rect(1, 1, w - 2, h - 2, rp[2])
        p.set(1, 1, rp[4])
        for (x, y) in sym:
            p.set(x, y, WHITE)
    return part(w, h, d)


def rotate_part(p, deg):
    a = math.radians(deg)
    n = int(math.ceil(math.hypot(p.w, p.h))) + 2
    r = Spr(n, n)
    cs, sn = math.cos(a), math.sin(a)
    for y in range(n):
        for x in range(n):
            u = (x + 0.5 - n / 2) * cs + (y + 0.5 - n / 2) * sn + p.w / 2
            v = -(x + 0.5 - n / 2) * sn + (y + 0.5 - n / 2) * cs + p.h / 2
            if 0 <= u < p.w and 0 <= v < p.h:
                c = p.p[int(v)][int(u)]
                if c is not None:
                    r.p[y][x] = c
    return r


def ic_cards(s):
    sym = [(3, 3), (2, 4), (3, 4), (4, 4), (3, 5)]
    s.paste(_card(7, 10, 0x4AA8F0, sym), 0, 5)
    s.paste(_card(7, 10, 0xE8483A, sym), 4, 3)
    s.paste(_card(7, 10, 0xF5C030, sym), 8, 1)


def _arrows(s, col, cx=8, cy=8, r=5.2):
    rp = ramp(col)
    for (a0, a1) in ((200, 330), (20, 150)):
        n = 40
        for i in range(n + 1):
            a = math.radians(a0 + (a1 - a0) * i / n)
            for rr, c in ((r + 0.6, rp[3]), (r - 0.6, rp[2])):
                s.set(round(cx + math.cos(a) * rr - 0.5), round(cy + math.sin(a) * rr - 0.5), c)
        a = math.radians(a1)
        tx, ty = -math.sin(a), math.cos(a)  # tangent (direction of travel)
        ex, ey = cx + math.cos(a) * r, cy + math.sin(a) * r
        s.poly([(ex + tx * 3.2, ey + ty * 3.2), (ex + math.cos(a) * 2.8, ey + math.sin(a) * 2.8),
                (ex - math.cos(a) * 2.8, ey - math.sin(a) * 2.8)], rp[2])


def ic_reroll(s):
    _arrows(s, 0x6CD05A)
    c = _card(5, 7, 0xF5C030, [(2, 2), (2, 3), (2, 4)])
    s.paste(c, 5, 4)


def ic_boss(s):
    a = fruit_apple(14)
    s.paste(a, 1, 2)
    cr = crown_part(9, 5)
    s.paste(cr, 3, 0)
    s.set(5, 9, OUTLINE); s.set(9, 9, OUTLINE)  # angry boss eyes
    s.set(4, 8, OUTLINE); s.set(10, 8, OUTLINE)


def _sack(s, cx, cy, rx, ry, neck_w, top_y, base=0xC8A070):
    b = ramp(base)
    s.ball(cx, cy, rx, ry, b, spec=False)
    s.rect(int(cx - neck_w / 2), top_y, neck_w, int(cy - ry) - top_y + 2, b[2])
    s.rect(int(cx - neck_w / 2), top_y, neck_w, 1, b[3])
    s.rect(int(cx - neck_w / 2) - 1, int(cy - ry) + 1, neck_w + 2, 1, (150, 60, 50))  # rope
    return b


def ic_seeds1(s):
    _sack(s, 7, 10.5, 5, 4.5, 4, 3)
    s.set(6, 3, (255, 200, 58)); s.set(7, 3, (255, 230, 120))
    sd = seed()
    s.paste(sd, 9, 7)


def ic_seeds2(s):
    b = _sack(s, 8, 10, 7, 5.5, 8, 2)
    for (x, y) in [(5, 2), (7, 2), (9, 2), (6, 1), (8, 1), (10, 2)]:
        s.set(x, y, (255, 214, 72) if (x + y) % 2 else (255, 240, 150))
    for (x, y) in [(5, 10), (10, 12), (8, 8)]:
        s.set(x, y, b[1])
    s.paste(seed(), 0, 7)
    s.paste(seed(), 10, 8)


def ic_seeds3(s):
    wd = ramp(0x9A5E34)
    gd = ramp(0xFFC83A)
    # golden seed pile peeking out of the open chest
    s.ellipse(8, 6.5, 6.5, 3.5, gd[2])
    for (x, y) in [(4, 5), (7, 4), (10, 5), (12, 6), (6, 6), (9, 3)]:
        s.set(x, y, gd[4]); s.set(x, y + 1, gd[3])
    for (x, y) in [(5, 7), (8, 6), (11, 7)]:
        s.set(x, y, gd[1])
    s.rect(1, 2, 14, 2, wd[3])  # lid edge (open, behind)
    s.rect(1, 1, 14, 1, wd[2])
    s.rect(1, 8, 14, 7, wd[2])
    s.shade_flat({wd[2]: wd})
    s.rect(1, 8, 14, 1, gd[2])  # metal bands
    s.rect(3, 8, 2, 7, gd[2]); s.rect(11, 8, 2, 7, gd[2])
    s.rect(3, 8, 1, 7, gd[3]); s.rect(11, 8, 1, 7, gd[3])
    s.rect(7, 10, 2, 3, (70, 50, 40)); s.set(7, 10, gd[4])
    s.set(2, 1, WHITE)


def ic_coins(s):
    g = ramp(0xFFC83A)
    for i in range(4):
        y = 13 - i * 2.6
        s.ellipse(6, y + 0.8, 5, 2, g[1])
        s.ellipse(6, y, 5, 2, g[2] if i < 3 else g[3])
    s.set(3, int(13 - 3 * 2.6) - 1, g[4]); s.set(4, int(13 - 3 * 2.6) - 1, g[4])
    c = coin_part(4.2)
    s.paste(c, 16 - c.w, 3)


def ic_crate(s):
    for i, (x, base) in enumerate([(2, 0xE8483A), (7, 0xF2D640), (12, 0x8B4FC8)]):
        jr = ramp(base)
        s.rect(x, 3, 3, 5, (220, 236, 240))
        s.rect(x, 5, 3, 3, jr[2])
        s.set(x + 2, 6, jr[1]); s.set(x + 2, 7, jr[1])
        s.rect(x + 1, 0, 1, 3, (176, 120, 72))
        s.set(x, 3, WHITE)
    wd = ramp(0xB07A44)
    s.rect(0, 7, 16, 9, OUTLINE)
    s.rect(1, 8, 14, 7, wd[2])
    for y in (10, 13):
        s.rect(1, y, 14, 1, wd[1])
    s.rect(1, 8, 14, 1, wd[3])
    s.line(2, 9, 13, 14, wd[3])
    s.rect(1, 8, 1, 7, wd[3]); s.rect(14, 8, 1, 7, wd[1])
    s.p[7][0] = s.p[7][15] = None


def ic_squeeze(s):
    wd = ramp(0x9A5E34)
    mt = ramp(0xB8C0D0)
    s.rect(1, 13, 14, 3, wd[2])  # base
    s.rect(2, 3, 2, 10, wd[2]); s.rect(12, 3, 2, 10, wd[2])  # posts
    s.rect(1, 2, 14, 2, wd[2])  # beam
    s.shade_flat({wd[2]: wd})
    s.rect(7, 0, 2, 7, mt[2]); s.rect(7, 0, 1, 7, mt[3])  # screw
    s.rect(4, 0, 8, 1, mt[3])  # handle
    s.rect(4, 7, 8, 2, mt[2]); s.rect(4, 7, 8, 1, mt[3])  # plate
    o = ramp(0xF58A3A)
    s.ellipse(8, 10.8, 4, 1.8, o[2])  # squashed orange
    s.rect(5, 10, 6, 1, o[3])
    s.set(6, 12, o[1]); s.set(10, 12, o[1])
    s.set(4, 12, (255, 200, 80)); s.set(11, 12, (255, 200, 80))


def ic_bcoins(s):
    s.paste(coin_part(5.2), 0, 0)
    text_px(s, "x2", 8, 10)


def ic_bseeds(s):
    sd = Spr(9, 12)
    rp = ramp(0xFFC83A)
    sd.ellipse(4.5, 7.5, 3.8, 4.2, rp[2])
    sd.poly([(4.5, 0.5), (7.5, 5), (1.5, 5)], rp[2])
    for y in range(12):
        for x in range(9):
            if sd.p[y][x] is not None:
                if x <= 3 and y <= 7:
                    sd.p[y][x] = rp[3]
                if x >= 7 or y >= 10:
                    sd.p[y][x] = rp[1]
    sd.set(3, 4, rp[4]); sd.set(3, 5, rp[4])
    sd.outline()
    s.paste(sd, 1, 0)
    text_px(s, "x2", 8, 10)


def ic_blucky(s):
    s.paste(big_bottle(0x6CD05A), 0, 1)
    def clover(p):
        lf = ramp(0x4CC04A)
        for (dx, dy) in ((-1.8, 0), (1.8, 0), (0, -1.8), (0, 1.8)):
            p.ellipse(4.5 + dx, 4.5 + dy, 1.7, 1.7, lf[2])
        p.set(4, 4, lf[1]); p.set(3, 2, lf[4]); p.set(2, 3, lf[3]); p.set(1, 4, lf[3])
        p.set(6, 7, lf[1]); p.set(7, 8, lf[1])
    s.paste(part(9, 9, clover), 7, 7)


def ic_pass_x2(s):
    s.paste(coin_part(4.4), 5, 0)
    s.paste(coin_part(4.4), 0, 2)
    text_px(s, "x2", 4, 8, (255, 226, 90), BIG, (232, 150, 30))


def ic_pass_auto(s):
    st = ramp(0xA8B4CC)
    hat = ramp((240, 200, 120))
    s.rect(4, 7, 9, 7, st[2])
    s.shade_flat({st[2]: st})
    s.rect(5, 9, 7, 3, (40, 40, 60))
    s.set(9, 10, (120, 240, 255)); s.set(10, 10, (120, 240, 255)); s.set(6, 10, (60, 140, 170))
    s.rect(6, 14, 5, 1, st[1])
    s.poly([(0.5, 7.5), (8.5, 1.5), (16, 7.5)], hat[2])
    s.rect(1, 7, 15, 1, (214, 166, 88))
    s.set(6, 3, hat[4]); s.set(5, 4, hat[3])
    s.line(13, 9, 15, 9, st[3]); s.set(15, 8, (232, 72, 58))  # ear antenna


def ic_pass_night(s):
    mn = ramp(0xF0E08A)
    s.ball(5, 5, 4.5, 4.5, mn, spec=False)
    s.ellipse(7.6, 3.6, 3.6, 3.6, None)
    sh = ramp(0xB07A44)
    rf = ramp(0xD8383A)
    s.rect(6, 10, 9, 6, sh[2])
    s.shade_flat({sh[2]: sh})
    s.poly([(4.5, 10.5), (10.5, 5.5), (16, 10.5)], rf[2])
    s.shade_flat({rf[2]: rf})
    s.rect(8, 11, 3, 3, (255, 214, 90)); s.set(8, 11, (255, 244, 180))
    s.rect(12, 12, 2, 4, (70, 46, 40))
    s.set(13, 2, WHITE); s.set(1, 13, (200, 200, 255))


def ic_pass_spout(s):
    mt = ramp(0x9AA4B8)
    s.rect(0, 1, 12, 4, mt[2]); s.rect(0, 1, 12, 1, mt[3]); s.rect(0, 4, 9, 1, mt[1])
    s.rect(9, 1, 4, 5, mt[2]); s.rect(12, 1, 1, 5, mt[1])
    s.rect(8, 5, 6, 1, mt[1])
    b = bottle()
    for y in range(b.h):
        for x in range(b.w):
            c = b.p[y][x]
            if c == JK: c = (232, 72, 58)
            elif c == JKD: c = (160, 36, 48)
            elif c == JKL: c = (255, 150, 130)
            if c is not None:
                s.set(x + 8, y + 6, c)
    text_px(s, "+1", 1, 9, (120, 230, 100))


def _mini_samurai(body, hat, eye=OUTLINE, face=(244, 196, 156)):
    def d(p):
        p.poly([(0.5, 4), (5, 0.3), (9.5, 4)], hat)
        p.rect(0, 3, 10, 1, hat)
        p.rect(2, 4, 6, 3, face)
        p.set(6, 5, eye)
        p.rect(1, 7, 8, 5, body)
        p.rect(1, 7, 8, 1, (216, 56, 58) if face != body else body)
    return part(12, 13, d)


def ic_pass_twin(s):
    sh = (52, 40, 96)
    s.paste(_mini_samurai(sh, (78, 62, 136), WHITE, sh), 0, 0)
    s.paste(_mini_samurai((58, 88, 168), (240, 200, 120)), 5, 3)


def ic_pass_dragon(s):
    d = Spr(16, 14)
    rp = ramp(0xE04848)
    d.ball(7, 7.5, 5.5, 4.8, rp)
    d.poly([(9, 5), (15.5, 6.5), (15.5, 10), (9, 11)], rp[2])
    for y in range(14):
        for x in range(10, 16):
            if d.p[y][x] == rp[2]:
                d.p[y][x] = rp[3] if y < 8 else rp[1]
    gd = (255, 210, 70)
    d.set(9, 6, WHITE); d.set(10, 6, OUTLINE)
    d.line(4, 3, 1, 0, gd); d.line(7, 3, 6, 0, gd)
    d.set(14, 9, OUTLINE); d.set(13, 9, OUTLINE)
    d.line(13, 10, 15, 13, (255, 236, 160))
    for (x, y) in [(3, 6), (4, 9), (6, 11)]:  # paper fold marks
        d.set(x, y, rp[1])
    d.rect(1, 9, 3, 1, gd)
    d.outline()
    s.paste(d, 0, 1)


def ic_pass_reroll(s):
    _arrows(s, 0xFFC83A)
    text_px(s, "+1", 4, 6, (120, 230, 100))


def ic_pass_star(s):
    s.paste(powerstar(), 0, 1)
    s.set(14, 0, WHITE); s.set(13, 1, (255, 240, 160)); s.set(15, 1, (255, 240, 160)); s.set(14, 2, (255, 240, 160))


def ic_pass_lucky(s):
    b = ramp(0xF58A3A)
    s.poly([(0.5, 9), (15.5, 9), (14, 15.5), (2, 15.5)], b[2])
    s.shade_flat({b[2]: b})
    s.rect(3, 12, 10, 1, b[1])
    text_px(s, "x5", 3, 0, (255, 226, 90), BIG, (232, 150, 30))


def ic_pass_vendor(s):
    rd = ramp(0xD8383A)
    s.rect(2, 0, 12, 16, rd[2])
    s.shade_flat({rd[2]: rd})
    s.rect(3, 2, 7, 10, OUTLINE)
    s.rect(4, 3, 5, 8, (60, 80, 96))
    for y in (4, 7):
        s.rect(4, y + 2, 5, 1, (120, 140, 156))
        for x in (4, 6):
            s.set(x, y, (255, 200, 58)); s.set(x, y + 1, (200, 140, 30)); s.set(x + 1, y + 1, (255, 230, 120))
    s.rect(11, 3, 2, 6, (60, 40, 50))
    s.set(11, 4, (255, 210, 58)); s.set(11, 6, (255, 210, 58))
    s.rect(4, 13, 6, 2, OUTLINE)
    s.set(4, 3, WHITE)


def ic_pass_fast(s):
    gr = ramp(0xB8B0A0)
    for y in range(16):
        for x in range(16):
            u, v = x + 0.5 - 10, y + 0.5 - 8
            d = math.sqrt(u * u + v * v)
            a = math.atan2(v, u) + 0.2
            rr = 4.2 + (1.8 if math.cos(a * 7) > 0.2 else 0)
            if 1.8 < d <= rr:
                s.p[y][x] = gr[3] if u + v < -1.5 else (gr[1] if u + v > 2.5 else gr[2])
    sp = ramp(0x8AE6FF)
    for (y, x0, x1) in ((4, 0, 3), (8, 0, 2), (12, 1, 3)):
        s.rect(x0, y, x1 - x0 + 1, 1, sp[3])


def ic_pass_vip(s):
    def d(p):
        g = ramp(0xFFC83A)
        p.poly([(0.5, 12.5), (0.5, 2.5), (4.5, 7), (8, 0.5), (11.5, 7), (15.5, 2.5), (15.5, 12.5)], g[2])
        p.shade_flat({g[2]: g})
        p.rect(1, 10, 14, 1, g[1])
        p.set(3, 8, (232, 56, 70)); p.set(8, 8, (90, 170, 255)); p.set(13, 8, (90, 220, 110))
        p.set(8, 4, g[4]); p.set(2, 5, g[4]); p.set(1, 4, g[4])
    s.paste(part(16, 14, d), 0, 1)


def ic_pass_club(s):
    gl = (214, 236, 244)
    s.poly([(2, 3), (11, 3), (10, 15.5), (3, 15.5)], gl)
    jr = ramp(0xF58A3A)
    for y in range(7, 16):
        for x in range(16):
            if s.p[y][x] == gl and 3 <= x <= 9 and y <= 14:
                s.p[y][x] = jr[3] if y == 7 else (jr[1] if x == 9 else jr[2])
    s.line(8, 9, 11, 0, (232, 72, 58))
    s.set(3, 4, WHITE); s.set(3, 5, WHITE); s.set(4, 9, jr[4])
    st = small_star(8, 0xC77DFF)
    s.paste(st, 8, 0)


def ic_peg16(base, mark):
    def d(s):
        rp = ramp(base)
        s.ball(8, 8, 6.6, 6.6, rp, bands=(-0.4, 0.2, 0.7))
        for (x, y) in mark:
            s.set(x, y, WHITE)
    return d


def ic_bomb16(s):
    s.ball(7.5, 9, 6, 6, ramp(0x3A3448))
    s.line(10, 4, 12, 2, (106, 58, 42))
    s.set(13, 1, (255, 210, 58)); s.set(14, 0, (255, 140, 40)); s.set(12, 0, (255, 140, 40)); s.set(14, 2, (255, 240, 160))
    s.set(5, 6, (200, 196, 220)); s.set(4, 7, (150, 144, 170))


def robux():
    """own price icon: green hexagon coin with a gold rim and a center notch (not the Roblox logo)"""
    s = Spr(9, 9)
    gd = ramp(0xFFC83A)
    gr = ramp(0x34B060)
    hexp = lambda r: [(4.5 + math.cos(math.radians(30 + 60 * i)) * r, 4.5 + math.sin(math.radians(30 + 60 * i)) * r)
                      for i in range(6)]
    s.poly(hexp(4.6), gd[2])
    s.shade_flat({gd[2]: gd})
    s.poly(hexp(3.0), gr[2])
    for y in range(9):
        for x in range(9):
            if s.p[y][x] == gr[2] and x + y <= 7:
                s.p[y][x] = gr[3]
    s.set(4, 4, OUTLINE)
    s.outline()
    return s


STORE_ICONS = {
    "shop_continue": ic_continue, "shop_armor": ic_armor, "shop_cards": ic_cards, "shop_reroll": ic_reroll,
    "shop_boss": ic_boss, "shop_seeds1": ic_seeds1, "shop_seeds2": ic_seeds2, "shop_seeds3": ic_seeds3,
    "shop_coins": ic_coins, "shop_crate": ic_crate, "shop_squeeze": ic_squeeze, "shop_bcoins": ic_bcoins,
    "shop_bseeds": ic_bseeds, "shop_blucky": ic_blucky,
    "pass_x2": ic_pass_x2, "pass_auto": ic_pass_auto, "pass_night": ic_pass_night, "pass_spout": ic_pass_spout,
    "pass_twin": ic_pass_twin, "pass_dragon": ic_pass_dragon, "pass_reroll": ic_pass_reroll, "pass_star": ic_pass_star,
    "pass_lucky": ic_pass_lucky, "pass_vendor": ic_pass_vendor, "pass_fast": ic_pass_fast, "pass_vip": ic_pass_vip,
    "pass_club": ic_pass_club,
    # peg token products use icon = "dup" / "ref" / "bomb"
    "dup": lambda s: (ic_peg16(0x3A8AE0, [])(s), text_px(s, "x2", 4, 6)),
    "ref": ic_peg16(0x9A4AE0, [(8, 4), (7, 5), (8, 5), (9, 5), (6, 6), (8, 6), (10, 6), (8, 7), (8, 8), (8, 9), (8, 10)]),
    "bomb": ic_bomb16,
}
for _nm, _fn in STORE_ICONS.items():
    add(_nm, icon16(_fn))
add("robux", robux())


# ------------------------------------------------------------------ late game content (2026-12-08)
# Everything in this section is NEW (maps 7-8 fruits, new tree icons, charms, peg tiers 5-8, blades, quest/blade
# buttons, samurai skin "triple"); all sprites above stay byte-identical.
LATE = []  # names added here (contact sheet tools/out/late_sheet.png)


def add_late(name, s):
    LATE.append(name)
    return add(name, s)


def fruit_spiritplum(sz=16):
    """ghostly teal plum: round plum with a soft cleft, teal leaf, a wavy ghost hem at the bottom and loose wisps"""
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0x5ED8C8)
    s.ball(8 * k, 9 * k, 6.4 * k, 6.2 * k, rp)
    for x in range(sz):  # ghost hem: scallops along the bottom
        if math.sin((x + 0.5) / k * 1.15) > 0.0:
            for y in range(int(13.8 * k), sz):
                s.set(x, y, None)
    for y in range(int(4.5 * k), int(13.5 * k)):
        x = int((9.2 + math.sin(y / 2.6) * 0.5) * k)
        if s.get(x, y) in (rp[2], rp[3]):
            s.set(x, y, rp[1])
    s.line(8 * k, 3.6 * k, 8.6 * k, 1.2 * k, STEM[1])
    lf = ramp(0x3EA8A0)
    pts = [(8.6 * k, 2.6 * k), (11 * k, 0.6 * k), (13.4 * k, 1.4 * k), (11.6 * k, 3.4 * k)]
    s.poly(pts, lf[2])
    s.set(int(10.6 * k), int(1.6 * k), lf[3])
    for (x, y) in [(4.5, 6.5), (5.5, 5.5)]:
        s.set(int(x * k), int(y * k), WHITE)
    s.outline()
    if sz >= 14:  # loose spirit wisps (no outline: they glow)
        for (x, y, c) in [(1, 3, (200, 255, 248)), (14, 8, (200, 255, 248)), (14, 9, (138, 240, 224))]:
            if s.get(x, y) is None:
                s.set(x, y, c)
    return s


def _petal_part(w, h, pts, rp, tip_dark=True):
    """one lotus petal with its own outline: deep pink tip, pale base, darker right edge"""
    def d(p):
        p.poly(pts, rp[2])
        ys = [y for y in range(h) for x in range(w) if p.p[y][x] is not None]
        y0, y1 = min(ys), max(ys)
        for y in range(h):
            for x in range(w):
                if p.p[y][x] is not None:
                    t = (y - y0) / max(1, y1 - y0)
                    c = rp[1] if t < 0.22 and tip_dark else (rp[2] if t < 0.55 else rp[3])
                    if p.get(x + 1, y) is None:
                        c = rp[1] if t < 0.55 else rp[2]
                    p.p[y][x] = c
    return part(w, h, d)


def fruit_lotus(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0xF59AC8)
    g = ramp(0x4CA86A)
    s.ellipse(8 * k, 14.2 * k, 7.6 * k, 1.9 * k, g[2])  # leaf pad
    for x in range(sz):
        for y in range(int(14 * k), sz):
            if s.get(x, y) == g[2] and (y > 14.6 * k or x > 11 * k):
                s.set(x, y, g[1])
    s.set(int(3 * k), int(13 * k), g[3])
    P = lambda pts: [(x * k, y * k) for x, y in pts]
    s.paste(_petal_part(sz, sz, P([(0.4, 5), (4.6, 7.6), (7.6, 13), (4, 14), (1.2, 10.5)]), rp), 0, 0)
    s.paste(_petal_part(sz, sz, P([(15.6, 5), (11.4, 7.6), (8.4, 13), (12, 14), (14.8, 10.5)]), rp), 0, 0)
    s.paste(_petal_part(sz, sz, P([(3.6, 1.8), (7.4, 6.5), (8, 14), (4.8, 13.2), (3, 8)]), rp), 0, 0)
    s.paste(_petal_part(sz, sz, P([(12.4, 1.8), (8.6, 6.5), (8, 14), (11.2, 13.2), (13, 8)]), rp), 0, 0)
    s.paste(_petal_part(sz, sz, P([(8, 0.3), (10.4, 5), (10.2, 10.6), (8, 14), (5.8, 10.6), (5.6, 5)]), rp), 0, 0)
    s.set(int(7 * k), int(5 * k), rp[4]); s.set(int(7 * k), int(6 * k), rp[4])
    s.outline()
    return s


def fruit_goldapple(sz=16):
    s = fruit_apple(sz, ramp(0xFFC830))
    k = sz / 16
    s.set(int(5 * k), int(7 * k), WHITE); s.set(int(4 * k), int(8 * k), WHITE)
    if sz >= 14:  # twinkle
        tw = (255, 250, 210)
        for (x, y) in [(13, 4), (13, 3), (12, 4), (14, 4), (13, 5)]:
            if s.get(x, y) is None:
                s.set(x, y, tw)
        s.set(13, 4, WHITE)
    return s


def fruit_crownmango(sz=16):
    s = Spr(sz, sz)
    k = sz / 16
    rp = ramp(0xFF9A2A)
    blush = ramp(0xF0503A)
    cx, cy, rx, ry, a = 8 * k, 10.4 * k, 6.6 * k, 4.9 * k, math.radians(-22)
    ca, sa = math.cos(a), math.sin(a)
    for y in range(sz):
        for x in range(sz):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            u, v = (dx * ca + dy * sa) / rx, (-dx * sa + dy * ca) / ry
            d = u * u + v * v
            if d <= 1:
                i = -0.55 * (dx / rx) - 0.7 * (dy / ry) + math.sqrt(1 - d) * 0.45
                if d > 0.8 and dx + dy > 0.5:
                    c = rp[0]
                elif i < -0.25:
                    c = rp[1]
                elif i < 0.3:
                    c = rp[2]
                elif i < 0.75:
                    c = rp[3]
                else:
                    c = rp[4]
                if u < -0.25 and v < 0.1 and c in (rp[2], rp[3]):  # red blush on the upper left cheek
                    c = blush[2] if c == rp[2] else blush[3]
                s.p[y][x] = c
    if sz < 14:  # small crown drawn by hand (crown_part gets mushy below 9 px)
        g = ramp(0xFFC83A)
        for x in range(3, 9):
            s.set(x, 3, g[2]); s.set(x, 2, g[3] if x in (3, 5, 6, 8) else None)
        for x in (3, 8):
            s.set(x, 1, g[4])
        s.set(5, 1, g[4]); s.set(6, 1, g[3])
        s.set(5, 3, (232, 56, 70)); s.set(6, 3, (232, 56, 70))
        s.outline()
        return s
    s.outline()
    cr = crown_part(int(9 * k), int(5 * k), ((232, 56, 70),))
    s.paste(cr, int(4 * k), int(0.2 * k))
    return s


LATE_FRUITS = {"spiritplum": fruit_spiritplum, "lotus": fruit_lotus, "goldapple": fruit_goldapple,
               "crownmango": fruit_crownmango}
for _nm, _fn in LATE_FRUITS.items():
    add_late(_nm, _fn(16))

# fruit icons 12x12 for orchard nodes (same way as cherry/grapes/lemon/banana above)
for _nm, _fn in [("pear", fruit_pear), ("blueberry", fruit_blueberry), ("kiwi", fruit_kiwi), ("pepper", fruit_pepper),
                 ("coconut", fruit_coconut), ("dragonfruit", fruit_dragon), ("peach", fruit_peach),
                 ("moonfruit", fruit_moon), ("starfruit", fruit_star), ("prismfruit", fruit_prism),
                 ("spiritplum", fruit_spiritplum), ("lotus", fruit_lotus), ("goldapple", fruit_goldapple),
                 ("crownmango", fruit_crownmango)]:
    _t = Spr(12, 12)
    _t.paste(_fn(12), 0, 0)
    add_late("icon_" + _nm, _t)


# ---- tree / card icons 12x12
def blade_icon(s, blade_base, guard=(236, 176, 48), handle=(106, 58, 42), length=10, ox=0, oy=0, edge=None):
    """diagonal sword like ic_sword, own blade ramp; returns list of blade pixels (for decorations)"""
    bl = ramp(blade_base)
    a = math.radians(-45)
    cx, cy = 3 + ox, 9 + oy
    pts = []
    for i in range(0, length):
        x, y = cx + math.cos(a) * i, cy + math.sin(a) * i
        if i > 2:
            s.set(round(x), round(y), bl[3])
            s.set(round(x + 1), round(y), edge or bl[2])
            pts.append((round(x), round(y)))
        else:
            s.set(round(x), round(y), handle)
    tip = pts[-1]
    s.set(tip[0] + 1, tip[1] - 1, bl[4])
    s.set(cx + 2, cy - 1, guard); s.set(cx + 1, cy - 2, guard); s.set(cx + 3, cy, guard)
    return pts


def burst(s, cx, cy, r1, r2, base, n=8):
    rp = ramp(base)
    s.poly(star_pts(cx, cy, r1, r2, n, -math.pi / 2 + math.pi / n), rp[2])
    s.shade_flat({rp[2]: rp})


def text_bang(s, x, y, col=WHITE):
    for yy in range(y, y + 4):
        s.set(x, yy, col)
    s.set(x, y + 5, col)


def _temper(s):
    blade_icon(s, 0xFF8A3A, guard=(150, 154, 170), handle=(70, 52, 60))
    for (x, y, c) in [(10, 5, (255, 230, 120)), (11, 6, (255, 200, 80)), (9, 1, (255, 230, 120)), (2, 3, (255, 200, 80))]:
        s.set(x, y, c)


def _crit(s):
    burst(s, 6, 6, 6, 2.6, 0xFFB43A)
    text_bang(s, 6, 3, OUTLINE)


def _crit2(s):
    burst(s, 6, 6, 6.2, 3, 0xF0503A, 10)
    text_bang(s, 5, 3, WHITE); text_bang(s, 7, 3, WHITE)


def _bossdmg(s):
    rp = ramp(0xE0383A)
    s.ball(6, 7.5, 5, 4.4, rp)
    g = ramp(0xFFC83A)
    for x in range(3, 10):
        s.set(x, 3, g[2])
    for x in (3, 6, 9):
        s.set(x, 2, g[3]); s.set(x, 1, g[4] if x == 6 else g[3])
    s.set(6, 3, (90, 170, 255))
    s.set(4, 7, OUTLINE); s.set(8, 7, OUTLINE); s.line(4, 9, 8, 9, rp[0])  # grumpy face
    s.set(4, 6, OUTLINE); s.set(8, 6, OUTLINE)


def _execute(s):
    s.line(2, 11, 8, 3, (150, 98, 54), 1)
    s.line(3, 11, 9, 3, (106, 58, 42), 1)
    st = ramp(0xB8C4D4)
    s.poly([(6.5, 1), (11.5, 2.5), (11.5, 7.5), (8.5, 5.5)], st[2])
    s.shade_flat({st[2]: st})
    for (x, y) in [(11, 3), (11, 4), (11, 5), (11, 6)]:
        s.set(x, y, (232, 72, 58))


def _ancblade(s):
    pts = blade_icon(s, 0xC88A3A, guard=(90, 190, 150), handle=(80, 60, 50))
    for (x, y) in pts[1::2]:
        s.set(x + 1, y, (90, 170, 130))  # green patina specks


def _moonblade(s):
    blade_icon(s, 0xD8E0F8, guard=(150, 160, 210), handle=(64, 60, 96), ox=1)
    m = ramp(0xF0E8A0)
    s.ellipse(2.6, 2.6, 2.4, 2.4, m[3])
    for y in range(6):
        for x in range(6):
            if ((x + 0.5 - 3.8) ** 2 + (y + 0.5 - 1.8) ** 2) <= 3.6:
                s.p[y][x] = None
    s.set(1, 3, m[2]); s.set(2, 4, m[2])


def _spiritblade(s):
    pts = blade_icon(s, 0x8AF0E0, guard=(200, 255, 245), handle=(46, 90, 96))
    fl = ramp(0xB8FFF4)
    for (x, y) in [(2, 2), (1, 4), (3, 1)]:
        s.set(x, y, fl[3])
    s.set(2, 3, fl[4])


def _chain(s):
    for (cx, cy) in [(2.5, 9.5), (9.5, 2.5)]:
        s.ball(cx, cy, 2.4, 2.4, ramp(0xE0383A), spec=False)
    zz = [(3, 7), (5, 7), (5, 5), (7, 5), (7, 3)]
    for i in range(len(zz) - 1):
        s.line(zz[i][0], zz[i][1], zz[i + 1][0], zz[i + 1][1], WHITE)
    s.set(4, 7, (190, 232, 255)); s.set(6, 5, (190, 232, 255))


def _flurry(s):
    for i, c in enumerate([(190, 232, 255), WHITE, (190, 232, 255)]):
        o = i * 3
        s.line(0 + o, 9, 4 + o, 1, c)
        s.set(4 + o, 0, WHITE) if i == 1 else None


def _clone2(s):
    def twin(col, eye):
        def d(p):
            rp = ramp(col)
            p.poly([(0.5, 4.5), (4, 1), (7.5, 4.5)], rp[3])
            p.rect(2, 5, 4, 2, rp[2])
            p.rect(1, 7, 6, 3, rp[1])
            p.set(4, 5, eye); p.set(5, 5, eye)
        return part(9, 11, d)
    s.paste(twin(0x34306A, (255, 110, 110)), -1, 1)
    s.paste(twin(0x8A6AE0, WHITE), 4, 0)
    bl = ramp(0xC8D8E8)
    s.line(9, 11, 11, 7, bl[3]); s.set(8, 11, (236, 176, 48)); s.set(9, 10, (236, 176, 48))


def _heart2(s):
    pal_b = {"r": (176, 60, 110), "R": (120, 36, 80), "w": (176, 60, 110)}
    pal_f = {"r": (232, 72, 58), "R": (160, 36, 48), "w": WHITE}
    H = [".rr.rr.", "rwrrrrr", "rrrrrrR", ".rrrrR.", "..rrR..", "...R..."]
    b = part(9, 8, lambda p: p.ascii(H, pal_b, 1, 1))
    f = part(9, 8, lambda p: p.ascii(H, pal_f, 1, 1))
    s.paste(b, 3, -1)
    s.paste(f, -1, 3)


def _soil(s):
    so = ramp(0x6A4428)
    s.ellipse(6, 10, 5.6, 3, so[2])
    s.shade_flat({so[2]: so})
    for (x, y) in [(3, 10), (7, 9), (9, 11)]:
        s.set(x, y, so[0])
    s.line(6, 8, 6, 4, LEAF[1])
    leaf(s, 6, 5); leaf(s, 6, 6, True)
    c = ramp(0xFFC83A)
    s.ball(9.5, 3, 2.2, 2.2, c, spec=False)


def _giant(s):
    s.ball(5, 6.5, 4.8, 4.8, ramp(0xE0383A))
    s.line(5, 2, 6, 0, STEM[1])
    s.ball(10, 9.5, 1.8, 1.8, ramp(0xE0383A), spec=False)
    for (x, y) in [(10, 1), (9, 2), (10, 2), (11, 2), (10, 3), (10, 4)]:
        s.set(x, y, WHITE)


def _frenzy(s):
    s.ball(3.5, 8.5, 2.6, 2.6, ramp(0xE0383A), spec=False)
    s.ball(8.5, 8.5, 2.6, 2.6, ramp(0x8A48C8), spec=False)
    s.ball(6, 4, 2.6, 2.6, ramp(0xF0D030), spec=False)
    for (x, y) in [(0, 2), (1, 1), (11, 2), (10, 1), (11, 4)]:
        s.set(x, y, (255, 230, 120))


def _grove(s):
    s.paste(seed(), 0, 2)
    s.paste(seed(), 5, 0)


def _turbo(s):
    jr = ramp(0xF58A3A)
    s.rect(6, 1, 3, 2, (176, 120, 72))
    s.rect(5, 3, 5, 8, (220, 236, 240))
    s.rect(5, 6, 5, 5, jr[2]); s.rect(9, 6, 1, 5, jr[1]); s.rect(5, 6, 2, 1, jr[3])
    s.set(6, 4, WHITE)
    sp = ramp(0x8AE6FF)
    for (y, x0, x1) in ((4, 0, 3), (7, 1, 3), (10, 0, 3)):
        s.rect(x0, y, x1 - x0 + 1, 1, sp[3])


BOLT_PTS = [(7, 0), (2, 6.5), (5.5, 6.5), (3.5, 12), (10, 4.5), (6.5, 4.5), (8.8, 0)]


def _bolt(s):
    y = ramp(0xFFD83A)
    s.poly(BOLT_PTS, y[2])
    s.shade_flat({y[2]: y})
    s.set(6, 1, WHITE); s.set(5, 2, y[4])


def snowflake(s, cx, cy, r, col, tip):
    for i in range(6):
        a = math.radians(i * 60 + 90)
        x1, y1 = cx + math.cos(a) * r, cy + math.sin(a) * r
        s.line(cx, cy, x1, y1, col)
        for side in (-1, 1):
            b = a + side * math.radians(45)
            mx, my = cx + math.cos(a) * r * 0.6, cy + math.sin(a) * r * 0.6
            s.set(round(mx + math.cos(b) * 1.4), round(my + math.sin(b) * 1.4), col)
        s.set(round(x1), round(y1), tip)
    s.set(round(cx), round(cy), WHITE)


def _frost(s):
    snowflake(s, 5.5, 5.5, 5.2, (130, 210, 255), WHITE)


for _nm, _fn in [("temper", _temper), ("crit", _crit), ("crit2", _crit2), ("bossdmg", _bossdmg), ("execute", _execute),
                 ("ancblade", _ancblade), ("moonblade", _moonblade), ("spiritblade", _spiritblade), ("chain", _chain),
                 ("flurry", _flurry), ("clone2", _clone2), ("heart2", _heart2), ("soil", _soil), ("giant", _giant),
                 ("frenzy", _frenzy), ("grove", _grove), ("turbo", _turbo), ("bolt", _bolt), ("frost", _frost)]:
    add_late("icon_" + _nm, icon(_fn))


# ---- charm items 13x13 (hunt pickups like windbomb / magnet / scroll): omamori pouch with a cord knot
def charm(base, symbol):
    s = Spr(13, 13)
    rp = ramp(base)
    s.poly([(3, 4.5), (5, 2.6), (8, 2.6), (10, 4.5), (10, 12.4), (3, 12.4)], rp[2])
    s.shade_flat({rp[2]: rp})
    s.rect(3, 5, 7, 1, rp[1])  # cord band
    gd = ramp(0xFFC83A)
    s.set(6, 1, gd[2]); s.set(5, 0, gd[3]); s.set(7, 0, gd[2]); s.set(6, 2, gd[1])  # knot
    s.set(4, 4, rp[4])
    symbol(s)
    s.outline()
    return s


def _charm_bolt_sym(s):
    y = (255, 226, 70)
    for (x, yy) in [(7, 6), (6, 7), (5, 8), (6, 8), (7, 8), (6, 9), (5, 10)]:
        s.set(x, yy, y)
    s.set(7, 6, WHITE)


def _charm_frost_sym(s):
    c = (220, 246, 255)
    for (x, y) in [(6, 6), (6, 7), (6, 8), (6, 9), (6, 10), (4, 8), (5, 8), (7, 8), (8, 8), (5, 7), (7, 7), (5, 9), (7, 9)]:
        s.set(x, y, c)
    s.set(6, 8, WHITE)


add_late("charm_bolt", charm(0x7A4AD8, _charm_bolt_sym))
add_late("charm_frost", charm(0x3A8AE0, _charm_frost_sym))


# ---- peg tiers 5..8 (same 5x5 ball + 1px outline as peg0..peg4)
def peg_late(tier):
    s = Spr(5, 5)
    base = {5: 0x34C07A, 6: 0x3A3450, 7: 0xFF9A2A, 8: 0xBCD8FF}[tier]
    rp = ramp(base)
    s.ball(2.5, 2.5, 2.3, 2.3, rp, bands=(-0.4, 0.2, 0.6))
    s.p[0][0] = s.p[0][4] = s.p[4][0] = s.p[4][4] = None
    if tier == 6:  # onyx: black stone with a hard white glint
        s.p[1][1] = WHITE; s.p[1][2] = rp[3]; s.p[3][3] = rp[0]
    elif tier == 7:  # sunstone: hot core
        s.p[2][2] = (255, 240, 150); s.p[1][1] = WHITE
    elif tier == 8:  # starlight: white sparkle cross
        for (x, y) in [(2, 1), (1, 2), (2, 2), (3, 2), (2, 3)]:
            s.p[y][x] = WHITE
        s.p[1][1] = (220, 236, 255)
    return s


for _t in range(5, 9):
    _big = Spr(7, 7)
    _big.paste(peg_late(_t), 1, 1)
    _big.outline()
    add_late(f"peg{_t}", _big)


# ---- blades: icon_blade_<id> 12x12 (diagonal) and blade_<id> 24x8 (side view, tip right, edge down)
BLADES = {
    #          blade base   guard              handle            wrap
    "bamboo": (0xB8C860, (120, 90, 50), (160, 120, 70), (120, 84, 50)),
    "meadow": (0xA8E08A, (92, 184, 58), (70, 110, 50), (220, 210, 150)),
    "frost": (0xA8E8FF, (220, 246, 255), (60, 90, 150), (200, 230, 255)),
    "ember": (0xFF6A2A, (60, 40, 46), (90, 30, 30), (255, 180, 60)),
    "sakura": (0xFFC0DA, (236, 120, 170), (120, 50, 80), (255, 220, 236)),
    "lunar": (0xDCE4F8, (150, 160, 210), (50, 50, 86), (200, 206, 236)),
    "nebula": (0x8A5AE0, (60, 40, 110), (40, 30, 70), (190, 140, 255)),
    "spirit": (0x8AF0E0, (200, 255, 245), (40, 90, 96), (150, 240, 225)),
    "crown": (0xFFD23A, (255, 200, 58), (150, 40, 50), (255, 230, 120)),
}


def blade_y(x):
    """top row of the blade at column x (blade curves up one pixel toward the tip)"""
    return 2 if x >= 17 else 3


def blade_side(bid):
    base, guard, handle, wrap = BLADES[bid]
    s = Spr(24, 8)
    bl = ramp(base)
    # handle x 1..6 (diamond wrap), pommel x 0, guard x 7 (rows 1..6), blade x 8..23: back, body, bright edge
    for x in range(1, 7):
        s.set(x, 3, wrap if x % 2 == 0 else handle)
        s.set(x, 4, handle if x % 2 == 0 else wrap)
    s.set(0, 3, guard); s.set(0, 4, guard)
    for y in range(1, 7):
        s.set(7, y, guard)
    s.set(7, 1, mix_c(guard, WHITE, 0.45))
    for x in range(8, 23):
        y = blade_y(x)
        s.set(x, y, bl[3]); s.set(x, y + 1, bl[2]); s.set(x, y + 2, bl[4])
    s.set(8, 3, mix_c(guard, WHITE, 0.3)); s.set(8, 4, mix_c(guard, WHITE, 0.2)); s.set(8, 5, mix_c(guard, WHITE, 0.3))
    s.set(23, 3, bl[4]); s.set(22, 2, bl[3]); s.set(23, 2, None); s.set(22, 4, bl[4])  # kissaki
    s.set(21, 2, WHITE)
    BLADE_DECO[bid](s, bl, "side")
    s.outline()
    return s


def mix_c(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def _deco_bamboo(s, bl, mode):
    node = ramp(0x8A9A40)
    if mode == "side":
        for x in (12, 18):
            y = blade_y(x)
            for yy in range(y, y + 3):
                s.set(x, yy, node[0] if yy == y + 1 else node[1])
        s.set(13, blade_y(13) - 1, LEAF[2]); s.set(14, blade_y(13) - 2, LEAF[2]); s.set(15, blade_y(13) - 2, LEAF[3])
    else:
        for (x, y) in [(6, 6), (8, 4)]:
            s.set(x, y, node[1]); s.set(x + 1, y, node[0])


def _deco_meadow(s, bl, mode):
    if mode == "side":
        for (x, y) in [(6, 1), (5, 0), (6, 0), (6, 6), (5, 7), (6, 7)]:
            s.set(x, y, LEAF[2])  # leaf-shaped guard
        s.set(5, 0, LEAF[3])
    else:
        leaf(s, 0, 3)


def _deco_frost(s, bl, mode):
    ice = (220, 246, 255)
    if mode == "side":
        for x in (11, 14, 19):
            s.set(x, blade_y(x) - 1, ice)
        s.set(14, blade_y(14) - 2, WHITE); s.set(19, blade_y(19) - 2, WHITE)
    else:
        for (x, y) in [(5, 4), (7, 2), (9, 0)]:
            s.set(x, y, ice)


def _deco_ember(s, bl, mode):
    fl = [(255, 230, 90), (255, 160, 50), (230, 70, 30)]
    if mode == "side":
        for x in range(9, 23):
            s.set(x, blade_y(x) + 2, fl[0] if x % 3 else fl[1])
        for (x, h) in [(11, 1), (14, 2), (18, 1), (20, 2)]:
            for d in range(1, h + 1):
                s.set(x, blade_y(x) - d, fl[1] if d == 1 else fl[0])
    else:
        for (x, y, c) in [(6, 3, fl[1]), (8, 1, fl[0]), (10, 0, fl[1])]:
            s.set(x, y, c)


def _deco_sakura(s, bl, mode):
    pk = [(236, 90, 150), (255, 236, 244)]
    if mode == "side":
        for x in (11, 15, 19):
            s.set(x, blade_y(x) + 1, pk[0]); s.set(x + 1, blade_y(x + 1) + 1, pk[1])  # petals on the blade
        s.set(0, 5, pk[0]); s.set(0, 6, pk[0]); s.set(1, 7, pk[1])  # tassel
    else:
        for (x, y, c) in [(1, 2, pk[0]), (2, 2, pk[1]), (10, 7, pk[0]), (11, 8, pk[1])]:
            s.set(x, y, c)


def _deco_lunar(s, bl, mode):
    m = (250, 240, 170)
    if mode == "side":  # crescent moon guard
        for (x, y) in [(6, 0), (7, 0), (8, 1), (6, 7), (7, 7), (8, 6)]:
            s.set(x, y, m)
        s.set(14, blade_y(14) + 1, WHITE)
    else:
        s.set(1, 1, m); s.set(2, 1, m); s.set(1, 2, m)


def _deco_nebula(s, bl, mode):
    st = [(255, 255, 255), (255, 226, 120), (120, 220, 255)]
    if mode == "side":
        for (x, c) in [(10, st[0]), (13, st[1]), (16, st[2]), (19, st[0])]:
            s.set(x, blade_y(x) + 1, c)
        s.set(14, blade_y(14) + 2, (255, 120, 220))
    else:
        for (x, y, c) in [(6, 5, st[0]), (8, 3, st[1]), (1, 1, st[2])]:
            s.set(x, y, c)


def _deco_spirit(s, bl, mode):
    fl = ramp(0xB8FFF4)
    if mode == "side":
        for (x, h) in [(12, 1), (16, 2), (20, 1)]:
            for d in range(1, h + 1):
                s.set(x - (d - 1), blade_y(x) - d, fl[3] if d == 1 else fl[4])
    else:
        for (x, y) in [(1, 3), (2, 2), (9, 7)]:
            s.set(x, y, fl[3])


def _deco_crown(s, bl, mode):
    if mode == "side":
        s.set(7, 3, (232, 56, 70)); s.set(7, 5, (90, 170, 255))
        s.set(3, 3, (232, 56, 70)); s.set(5, 4, (90, 200, 120)); s.set(0, 3, WHITE)
        s.set(15, blade_y(15) + 1, WHITE)
    else:
        s.set(5, 6, (232, 56, 70)); s.set(4, 7, (90, 170, 255))


BLADE_DECO = {"bamboo": _deco_bamboo, "meadow": _deco_meadow, "frost": _deco_frost, "ember": _deco_ember,
              "sakura": _deco_sakura, "lunar": _deco_lunar, "nebula": _deco_nebula, "spirit": _deco_spirit,
              "crown": _deco_crown}


def blade_icon12(bid):
    base, guard, handle, wrap = BLADES[bid]

    def d(s):
        blade_icon(s, base, guard=guard, handle=handle)
        s.set(2, 10, wrap)  # pommel wrap
        if bid == "crown":
            s.set(5, 7, (232, 56, 70))
        BLADE_DECO[bid](s, ramp(base), "icon")
    return icon(d)


for _bid in BLADES:
    add_late("icon_blade_" + _bid, blade_icon12(_bid))
    add_late("blade_" + _bid, blade_side(_bid))


# ---- shop buttons 16x16 like ui_gift: quests scroll, blades (crossed swords)
def ui_scroll():
    s = Spr(16, 16)
    pp = ramp(0xF0E0B8)
    s.rect(3, 2, 10, 12, pp[2])
    s.shade_flat({pp[2]: pp})
    wd = ramp(0xB07A44)
    for yy in (1, 13):  # rollers top and bottom
        s.rect(1, yy, 14, 2, wd[2])
        s.rect(1, yy, 14, 1, wd[3])
        s.set(0, yy, wd[1]); s.set(15, yy, wd[1]); s.set(0, yy + 1, wd[1]); s.set(15, yy + 1, wd[1])
    ink = (150, 104, 54)
    for y in (4, 6, 8):
        s.rect(5, y, 6 if y != 8 else 4, 1, ink)
    s.set(4, 4, (92, 200, 74)); s.set(4, 6, (92, 200, 74)); s.set(4, 8, ink)
    rb = ramp(0xD8383A)  # red seal
    s.ellipse(11, 10.6, 2, 2, rb[2])
    s.set(10, 10, rb[3])
    s.outline()
    return s


def ui_blades():
    s = Spr(16, 16)

    def katana(flip):
        def d(p):
            bl = ramp(0xC8D8E8)
            for i in range(0, 15):
                x, y = 1 + i * 0.93, 14.5 - i * 0.93
                if i < 4:
                    c = (106, 58, 42) if i % 2 == 0 else (150, 98, 54)
                else:
                    c = bl[3]
                p.set(round(x), round(y), c)
                if i >= 4:
                    p.set(round(x) + 1, round(y), bl[2])
            p.set(15, 0, WHITE)
            g = (236, 176, 48)
            p.set(4, 10, g); p.set(5, 11, g); p.set(3, 9, g); p.set(6, 12, g)
        k = part(17, 17, d)
        if flip:
            f = Spr(17, 17)
            for y in range(17):
                for x in range(17):
                    f.p[y][16 - x] = k.p[y][x]
            return f
        return k
    s.paste(katana(True), -1, -1)
    s.paste(katana(False), 0, -1)
    return s


add_late("ui_scroll", ui_scroll())
add_late("ui_blades", ui_blades())


# ---- samurai skin "triple" (THREE BLADES): own burly three-sword swordsman. Short spiky black hair, stern face,
# open white kimono over a bare chest, navy sash, black hakama, dark boots; one katana in each hand and the third
# sheathed at the hip. NOT any existing anime character: no green anywhere, no bandana, no earrings, no eye scar,
# nothing held in the mouth.
TRI_PAL = dict(SPAL)
TRI_PAL.update({
    "w": (238, 236, 242), "W": (178, 176, 198), "l": (255, 255, 255), "c": (236, 184, 140), "C": (196, 136, 100),
    "n": (52, 66, 128), "N": (36, 44, 92), "p": (50, 48, 64), "P": (78, 76, 98), "f": (84, 62, 56),
    "k": (50, 48, 64), "K": (78, 76, 98),
})
TRI_TORSO = [
    "....owwccccccwWo....",
    "...owwwcccccCwWwo...",
    "..owlwwcCCcCCwWwwo..",
    "..owllwwcccCwWwwwo..",
    "..owwwwwwcCwWwwWwo..",
    "..onnnnnnnnnnnnNo...",
    "...oPpppppppppPpo...",
]
HAIR = ramp((60, 58, 82))
TRI_STEEL = ramp(0xC8D8E8)


def tri_sword(s, hand, angle, length=12):
    """katana with plain dark hilt and a dark steel guard"""
    a = math.radians(angle)
    hx_, hy_ = hand
    for i in range(-3, length + 1):
        x = hx_ + math.cos(a) * i
        y = hy_ + math.sin(a) * i
        if i < 0:
            s.set(round(x), round(y), (52, 50, 66) if i % 2 else (88, 86, 104))
        elif i == 0:
            s.set(round(x), round(y), (128, 132, 150))
        else:
            s.set(round(x), round(y), TRI_STEEL[3] if i < length else WHITE)
    for i in range(2, length):
        x = hx_ + math.cos(a) * i - math.sin(a)
        y = hy_ + math.sin(a) * i + math.cos(a)
        s.set(round(x), round(y), TRI_STEEL[2])


def tri_head(s, ox, oy, legs):
    face = ramp((236, 184, 140))
    s.ball(ox + 10.6, oy + 5.8, 4.4, 3.7, [face[1], face[1], face[2], face[3], face[3]], spec=False)
    # short spiky black hair: cap over the top and the back of the head, spikes up and back
    for y in range(oy, oy + 9):
        for x in range(ox + 4, ox + 17):
            u, v = (x + 0.5 - (ox + 10)) / 5.2, (y + 0.5 - (oy + 3.6)) / 3.2
            back = x < ox + 8 and y < oy + 8
            if (u * u + v * v <= 1 and y <= oy + 3) or (back and ((x + 0.5 - (ox + 8)) / 3.6) ** 2 + ((y + 0.5 - (oy + 4.5)) / 3.6) ** 2 <= 1):
                s.set(x, y, HAIR[3] if (x - ox) + (y - oy) < 10 else HAIR[2])
    spikes = [(ox + 5.5, oy + 1.8, ox + 2.4, oy + 0.2), (ox + 8, oy + 1, ox + 6.6, oy - 2.4),
              (ox + 11, oy + 0.8, ox + 10.6, oy - 2.6), (ox + 14, oy + 1.4, ox + 15.4, oy - 1.2),
              (ox + 5.4, oy + 5, ox + 2.4, oy + 5)]
    for (bx, by, tx, ty) in spikes:
        s.poly([(bx - 1.6, by + 1), (tx, ty), (bx + 1.6, by + 1)], HAIR[2])
    for (bx, by, tx, ty) in spikes[1:4]:
        s.set(round(tx + (bx - tx) * 0.4), round(ty + (by - ty) * 0.4), HAIR[4])
    # short fringe tufts, heavy brow, eye, flat mouth (stern)
    for (x, y) in [(ox + 10, oy + 4), (ox + 12, oy + 4)]:
        s.set(x, y, HAIR[2])
    s.set(ox + 12, oy + 5, HAIR[1])  # slanted brow (stern) above-left of the eye
    s.set(ox + 13, oy + 6, OUTLINE)  # eye
    s.set(ox + 13, oy + 8, face[0]); s.set(ox + 14, oy + 8, face[0])  # mouth


def samurai_triple(legs="stand", front=None, back=None, bob=0, slash=False):
    W, H = 32, 26
    s = Spr(W, H)
    ox, oy = 6, 3 + bob
    body = ["." * 20] * 9 + TRI_TORSO + LEGS[legs]
    # third katana: sheathed at the hip, pointing back-down (behind the body)
    sy = (46, 44, 60)
    s.line(ox + 4, oy + 15, ox - 1, oy + 18, sy, 1)
    s.line(ox + 4, oy + 16, ox - 1, oy + 19, (92, 90, 112), 1)
    s.set(ox - 2, oy + 19, (128, 132, 150))
    # back-hand katana (behind the body)
    if back is not None:
        bhand, bang, blen = back
        tri_sword(s, bhand, bang, blen)
    s.ascii(body, TRI_PAL, ox, oy)
    # hilt of the hip katana over the sash
    s.set(ox + 5, oy + 14, (128, 132, 150)); s.set(ox + 6, oy + 13, (52, 50, 66)); s.set(ox + 7, oy + 12, (88, 86, 104))
    tri_head(s, ox, oy, legs)
    if back is not None:
        s.set(back[0][0], back[0][1], TRI_PAL["c"])
    hand = (ox + 16, oy + 13)
    if front is not None:
        if front < -100:
            hand = (ox + 13, oy + 9)
            tri_sword(s, hand, front, 13)
        else:
            tri_sword(s, hand, front, 13 if slash else 12)
    s.set(hand[0], hand[1], TRI_PAL["c"])
    s.outline()
    return s


add_late("samurai_idle_triple", samurai_triple("stand", 60, ((6 + 3, 3 + 12), -168, 9)))
add_late("samurai_run1_triple", samurai_triple("run1", 30, ((6 + 3, 2 + 12), -165, 9), bob=-1))
add_late("samurai_run2_triple", samurai_triple("run2", 30, ((6 + 3, 3 + 12), -160, 9)))
add_late("samurai_slash1_triple", samurai_triple("stand", -120, ((6 + 3, 3 + 12), 165, 9)))
add_late("samurai_slash2_triple", samurai_triple("run1", 5, ((6 + 15, 3 + 11), -25, 11), slash=True))


def late_sheet(scale=4):
    """contact sheet of everything added in the late game section, labelled by group order"""
    items = [(n, SPRITES[n]) for n in LATE]
    pad, maxw = 4, 300
    x = y = rowh = 0
    pos = []
    for name, s in items:
        if x + s.w > maxw:
            x, y, rowh = 0, y + rowh + pad, 0
        pos.append((x, y, s))
        x += s.w + pad
        rowh = max(rowh, s.h)
    H = y + rowh + pad
    img = Image.new("RGB", (maxw, H), (120, 170, 90))
    for (x, y, s) in pos:
        for yy in range(s.h):
            for xx in range(s.w):
                c = s.p[yy][xx]
                if c is not None:
                    img.putpixel((x + xx, y + yy), tuple(int(v) for v in c[:3]))
    return img.resize((maxw * scale, H * scale), Image.NEAREST)


# ------------------------------------------------------------------ maps 9-22 content (2026-12-08)
# Everything in this section is NEW: 28 fruits (+ 12x12 orchard icons), peg tiers 9-15, 14 blades, ui_rebirth.
# All sprites above stay byte-identical. Fruits are drawn in 16-unit design space scaled by k (k=1 -> sprite size),
# so the same function also makes the 12x12 tree icon. Golden / halves / juice come from Art.luau at runtime.
M22 = []  # names added here (contact sheet tools/out/maps22_sheet.png)
MASK = (1, 2, 3)  # temporary fill color, replaced by shade_shape


def add22(name, s):
    M22.append(name)
    return add(name, s)


def shade_shape(s, rp, cx, cy, rx, ry, mask=MASK, spec=True, bands=(-0.25, 0.3, 0.72), light=(-0.55, -0.7), rim=True):
    """shade every `mask` pixel like Spr.ball would, using a bounding ellipse as the surface normal"""
    lx, ly = light
    lz = math.sqrt(max(0, 1 - lx * lx - ly * ly))
    src = [row[:] for row in s.p]
    for y in range(s.h):
        for x in range(s.w):
            if src[y][x] != mask:
                continue
            u, v = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            d = min(1.0, u * u + v * v)
            i = u * lx + v * ly + math.sqrt(1 - d) * lz
            rt = src[y][x + 1] if x + 1 < s.w else None
            dn = src[y + 1][x] if y + 1 < s.h else None
            if rim and (rt is None or dn is None) and u + v > 0.15:
                c = rp[0]
            elif i < bands[0]:
                c = rp[1]
            elif i < bands[1]:
                c = rp[2]
            elif i < bands[2] or not spec:
                c = rp[3]
            else:
                c = rp[4]
            s.p[y][x] = c


def fspr(W0, H0, k):
    return Spr(max(1, round(W0 * k)), max(1, round(H0 * k)))


def sc(k, pts):
    return [(x * k, y * k) for x, y in pts]


def px(s, k, x, y, c):
    s.set(int(x * k), int(y * k), c)


def glow_px(s, k, pts, c):
    """loose glowing pixels (after outline: no outline of their own), only on empty spots"""
    for (x, y) in pts:
        xx, yy = int(x * k), int(y * k)
        if s.get(xx, yy) is None:
            s.set(xx, yy, c)


def fr_pineapple(k=1.0):
    s = fspr(16, 16, k)
    rp = ramp(0xF0B830)
    s.ball(8 * k, 10.6 * k, 5.4 * k, 5.2 * k, rp, bands=(-0.3, 0.25, 0.75))
    # diamond scales: dark criss-cross lines, a light dot in the middle of every diamond
    for y in range(s.h):
        for x in range(s.w):
            c = s.p[y][x]
            if c is None or c == rp[0]:
                continue
            u, v = (x + 0.5) / k, (y + 0.5) / k
            a, b = math.floor((u + v) / 2.6), math.floor((u - v) / 2.6)
            fa, fb = ((u + v) / 2.6) % 1, ((u - v) / 2.6) % 1
            if fa < 0.28 or fb < 0.28:
                s.p[y][x] = rp[1] if c != rp[1] else rp[0]
            elif 0.5 < fa < 0.8 and 0.5 < fb < 0.8 and c in (rp[2], rp[3]):
                s.p[y][x] = rp[4] if c == rp[3] else rp[3]
    g = ramp(0x4AAE3E)
    leaves = [[(8, 0), (6.8, 6), (9.2, 6)], [(4, 1.5), (6, 6.2), (8, 6)], [(12, 1.5), (8, 6), (10, 6.2)],
              [(2, 4), (5.5, 6.6), (7, 5.8)], [(14, 4), (9, 5.8), (10.5, 6.6)]]
    for i, pts in enumerate(leaves):
        s.poly(sc(k, pts), g[2] if i in (0, 3, 4) else g[1])
    px(s, k, 7.6, 2.2, g[3]); px(s, k, 7.6, 3.4, g[3]); px(s, k, 5.2, 3.6, g[3]); px(s, k, 11, 3.6, g[2])
    s.outline()
    return s


def fr_mango(k=1.0):
    """jade mango: jade-green kidney, ripe orange blush low right, long leaf"""
    s = fspr(16, 16, k)
    rp = ramp(0x34B67E)
    blush = ramp(0xF0A030)
    cx, cy, rx, ry, a = 8.2 * k, 9.6 * k, 6.6 * k, 5.0 * k, math.radians(28)
    ca, sa = math.cos(a), math.sin(a)
    for y in range(s.h):
        for x in range(s.w):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            u, v = (dx * ca + dy * sa) / rx, (-dx * sa + dy * ca) / ry
            d = u * u + v * v - 0.18 * max(0, -v) * math.exp(-u * u * 6)  # small dent on the upper side
            if d <= 1:
                s.p[y][x] = MASK
    shade_shape(s, rp, cx, cy, rx, ry * 1.2)
    for y in range(s.h):
        for x in range(s.w):
            c = s.p[y][x]
            if c in (rp[1], rp[2], rp[0]) and (x + 0.5) / k + (y + 0.5) / k > 20:
                s.p[y][x] = blush[1] if c in (rp[1], rp[0]) else blush[2]
    px(s, k, 5, 7, rp[4]); px(s, k, 6, 6, rp[4]); px(s, k, 5, 8, WHITE)  # jade sheen
    s.line(5 * k, 5.2 * k, 4.2 * k, 3 * k, STEM[1])
    lf = ramp(0x3E8A36)
    s.poly(sc(k, [(4.4, 3.4), (7.5, 0.6), (11.6, 1), (8.2, 3.4)]), lf[2])
    s.line(5 * k, 3.2 * k, 10.5 * k, 1.2 * k, lf[1])
    s.outline()
    return s


def fr_sundate(k=1.0):
    """three long glossy amber dates hanging apart from a golden sprig"""
    s = fspr(16, 16, k)
    gold = ramp(0xE8B040)
    s.line(8 * k, 0.4 * k, 8 * k, 3.6 * k, gold[2], max(1, round(k)))
    s.line(8 * k, 3.4 * k, 3.6 * k, 5.4 * k, gold[1])
    s.line(8 * k, 3.4 * k, 12.4 * k, 5.4 * k, gold[1])
    s.line(8 * k, 3.4 * k, 8 * k, 6 * k, gold[1])
    rp = ramp(0xB0521E)
    for (x, y) in [(3.4, 9.6), (12.6, 9.6), (8, 11.2)]:
        p = Spr(s.w, s.h)
        p.ball(x * k, y * k, 2.3 * k, 4.4 * k, rp, bands=(-0.3, 0.2, 0.62))
        px(p, k, x - 0.9, y - 2.4, (255, 214, 140))  # sun glint
        if k >= 0.9:
            px(p, k, x - 0.9, y - 1.4, (255, 190, 110))
        p.set(int(x * k), int((y - 4.4) * k), gold[1])  # cap
        p.outline()
        s.paste(p, 0, 0)
    if k >= 0.9:  # little sun sparkle
        for (x, y) in [(13, 1), (12, 1), (14, 1), (13, 0), (13, 2)]:
            s.set(x, y, (255, 226, 110))
        s.set(13, 1, WHITE)
    s.outline()
    return s


def fr_cactuspear(k=1.0):
    """prickly pear: magenta egg-fruit growing on the rim of a green cactus pad with white spines"""
    s = fspr(16, 16, k)
    pad = Spr(s.w, s.h)
    g = ramp(0x58A83E)
    pad.ball(5.8 * k, 10.6 * k, 4.8 * k, 5.2 * k, g, spec=False, bands=(-0.3, 0.25, 0.8))
    for (x, y) in [(3.4, 8.4), (6.4, 7.6), (4.2, 11.6), (7.2, 12.4), (3, 14), (8.6, 10)]:
        if pad.get(int(x * k), int(y * k)) not in (None, g[0]):
            px(pad, k, x, y, (240, 250, 220))
    pad.outline()
    s.paste(pad, 0, 0)
    fr = Spr(s.w, s.h)
    rp = ramp(0xD8306E)
    fr.ball(10.6 * k, 7.2 * k, 4.4 * k, 5.2 * k, rp, bands=(-0.25, 0.3, 0.75))
    for y in range(int(2.6 * k)):
        for x in range(fr.w):
            if fr.p[y][x] is not None and abs(x + 0.5 - 10.6 * k) > 2.2 * k:
                fr.p[y][x] = None
    fr.ellipse(10.6 * k, 2.6 * k, 1.8 * k, 0.9 * k, rp[0])  # flat dimpled top
    for (x, y) in [(8.6, 5.4), (12, 6), (9.6, 8.6), (12.6, 9.4), (10.4, 11)]:
        if fr.get(int(x * k), int(y * k)) not in (None, rp[0]):
            px(fr, k, x, y, (255, 236, 150))
    fr.outline()
    s.paste(fr, 0, 0)
    return s


def fr_seagrape(k=1.0):
    """sea grapes: a wavy green stalk with round teal beads on both sides (tall, narrow bunch)"""
    s = fspr(16, 16, k)
    st = ramp(0x3E9A5A)
    for i in range(32):
        y = 0.6 + i * 0.47
        s.set(int((8 + math.sin(y * 0.8) * 0.5) * k), int(y * k), st[1])
    rp = ramp(0x40CCB0)
    rim = (30, 120, 120)
    beads = [(8, 2.2, 2.0), (5.4, 4.8, 2.1), (10.6, 5.8, 2.1), (5.4, 9.0, 2.2), (10.6, 10.0, 2.2),
             (5.8, 13.0, 2.0), (10.2, 13.8, 1.9)]
    if k < 0.9:
        beads = [(8, 2.2, 2.2), (5.2, 5.6, 2.4), (10.8, 7.2, 2.4), (5.4, 10.6, 2.4), (10.4, 13.2, 2.2)]
    for (x, y, r) in beads:
        cx, cy, rr = x * k, y * k, r * k
        for yy in range(s.h):
            for xx in range(s.w):
                dx, dy = xx + 0.5 - cx, yy + 0.5 - cy
                d = math.hypot(dx, dy)
                if d <= rr:
                    if d > rr - 0.75 and dx + dy > -0.5 * rr:
                        c = rim
                    elif dx + dy < -0.6 * rr:
                        c = rp[3]
                    else:
                        c = rp[2]
                    s.p[yy][xx] = c
        if k >= 0.9:
            s.set(int(cx - rr * 0.45), int(cy - rr * 0.45), WHITE)
    s.outline()
    glow_px(s, k, [(13.6, 2), (2, 11.4)], (200, 250, 255))
    return s


def fr_pearlplum(k=1.0):
    """pearly white-lilac plum resting in an open coral clam shell"""
    s = fspr(16, 16, k)
    sh = ramp(0xF08A80)
    shell = Spr(s.w, s.h)
    for y in range(shell.h):
        for x in range(shell.w):
            u, v = (x + 0.5 - 8 * k) / (7.6 * k), (y + 0.5 - 15.8 * k) / (5.6 * k)
            ang = math.atan2(-v, u)
            scallop = 1 - 0.07 * abs(math.sin(ang * 4.5))
            if u * u + v * v <= scallop * scallop and v <= 0:
                ridge = (ang * 9 / math.pi) % 1
                shell.p[y][x] = sh[1] if ridge < 0.3 else (sh[3] if u < -0.2 else sh[2])
    shell.outline()
    s.paste(shell, 0, 0)
    pl = Spr(s.w, s.h)
    rp = [(150, 130, 190), (196, 180, 226), (232, 224, 244), (250, 246, 255), (255, 255, 255)]
    pl.ball(8 * k, 7.6 * k, 5.4 * k, 5.2 * k, rp, bands=(-0.3, 0.25, 0.7))
    for y in range(int(3 * k), int(12 * k)):
        x = int((9.4 + math.sin(y / 2.4) * 0.4) * k)
        if pl.get(x, y) in (rp[2], rp[3]):
            pl.set(x, y, rp[1])
    for (x, y) in [(5, 10), (6, 11), (4.5, 9)]:  # pink iridescence
        if pl.get(int(x * k), int(y * k)) in (rp[1], rp[2]):
            px(pl, k, x, y, (246, 196, 222))
    px(pl, k, 5.2, 5, WHITE); px(pl, k, 6, 4.4, WHITE)
    pl.line(8 * k, 2.6 * k, 8.6 * k, 1 * k, STEM[1])
    pl.outline()
    s.paste(pl, 0, 0)
    return s


def fr_sporeberry(k=1.0):
    """glowing lime mushroom-berry: round spotted cap, short pale stem, loose spores"""
    s = fspr(16, 16, k)
    stem = ramp(0xE8DCC0)
    s.rect(int(6.2 * k), int(8 * k), max(2, round(3.6 * k)), max(2, round(6.4 * k)), stem[2])
    for y in range(int(8 * k), int(14.4 * k)):
        s.set(int(9.4 * k), y, stem[1])
        s.set(int(6.2 * k), y, stem[3])
    cap = Spr(s.w, s.h)
    rp = ramp(0x5CC02E)
    cap.ball(8 * k, 7.6 * k, 7 * k, 6 * k, rp, bands=(-0.3, 0.3, 0.85))
    for y in range(cap.h):
        for x in range(cap.w):
            if (y + 0.5) > 9.2 * k:
                cap.p[y][x] = None
    for x in range(cap.w):  # gills: dark rim under the cap
        y = int(9.2 * k) - 1
        if cap.p[y][x] is not None:
            cap.p[y][x] = rp[0]
    spot, spotLo = (246, 255, 190), (180, 236, 120)
    spots = [(4.6, 4.6), (9.6, 3.4), (12, 6.4), (7.4, 6.6), (2.6, 7.6)]
    for (x, y) in spots:
        px(cap, k, x, y, spot)
        if k >= 0.9:
            px(cap, k, x + 1, y, spot); px(cap, k, x, y + 1, spotLo); px(cap, k, x + 1, y + 1, spotLo)
    cap.outline()
    s.paste(cap, 0, 0)
    s.outline()
    glow_px(s, k, [(1, 2), (14.5, 1.5), (14, 11), (1.5, 12)], (200, 255, 120))
    return s


def fr_trufflemelon(k=1.0):
    """big round truffle-brown melon (20x18): pale tan melon stripes, dark warts, curly vine"""
    s = fspr(20, 18, k)
    rp = ramp(0x6E4C2E)
    cx, cy = 10 * k, 10 * k
    for y in range(s.h):
        for x in range(s.w):
            dx, dy = (x + 0.5 - cx) / k, (y + 0.5 - cy) / k
            a = math.atan2(dy, dx)
            r = 1 + 0.035 * math.sin(a * 6 + 0.4)
            if (dx / 8.8) ** 2 + (dy / 7.6) ** 2 <= r * r:
                s.p[y][x] = MASK
    shade_shape(s, rp, cx, cy, 8.8 * k, 7.6 * k, bands=(-0.3, 0.25, 0.8))
    tan = ramp(0xC8A070)
    for y in range(s.h):
        for x in range(s.w):
            c = s.p[y][x]
            if c is None or c == rp[0]:
                continue
            u = ((x + 0.5) / k - 10) / 8.8
            v = ((y + 0.5) / k - 10) / 7.6
            stripe = math.sin((u * 2.6 + v * v * 0.25) * math.pi * 1.6 + 0.3 * math.sin(v * 9))
            if stripe > 0.7:
                s.p[y][x] = tan[1] if c in (rp[1],) else (tan[3] if c in (rp[3], rp[4]) else tan[2])
    wart = ramp(0x4A3020)
    for (x, y) in [(5.4, 8.4), (12.4, 12.4), (9.4, 15.2), (14.4, 7.4), (4.4, 13), (8.6, 10.6), (15.6, 11)]:
        px(s, k, x, y, wart[1])
        if k >= 0.9:
            px(s, k, x - 1, y - 1, rp[3])
    vine = ramp(0x6A9A3A)
    s.line(10 * k, 3.2 * k, 10 * k, 1 * k, STEM[1], max(1, round(k)))
    for (x, y) in [(11, 1), (12, 0.4), (13, 1), (13.4, 2), (12.6, 2.6)]:
        px(s, k, x, y, vine[2])
    lf = Spr(s.w, s.h)
    lf.poly(sc(k, [(9.5, 2.6), (6.4, 0.4), (4, 1.6), (6.4, 3.4)]), vine[2])
    px(lf, k, 6.4, 1.6, vine[3])
    s.paste(lf, 0, 0)
    s.outline()
    return s


def fr_voltlemon(k=1.0):
    """electric lemon: bright yellow, cyan lightning bolt across, loose sparks"""
    s = fspr(16, 16, k)
    rp = ramp(0xF6E640)
    s.ball(8 * k, 8.8 * k, 6.2 * k, 5.0 * k, rp)
    s.set(int(1.4 * k), int(8.8 * k), rp[2]); s.set(int(14.5 * k), int(8.8 * k), rp[1])
    s.set(int(1.4 * k), int(7.8 * k), rp[3])
    bolt = [(9.6, 4.2), (6.6, 8.2), (9.4, 8.6), (6.4, 13.2)]
    for i in range(len(bolt) - 1):
        s.line(bolt[i][0] * k, bolt[i][1] * k, bolt[i + 1][0] * k, bolt[i + 1][1] * k, (90, 210, 250))
    px(s, k, 8.2, 6.2, WHITE); px(s, k, 7.4, 11, WHITE)
    s.line(9.2 * k, 3.8 * k, 10.2 * k, 1.6 * k, (90, 210, 250))
    s.outline()
    sp = (150, 236, 255)
    glow_px(s, k, [(13, 2), (14, 3), (12, 3), (13, 4), (1.5, 13), (2.5, 14), (14.5, 13.5)], sp)
    return s


def fr_stormpear(k=1.0):
    """indigo-blue pear with a little grey storm cloud hovering over its shoulder, dropping a bolt"""
    s = fspr(16, 16, k)
    rp = ramp(0x5876E0)
    s.ball(7 * k, 11 * k, 5.4 * k, 4.6 * k, rp)
    s.ball(7 * k, 7 * k, 3.2 * k, 3.6 * k, rp, spec=False)
    s.line(7 * k, 3.6 * k, 7.6 * k, 1.6 * k, STEM[1])
    for (x, y) in [(4, 10), (9, 13), (5.5, 13)]:
        if s.get(int(x * k), int(y * k)) is not None:
            px(s, k, x, y, (176, 196, 255))
    s.outline()
    cl = Spr(s.w, s.h)
    g = [(96, 100, 128), (150, 156, 184), (210, 214, 232), (244, 246, 255), (255, 255, 255)]
    for (x, y, r) in [(10.8, 3.4, 1.8), (13.8, 3.2, 2.0), (12.4, 2.2, 2.0)]:
        cl.ball(x * k, y * k, r * k, r * k * 0.9, g, spec=False, bands=(-0.35, 0.05, 0.6))
    for x in range(cl.w):  # flat dark cloud base
        y = int(4.4 * k)
        if cl.get(x, y) is not None:
            cl.set(x, y, g[1])
    cl.outline()
    s.paste(cl, 0, 0)
    y_ = (255, 222, 60)
    if k >= 0.9:
        for (x, y) in [(13, 6), (12, 7), (13, 7), (12, 8)]:
            s.set(x, y, y_)
        s.set(11, 9, (255, 250, 200))
    return s


def fr_bogberry(k=1.0):
    """murky olive berry dipped in bog mud (dark lower band, one drip), speckles, two reed leaves"""
    s = fspr(16, 16, k)
    rp = ramp(0x8AAA36)
    reed = ramp(0x4E7A34)
    s.line(6 * k, 4 * k, 4.4 * k, 0.4 * k, reed[2], max(1, round(k)))
    s.line(9 * k, 4 * k, 10.8 * k, 0.8 * k, reed[1], max(1, round(k)))
    s.ball(8 * k, 8.8 * k, 6.2 * k, 5.8 * k, rp)
    mud = ramp(0x6A5A30)
    for y in range(s.h):
        for x in range(s.w):
            c = s.p[y][x]
            if c is not None and c not in (reed[1], reed[2]):
                v = (y + 0.5) / k + 0.6 * math.sin((x + 0.5) / k * 1.3)
                if v > 11.6:
                    s.p[y][x] = mud[1] if c in (rp[0], rp[1]) else mud[2]
    for y in range(int(14.4 * k), int(15.8 * k)):
        s.set(int(9 * k), y, mud[1])
    for (x, y) in [(6, 7), (10, 6), (11.2, 9.4), (4.4, 9)]:
        px(s, k, x, y, mud[0])
    px(s, k, 5, 5.6, rp[4]); px(s, k, 6, 5, rp[4])
    px(s, k, 5, 12.8, mud[3]); px(s, k, 11, 12.6, mud[3])
    s.outline()
    glow_px(s, k, [(13, 2), (14, 3)], (200, 230, 170))
    return s


def fr_ghostpumpkin(k=1.0):
    """pale mint pumpkin (18x16) with a dark carved face glowing from inside, curly stem, loose wisps"""
    s = fspr(18, 16, k)
    rp = [(120, 150, 150), (176, 206, 200), (214, 236, 230), (238, 250, 246), (255, 255, 255)]
    lobes = [(4.8, 9.8, 4.2, 5.4), (13.2, 9.8, 4.2, 5.4), (9, 9.4, 5, 6)]
    for (cx, cy, rx, ry) in lobes:
        p = Spr(s.w, s.h)
        p.ball(cx * k, cy * k, rx * k, ry * k, rp, bands=(-0.3, 0.2, 0.75))
        for yy in range(p.h):
            for xx in range(p.w):
                if p.p[yy][xx] is not None:
                    s.p[yy][xx] = p.p[yy][xx]
    for y in range(int(5 * k), int(15 * k)):  # ribs between the lobes
        for x0 in (6.4, 11.6):
            xx = int((x0 + (0.5 if x0 < 9 else -0.5) * math.sin((y / k - 4) / 3.2)) * k)
            if s.get(xx, y) is not None:
                s.set(xx, y, rp[1])
    hole, glow, glowHi = (34, 60, 56), (90, 220, 150), (200, 255, 220)
    for (ex, flip) in [(6.2, 1), (11.8, -1)]:  # triangle eyes
        s.poly(sc(k, [(ex - 1.8, 9.4), (ex + 1.8, 9.4), (ex + 0.3 * flip, 6.4)]), hole)
        px(s, k, ex + 0.2 * flip, 8.4, glowHi)
        if k >= 0.9:
            px(s, k, ex + 0.2 * flip, 9, glow)
    s.poly(sc(k, [(5.4, 11.2), (12.6, 11.2), (11.6, 13.4), (6.4, 13.4)]), hole)
    for x in (7.2, 9.2, 11.0):  # glowing teeth
        px(s, k, x, 11.4, glow)
    px(s, k, 8.2, 12.8, glowHi); px(s, k, 10.2, 12.8, glow)
    s.rect(int(8.4 * k), int(1.4 * k), max(1, round(1.6 * k)), max(2, round(3 * k)), (90, 110, 96))
    px(s, k, 10, 1.4, (90, 110, 96)); px(s, k, 11, 2, (90, 110, 96))
    s.outline()
    glow_px(s, k, [(1, 2), (2, 1), (16.5, 3), (16.8, 4)], (200, 255, 230))
    return s


def fr_geodefig(k=1.0):
    """stone-grey fig split open on the front: a window of purple amethyst crystals"""
    s = fspr(16, 16, k)
    rp = ramp(0x8A7E92)
    s.ball(8 * k, 10.4 * k, 5.8 * k, 5.2 * k, rp, spec=False)
    s.ball(8 * k, 6 * k, 2.8 * k, 3.6 * k, rp, spec=False)
    for (x, y) in [(5, 8), (11, 12), (6, 13.5), (10.5, 7.5)]:
        if s.get(int(x * k), int(y * k)) in (rp[2], rp[3]):
            px(s, k, x, y, rp[1])
    am = ramp(0xA45EE6)
    cx, cy, rx, ry = 8.4 * k, 10.6 * k, 3.5 * k, 3.1 * k
    for y in range(s.h):
        for x in range(s.w):
            u, v = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            d = u * u + v * v
            if d <= 1.0:
                if d > 0.62:
                    s.p[y][x] = (236, 228, 244)  # white quartz crust
                else:
                    f = (math.floor(math.atan2(v, u) / (math.pi / 3)) + 3) % 3
                    s.p[y][x] = [am[3], am[2], am[1]][f] if (u + v) > -0.4 else am[4]
    px(s, k, 7.6, 9.6, WHITE)
    s.line(8 * k, 2.4 * k, 8.8 * k, 0.6 * k, STEM[1])
    s.outline()
    return s


def fr_crystalgrape(k=1.0):
    """bunch of faceted cyan gem-grapes (diamonds instead of balls), silver stem"""
    s = fspr(16, 16, k)
    rp = ramp(0x6AD4EE)
    pos = [(4.6, 9), (11.4, 9), (5, 5.6), (8, 5.6), (11, 5.6), (6.5, 9.2), (9.5, 9.2), (8, 12.8)]
    if k < 0.9:
        pos = [(5, 5.6), (8, 5.6), (11, 5.6), (6.5, 9.2), (9.5, 9.2), (8, 12.8)]
    for (gx, gy) in pos:
        for y in range(s.h):
            for x in range(s.w):
                u, v = (x + 0.5) / k - gx, (y + 0.5) / k - gy
                d = abs(u) / 2.3 + abs(v) / 2.5
                if d <= 1:
                    if d > 0.78 and u + v > 0:
                        c = rp[0]
                    elif u <= 0 and v <= 0:
                        c = rp[4] if d < 0.45 else rp[3]
                    elif u > 0 and v > 0:
                        c = rp[1]
                    else:
                        c = rp[2]
                    s.p[y][x] = c
    s.line(8 * k, 3.2 * k, 9 * k, 0.6 * k, (190, 200, 214))
    s.set(int(9 * k), int(0.6 * k), WHITE)
    s.outline()
    glow_px(s, k, [(13.5, 1.5), (13.5, 2.5), (12.5, 2), (14.5, 2)], (220, 250, 255))
    return s


def fr_windapple(k=1.0):
    """pale green apple, leaf blown flat to the right, a white wind spiral on its cheek, loose gusts"""
    s = fspr(16, 16, k)
    rp = ramp(0xA8DC7A)
    s.ball(8.4 * k, 9.6 * k, 6.2 * k, 5.8 * k, rp)
    s.set(int(8.4 * k), int(4.0 * k), rp[1])
    s.line(8.4 * k, 4.2 * k, 9.2 * k, 1.8 * k, STEM[1])
    lf = ramp(0x5CB83A)
    s.poly(sc(k, [(9.2, 2.2), (12.4, 0.6), (15.8, 1.4), (12.6, 3.0)]), lf[2])
    px(s, k, 12.4, 1.4, lf[3])
    wc = (250, 255, 255)
    if k >= 0.9:  # spiral: center (6, 10)
        for (x, y) in [(6, 10), (7, 10), (7, 11), (6, 12), (5, 12), (4, 11), (4, 10), (4, 9), (5, 8), (6, 8),
                       (7, 8), (8, 8), (9, 9), (10, 9), (11, 9), (12, 8)]:
            s.set(x, y, wc)
        s.set(9, 9, rp[4]); s.set(12, 8, rp[4])
    else:
        for (x, y) in [(4, 7), (5, 8), (4, 9), (5, 6), (6, 6), (7, 7), (8, 7)]:
            s.set(x, y, wc)
    s.outline()
    glow_px(s, k, [(0.6, 6), (1.4, 6), (0.4, 11.6), (1.2, 11.6), (2, 11.6), (15, 7), (15.4, 12.4)], (236, 252, 255))
    return s


def fr_cloudpeach(k=1.0):
    """pink peach floating on a fluffy white cloud"""
    s = fspr(16, 16, k)
    pe = Spr(s.w, s.h)
    rp = ramp(0xFFAEC4)
    pe.ball(8 * k, 7.4 * k, 5.6 * k, 5.2 * k, rp)
    for y in range(int(3 * k), int(12 * k)):
        x = int((8 + math.sin(y / 3) * 0.6) * k)
        if pe.get(x, y) is not None:
            pe.set(x, y, rp[1])
    leaf(pe, int(8 * k), int(2.2 * k), size=1 if k >= 0.9 else 1)
    pe.outline()
    s.paste(pe, 0, 0)
    cl = Spr(s.w, s.h)
    w = [(150, 170, 210), (206, 220, 244), (240, 246, 255), (255, 255, 255), (255, 255, 255)]
    for (x, y, r) in [(3.6, 13, 2.6), (12.4, 13, 2.6), (6.4, 12, 2.6), (9.8, 11.8, 2.8), (8, 13.6, 2.4)]:
        cl.ball(x * k, y * k, r * k, r * k * 0.85, w, spec=False, bands=(-0.35, 0.1, 0.6))
    cl.outline()
    s.paste(cl, 0, 0)
    return s


def fr_gearorange(k=1.0):
    """orange in front of a steel cog that peeks out top-right"""
    s = fspr(16, 16, k)
    gear = Spr(s.w, s.h)
    gr = ramp(0x9AA0B0)
    gcx, gcy = 11.6 * k, 4.6 * k
    for y in range(gear.h):
        for x in range(gear.w):
            dx, dy = (x + 0.5 - gcx) / k, (y + 0.5 - gcy) / k
            d = math.hypot(dx, dy)
            a = math.atan2(dy, dx) + 0.2
            rr = 3.4 + (1.2 if math.cos(a * 7) > 0.2 else 0)
            if 1.0 < d <= rr:
                gear.p[y][x] = gr[3] if dx + dy < -1.5 else (gr[1] if dx + dy > 1.5 else gr[2])
    gear.outline()
    s.paste(gear, 0, 0)
    org = Spr(s.w, s.h)
    rp = ramp(0xF0842A)
    org.ball(7.2 * k, 9.8 * k, 6 * k, 5.8 * k, rp)
    r = random.Random(17)
    for _ in range(int(12 * k)):
        x, y = r.uniform(3, 12), r.uniform(6, 15)
        if org.get(int(x * k), int(y * k)) in (rp[2], rp[3]):
            px(org, k, x, y, rp[1] if org.get(int(x * k), int(y * k)) == rp[2] else rp[2])
    px(org, k, 7.2, 4.6, (90, 60, 30))
    px(org, k, 4.4, 7.4, rp[4]); px(org, k, 5.2, 6.8, rp[4])
    org.outline()
    s.paste(org, 0, 0)
    return s


def fr_brasspear(k=1.0):
    """clockwork pear in polished brass: seam band with rivets, a wind-up key sticking out of its side"""
    s = fspr(16, 16, k)
    key = ramp(0xB88A3A)
    kx = 11.8
    if k >= 0.9:  # butterfly bow of the wind-up key
        KEY = ["..K.", ".KHK", ".KhK", "SSK.", ".KhK", ".KKk", "..k."]
        pal = {"K": key[2], "H": key[4], "h": key[0], "S": key[1], "k": key[1]}
        s.ascii(KEY, pal, 12, 7)
    else:
        s.rect(9, 7, 1, 1, key[1]); s.set(10, 6, key[2]); s.set(10, 8, key[2]); s.set(11, 7, key[2])
    rp = [(96, 58, 24), (160, 104, 40), (206, 150, 58), (242, 202, 112), (255, 246, 204)]
    s.ball(7 * k, 11 * k, 5.4 * k, 4.6 * k, rp, bands=(-0.2, 0.12, 0.5))
    s.ball(7 * k, 7.2 * k, 3.5 * k, 3.4 * k, rp, spec=False, bands=(-0.2, 0.12, 0.5))
    for x in range(s.w):  # seam
        y = int(9.4 * k)
        if s.get(x, y) in rp:
            s.set(x, y, rp[0])
    for (x, y) in [(3.2, 10.6), (6, 10.6), (9, 10.6), (2.6, 12.6), (5.4, 7.2), (8.6, 7.2)]:
        if s.get(int(x * k), int(y * k)) in rp:
            px(s, k, x, y, (255, 240, 180))
    s.line(7 * k, 3.8 * k, 7.6 * k, 1 * k, rp[0])  # dark brass stem
    lf = ramp(0xB8862E)  # riveted brass leaf plate
    s.poly(sc(k, [(7.8, 2.4), (10.4, 0.4), (12.8, 1.0), (10.6, 3.2)]), lf[2])
    s.line(8.4 * k, 2.4 * k, 11.6 * k, 1.0 * k, lf[1])
    px(s, k, 10, 1.2, lf[4])
    s.outline()
    return s


def fr_candyapple(k=1.0):
    """glossy red candy apple on a pale wooden stick, candy skirt pooled at its base"""
    s = fspr(16, 16, k)
    stick = ramp(0xEAD4A6)
    s.rect(int(7.4 * k), 0, max(2, round(1.8 * k)), max(2, round(5 * k)), stick[2])
    s.rect(int(7.4 * k) + max(2, round(1.8 * k)) - 1, 0, 1, max(2, round(5 * k)), stick[1])
    s.set(int(7.4 * k), 0, stick[3])
    rp = ramp(0xE01C30)
    s.ellipse(8 * k, 14.4 * k, 6.8 * k, 1.5 * k, rp[1])
    s.ball(8 * k, 9.6 * k, 6 * k, 5.4 * k, rp, bands=(-0.25, 0.35, 0.6))
    for (x, y) in [(5, 7), (5, 8), (6, 6.4), (4.6, 9)]:  # big candy shine
        px(s, k, x, y, WHITE)
    px(s, k, 11.4, 12.2, (255, 140, 150))
    s.outline()
    return s


def fr_jellymelon(k=1.0):
    """big wobbly mint jelly (20x18) from a fluted mold: flat-topped dome, curved flutes, glossy streak, bubbles"""
    s = fspr(20, 18, k)
    rp = ramp(0x5ADC98)
    for y in range(s.h):
        for x in range(s.w):
            u, v = ((x + 0.5) / k - 10) / 9.2, ((y + 0.5) / k - 16.6) / 13.2
            if v <= 0 and abs(u) ** 2.4 + abs(v) ** 2.8 <= 1:
                s.p[y][x] = MASK
    shade_shape(s, rp, 10 * k, 11 * k, 9 * k, 7.4 * k, bands=(-0.25, 0.3, 0.8))
    dk = ramp(0x32AC76)
    for y in range(s.h):
        for x in range(s.w):
            c = s.p[y][x]
            if c is None or c == rp[0]:
                continue
            u, v = (x + 0.5) / k - 10, (y + 0.5) / k
            uu = u * (1 + (16.6 - v) / 22)
            if math.cos(uu / 3.4 * math.tau) > 0.62:
                s.p[y][x] = dk[1] if c == rp[1] else (dk[3] if c in (rp[3], rp[4]) else dk[2])
    for x in range(s.w):  # flat base row
        y = int(16 * k)
        if s.get(x, y) is not None:
            s.set(x, y, rp[0])
    for (x, y, r) in [(13.4, 9.4, 1.1), (6.8, 12.6, 0.9), (12.4, 13.8, 0.7)]:
        cx, cy = x * k, y * k
        for yy in range(s.h):
            for xx in range(s.w):
                d = math.hypot(xx + 0.5 - cx, yy + 0.5 - cy)
                if r * k - 0.7 <= d <= r * k + 0.3 and s.p[yy][xx] is not None:
                    s.p[yy][xx] = (236, 255, 244)
    for y in range(int(6 * k), int(13 * k)):
        px(s, k, 3.6 + (y / k - 6) * 0.1, y / k, WHITE)
    px(s, k, 6, 5, WHITE); px(s, k, 7, 4.6, WHITE)
    s.outline()
    return s


def fr_voidcherry(k=1.0):
    """two dark violet cherries with a magenta rim light and a star speck in each"""
    s = fspr(16, 16, k)
    stem = ramp(0x5A2A7A)
    s.line(5 * k, 9 * k, 9 * k, 2 * k, stem[2])
    s.line(11 * k, 9 * k, 9 * k, 2 * k, stem[2])
    rp = [(40, 14, 64), (70, 30, 120), (110, 52, 178), (150, 96, 220), (214, 180, 255)]
    rim = (240, 96, 240)
    for (x, y) in [(5, 11), (11, 11.5)]:
        p = Spr(s.w, s.h)
        p.ball(x * k, y * k, 3.7 * k, 3.7 * k, rp)
        for yy in range(p.h):
            for xx in range(p.w):
                if p.p[yy][xx] == rp[0]:
                    p.p[yy][xx] = rim
        px(p, k, x + 0.6, y + 0.8, WHITE)
        for yy in range(p.h):
            for xx in range(p.w):
                if p.p[yy][xx] is not None:
                    s.p[yy][xx] = p.p[yy][xx]
    lf = ramp(0x7A3AB0)
    s.poly(sc(k, [(9, 2), (12, 0), (14, 1), (12, 3)]), lf[2])
    s.outline()
    glow_px(s, k, [(1.5, 3), (14.5, 6)], (255, 170, 255))
    return s


def fr_riftfruit(k=1.0):
    """indigo fruit torn in two by a glowing magenta rift (the halves drift apart)"""
    s = fspr(16, 16, k)
    rp = ramp(0x4A2C96)
    crack = [(8.2, 0.6), (7, 3.6), (9, 6.2), (7.2, 9.2), (9.2, 12), (8, 15.6)]

    def crack_x(v):
        for i in range(len(crack) - 1):
            (x0, y0), (x1, y1) = crack[i], crack[i + 1]
            if y0 <= v <= y1:
                return x0 + (x1 - x0) * (v - y0) / (y1 - y0)
        return 8
    left, right = Spr(s.w, s.h), Spr(s.w, s.h)
    full = Spr(s.w, s.h)
    full.ball(8 * k, 8.6 * k, 6.4 * k, 6.6 * k, rp)
    for y in range(s.h):
        for x in range(s.w):
            c = full.p[y][x]
            if c is None:
                continue
            u, v = (x + 0.5) / k, (y + 0.5) / k
            cx = crack_x(v)
            if u < cx - 0.7:
                left.p[y][x] = c
            elif u > cx + 0.7:
                right.p[y][x] = c
    for p in (left, right):
        p.outline()
    s.paste(left, -max(1, round(0.6 * k)) if k >= 0.9 else 0, 0)
    s.paste(right, max(1, round(0.6 * k)) if k >= 0.9 else 0, -1 if k >= 0.9 else 0)
    for v10 in range(0, 160):
        v = v10 / 10
        x = crack_x(v)
        xx, yy = int(x * k), int(v * k)
        if s.get(xx, yy) is None or s.get(xx, yy) == OUTLINE:
            s.set(xx, yy, (255, 220, 255) if 3 < v < 13 else (240, 90, 240))
    for (x, y) in [(5, 5), (11.5, 4.6)]:
        if s.get(int(x * k), int(y * k)) not in (None, OUTLINE):
            px(s, k, x, y, rp[4])
    glow_px(s, k, [(10.5, 0.5), (5.5, 15), (12, 15.4)], (240, 120, 250))
    return s


def fr_solarorange(k=1.0):
    """blazing orange inside a ring of yellow sun rays"""
    s = fspr(16, 16, k)
    ray = Spr(s.w, s.h)
    yr = ramp(0xFFCE38)
    ray.poly(star_pts(8 * k, 8 * k, 7.8 * k, 5.2 * k, 10, -math.pi / 2), yr[2])
    ray.shade_flat({yr[2]: yr})
    ray.outline()
    s.paste(ray, 0, 0)
    org = Spr(s.w, s.h)
    rp = ramp(0xFF8E1C)
    org.ball(8 * k, 8 * k, 4.8 * k, 4.8 * k, rp, bands=(-0.3, 0.2, 0.62))
    px(org, k, 6.4, 6.2, (255, 250, 210)); px(org, k, 7, 5.6, (255, 250, 210))
    for (x, y) in [(9.6, 9.6), (7, 10), (10.4, 7.4)]:
        if org.get(int(x * k), int(y * k)) == rp[2]:
            px(org, k, x, y, rp[1])
    org.outline()
    s.paste(org, 0, 0)
    return s


def fr_flarepepper(k=1.0):
    """long curved chili, red at the top to yellow at the tip, a little flame for a stem"""
    s = fspr(16, 16, k)
    top, tip = ramp(0xF0401A), ramp(0xFFB020)
    P0, P1, P2 = (9.6, 5.2), (14, 11.4), (4.2, 15)
    for i in range(60):
        t = i / 59
        x = (1 - t) ** 2 * P0[0] + 2 * (1 - t) * t * P1[0] + t * t * P2[0]
        y = (1 - t) ** 2 * P0[1] + 2 * (1 - t) * t * P1[1] + t * t * P2[1]
        r = 2.7 * (1 - t) + 0.55 * t
        s.ellipse(x * k, y * k, max(0.55, r * k), max(0.55, r * k), (t, 0, 0))  # marker: t in the red channel
    for y in range(s.h):
        for x in range(s.w):
            c = s.p[y][x]
            if c is None:
                continue
            t = c[0]
            rp = top if t < 0.55 else tip
            lft = s.get(x - 1, y) is None or s.get(x, y - 1) is None
            rt = s.get(x + 1, y) is None or s.get(x, y + 1) is None
            s.p[y][x] = rp[3] if lft and not rt else (rp[1] if rt else rp[2])
    for (x, y) in [(10, 6.4), (10.8, 7.2), (11.6, 8.2)]:
        px(s, k, x, y, (255, 214, 150))
    g = ramp(0x4C9A3A)
    s.rect(int(8 * k), int(3.8 * k), max(2, round(3.4 * k)), max(1, round(1.4 * k)), g[2])
    fl = [(255, 246, 170), (255, 196, 60), (246, 100, 30)]
    s.poly(sc(k, [(8, 4), (7.6, 1.6), (8.8, 2.4), (9.6, 0), (10.4, 2.2), (11.6, 1), (11.4, 4)]), fl[2])
    s.poly(sc(k, [(8.8, 4), (9.4, 1.8), (10.6, 4)]), fl[1])
    px(s, k, 9.6, 3.2, fl[0])
    s.outline()
    return s


def fr_halopear(k=1.0):
    """cream-gold pear with little white wings and a golden halo hovering above"""
    s = fspr(16, 16, k)
    wing = ramp(0xE8ECF8)
    for flip in (False, True):
        pts = [(4.2, 8.6), (0.4, 6.6), (0.2, 8.6), (1, 10.4), (3.8, 11)]
        if flip:
            pts = [(16 - x, y) for x, y in pts]
        s.poly(sc(k, pts), wing[2])
        px(s, k, 2 if not flip else 13.4, 9.8, wing[1]); px(s, k, 1.4 if not flip else 14, 8, wing[3])
    rp = ramp(0xF6E296)
    s.ball(8 * k, 11.2 * k, 4.8 * k, 4.4 * k, rp)
    s.ball(8 * k, 7.6 * k, 3 * k, 3.2 * k, rp, spec=False)
    s.line(8 * k, 4.6 * k, 8.4 * k, 3.4 * k, STEM[1])
    s.outline()
    halo = Spr(s.w, s.h)
    for y in range(s.h):
        for x in range(s.w):
            u, v = (x + 0.5 - 8.2 * k) / (3.8 * k), (y + 0.5 - 1.6 * k) / (1.3 * k)
            d = u * u + v * v
            if 0.3 <= d <= 1.0:
                halo.p[y][x] = (255, 226, 90) if v < 0.1 else (232, 160, 40)
    halo.outline()
    for y in range(s.h):
        for x in range(s.w):
            if halo.p[y][x] is not None and (s.p[y][x] is None or halo.p[y][x] != OUTLINE):
                s.p[y][x] = halo.p[y][x]
    return s


def fr_aurorafruit(k=1.0):
    """round fruit with flowing aurora bands (green, teal, violet) and a twinkle"""
    s = fspr(16, 16, k)
    tone = [0, 1, 2, 3, 4]
    s.ball(8 * k, 9 * k, 6.4 * k, 6.2 * k, tone)
    bands = [ramp(0x5AE6A0), ramp(0x4ACFE0), ramp(0x8A7AF0), ramp(0x6AF0C8)]
    for y in range(s.h):
        for x in range(s.w):
            c = s.p[y][x]
            if c is None:
                continue
            u, v = (x + 0.5) / k, (y + 0.5) / k
            b = int(math.floor((v + 1.8 * math.sin(u * 0.75)) / 3.0)) % len(bands)
            s.p[y][x] = bands[b][c]
    lf = ramp(0x3EA8A0)
    s.line(8 * k, 3 * k, 8.6 * k, 1 * k, STEM[1])
    s.poly(sc(k, [(8.4, 2.4), (11, 0.4), (13.4, 1.2), (11.4, 3)]), lf[2])
    s.outline()
    glow_px(s, k, [(2, 2), (2, 1), (1, 2), (3, 2), (2, 3), (14.5, 12)], (230, 255, 250))
    return s


def fr_cosmicdurian(k=1.0):
    """spiky lime durian (18x18) with violet shadows and star specks in the husk"""
    s = fspr(18, 18, k)
    rp = ramp(0x8ED83E)
    cx, cy = 9 * k, 10 * k
    for y in range(s.h):
        for x in range(s.w):
            dx, dy = (x + 0.5 - cx) / k, (y + 0.5 - cy) / k
            a = math.atan2(dy, dx)
            spike = max(0, math.cos(a * 9)) ** 3 * 1.6
            if math.hypot(dx / 6.6, dy / 6.9) * 6.8 <= 6.8 + spike:
                s.p[y][x] = MASK
    shade_shape(s, rp, cx, cy, 7.4 * k, 7.6 * k, bands=(-0.3, 0.2, 0.7))
    for y in range(s.h):  # husk pyramids: light top pixel + dark under it on a staggered grid
        for x in range(s.w):
            u, v = (x + 0.5) / k, (y + 0.5) / k
            gx, gy = (u + (math.floor(v / 3) % 2) * 1.5) % 3, v % 3
            c = s.p[y][x]
            if c in (rp[2], rp[3], rp[1]) and gx < 1 and gy < 1:
                s.p[y][x] = rp[4] if c != rp[1] else rp[2]
                if s.get(x, y + 1) in (rp[2], rp[3], rp[1]):
                    s.set(x, y + 1, rp[0])
    for (x, y, c) in [(6, 8, WHITE), (11.4, 12.4, (255, 190, 240)), (12, 7, WHITE), (7.6, 14, (190, 230, 255))]:
        if s.get(int(x * k), int(y * k)) not in (None,):
            px(s, k, x, y, c)
    s.rect(int(8.4 * k), int(1.4 * k), max(1, round(1.4 * k)), max(2, round(2.4 * k)), (110, 84, 50))
    s.outline()
    return s


def fr_infinityfruit(k=1.0):
    """golden fruit (20x16) wrapped in a rainbow ribbon shaped like an infinity loop: the back strand runs behind the
    fruit, the front strand crosses over its middle; leaf on top, sparkles"""
    s = fspr(20, 16, k)
    cx, cy, a = 10 * k, 8.8 * k, 9.4 * k
    rb = [(255, 130, 180), (255, 214, 90), (130, 236, 160), (110, 196, 255), (196, 150, 255)]

    def ribbon(front):
        p = Spr(s.w, s.h)
        n = 360
        for i in range(n):
            tt = i / n * math.tau
            d = 1 + math.sin(tt) ** 2
            x = cx + a * math.cos(tt) / d
            y = cy + a * math.sin(tt) * math.cos(tt) / d * 0.95
            if ((x - cx) * (y - cy) >= 0) == front:
                c = rb[int(i / n * 10) % 5]
                p.set(int(x), int(y), c)
                if k >= 0.9:
                    p.set(int(x), int(y) + 1, mix_c(c, (60, 30, 60), 0.35))
        p.outline()
        return p
    s.paste(ribbon(False), 0, 0)
    fr = Spr(s.w, s.h)
    rp = ramp(0xFFC838)
    fr.ball(10 * k, 8.8 * k, 5.4 * k, 5.4 * k, rp, bands=(-0.3, 0.25, 0.7))
    px(fr, k, 7.6, 6, WHITE); px(fr, k, 8.4, 5.2, WHITE)
    g = ramp(0x5CC04A)
    fr.line(10 * k, 3.6 * k, 10.4 * k, 1.6 * k, STEM[1])
    fr.poly(sc(k, [(10.4, 2.4), (12.8, 0.4), (15.2, 1.0), (13, 3.0)]), g[2])
    px(fr, k, 12.8, 1.4, g[3])
    fr.outline()
    s.paste(fr, 0, 0)
    s.paste(ribbon(True), 0, 0)
    glow_px(s, k, [(2, 1), (2, 0.2), (1, 1), (3, 1), (2, 2), (18, 14.4), (17.4, 2)], (255, 250, 210))
    return s


FRUITS22 = [  # (sprite name, fn, design size)
    ("pineapple", fr_pineapple, (16, 16)), ("mango", fr_mango, (16, 16)), ("sundate", fr_sundate, (16, 16)),
    ("cactuspear", fr_cactuspear, (16, 16)), ("seagrape", fr_seagrape, (16, 16)), ("pearlplum", fr_pearlplum, (16, 16)),
    ("sporeberry", fr_sporeberry, (16, 16)), ("trufflemelon", fr_trufflemelon, (20, 18)),
    ("voltlemon", fr_voltlemon, (16, 16)), ("stormpear", fr_stormpear, (16, 16)), ("bogberry", fr_bogberry, (16, 16)),
    ("ghostpumpkin", fr_ghostpumpkin, (18, 16)), ("geodefig", fr_geodefig, (16, 16)),
    ("crystalgrape", fr_crystalgrape, (16, 16)), ("windapple", fr_windapple, (16, 16)),
    ("cloudpeach", fr_cloudpeach, (16, 16)), ("gearorange", fr_gearorange, (16, 16)),
    ("brasspear", fr_brasspear, (16, 16)), ("candyapple", fr_candyapple, (16, 16)),
    ("jellymelon", fr_jellymelon, (20, 18)), ("voidcherry", fr_voidcherry, (16, 16)),
    ("riftfruit", fr_riftfruit, (16, 16)), ("solarorange", fr_solarorange, (16, 16)),
    ("flarepepper", fr_flarepepper, (16, 16)), ("halopear", fr_halopear, (16, 16)),
    ("aurorafruit", fr_aurorafruit, (16, 16)), ("cosmicdurian", fr_cosmicdurian, (18, 18)),
    ("infinityfruit", fr_infinityfruit, (20, 16)),
]
for _nm, _fn, _sz in FRUITS22:
    add22(_nm, _fn(1.0))
# orchard / tree icons 12x12 (same fruit drawn at k = 12 / size, centered)
for _nm, _fn, _sz in FRUITS22:
    _sp = _fn(12 / max(_sz))
    _t = Spr(12, 12)
    _t.paste(_sp, (12 - _sp.w) // 2, (12 - _sp.h) // 2)
    add22("icon_" + _nm, _t)


# ---- peg tiers 9..15 (same 5x5 ball + 1px outline as peg0..peg8)
def peg22(tier):
    s = Spr(5, 5)
    base = {9: 0xFF6A48, 10: 0xE8962A, 11: 0x5A6AA8, 12: 0xEAAEE0, 13: 0x4AE0B0, 14: 0x5A2A8A, 15: 0xFFE070}[tier]
    rp = ramp(base)
    s.ball(2.5, 2.5, 2.3, 2.3, rp, bands=(-0.4, 0.2, 0.6))
    s.p[0][0] = s.p[0][4] = s.p[4][0] = s.p[4][4] = None
    if tier == 9:  # coral: porous pale dots
        s.p[1][3] = (255, 214, 200); s.p[3][1] = (255, 214, 200); s.p[2][2] = rp[1]; s.p[1][1] = WHITE
    elif tier == 10:  # amber: dark trapped speck in warm glass
        s.p[2][2] = (90, 44, 20); s.p[1][1] = (255, 236, 170)
    elif tier == 11:  # storm: yellow bolt through grey-blue
        for (x, y) in [(2, 0), (2, 1), (1, 2), (2, 2), (3, 2), (2, 3), (2, 4)]:
            s.p[y][x] = rp[1] if (x, y) in ((1, 2), (3, 2)) else s.p[y][x]
        s.p[1][2] = (255, 230, 70); s.p[2][2] = (255, 230, 70); s.p[3][1] = (255, 230, 70); s.p[0][2] = (255, 250, 190)
    elif tier == 12:  # quartz: hard facets
        s.p[1][1] = WHITE; s.p[1][2] = WHITE; s.p[2][1] = WHITE; s.p[3][3] = (150, 90, 160); s.p[2][3] = (200, 140, 200)
    elif tier == 13:  # aurora: green / teal / violet bands
        cols = [ramp(0x5AE6A0), ramp(0x4ACFE0), ramp(0x9A7AF0)]
        for y in range(5):
            for x in range(5):
                if s.p[y][x] is not None:
                    s.p[y][x] = cols[min(2, (y + (x > 2)) // 2)][3 if x + y < 4 else 2]
        s.p[1][1] = WHITE
    elif tier == 14:  # void: near-black with a magenta rim and a star
        for (x, y) in [(4, 2), (4, 3), (3, 4), (2, 4), (3, 3)]:
            s.p[y][x] = (230, 90, 240)
        s.p[1][1] = WHITE
    elif tier == 15:  # infinity: gold core, iridescent rim
        rim = [(255, 150, 190), (150, 240, 170), (130, 200, 255), (210, 160, 255)]
        i = 0
        for (x, y) in [(1, 0), (2, 0), (3, 0), (4, 1), (4, 2), (4, 3), (3, 4), (2, 4), (1, 4), (0, 3), (0, 2), (0, 1)]:
            s.p[y][x] = rim[i % 4]
            i += 1
        s.p[2][2] = WHITE; s.p[1][1] = (255, 250, 210)
    return s


for _t in range(9, 16):
    _big = Spr(7, 7)
    _big.paste(peg22(_t), 1, 1)
    _big.outline()
    add22(f"peg{_t}", _big)


# ---- blades for maps 9-22: icon_blade_<id> 12x12 and blade_<id> 24x8, same builders as the first nine
BLADES22 = {
    #           blade base   guard              handle            wrap
    "jadecut": (0x46C88E, (236, 176, 48), (34, 80, 56), (200, 236, 210)),
    "dune": (0xE6C27A, (150, 92, 42), (96, 58, 30), (232, 204, 150)),
    "tide": (0x44B6E6, (240, 128, 100), (28, 58, 100), (176, 228, 250)),
    "spore": (0x92DA40, (200, 56, 80), (76, 58, 90), (232, 220, 200)),
    "thunder": (0xF6DE36, (80, 84, 116), (40, 40, 60), (250, 240, 150)),
    "wraith": (0xB4ECDC, (64, 84, 86), (40, 40, 52), (150, 220, 200)),
    "geode": (0x9C5CDC, (140, 128, 140), (70, 60, 72), (186, 176, 190)),
    "zephyr": (0xCDF2DE, (110, 196, 150), (56, 106, 88), (220, 250, 232)),
    "cog": (0xC8964A, (150, 152, 164), (84, 62, 50), (206, 172, 110)),
    "sugar": (0xF4ECF2, (255, 120, 160), (236, 70, 110), (255, 226, 238)),
    "void": (0x4A2A72, (30, 20, 44), (22, 14, 30), (210, 80, 236)),
    "solar": (0xFFAA2C, (255, 214, 60), (120, 50, 20), (255, 160, 40)),
    "aurora": (0x5AE6B0, (226, 238, 255), (40, 50, 92), (120, 240, 200)),
    "infinity": (0xFFF0C4, (255, 206, 72), (92, 40, 112), (255, 238, 180)),
}
BLADES.update(BLADES22)


def blade_px(s, mode):
    """the blade pixels of a side view (x 8..23 rows y..y+2) or of the 12x12 icon (bl[3]/bl[2] diagonal)"""
    out = []
    if mode == "side":
        for x in range(8, 24):
            y = blade_y(x)
            for yy in range(y, y + 3):
                if s.get(x, yy) is not None:
                    out.append((x, yy))
    else:
        a = math.radians(-45)
        for i in range(3, 10):
            x, y = round(3 + math.cos(a) * i), round(9 + math.sin(a) * i)
            out += [(x, y), (x + 1, y)]
    return out


def _d_jadecut(s, bl, mode):
    tas = [(214, 52, 60), (160, 30, 44)]
    if mode == "side":
        for x in range(10, 22, 4):  # gold inlay dots on the back
            s.set(x, blade_y(x), (255, 214, 90))
        s.set(0, 5, tas[0]); s.set(0, 6, tas[0]); s.set(1, 6, tas[1]); s.set(0, 7, tas[1])  # red tassel
        s.set(7, 3, (120, 230, 170)); s.set(7, 4, (120, 230, 170))  # jade disc in the guard
    else:
        s.set(1, 10, tas[0]); s.set(1, 11, tas[1]); s.set(2, 11, tas[0])


def _d_dune(s, bl, mode):
    if mode == "side":  # scimitar belly near the tip
        for x in range(14, 22):
            s.set(x, blade_y(x) + 3, bl[4] if x < 20 else bl[3])
        s.set(22, blade_y(22) + 3, bl[3])
        s.set(7, 0, (255, 214, 90)); s.set(7, 7, (255, 214, 90))  # sun studs on the guard
    else:
        s.set(9, 4, bl[4]); s.set(8, 5, bl[4]); s.set(10, 3, bl[3])


def _d_tide(s, bl, mode):
    if mode == "side":
        for x in (10, 14, 18):  # curling wave crests on the back
            y = blade_y(x)
            s.set(x, y - 1, WHITE); s.set(x + 1, y - 1, bl[4]); s.set(x - 1, y, WHITE)
        s.set(22, blade_y(22) - 1, WHITE)
    else:
        for (x, y) in [(6, 4), (8, 2), (10, 0)]:
            s.set(x, y, WHITE)


def _d_spore(s, bl, mode):
    cap = [(200, 56, 80), (240, 110, 120)]
    if mode == "side":
        for (x, y) in [(6, 0), (7, 0), (8, 0), (5, 1), (6, 1), (7, 1), (8, 1), (9, 1)]:  # mushroom-cap guard
            s.set(x, y, cap[0])
        s.set(7, 0, cap[1]); s.set(6, 1, WHITE); s.set(8, 1, WHITE)
        for x in (12, 16, 20):
            s.set(x, blade_y(x) - 2, (190, 255, 110))  # loose spores
    else:
        s.set(4, 6, cap[0]); s.set(5, 6, cap[1]); s.set(6, 7, cap[0])
        s.set(8, 1, (190, 255, 110)); s.set(10, 5, (190, 255, 110))


def _d_thunder(s, bl, mode):
    if mode == "side":  # jagged lightning edge
        for x in range(9, 23):
            y = blade_y(x)
            if x % 4 == 1:
                s.set(x, y + 3, bl[4])
            if x % 4 == 3:
                s.set(x, y + 2, bl[2])
        s.set(22, blade_y(22) - 1, WHITE); s.set(23, blade_y(23) - 2, (150, 236, 255))
    else:
        s.set(11, 0, (150, 236, 255)); s.set(10, 4, bl[4]); s.set(7, 6, bl[4])


def _d_wraith(s, bl, mode):
    ghost = (150, 214, 200)
    if mode == "side":
        for x in range(9, 22, 2):  # see-through body
            s.set(x, blade_y(x) + 1, ghost)
        for (x, y) in [(13, 1), (15, 0), (19, 0), (21, 1)]:  # wisps trailing off the back
            s.set(x, y, (220, 255, 246))
    else:
        for (x, y) in [(9, 6), (11, 4), (2, 3)]:
            s.set(x, y, (220, 255, 246))


def _d_geode(s, bl, mode):
    cr = ramp(0xC89AF8)
    if mode == "side":
        for x in (11, 15, 19):  # crystal points on the back
            y = blade_y(x)
            s.set(x, y - 1, cr[3]); s.set(x, y - 2, WHITE); s.set(x + 1, y - 1, cr[2])
    else:
        s.set(6, 4, cr[3]); s.set(6, 3, WHITE); s.set(9, 1, cr[3])


def _d_zephyr(s, bl, mode):
    fe = [(110, 196, 150), (200, 246, 220)]
    if mode == "side":  # feather guard, thin blade, wind dashes
        for (x, y) in [(5, 0), (6, 0), (6, 1), (5, 7), (6, 7), (6, 6), (4, 0), (4, 7)]:
            s.set(x, y, fe[0])
        s.set(5, 0, fe[1]); s.set(5, 7, fe[1])
        for x in range(9, 23):
            s.set(x, blade_y(x) + 2, None) if x % 3 == 0 else None
        for x in range(11, 14):
            s.set(x, 7, WHITE)
        for x in range(16, 18):
            s.set(x, 0, WHITE)
    else:
        s.set(2, 7, fe[0]); s.set(1, 7, fe[1]); s.set(1, 8, fe[0])


def _d_cog(s, bl, mode):
    gr = ramp(0x9AA0B0)
    if mode == "side":
        for x in range(9, 23, 2):  # gear teeth along the back
            s.set(x, blade_y(x) - 1, bl[3])
        for (x, y) in [(6, 1), (8, 1), (6, 6), (8, 6), (5, 3), (5, 4), (9, 3), (9, 4)]:  # round gear guard
            s.set(x, y, gr[2])
        s.set(7, 3, gr[0]); s.set(7, 4, gr[0])
    else:
        s.set(7, 3, bl[3]); s.set(9, 1, bl[3]); s.set(5, 9, gr[2])


def _d_sugar(s, bl, mode):
    red, redHi = (226, 40, 64), (255, 110, 130)
    for (x, y) in blade_px(s, mode):
        if (x + y) % 4 < 2:
            s.set(x, y, red if mode == "icon" or y != blade_y(x) + 2 else redHi)
    if mode == "side":
        s.set(0, 2, (255, 120, 160)); s.set(0, 5, (255, 120, 160))


def _d_void(s, bl, mode):
    mg = (236, 96, 246)
    if mode == "side":
        for x in range(8, 23):
            s.set(x, blade_y(x) + 2, mg)
        s.set(23, blade_y(23) + 1, mg)
        for x in (11, 15, 19):
            s.set(x, blade_y(x) + 1, WHITE if x != 15 else (180, 160, 255))
    else:
        for (x, y) in blade_px(s, mode)[1::2]:
            s.set(x, y, mg)


def _d_solar(s, bl, mode):
    sun = ramp(0xFFD23C)
    if mode == "side":  # big sun-disc guard with rays, white-hot edge
        for y in range(0, 8):
            for x in range(5, 10):
                if (x - 7) ** 2 + (y - 3.5) ** 2 <= 5.5:
                    s.set(x, y, sun[2] if (x - 7) + (y - 3.5) > 0.5 else sun[3])
        s.set(7, 3, WHITE); s.set(7, 4, (255, 240, 170))
        for x in range(10, 23):
            s.set(x, blade_y(x) + 2, (255, 248, 220))
    else:
        for (x, y) in [(4, 6), (5, 6), (6, 7), (6, 8), (4, 7)]:
            s.set(x, y, sun[2])
        s.set(5, 7, WHITE)


def _d_aurora(s, bl, mode):
    hues = [ramp(0x5AE6A0), ramp(0x4ACFE0), ramp(0x5A8AF0), ramp(0xA07AF0)]
    for (x, y) in blade_px(s, mode):
        t = (x - 8) / 15 if mode == "side" else (x - 4) / 7
        rp = hues[min(3, max(0, int(t * 4)))]
        if mode == "side":
            row = y - blade_y(x)
            s.set(x, y, rp[3] if row == 0 else (rp[2] if row == 1 else rp[4]))
        else:
            s.set(x, y, rp[3] if (x + y) % 2 else rp[2])


def _d_infinity(s, bl, mode):
    rb = [(255, 120, 170), (255, 210, 90), (120, 230, 150), (110, 190, 255), (200, 140, 255)]
    if mode == "side":
        for x in range(8, 23):
            s.set(x, blade_y(x) + 2, rb[(x // 2) % 5])
        for (x, y) in [(6, 1), (8, 1), (7, 2), (6, 5), (8, 5), (7, 4), (6, 6), (8, 6), (6, 0), (8, 0)]:  # infinity guard
            s.set(x, y, (255, 206, 72))
        s.set(7, 3, WHITE)
        s.set(23, blade_y(23) - 1, WHITE); s.set(20, 0, (255, 250, 210))
    else:
        for i, (x, y) in enumerate(blade_px(s, mode)[1::2]):
            s.set(x, y, rb[i % 5])
        s.set(11, 0, WHITE)


BLADE_DECO.update({"jadecut": _d_jadecut, "dune": _d_dune, "tide": _d_tide, "spore": _d_spore, "thunder": _d_thunder,
                   "wraith": _d_wraith, "geode": _d_geode, "zephyr": _d_zephyr, "cog": _d_cog, "sugar": _d_sugar,
                   "void": _d_void, "solar": _d_solar, "aurora": _d_aurora, "infinity": _d_infinity})
for _bid in BLADES22:
    add22("icon_blade_" + _bid, blade_icon12(_bid))
    add22("blade_" + _bid, blade_side(_bid))


# ---- shop button 16x16 like ui_blades / ui_scroll: rebirth (purple circling arrows around a flame)
def ui_rebirth():
    s = Spr(16, 16)
    rp = ramp(0xA870F0)
    cx, cy, r = 7.5, 7.5, 6.0
    for (a0, a1) in ((205, 335), (25, 155)):
        n = 48
        for i in range(n + 1):
            a = math.radians(a0 + (a1 - a0) * i / n)
            for rr, c in ((r + 0.7, rp[3]), (r - 0.5, rp[1])):
                s.set(round(cx + math.cos(a) * rr), round(cy + math.sin(a) * rr), c)
        a = math.radians(a1)
        tx, ty = -math.sin(a), math.cos(a)
        ex, ey = cx + 0.5 + math.cos(a) * r, cy + 0.5 + math.sin(a) * r
        s.poly([(ex + tx * 3.4, ey + ty * 3.4), (ex + math.cos(a) * 2.9, ey + math.sin(a) * 2.9),
                (ex - math.cos(a) * 2.9, ey - math.sin(a) * 2.9)], rp[2])
    fl = Spr(16, 16)
    o, y_, w = (246, 110, 36), (255, 200, 60), (255, 248, 200)
    fl.poly([(8, 3.4), (10.6, 6.8), (11, 9.6), (9.6, 12.2), (6.4, 12.2), (5, 9.6), (5.6, 7), (7, 8.4)], o)
    fl.poly([(8.2, 6.2), (9.8, 9), (9.2, 11.4), (6.8, 11.4), (6.4, 9.6), (7.4, 9.6)], y_)
    fl.set(8, 10, w); fl.set(7, 10, w); fl.set(8, 9, w)
    fl.outline()
    s.outline()
    s.paste(fl, 0, 0)
    return s


add22("ui_rebirth", ui_rebirth())


def maps22_sheet(scale=4):
    """contact sheet of this section: fruits at 1x and 3x, icons, pegs, blades, button"""
    fr = [n for n, _, _ in FRUITS22]
    rest = [n for n in M22 if n not in fr]
    W_, pad = 420, 4
    img = Image.new("RGB", (W_, 400), (120, 170, 90))

    def put(s, x, y, k=1):
        for yy in range(s.h * k):
            for xx in range(s.w * k):
                c = s.p[yy // k][xx // k]
                if c is not None:
                    img.putpixel((x + xx, y + yy), tuple(int(v) for v in c[:3]))
    x, y = pad, pad
    for n in fr:
        put(SPRITES[n], x, y)
        x += 22
        if x > W_ - 22:
            x, y = pad, y + 22
    y += 24
    x = pad
    for n in fr:
        s = SPRITES[n]
        if x + s.w * 3 > W_:
            x, y = pad, y + 58
        put(s, x, y, 3)
        x += s.w * 3 + pad
    y += 60
    x, rowh = pad, 0
    for n in rest:
        s = SPRITES[n]
        if x + s.w > W_:
            x, y, rowh = pad, y + rowh + pad, 0
        put(s, x, y)
        x += s.w + pad
        rowh = max(rowh, s.h)
    H_ = y + rowh + pad
    img = img.crop((0, 0, W_, H_))
    return img.resize((W_ * scale, H_ * scale), Image.NEAREST)


# ------------------------------------------------------------------ export
def to_luau():
    out = ["-- GENERATED by tools/art.py — do not edit by hand",
           "-- sprite = { w, h, palette (hex list), data (1 char per pixel, alphabet index; '.' = transparent) }",
           "return {", f'\talphabet = "{ALPHABET}",', "\tsprites = {"]
    for name, s in SPRITES.items():
        pal, idx = [], {}
        chars = []
        for y in range(s.h):
            for x in range(s.w):
                c = s.p[y][x]
                if c is None:
                    chars.append(".")
                    continue
                c = tuple(int(v) for v in c[:3])
                if c not in idx:
                    pal.append(c)
                    idx[c] = len(pal)
                    assert len(pal) < len(ALPHABET), name
                chars.append(ALPHABET[idx[c]])
        hexes = ", ".join("0x%02X%02X%02X" % c for c in pal)
        data = "".join(chars)
        assert '"' not in data and "\\" not in data
        out.append(f'\t\t["{name}"] = {{ {s.w}, {s.h}, {{ {hexes} }}, "{data}" }},')
    out.append("\t},")
    out.append("}")
    return "\n".join(out) + "\n"


def sheet(scale=4):
    items = list(SPRITES.items())
    pad = 4
    maxw = 480
    x = y = 0
    rowh = 0
    pos = []
    for name, s in items:
        if x + s.w > maxw:
            x = 0
            y += rowh + pad
            rowh = 0
        pos.append((x, y, s))
        x += s.w + pad
        rowh = max(rowh, s.h)
    H = y + rowh
    img = Image.new("RGB", (maxw, H), (120, 170, 90))
    for (x, y, s) in pos:
        for yy in range(s.h):
            for xx in range(s.w):
                c = s.p[yy][xx]
                if c is not None:
                    img.putpixel((x + xx, y + yy), tuple(int(v) for v in c[:3]))
    return img.resize((maxw * scale, H * scale), Image.NEAREST)


if __name__ == "__main__":
    path = os.path.join(ROOT, "src", "ReplicatedStorage", "JuiceRonin", "Sprites.luau")
    open(path, "w", encoding="utf-8").write(to_luau())
    os.makedirs(os.path.join(ROOT, "tools", "out"), exist_ok=True)
    sheet(3).save(os.path.join(ROOT, "tools", "out", "sheet.png"))
    late_sheet(4).save(os.path.join(ROOT, "tools", "out", "late_sheet.png"))
    maps22_sheet(4).save(os.path.join(ROOT, "tools", "out", "maps22_sheet.png"))
    print("sprites:", len(SPRITES), "->", path)
