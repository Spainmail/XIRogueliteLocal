# Makes the fonts and skin.png for the windows of the add-on in launcher/addons/roguelite. Needs fonttools, brotli, numpy
# and pillow. The first argument is a folder with the npm packages @fontsource/arimo and @fontsource/zilla-slab,
# unpacked into arimo/package and zilla-slab/package. The second one is the folder of the add-on.
import sys, numpy as np
from PIL import Image
from fontTools.ttLib import TTFont
src, out = sys.argv[1:3]

# The game leaves space between letters, and ImGui can't. So the letters themselves are wider here.
def font(path, name, file, spacing):
    f = TTFont(path); f.flavor = None
    extra = round(f['head'].unitsPerEm * spacing)
    for glyph, (wide, left) in list(f['hmtx'].metrics.items()):
        if wide: f['hmtx'].metrics[glyph] = (wide + extra, left)
    f['hhea'].advanceWidthMax += extra
    for tag in ('GPOS', 'GSUB', 'kern', 'GDEF', 'STAT', 'fvar', 'gvar', 'avar', 'HVAR', 'MVAR'):
        if tag in f: del f[tag]
    for r in f['name'].names:
        if r.nameID in (1, 4, 16): r.string = name
        if r.nameID == 6: r.string = name.replace(' ', '')
    f.save(f'{out}/{file}'); return f
font(f'{src}/arimo/package/files/arimo-latin-600-italic.woff2', 'Roguelite Italic', 'roguelite-italic.ttf', .055)
font(f'{src}/arimo/package/files/arimo-latin-500-normal.woff2', 'Roguelite Plain', 'roguelite-plain.ttf', .06)
font(f'{src}/zilla-slab/package/files/zilla-slab-latin-700-italic.woff2', 'Roguelite Title', 'roguelite-title.ttf', .05)

K = 8
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): return a + (b - a) * t[..., None]
def pill(top, mid, low, cap):
    w, h = 64 * K, 32 * K
    y, x = np.mgrid[0:h, 0:w]; x = (x + .5) / K; y = (y + .5) / K
    def inside(ox, oy, r, cy): # Distance to a pill, negative within
        cx = np.clip(x - ox, 2 + r, 60 - r); return np.hypot(x - ox - cx, y - oy - cy) - r
    c = lambda v: np.array(v, float)
    shadow = np.clip(.5 - inside(2.5, 2.5, 14, 15) * 1.0, 0, 1)
    d = inside(0, 0, 14, 15)
    body = np.clip(.5 - d * 1.5, 0, 1)
    t = (y - 1) / 28
    col = mix(c(top)[None, None], c(mid)[None, None], smooth(0, .45, t)); col = mix(col, c(low)[None, None], smooth(.5, 1, t))
    left = smooth(18, 2, x) * smooth(1.05, .45, t)
    col = mix(col, c(cap)[None, None], left * .85)
    col = mix(col, c(low)[None, None] * .8, smooth(50, 62, x) * .7)
    a = body + shadow * .85 * (1 - body)
    col = col * (body / np.maximum(a, 1e-6))[..., None]
    return np.dstack([col, a * 255])
def tile(mid, high, side, low, alpha):
    n = 32 * K; y, x = np.mgrid[0:n, 0:n]; x = (x + .5) / K; y = (y + .5) / K
    col = np.ones((n, n, 3)) * np.array(mid, float); b = 3.5
    col += ((y - 16) / 16 * -10)[..., None]
    for mask, c in ((y < b, high), (x < b, mid), (32 - y < b, low), (32 - x < b, side)):
        edge = {0: y, 1: x, 2: 32 - y, 3: 32 - x}[[high, mid, low, side].index(c)]
        near = np.minimum.reduce([x, y, 32 - x, 32 - y]); col[mask & (edge <= near)] = c
    return np.dstack([col, np.full((n, n), alpha * 255.)])
A = np.zeros((128 * K, 128 * K, 4))
def put(x, y, p): A[y * K:y * K + p.shape[0], x * K:x * K + p.shape[1]] = p
put(0, 0, pill((118, 126, 166), (132, 137, 192), (46, 46, 72), (158, 152, 252)))
put(0, 32, pill((138, 88, 58), (168, 102, 50), (58, 30, 16), (206, 136, 118)))
put(0, 64, pill((82, 88, 122), (88, 92, 138), (38, 38, 60), (104, 102, 158)))
put(64, 0, tile((140, 135, 186), (166, 161, 208), (192, 187, 228), (104, 97, 160), .88))
put(96, 0, tile((150, 82, 96), (190, 110, 90), (190, 110, 90), (120, 60, 80), .9))
put(64, 32, tile((118, 118, 128), (140, 140, 150), (160, 160, 168), (92, 92, 102), .88))
pre = A.copy(); pre[..., :3] *= A[..., 3:] / 255
s = pre.reshape(128, K, 128, K, 4).mean((1, 3)); s[..., :3] /= np.maximum(s[..., 3:], 1e-6) / 255
Image.fromarray(np.clip(s, 0, 255).round().astype('uint8')).save(f'{out}/skin.png')
