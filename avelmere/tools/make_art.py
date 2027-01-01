"""Draws every picture in the game. Run: python3 tools/make_art.py  (from the avelmere folder)
Writes art/ground.png, art/objects.png + objects.json, art/player.png, art/roof_*.png, art/noise.png"""
import json, math, os
import numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(__file__), "..", "art")
R = np.random.default_rng(7)
def hx(s): return tuple(int(s[i:i+2], 16) for i in (0, 2, 4))
def pal(s): return [hx(c) for c in s.split()]
BAYER = np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]]) / 16.0 - 0.47

# ---------------------------------------------------------------- ground
def tnoise(n, sigma, seed):
    """Seamless (wrapping) smooth noise, 0..1"""
    r = np.random.default_rng(seed).normal(size=(n, n))
    f = np.fft.fftfreq(n)
    k = np.exp(-2 * (math.pi * sigma) ** 2 * (f[:, None] ** 2 + f[None] ** 2))
    a = np.fft.ifft2(np.fft.fft2(r) * k).real
    a = a.argsort(axis=None).argsort().reshape(n, n) / (n * n - 1)
    return a
def quant(v, p, dither=0.5):
    n = len(p); b = np.tile(BAYER, (v.shape[0] // 4 + 1, v.shape[1] // 4 + 1))[:v.shape[0], :v.shape[1]]
    i = np.clip((v * n + b * dither).astype(int), 0, n - 1)
    return np.array(p, float)[i]
G = 64
def base(p, s1, seed, grain=.25, dither=.6):
    v = tnoise(G, s1, seed) * (1 - grain) + tnoise(G, .6, seed + 99) * grain
    return quant(v, p, dither)
def put(a, x, y, c): a[y % G, x % G] = c
def tufts(a, n, cols, seed, h=(2, 5)):
    r = np.random.default_rng(seed)
    for _ in range(n):
        x, y = r.integers(0, G, 2); c = cols[r.integers(len(cols))]
        for b in (-1, 0, 1):
            for k in range(r.integers(*h) - abs(b)):
                put(a, x + b + (b if k > 1 else 0), y - k, c)
def pebbles(a, n, lo, hi, sh, seed):
    r = np.random.default_rng(seed)
    for _ in range(n):
        x, y = r.integers(0, G, 2); w = r.integers(2, 5)
        for i in range(w):
            put(a, x + i, y, lo); put(a, x + i, y + 1, sh)
            if 0 < i < w - 1 or w == 2: put(a, x + i, y - 1, hi)
def voronoi(n, seed):
    r = np.random.default_rng(seed); m = int(math.sqrt(n)); pts = []
    for i in range(m):
        for j in range(m): pts.append(((i + .5 + r.uniform(-.28, .28) + (.5 if j % 2 else 0)) * G / m, (j + .5 + r.uniform(-.2, .2)) * G / m))
    Y, X = np.mgrid[0:G, 0:G]; D = []
    for px, py in pts:
        dx = np.abs(X - px) % G; dx = np.minimum(dx, G - dx); dy = np.abs(Y - py) % G; dy = np.minimum(dy, G - dy)
        D.append(np.hypot(dx, dy))
    D = np.array(D); o = np.sort(D, 0); return D.argmin(0), o[1] - o[0]
def stones(p, n, seed, gap):
    idx, e = voronoi(n, seed); r = np.random.default_rng(seed); t = r.uniform(.3, .8, n + 9)
    v = t[idx] + (tnoise(G, 1.2, seed) - .5) * .35
    hl = (e > 1.6) & (np.roll(e, 2, 0) <= 1.6); v = np.where(hl, v + .3, v)
    a = quant(np.clip(v, 0, .99), p, .3); a[e <= 1.6] = gap; return a
def planks(p, seed, ph=8, gap=hx("3b2618")):
    r = np.random.default_rng(seed); a = np.zeros((G, G, 3))
    for k in range(G // ph):
        g = tnoise(G, .7, seed + k)[:ph]; g = np.repeat(g[:, ::8], 8, 1) * .5 + g * .2 + r.uniform(0, .35)
        a[k*ph:(k+1)*ph] = quant(g, p, .4); a[(k+1)*ph-1] = gap; a[k*ph] = a[k*ph] * 1.1
        j = r.integers(0, G); a[k*ph:(k+1)*ph, j] = gap; put(a, j+2, k*ph+3, gap); put(a, j-2, k*ph+3, gap)
    return a
def waves(a, c, n, seed):
    r = np.random.default_rng(seed)
    for _ in range(n):
        x, y = r.integers(0, G, 2); w = r.integers(4, 11)
        for i in range(w): put(a, x + i, y + (1 if i in (0, w - 1) else 0), c)
def ground():
    T = []
    a = base(pal("173f63 1a466c 1d4d75"), 7, 1, .1); waves(a, hx("2a6189"), 12, 1); T.append(a)            # 0 deep water
    a = base(pal("2b6f92 3079a0 3985a8"), 6, 2, .1); waves(a, hx("69b0c4"), 14, 2); T.append(a)            # 1 shallow water
    a = base(pal("cfb37c d9bf88 e2ca96 e9d4a4"), 5, 3); pebbles(a, 7, hx("bfa574"), hx("f3e6c4"), hx("a98e5f"), 3); T.append(a)  # 2 beach
    a = base(pal("4d7a35 55853a 5e9040 689b47"), 6, 4); tufts(a, 46, pal("7db355 47702f 87bd5c"), 4); T.append(a)  # 3 grass
    a = base(pal("37562c 3f6030 486a35 54703a"), 5, 5); tufts(a, 26, pal("5f8442 2f4b26"), 5)
    r = np.random.default_rng(5)
    for _ in range(50): x, y = r.integers(0, G, 2); c = [hx("8a6334"), hx("6d4f2c"), hx("a0742f")][r.integers(3)]; put(a, x, y, c); put(a, x+1, y, c)
    T.append(a)                                                                                             # 4 forest floor
    a = base(pal("2c6654 337360 3b806a 478d74"), 6, 6); tufts(a, 40, pal("66b595 255a4a 8ad0b0"), 6)
    for _ in range(12): x, y = r.integers(0, G, 2); put(a, x, y, hx("d8f4e6")); put(a, x, y+1, hx("8fd6c0"))
    T.append(a)                                                                                             # 5 elf grass
    a = base(pal("6c6a66 77756f 827f78 8d8a82"), 5, 7, .35); pebbles(a, 22, hx("908d85"), hx("aaa79e"), hx("57554f"), 7); T.append(a)  # 6 mountain
    a = base(pal("84827e 918f8a 9f9d97 adaba4"), 4, 8, .4)
    idx, e = voronoi(16, 8); a[e < 1.0] = hx("6c6a67"); T.append(a)                                         # 7 cliff top
    a = base(pal("d3e0ea dde8f0 e7eff5 f2f7fa"), 7, 9, .15); 
    for _ in range(26): x, y = r.integers(0, G, 2); put(a, x, y, hx("ffffff")); put(a, x, y+1, hx("bccfdf"))
    T.append(a)                                                                                             # 8 snow
    a = base(pal("94c2d8 a2cde0 b2d8e7"), 6, 10, .1); idx, e = voronoi(9, 10); a[e < .7] = hx("dff2f8"); waves(a, hx("d4ecf4"), 8, 10); T.append(a)  # 9 ice
    Y, X = np.mgrid[0:G, 0:G]
    v = .5 + .33 * np.sin((Y + 4 * np.sin(X / G * 2 * math.pi)) / 8 * 2 * math.pi) + (tnoise(G, 2, 11) - .5) * .4
    T.append(quant(np.clip(v, 0, .99), pal("d2a45f dab06a e1bb76 e8c684"), .7))                             # 10 desert
    a = base(pal("3d4028 47492d 515333 5b5b38"), 5, 12, .3); tufts(a, 30, pal("6f7a3c 343a22"), 12); T.append(a)  # 11 swamp mud
    a = base(pal("2c3d2e 33472f 3c5133"), 6, 13, .15); waves(a, hx("56704a"), 9, 13)
    for _ in range(16): x, y = r.integers(0, G, 2); [put(a, x+i, y+j, hx("6f8f3e")) for i in range(3) for j in range(2)]
    T.append(a)                                                                                             # 12 swamp water
    a = base(pal("36322f 3f3a37 494440 544e49"), 5, 14, .35); pebbles(a, 14, hx("5d5650"), hx("6f6760"), hx("282523"), 14); T.append(a)  # 13 ash
    v = tnoise(G, 4, 15); idx, e = voronoi(9, 15); v = np.clip(1 - e / 9 + (v - .5) * .5, 0, .99)
    T.append(quant(v, pal("7a1d0c a52c0d d4480f f0781c fbb03b ffe07a"), .6))                                # 14 lava
    a = base(pal("7d603c 886a43 92744b 9c7e54"), 5, 16, .35); pebbles(a, 16, hx("a58a62"), hx("bca37a"), hx("664c2e"), 16); T.append(a)  # 15 road
    T.append(stones(pal("77736c 86827a 959087 a49f95 b3aea3"), 64, 17, hx("57524b")))                       # 16 cobble
    T.append(planks(pal("7d5836 8a633d 977047 a47c51"), 18))                                                # 17 bridge/dock
    a = base(pal("523620 5c3e26 67472c"), 3, 19, .4)
    for y in range(0, G, 8): a[y:y+2] = hx("3f2917"); a[y+4] = a[y+4] * .6 + np.array(hx("85603d")) * .4
    T.append(a)                                                                                             # 18 field
    T.append(planks(pal("85603a 916a42 9c744a"), 20, 16))                                                   # 19 wood floor
    a = np.zeros((G, G, 3)); t = tnoise(G, 2, 21)
    for j in range(4):
        for i in range(4): a[j*16:j*16+16, i*16:i*16+16] = quant(np.clip(t[j*16:j*16+16, i*16:i*16+16]*.5+((i+j)%2)*.4, 0, .99), pal("7b7c80 888a8e 96989b a3a5a7"), .4)
    a[::16] = hx("5c5d61"); a[:, ::16] = hx("5c5d61"); T.append(a)                                          # 20 stone floor
    T.append(np.full((G, G, 3), hx("2a231d"), float))                                                       # 21 wall footing
    Y, X = np.mgrid[0:G, 0:G]                                                                                # 22 cliff face
    v = .45 + (tnoise(G, 1.5, 23).mean(0)[None] - .5) * 1.5 + (tnoise(G, 1.2, 24) - .5) * .5; col = tnoise(G, .9, 25)[3]
    v = v + (np.repeat(col[::4], 4)[None] - .5) * .6
    T.append(quant(np.clip(v, 0, .99), pal("45433f 54524d 64625c 74716a"), .5))
    a = base(pal("72313a 7e3841 8a4049"), 5, 26, .3); a[::16, ::2] = hx("c9a35a"); a[:, ::16] = hx("9a5159"); T.append(a)  # 23 rug
    cols = 8; rows = math.ceil(len(T) / cols); img = np.zeros((rows * G, cols * G, 3))
    for i, t in enumerate(T): img[i//cols*G:i//cols*G+G, i%cols*G:i%cols*G+G] = t
    Image.fromarray(np.clip(img, 0, 255).astype("uint8")).save(f"{OUT}/ground.png")
    n = np.stack([tnoise(256, 3, 30), tnoise(256, 9, 31), tnoise(256, 24, 32)], -1)
    Image.fromarray((n * 255).astype("uint8")).save(f"{OUT}/noise.png")

# ---------------------------------------------------------------- sprites
class S:
    def __init__(s, w, h, seed=0): s.w, s.h = w, h; s.a = np.zeros((h, w, 4), float); s.r = np.random.default_rng(seed); s.sh = None
    def px(s, x, y, c, al=255):
        x, y = int(x), int(y)
        if 0 <= x < s.w and 0 <= y < s.h: s.a[y, x] = (*c[:3], al)
    def rect(s, x, y, w, h, c):
        for j in range(int(h)):
            for i in range(int(w)): s.px(x + i, y + j, c)
    def box(s, x, y, w, h, p):
        """bevelled box: p = dark..light"""
        s.rect(x, y, w, h, p[1]); s.rect(x, y, w, 1, p[-1]); s.rect(x, y, 1, h, p[-1]); s.rect(x, y + h - 1, w, 1, p[0]); s.rect(x + w - 1, y, 1, h, p[0])
    def grain(s, x, y, w, h, c, n, vert=False):
        for _ in range(n):
            i, j = s.r.integers(0, w), s.r.integers(0, h); l = s.r.integers(2, 6)
            for k in range(l):
                a, b = (i, j + k) if vert else (i + k, j)
                if a < w and b < h: s.px(x + a, y + b, c)
    def ball(s, cx, cy, rx, ry, p, rough=.18, amb=0.):
        Y, X = np.mgrid[0:s.h, 0:s.w]; nx, ny = (X + .5 - cx) / rx, (Y + .5 - cy) / ry
        d = np.hypot(nx, ny); nz = np.sqrt(np.clip(1 - d * d, 0, 1))
        n = s.r.uniform(-1, 1, (s.h, s.w)); n2 = (n + np.roll(n, 1, 0) + np.roll(n, 1, 1)) / 2
        m = d + n2 * rough * .6 < 1
        v = .48 + .5 * (-.45 * nx - .65 * ny + .35 * nz) - .12 + amb + n * .09
        c = quant(np.clip(v, 0, .99), p, .5)
        s.a[m, :3] = c[m]; s.a[m, 3] = 255
    def crown(s, cx, cy, rx, ry, p, n=26, r=(7, 11), rough=.3):
        pts = []
        for _ in range(n):
            t = s.r.uniform(0, 2 * math.pi); q = math.sqrt(s.r.uniform(0, 1)) * .82
            pts.append((cx + math.cos(t) * q * rx, cy + math.sin(t) * q * ry))
        pts.sort(key=lambda q: -q[1])                       # low clumps first, sunlit top clumps last
        for x, y in pts:
            k = s.r.uniform(*r); s.ball(x, y, k, k * .85, p, rough, amb=-(y - cy) / ry * .2 - (x - cx) / rx * .08)
    def trunk(s, x, y0, y1, w, p, flare=3):
        for y in range(int(y0), int(y1)):
            t = max(0, 1 - (y1 - y) / 7); ww = w + 2 * flare * t * t
            for i in range(int(ww)):
                u = i / max(1, ww - 1); k = int(np.clip((1 - u) * len(p) + s.r.uniform(-.6, .4), 0, len(p) - 1)); s.px(x - ww / 2 + i, y, p[k])
    def line(s, x0, y0, x1, y1, c, w=1):
        n = int(max(abs(x1 - x0), abs(y1 - y0), 1))
        for i in range(n + 1): s.rect(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), w, w, c)
    def outline(s, k=.38):
        m = s.a[..., 3] > 0; P = np.pad(m, 1); A = np.pad(s.a[..., :3], ((1, 1), (1, 1), (0, 0)))
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            q = np.roll(P, (dy, dx), (0, 1))[1:-1, 1:-1] & ~m & (s.a[..., 3] == 0)
            s.a[q, :3] = np.roll(A, (dy, dx), (0, 1))[1:-1, 1:-1][q] * k; s.a[q, 3] = 255
        return s
    def shadow(s, rx, ry=None, cy=None, cx=None):
        ry = ry or rx * .4; cx = s.w / 2 if cx is None else cx; cy = s.h - ry - 1 if cy is None else cy; Y, X = np.mgrid[0:s.h, 0:s.w]
        m = (((X + .5 - cx - 1) / rx) ** 2 + ((Y + .5 - cy) / ry) ** 2 < 1) & (s.a[..., 3] == 0); s.a[m] = (12, 16, 24, 80); return s
BARK = pal("3a2817 4f3820 66492b 7d5c38"); WOOD = pal("4a3220 6b4a2d 86603b a47b50"); STONE = pal("4f4e4c 6b6a66 86847e a3a19a"); IRON = pal("25272b 3b3e44 555960 7d828a")
O = {}
def add(n, s, out=True): O[n] = s.outline() if out else s; return O[n]
def leafy(n, w, h, p, crown, tr=7, bark=BARK, seed=1, num=30, r=(7, 11), sh=None):
    s = S(w, h, seed); cx, cy, rx, ry = crown; s.trunk(w / 2, cy, h - 5, tr, bark); s.crown(cx, cy, rx, ry, p, num, r); add(n, s).shadow(sh or rx * .75, cy=h - 7); return s
def conifer(n, w, h, p, seed, snow=None, tiers=5):
    s = S(w, h, seed); s.trunk(w / 2, h - 22, h - 5, 6, BARK, 2); top = 3; bot = h - 14
    for k in range(tiers):                                   # tiers from bottom to top
        t = tiers - 1 - k; y1 = top + (bot - top) * (t + 1) / tiers; y0 = max(top, y1 - (bot - top) / tiers * 1.75); hw = 5 + (w / 2 - 7) * (t + 1) / tiers
        for y in range(int(y0), int(y1) + 1):
            u = (y - y0) / (y1 - y0); ww = hw * u
            for x in range(int(w / 2 - ww), int(w / 2 + ww) + 1):
                if y > y1 - 3 and (x * 7 + k * 3) % 5 < (y - y1 + 3): continue
                v = .75 - .55 * (x - w / 2 + ww) / (2 * ww + 1) - .3 * u + s.r.uniform(-.16, .16) + .12
                c = p[int(np.clip(v * len(p), 0, len(p) - 1))]
                if snow and u < .55 + .2 * math.sin(x * 1.3) and s.r.random() > .12: c = snow[int(np.clip(v * 3 + .8, 0, 2))]
                s.px(x, y, c)
    add(n, s).shadow(w * .36, cy=h - 7)
def rock(n, w, h, p, seed, lumps=3, snow=None):
    s = S(w, h, seed)
    for i in range(lumps):
        rx = w * s.r.uniform(.26, .36); ry = h * s.r.uniform(.28, .38); s.ball(w * s.r.uniform(.36, .64), h - ry - 4 - (lumps - i - 1) * h * .045, rx, ry, p, .12)
    for _ in range(w // 8): x, y = s.r.integers(w//4, 3*w//4), s.r.integers(h//3, h-6); [s.px(x+k, y+k*(1 if _%2 else -1), p[0]) for k in range(4) if 0<=y+k<h and s.a[min(h-1,y+k), min(w-1,x+k), 3]]
    if snow:
        for x in range(w):
            col = np.nonzero(s.a[:, x, 3])[0]
            if len(col): [s.px(x, col[0] + k, snow) for k in range(int(3 + s.r.integers(0, 3)))]
    add(n, s).shadow(w * .44, cy=h - w * .16 - 1)
def sprites():
    GR = pal("1f4422 2c5a2a 3c7332 52903e 74b04f"); 
    leafy("oak", 84, 96, GR, (42, 38, 36, 32), 10, seed=1, num=42, r=(8, 12))
    leafy("oak2", 72, 84, pal("2a4a1f 3a6126 4f7a2e 6b9639 91b64c"), (36, 34, 30, 28), 9, seed=2, num=36)
    leafy("maple", 76, 92, pal("6b2314 96351a bf5320 dd7b2d f0a848"), (38, 36, 32, 30), 9, seed=3, num=38)
    b = leafy("birch", 56, 92, pal("3f6a2a 568535 72a143 93bb56 bcd673"), (28, 33, 22, 30), 6, pal("8f8d86 c4c2b8 dddbd1 f0eee6"), 4, 30, (6, 9))
    for y in range(58, 84, 5): b.rect(25 + y % 3, y, 3, 1, hx("3c3a36"))
    s = S(92, 96, 5); s.trunk(46, 30, 91, 10, BARK); P = pal("31522b 456d33 5c883e 7aa44e 9bbf66"); s.crown(46, 30, 36, 24, P, 34)
    for _ in range(75):
        x = s.r.integers(8, 84); y = 30 + 18 * math.sqrt(max(0, 1 - ((x - 46) / 42) ** 2)) - 6
        for k in range(s.r.integers(10, 34)): s.px(x + math.sin(k / 5 + x) * .9, y + k, P[min(4, max(0, 3 - k // 10 + int(s.r.integers(0, 2))))])
    add("willow", s).shadow(30, cy=89)
    s = leafy("silverwood", 92, 124, pal("1d5560 2a7a7c 43a095 74c7ae b6ead0"), (46, 44, 40, 38), 11, pal("7e8a99 a7b2bf c8d2da e6edf0"), 6, 50, (8, 13))
    for _ in range(16): x, y = s.r.integers(14, 78), s.r.integers(16, 74); s.px(x, y, hx("fdf7c8")); s.px(x+1, y, hx("f3e48f"))
    conifer("pine", 60, 100, pal("16352c 1f4636 2a5a41 3a714d 52895c"), 7); conifer("snowpine", 60, 100, pal("17363a 204a4c 2c5f5d 3e7672"), 8, pal("b7cddd dbe8f1 f6fafc"))
    s = S(76, 92, 9)
    for y in range(26, 87): k = (86 - y) / 60; x = 40 - 9 * math.sin(k * 1.6); [s.px(x + i, y, pal("5a4023 7b5a33 9b7644 b8935a")[3 - min(3, int(i / 1.6))] if y % 5 else hx("4a331b")) for i in range(6)]
    P = pal("2d5a24 41782d 5b9638 82b64b")
    for ang, L in ((-170, 30), (-140, 30), (-100, 20), (-60, 26), (-25, 32), (10, 28), (165, 27)):
        for k in range(L):
            t = k / L; x = 33 + math.cos(math.radians(ang)) * k; y = 24 + math.sin(math.radians(ang)) * k * .6 + t * t * 20
            for q in range(-1, 2 + int(6 * math.sin(math.pi * min(1, t + .15)))): s.px(x, y + q, P[3 if q < 1 else 2 if q < 3 else 1]) if (k + q) % 4 or q < 2 else None
    s.ball(31, 28, 3, 3, pal("4a2f18 6e4825 8f6233")); s.ball(36, 29, 3, 3, pal("4a2f18 6e4825 8f6233")); add("palm", s).shadow(16, cy=85)
    s = S(44, 60, 10); P = pal("24502f 33693a 478447 66a058"); 
    def pill(x, y0, y1, w): [s.px(x + i, y, P[3 - min(3, int(i / w * 4))] if (i % 4) else P[0]) for y in range(y0, y1) for i in range(w) if not (y < y0 + 2 and i in (0, w - 1))]
    pill(17, 6, 56, 10); pill(5, 20, 36, 7); s.rect(5, 33, 13, 5, P[1]); pill(32, 14, 32, 7); s.rect(26, 29, 12, 5, P[1]); s.rect(20, 3, 4, 3, hx("e06a8a")); add("cactus", s).shadow(13, cy=54)
    def bare(n, p, seed, glow=None):
        s = S(64, 84, seed); s.trunk(32, 38, 79, 8, p)
        def br(x, y, a, L, w):
            x1, y1 = x + math.cos(a) * L, y + math.sin(a) * L; s.line(x, y, x1, y1, p[2 if w > 1 else 1], w)
            if L > 6: br(x1, y1, a + s.r.uniform(.25, .7), L * .68, max(1, w - 1)); br(x1, y1, a - s.r.uniform(.25, .7), L * .68, max(1, w - 1))
        br(31, 42, -1.57, 15, 4); br(30, 48, -2.5, 15, 3); br(32, 46, -.7, 15, 3)
        if glow: [s.px(28 + s.r.integers(0, 8), s.r.integers(44, 78), glow) for _ in range(14)]
        add(n, s).shadow(15, cy=77)
    bare("deadtree", pal("40382c 5a5040 766a55 8f826a"), 11); bare("charred", pal("161414 262221 37312f 4a4340"), 12, hx("f07a24"))
    s = S(88, 92, 13); 
    for dx in (-22, -14, -6, 5, 13, 21): s.line(44, 46, 44 + dx, 86, BARK[abs(dx) % 3], 3)
    s.crown(44, 32, 38, 24, pal("1f3a26 2c4e2e 3d6337 557a42 73924f"), 40); 
    for _ in range(22): x = s.r.integers(12, 76); y = s.r.integers(44, 54); [s.px(x, y + k, hx("6f8a55") if k % 3 else hx("4c6340")) for k in range(s.r.integers(6, 20))]
    add("mangrove", s).shadow(28, cy=84)
    # small plants
    def bush(n, p, seed, berry=None):
        s = S(36, 30, seed); s.crown(18, 16, 13, 9, p, 14, (4, 7)); 
        if berry: [(s.rect(x, y, 2, 2, hx(berry)), s.px(x, y, (255, 225, 215))) for x, y in zip(s.r.integers(7, 28, 10), s.r.integers(8, 23, 10))]
        add(n, s).shadow(14, 5, cy=24)
    bush("bush", GR, 20); bush("berrybush", pal("274d27 356432 48803d 629a4b"), 21, "c8283c"); bush("elfbush", pal("1e5a58 2c7770 459a88 7cc4a4"), 22, "e9d8ff"); bush("snowbush", pal("5b7c86 8eaab5 c4d7e2 f3f8fb"), 23, "b8344a"); bush("scrub", pal("6a6132 857a3e a3964f bdb06a"), 24)
    def flower(n, c, seed, k=6):
        s = S(28, 20, seed)
        for _ in range(k):
            x, y = s.r.integers(4, 24), s.r.integers(6, 13); s.line(x, y, x, y + 5, hx("3f7030")); s.px(x + 1, y + 4, hx("5a9440")); q = hx(c[s.r.integers(len(c))])
            for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)): s.px(x + dx, y + dy, q)
            s.px(x, y, hx("ffe27a"))
        O[n] = s
    flower("flowers_red", ["d8413c", "e8695a"], 30); flower("flowers_blue", ["5a78e0", "86a2f2"], 31); flower("flowers_white", ["f4f4ee", "e6dcf2"], 32); flower("flowers_elf", ["c79af2", "a5f0e4"], 33, 8); flower("frostbloom", ["a9e4ff", "dff6ff"], 34, 4)
    def grass(n, p, seed, hgt=(7, 14), k=16):
        s = S(28, 22, seed)
        for _ in range(k):
            x = s.r.integers(5, 23); L = s.r.integers(*hgt); b = s.r.uniform(-.35, .35); [s.px(x + b * j * j / 9, 20 - j, p[min(len(p) - 1, j * len(p) // L)]) for j in range(L)]
        O[n] = s; return s
    grass("tallgrass", pal("3f6a2e 5b8b3c 7fae52"), 40); grass("fern", pal("234a28 346a36 4f8d48"), 41, (5, 11), 22); grass("drygrass", pal("8a7338 ab9350 ccb572"), 42, (5, 11)); grass("ashgrass", pal("2b2725 4b423d 6b5d54"), 43, (4, 9), 10)
    s = grass("reeds", pal("46592f 64793a 8b9a50"), 44, (11, 20), 14); [s.rect(x, y, 2, 5, hx("6a4526")) for x, y in ((8, 3), (15, 1), (20, 5))]
    grass("wheat", pal("8f7430 c2a044 e6c862"), 45, (11, 20), 30)
    s = S(30, 24, 46); s.crown(15, 14, 9, 7, pal("3f7a46 5b9c58 86bf78 b6dd9c"), 9, (3, 5)); add("cabbage", s).shadow(11, 4)
    s = S(24, 20, 47)
    for x, y, r in ((8, 9, 5), (16, 12, 4)): s.rect(x - 1, y, 3, 7, hx("e8dcc4")); s.ball(x, y, r, r * .7, pal("8f2320 b8322b d9534a")); s.px(x - 2, y - 1, (255, 240, 230)); s.px(x + 1, y, (255, 240, 230))
    add("mushroom", s).shadow(9, 3)
    s = S(30, 30, 48)
    for x, y, r in ((10, 13, 7), (21, 18, 5)): s.rect(x - 1, y, 3, 11, hx("b7c7c2")); s.ball(x, y, r, r * .6, pal("27658a 3a93b5 6fd0dc")); s.px(x - 2, y, (220, 255, 250)); s.px(x + 2, y - 1, (220, 255, 250))
    add("glowcap", s).shadow(11, 3)
    s = S(30, 18, 49); s.ball(11, 9, 8, 4.5, pal("2f5f33 447c3e 5d9a4c"), .05); s.ball(22, 12, 5, 3, pal("2f5f33 447c3e 5d9a4c"), .05); s.rect(10, 5, 3, 3, hx("f2c8dc")); O["lilypad"] = s
    rock("rock", 30, 22, STONE, 50, 2); rock("boulder", 48, 42, STONE, 51, 4); rock("snowrock", 44, 36, STONE, 52, 3, hx("f4f8fb")); rock("sandstone", 48, 44, pal("8a5a33 ab7644 c8945a deb27a"), 53, 4); rock("ashrock", 44, 40, pal("1c1a1a 2e2a29 423c3a 5a524e"), 54, 4)
    def crystal(n, p, seed):
        s = S(36, 44, seed)
        for x, w, t in ((9, 7, 20), (24, 7, 15), (16, 9, 4)):
            for y in range(t, 38):
                ww = min(w, (y - t) * 1.1 + 1); [s.px(x + i - ww / 2, y, p[3 if i < ww * .3 else 2 if i < ww * .6 else 1]) for i in range(int(ww))]
        add(n, s).shadow(14, 5)
    crystal("icecrystal", pal("3f7fa8 64a8cc 98d2ea e6fbff"), 55); crystal("obsidian", pal("120e1a 241c33 3c2f55 7f6ba8"), 56)
    s = S(36, 24, 57); B = pal("a59a80 cfc5a8 ece5cf"); s.ball(9, 13, 6, 5, B, .05); s.rect(6, 13, 2, 2, hx("2b2620")); s.rect(10, 13, 2, 2, hx("2b2620")); [s.line(18 + i * 5, 8, 20 + i * 5, 18, B[1], 2) for i in range(3)]; s.line(16, 13, 32, 13, B[2], 2); add("bones", s).shadow(15, 4)
    s = S(30, 24, 58); s.box(7, 8, 16, 12, BARK); s.ball(15, 8, 8, 4, pal("8f6b40 b08a58 cfa976"), .03); s.ball(15, 8, 4, 2, pal("7d5c38 9a7648"), .03); add("stump", s).shadow(12, 4)
    s = S(30, 24, 59); s.ball(15, 14, 11, 7, pal("1c1a1a 332c2a 4a3f3b")); s.ball(15, 12, 6, 3, pal("a52c0d f0781c ffe07a"), .1); add("vent", s)
    # town & structures
    s = S(32, 34, 60); [(s.box(x, 9, 5, 21, WOOD)) for x in (3, 24)]; [s.box(0, y, 32, 4, WOOD) for y in (13, 21)]; add("fence", s).shadow(15, 3, cy=30)
    s = S(12, 50, 61); s.h; s.box(3, 8, 6, 38, WOOD); add("fencev", s)
    s = S(28, 72, 62); s.box(12, 18, 4, 48, IRON); s.box(9, 62, 10, 6, IRON); s.box(8, 5, 12, 14, IRON); s.rect(10, 8, 8, 9, hx("ffd978")); s.rect(12, 10, 4, 5, hx("fff6cf")); s.rect(10, 2, 8, 3, IRON[1]); add("lamp", s).shadow(9, 3)
    s = S(36, 44, 63); s.box(16, 14, 4, 26, WOOD); s.box(4, 6, 28, 14, WOOD); [s.rect(8, y, 20, 1, hx("3b2618")) for y in (10, 13, 16)]; add("sign", s).shadow(9, 3)
    s = S(48, 60, 64); s.box(6, 34, 36, 20, STONE); [s.rect(6, y, 36, 1, STONE[0]) for y in (40, 47)]; [s.rect(x, 34 + (x % 2) * 7, 1, 7, STONE[0]) for x in (13, 20, 27, 34)]; s.ball(24, 35, 17, 6, STONE, .02); s.ball(24, 35, 13, 4, pal("0f2435 183a52 245473"), .02); s.box(8, 10, 4, 26, WOOD); s.box(36, 10, 4, 26, WOOD)
    for y in range(12): s.rect(24 - 8 - y * 1.1, 2 + y, 16 + 2.2 * y, 1, pal("6b2f26 8a4033 a3523f")[y % 3]); 
    s.rect(23, 14, 1, 17, hx("c9b88a")); s.box(21, 26, 6, 6, WOOD); add("well", s).shadow(22, 6)
    s = S(26, 34, 65); s.box(4, 7, 18, 23, WOOD); [s.rect(x, 8, 1, 21, WOOD[0]) for x in (8, 13, 18)]; [s.rect(4, y, 18, 2, IRON[2]) for y in (11, 24)]; s.ball(13, 7, 9, 3.5, WOOD, .02); add("barrel", s).shadow(11, 4)
    s = S(30, 34, 66); s.box(3, 8, 24, 22, WOOD); s.box(3, 4, 24, 6, pal("6b4a2d 97704a b48b5f c9a377")); s.line(5, 12, 24, 27, WOOD[0], 2); s.rect(3, 12, 2, 18, WOOD[3]); add("crate", s).shadow(14, 4)
    for n, c in (("stall_red", "b5372f"), ("stall_blue", "3a62a8")):
        s = S(68, 68, 67); [s.box(x, 20, 4, 42, WOOD) for x in (5, 59)]; s.box(3, 42, 62, 18, WOOD); s.grain(4, 44, 60, 14, WOOD[0], 20)
        for x in range(0, 68):
            k = hx(c) if (x // 8) % 2 else hx("eee6d2"); [s.px(x, y, tuple(int(q * (1.05 - (y - 6) * .016)) for q in k)) for y in range(6, 27 + (2 if x % 8 in (2, 3, 4, 5) else 0))]
        for i in range(9): s.ball(9 + i * 6.2, 41, 3.4, 3, [pal("7a1f1c b5372f e2665a"), pal("8a6a1c c99b2e f0cf63"), pal("3c6a2c 5d9440 8cc060")][i // 3], .05)
        add(n, s).shadow(33, 5)
    s = S(44, 36, 68); s.ball(22, 18, 18, 14, pal("8f7430 b0913c cfb052 e6cd78"), .1); s.ball(22, 18, 10, 8, pal("a5883a c2a348 dcc164"), .1); s.ball(22, 18, 4, 3, pal("7f6628 a5883a"), .1); add("hay", s).shadow(18, 5)
    s = S(36, 64, 69); P = pal("4d5550 69726b 87908a a6afa8")
    for y in range(4, 58): ww = 20 + y * .1 - max(0, 9 - y) * 2; [s.px(18 - ww / 2 + i, y, P[int(np.clip((1 - i / ww) * 4 + s.r.uniform(-.5, .5), 0, 3))]) for i in range(int(ww))]
    for y in (18, 27, 36): s.line(14, y, 21, y + 4, hx("7ff0dc"), 2)
    add("standingstone", s).shadow(16, 5)
    for n, t in (("pillar", 6), ("pillar_broken", 34)):
        s = S(32, 72, 70 + t); M = pal("7f7a6c a09a88 bfb9a5 dcd6c2"); [s.rect(8 + i, t + (s.r.integers(0, 7) if t > 9 else 0), 1, 58 - t, M[3 - min(3, i // 4)] if i % 4 else M[0]) for i in range(16)]; s.box(4, 60, 24, 7, M)
        if t < 9: s.box(4, 2, 24, 7, M)
        add(n, s).shadow(14, 4)
    s = S(40, 48, 72); M = pal("6e6a5f 8b8676 a8a28f c2bca8")
    for j in range(5):
        for i in range(4):
            if j > 1 or s.r.random() > .5: s.box(i * 10 + (5 if j % 2 else 0) - 2, 6 + j * 8, 10, 8, [M, [tuple(int(v * .9) for v in c) for c in M]][s.r.integers(2)])
    for _ in range(18): s.ball(s.r.integers(2, 38), s.r.integers(28, 44), 2, 2, pal("3c5a2c 557a3a"), .3)
    add("ruinwall", s).shadow(19, 4)
    s = S(96, 84, 73); s.ball(48, 48, 44, 40, STONE, .08); s.rect(0, 78, 96, 6, (0, 0, 0)); s.a[78:] = 0; s.ball(48, 62, 18, 26, pal("050505 0b0a0a 120f0e"), .02); s.a[79:] = 0; s.box(27, 36, 6, 42, WOOD); s.box(63, 36, 6, 42, WOOD); s.box(23, 31, 50, 7, WOOD); add("mine", s)
    s = S(80, 64, 74); P = pal("8a7348 a88f5e c4ab78 dcc693")
    for y in range(4, 56): ww = (y - 2) * 1.35; [s.px(40 - ww / 2 + i, y, P[int(np.clip(3.4 - 2.4 * i / ww + s.r.uniform(-.3, .3), 0, 3))]) for i in range(int(ww))]
    for y in range(22, 56): ww = (y - 20) * .5; s.rect(40 - ww / 2, y, ww, 1, hx("2b2117"))
    add("tent", s).shadow(36, 5)
    s = S(36, 36, 75); [s.ball(18 + math.cos(a) * 12, 25 + math.sin(a) * 6, 4, 3, STONE) for a in np.arange(0, 6.3, .8)]; s.line(10, 27, 26, 21, BARK[2], 3); s.line(10, 21, 26, 27, BARK[1], 3)
    for r, c in ((7, "d4480f"), (5, "f0781c"), (3, "ffd25a")): s.ball(18, 20 - r * .3, r * .8, r * 1.5, [hx(c)] * 2, .25)
    add("campfire", s)
    s = S(96, 96, 76); s.ball(48, 68, 44, 22, STONE, .02); s.ball(48, 65, 38, 17, pal("1f5a80 2b7ba5 4fa3c6"), .02); s.ball(48, 60, 9, 5, STONE, .02); s.box(44, 26, 8, 36, STONE); s.ball(48, 42, 17, 6, STONE, .02); s.ball(48, 40, 13, 4, pal("2b7ba5 4fa3c6 8fd0e4"), .02); s.box(45, 20, 6, 20, STONE); s.ball(48, 18, 6, 6, pal("8f7430 c2a044 f0d070"), .02)
    for a in (-1, 1): [s.rect(48 + a * (3 + k * .55), 20 + k * k / 20, 2, 2, hx("c4ecf7")) for k in range(20)]; [s.rect(48 + a * (16 + k * .3), 43 + k, 1, 1, hx("c4ecf7")) for k in range(20)]
    add("fountain", s).shadow(46, 22, cy=71)
    s = S(44, 28, 77); s.box(3, 10, 38, 7, WOOD); s.box(5, 17, 4, 7, WOOD); s.box(35, 17, 4, 7, WOOD); s.box(3, 4, 38, 5, WOOD); add("bench", s).shadow(20, 3)
    s = S(72, 44, 78); s.ball(36, 22, 33, 15, WOOD, .02); s.ball(36, 20, 28, 10, pal("33210f 46301a 5b4024"), .02); [s.box(x, 11, 5, 18, WOOD) for x in (22, 44)]; add("boat", s)
    s = S(28, 36, 79); s.box(5, 10, 18, 22, STONE); s.ball(14, 11, 9, 8, STONE, .02); s.rect(13, 12, 2, 10, STONE[0]); s.rect(10, 15, 8, 2, STONE[0]); add("grave", s).shadow(12, 4)
    # furniture
    s = S(32, 54, 80); s.box(2, 4, 28, 12, WOOD); s.rect(3, 14, 26, 34, hx("e9e2d0")); s.box(6, 15, 20, 9, pal("bdb6a4 f6f1e4 fffdf6")); s.box(3, 26, 26, 22, pal("6b2530 93364a a84a5c c0677a")); s.box(2, 46, 28, 6, WOOD); add("bed", s)
    s = S(48, 38, 81); s.box(4, 20, 5, 15, WOOD); s.box(39, 20, 5, 15, WOOD); s.box(1, 6, 46, 20, WOOD); s.grain(3, 8, 40, 14, WOOD[0], 14); s.ball(15, 14, 5, 3, pal("a59a80 cfc5a8 ece5cf"), .02); s.box(29, 8, 6, 8, pal("7d4a20 a8672e c98a4a")); add("table", s)
    s = S(20, 32, 82); s.box(3, 3, 14, 14, WOOD); s.box(2, 16, 16, 6, WOOD); s.box(3, 22, 3, 7, WOOD); s.box(14, 22, 3, 7, WOOD); add("chair", s)
    s = S(32, 38, 83); s.box(0, 6, 32, 11, pal("6b4a2d a47b50 b98f61 d0a878")); s.box(0, 17, 32, 18, WOOD); s.rect(15, 18, 1, 16, WOOD[0]); add("counter", s, False)
    s = S(34, 60, 84); s.box(1, 2, 32, 54, WOOD)
    for j in range(3): 
        s.rect(4, 6 + j * 16, 26, 13, hx("2a1b0f")); x = 4
        while x < 29: w = s.r.integers(2, 4); k = s.r.integers(8, 12); s.rect(x, 19 + j * 16 - k, min(w, 30 - x), k, pal("8a3030 35608a 4a7a40 a08030 6b4480 b0a080")[s.r.integers(6)]); x += w
    add("bookshelf", s)
    s = S(34, 34, 85); s.box(9, 20, 16, 10, WOOD); s.box(13, 14, 8, 7, IRON); s.box(4, 8, 26, 7, IRON); s.rect(1, 9, 4, 3, IRON[2]); add("anvil", s).shadow(13, 4)
    s = S(62, 74, 86); s.box(2, 24, 58, 46, STONE); s.box(14, 2, 34, 24, STONE); [s.rect(2, y, 58, 1, STONE[0]) for y in range(32, 70, 8)]; [s.rect(4 + (y // 8 % 2) * 6 + i * 12, y, 1, 8, STONE[0]) for y in range(24, 66, 8) for i in range(5)]
    s.ball(31, 52, 17, 14, pal("120c0a 1c1210"), .02); s.ball(31, 58, 13, 7, pal("a52c0d f0781c ffe07a"), .2); s.rect(10, 66, 42, 4, STONE[1]); add("forge", s)
    s = S(46, 66, 87); s.box(2, 20, 42, 42, STONE); s.box(10, 1, 26, 20, STONE); s.box(0, 18, 46, 5, WOOD); s.rect(10, 32, 26, 26, hx("140d0a")); s.ball(23, 52, 9, 7, pal("a52c0d f0781c ffe07a"), .25); s.box(11, 55, 24, 4, BARK); add("hearth", s)
    s = S(30, 36, 88); s.box(3, 10, 24, 22, WOOD); s.ball(15, 11, 12, 6, WOOD, .02); [s.rect(x, 8, 2, 23, hx("c9a23c")) for x in (6, 22)]; s.rect(13, 17, 5, 6, hx("e8c55a")); add("chest", s).shadow(13, 4)
    # walls: 32 wide, 64 tall, and the 'cut away' stub shown when you are inside
    def wall(st):
        s = S(32, 64, 90)
        if st == "timber":
            s.a[:, :, :3] = quant(tnoise(64, 2, 91)[:, :32] * .5 + .3, pal("c0b08c cfc09c dccfae e6dbbd"), .5); s.a[..., 3] = 255; T_ = pal("3a2616 50361f 654628"); [s.box(0, y, 32, 5, T_) for y in (0, 30)]; s.box(0, 0, 4, 64, T_); s.box(28, 0, 4, 64, T_); s.box(0, 52, 32, 12, STONE); [s.rect(x, 53, 1, 10, STONE[0]) for x in (9, 20)]
        elif st == "stone":
            for j in range(8):
                for i in range(-1, 3): k = s.r.uniform(.88, 1.08); s.box(i * 14 + (7 if j % 2 else 0), j * 8, 14, 8, [tuple(int(min(255, v * k)) for v in c) for c in pal("5f605f 7e7f7c 90918d a7a8a2")])
        else:
            for j in range(8): s.box(0, j * 8, 32, 8, pal("4a3220 7a5836 8a6540 a27c52")); s.grain(0, j * 8 + 2, 32, 4, WOOD[1], 5)
        return s
    for st in ("timber", "stone", "log"):
        add(f"wall_{st}", wall(st), False); s = wall(st); s.box(7, 12, 18, 24, pal("3a2616 50361f 654628")); s.rect(9, 14, 14, 20, hx("e8b95a")); s.rect(9, 14, 14, 8, hx("f6d888")); s.rect(15, 14, 2, 20, hx("50361f")); s.rect(9, 23, 14, 2, hx("50361f")); s.box(5, 36, 22, 4, WOOD); [s.ball(8 + i * 5, 35, 2.4, 2, pal(c), .1) for i, c in enumerate(("8f2320 d9534a", "3c6a2c 5d9440", "c9a23c f0d070", "3c6a2c 5d9440"))]; add(f"window_{st}", s, False)
        s = wall(st); s.box(3, 12, 26, 52, pal("3a2616 50361f 654628")); s.rect(6, 15, 20, 49, hx("1a120c")); s.rect(6, 15, 5, 49, hx("6b4a2d")); s.rect(10, 15, 1, 49, hx("3b2618")); add(f"door_{st}", s, False)
        s = wall(st); s.a[:50] = 0; s.rect(0, 50, 32, 4, tuple(int(c * .55) for c in hx("a08060"))); add(f"stub_{st}", s, False)
    s = S(20, 34, 95); s.box(3, 4, 14, 28, pal("6a3a2c 8a4f3c 9c5f4a b0745c")); [s.rect(3, y, 14, 1, hx("5a3024")) for y in range(8, 32, 5)]; s.box(1, 2, 18, 5, STONE); add("chimney", s, False)
    def board(n, draw):
        s = S(26, 28, 96); s.rect(1, 2, 24, 2, IRON[1]); s.rect(5, 4, 1, 4, IRON[2]); s.rect(20, 4, 1, 4, IRON[2]); s.box(2, 8, 22, 17, WOOD); draw(s); add(n, s)
    Y_ = hx("f0d070"); W_ = hx("e6e6e0")
    board("icon_smith", lambda s: (s.rect(7, 12, 12, 4, W_), s.rect(10, 16, 5, 3, W_), s.rect(8, 19, 9, 3, W_)))
    board("icon_inn", lambda s: (s.rect(8, 12, 8, 10, Y_), s.rect(8, 11, 8, 2, W_), s.rect(16, 14, 3, 1, Y_), s.rect(18, 14, 1, 5, Y_), s.rect(16, 18, 3, 1, Y_)))
    board("icon_bank", lambda s: (s.ball(13, 16, 6, 6, pal("a8842c d8b040 f6e08a"), .01), s.rect(12, 13, 2, 7, hx("8a6a1c"))))
    board("icon_store", lambda s: (s.ball(13, 18, 6, 5, pal("7a5836 a88458 c9a678"), .02), s.rect(11, 11, 5, 3, hx("c9a678"))))
    board("icon_bow", lambda s: ([s.rect(9 + 7 * math.sin(k / 11 * 3.14), 11 + k, 1, 1, Y_) for k in range(12)], s.rect(9, 11, 1, 12, W_), s.rect(6, 16, 13, 1, W_)))
    board("icon_hide", lambda s: (s.rect(8, 12, 11, 10, hx("c08a50")), s.rect(6, 12, 3, 3, hx("c08a50")), s.rect(18, 12, 3, 3, hx("c08a50")), s.rect(6, 20, 3, 2, hx("c08a50")), s.rect(18, 20, 3, 2, hx("c08a50"))))
    board("icon_herb", lambda s: (s.rect(12, 12, 1, 10, hx("8cc060")), s.ball(9, 15, 3, 2, pal("5d9440 8cc060"), .01), s.ball(16, 14, 3, 2, pal("5d9440 8cc060"), .01), s.ball(16, 19, 3, 2, pal("5d9440 8cc060"), .01)))
    board("icon_horse", lambda s: (s.rect(8, 11, 2, 9, W_), s.rect(16, 11, 2, 9, W_), s.rect(9, 20, 8, 2, W_)))
    board("icon_hall", lambda s: (s.rect(7, 20, 12, 2, W_), s.rect(8, 13, 2, 7, W_), s.rect(12, 13, 2, 7, W_), s.rect(16, 13, 2, 7, W_), s.rect(7, 11, 12, 2, W_)))
    # pack
    W = 1024; x = y = rowh = 0; reg = {}; items = sorted(O.items(), key=lambda k: -k[1].h); sheet = np.zeros((1024, W, 4))
    for n, s in items:
        if x + s.w + 2 > W: x = 0; y += rowh + 2; rowh = 0
        sheet[y:y+s.h, x:x+s.w] = s.a; reg[n] = [x, y, s.w, s.h]; x += s.w + 2; rowh = max(rowh, s.h)
    H = y + rowh; assert H < 1024; Image.fromarray(np.clip(sheet[:H], 0, 255).astype("uint8")).save(f"{OUT}/objects.png"); json.dump(reg, open(f"{OUT}/objects.json", "w"), indent=0)
    print(len(reg), "sprites, sheet height", H)
def roofs():
    for n, p in (("red", "5e2a22 7c392c 964a38 ad6048"), ("slate", "333c4a 445062 57667a 6e7f93"), ("thatch", "7a6230 98803f b59b54 cdb56e"), ("green", "29443a 365a4a 47725c 5e8c72")):
        P = pal(p); a = np.zeros((32, 32, 3)); r = np.random.default_rng(5)
        for j in range(4):
            for x in range(-1, 5):
                t = r.uniform(.3, .7) if x not in (-1, 4) else .5; x0 = x * 8 + (4 if j % 2 else 0)
                for y in range(8):
                    for i in range(8):
                        v = t + .3 * (1 - y / 4) + r.uniform(-.1, .1); c = P[int(np.clip(v * 4, 0, 3))]
                        if y == 7 or i == 7 or (n != "thatch" and y == 6 and i in (0, 6)): c = tuple(int(q * .62) for q in P[0])
                        if n == "thatch": c = P[int(np.clip((r.uniform(0, 1) * .7 + .3 * (1 - y / 7)) * 4, 0, 3))] if y < 7 else P[0]
                        a[j * 8 + y, (x0 + i) % 32] = c
        Image.fromarray(a.astype("uint8")).save(f"{OUT}/roof_{n}.png")
def player():
    """4 rows (down, left, right, up) x 5 columns (stand + 4 walking steps), 32x48 each"""
    SK = pal("a86b48 d09468 e8b488"); HA = pal("3a2412 573819 744e25"); TU = pal("23435e 2f5a7d 3f739a 5a90b5"); PA = pal("3b2e22 55432f 6b563d"); BO = pal("2a1b10 46301d 5f442a"); CL = pal("5a1f22 7c2c2e 96403c"); BE = hx("caa24a")
    sheet = np.zeros((48 * 4, 32 * 5, 4))
    for d in range(4):
        for f in range(5):
            s = S(32, 48, 3); ph = [0, 1, 0, -1, 0][f]; bob = 1 if f in (1, 3) else 0; y = 6 + bob; side = d in (1, 2)
            if side:                                             # drawn facing left, mirrored for right
                s.rect(18, y + 16, 5, 17 - bob, CL[0]); s.rect(20, y + 17, 3, 15, CL[1])
                for k, sh in ((-ph, 0), (ph, 1)):
                    lx = 14 + k * 4; s.rect(lx, y + 27, 4, 9 - bob, PA[sh]); s.rect(lx - 1, 39 - (1 if k > 0 and f else 0), 6, 4, BO[sh])
                s.rect(12, y + 15, 9, 13, TU[1]); s.rect(12, y + 15, 3, 12, TU[2]); s.rect(12, y + 25, 9, 2, BE); s.rect(11, y + 27, 10, 4, TU[0])
                ax = 15 - ph * 3; s.line(16, y + 16, ax, y + 24, TU[3], 4); s.rect(ax, y + 26, 4, 3, SK[1])
                s.rect(11, y + 3, 11, 12, SK[1]); s.rect(11, y + 4, 3, 10, SK[2]); s.rect(10, y + 9, 1, 2, SK[2]); s.rect(12, y + 7, 2, 3, hx("2b2018")); s.rect(11, y, 11, 4, HA[1]); s.rect(16, y + 3, 7, 10, HA[1]); s.rect(20, y + 3, 3, 11, HA[0]); s.rect(12, y, 7, 2, HA[2])
            else:
                up = d == 3
                if not up: s.rect(8, y + 16, 16, 16 - bob, CL[0])
                for k, lx in ((ph, 11), (-ph, 17)):
                    lift = 2 if k > 0 else 0; s.rect(lx, y + 27, 4, 9 - bob - lift, PA[1]); s.rect(lx, y + 27, 1, 9 - bob - lift, PA[2]); s.rect(lx - (1 if lx == 11 else 0), 39 - lift, 5, 4, BO[1]); s.rect(lx, 39 - lift, 2, 1, BO[2])
                s.rect(10, y + 15, 12, 13, TU[1]); s.rect(10, y + 15, 4, 12, TU[2]); s.rect(20, y + 15, 2, 13, TU[0]); s.rect(10, y + 25, 12, 2, BE); s.rect(10, y + 27, 12, 4, TU[0]); s.rect(11, y + 27, 4, 3, TU[1])
                for k, ax in ((-ph, 7), (ph, 22)): s.rect(ax, y + 16, 3, 9 + k, TU[3 if ax == 7 else 0]); s.rect(ax, y + 25 + k, 3, 3, SK[1])
                if up: s.rect(9, y + 15, 14, 17 - bob, CL[1]); s.rect(9, y + 15, 3, 16 - bob, CL[2]); s.rect(15, y + 17, 1, 14, CL[0]); s.rect(20, y + 16, 3, 15 - bob, CL[0])
                else: s.rect(9, y + 14, 14, 3, CL[1]); s.rect(15, y + 15, 2, 2, BE)
                s.rect(10, y + 3, 12, 12, SK[1]); s.rect(10, y + 3, 4, 10, SK[2])
                if up: s.rect(9, y, 14, 14, HA[1]); s.rect(10, y, 6, 4, HA[2]); s.rect(20, y + 3, 3, 11, HA[0]); s.rect(12, y + 5, 1, 8, HA[0]); s.rect(17, y + 4, 1, 9, HA[0])
                else: s.rect(12, y + 7, 2, 3, hx("2b2018")); s.rect(18, y + 7, 2, 3, hx("2b2018")); s.px(12, y + 7, (255, 255, 255)); s.px(18, y + 7, (255, 255, 255)); s.rect(14, y + 12, 4, 1, SK[0]); s.rect(9, y, 14, 4, HA[1]); s.rect(9, y + 3, 2, 8, HA[1]); s.rect(21, y + 3, 2, 8, HA[0]); s.rect(11, y, 7, 2, HA[2]); s.rect(13, y + 4, 4, 1, HA[1])
            s.outline(.3); s.shadow(9, 3, 43, 15.5)
            sheet[d*48:d*48+48, f*32:f*32+32] = s.a[:, ::-1] if d == 2 else s.a
    Image.fromarray(np.clip(sheet, 0, 255).astype("uint8")).save(f"{OUT}/player.png")
if __name__ == "__main__":
    ground(); sprites(); roofs(); player()
