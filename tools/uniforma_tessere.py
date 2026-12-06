# Uniforma le tessere Kling della planimetria: sfondo bianco -> trasparente, palette comune, 512 px webp
import sys
from PIL import Image, ImageOps, ImageDraw, ImageFilter
import numpy as np

def mappa(lum):
    # palette comune: acciaio scuro -> bronzo -> crema
    pts = [(0, (18, 17, 16)), (70, (58, 50, 40)), (140, (128, 104, 70)), (200, (196, 178, 140)), (255, (240, 232, 210))]
    out = np.zeros(lum.shape + (3,), np.float32)
    for (a, ca), (b, cb) in zip(pts, pts[1:]):
        m = (lum >= a) & (lum <= b)
        t = ((lum - a) / max(1, b - a))[..., None]
        out[m] = (np.array(ca) * (1 - t) + np.array(cb) * t)[m]
    return out

def elabora(src, dst, lato=512, mix=0.65):
    im = Image.open(src).convert("RGBA")
    rgb = im.convert("RGB")
    # sfondo: riempimento dai bordi dei pixel quasi bianchi
    m = Image.new("L", im.size, 0)
    a = np.array(rgb).astype(int)
    ang = np.median(np.concatenate([a[:12, :12].reshape(-1, 3), a[-12:, -12:].reshape(-1, 3)]), axis=0)
    bianco = ((np.abs(a - ang).max(axis=2) < 26)).astype(np.uint8) * 255
    from scipy import ndimage
    lab, _ = ndimage.label(bianco > 0)
    angoli = {lab[0, 0], lab[0, -1], lab[-1, 0], lab[-1, -1]} - {0}
    fondo = np.isin(lab, list(angoli))
    alfa = np.where(fondo, 0, 255).astype(np.uint8)
    alfa = np.array(Image.fromarray(alfa).filter(ImageFilter.MinFilter(5)).filter(ImageFilter.GaussianBlur(1.5)))
    # palette
    f = np.array(rgb).astype(np.float32)
    lum = f @ np.array([0.299, 0.587, 0.114])
    lum = np.clip((lum - lum[~fondo].min()) / (np.percentile(lum[~fondo], 99.5) - lum[~fondo].min() + 1e-3) * 255, 0, 255)
    g = mappa(lum)
    out = g * mix + f * (1 - mix)
    res = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).convert("RGBA")
    res.putalpha(Image.fromarray(alfa))
    bb = res.getbbox()
    res = res.crop(bb).resize((lato, lato), Image.LANCZOS)
    res.save(dst, "WEBP", quality=86)

if __name__ == "__main__":
    for coppia in sys.argv[1:]:
        s, d = coppia.split("=")
        elabora(s, d)
