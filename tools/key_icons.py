#!/usr/bin/env python3
"""Magenta-Hintergrund der gerenderten Warenbilder freistellen und als 96×96-Symbole speichern."""
import sys, glob, os
from PIL import Image
src, dst = sys.argv[1], sys.argv[2]
for f in glob.glob(os.path.join(src, '*.png')):
    im = Image.open(f).convert('RGBA')
    px = im.load()
    W, H = im.size
    for y in range(H):
        for x in range(W):
            r, g, b, a = px[x, y]
            m = min(r, b) - g   # wie stark magenta
            if m > 120 and abs(r - b) < 90:
                px[x, y] = (0, 0, 0, 0)
            elif m > 40 and abs(r - b) < 90:   # Kantenpixel: Magenta herausrechnen, halb durchsichtig
                k = (m - 40) / 80.0
                px[x, y] = (int(min(255, max(0, (r - 255 * k) / (1 - k * 0.999)))), g, int(min(255, max(0, (b - 255 * k) / (1 - k * 0.999)))), int(255 * (1 - k)))
    bb = im.getbbox()
    if bb:
        im = im.crop(bb)
    s = max(im.size)
    sq = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    sq.paste(im, ((s - im.size[0]) // 2, (s - im.size[1]) // 2))
    sq = sq.resize((88, 88), Image.LANCZOS)
    out = Image.new('RGBA', (96, 96), (0, 0, 0, 0))
    out.paste(sq, (4, 4))
    out.save(os.path.join(dst, os.path.basename(f)))
