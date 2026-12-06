#!/usr/bin/env python3
"""Ritaglia le illustrazioni di Silvio Cadelo dalle pagine del volume "Creature" della ristampa.

Uso: python3 tools/ritaglia_creature.py <cartella con p-01.png ... p-40.png> 
Le pagine sono in ordine di riferimento della Guida Incontri (1/1 ... 1/9, 2/1 ... 2/13, 3/1 ... 3/18).
Scrive grafica/originale/creature/<id>.webp: carta resa bianca, tratto nero, bordi tagliati.
"""
import os, sys
import numpy as np
from PIL import Image, ImageOps, ImageFilter


def sfondo_bianco(im):
    """Divide ogni colonna per la luminosita' tipica della carta in quella colonna (a fasce di 90 righe):
    le righe verticali chiare stampate sulla pagina e l'ombra della fotografia spariscono."""
    a = np.asarray(im, dtype=np.float32)
    h, w = a.shape
    passo = 90
    fasce = []
    centri = []
    for y in range(0, h, passo):
        blocco = a[y:y + passo * 2]
        fasce.append(np.percentile(blocco, 80, axis=0))
        centri.append(min(h - 1, y + passo))
    fasce = np.array(fasce)
    bg = np.empty_like(a)
    for x in range(w):
        bg[:, x] = np.interp(np.arange(h), centri, fasce[:, x])
    bg = np.maximum(bg, 60)
    out = np.clip(a / bg * 255.0, 0, 255)
    return Image.fromarray(out.astype(np.uint8))

ORDINE = ["amoeba", "cerberus", "litofagus", "sphaerae", "nubis", "subterranei", "aeriformi", "mimesis", "oz",
          "liana", "bavosus", "radicales", "sevolventes", "gigans", "primitis", "upomedi", "alghidi", "troncidi",
          "ipnotici", "psico", "normo", "secor",
          "elph", "nilbog", "tarils", "skin", "pelasgi", "tulii", "napos", "sipco", "attlers", "cronos",
          "aspis", "scorpio", "manta", "tyrannosaurus", "hydra", "minos", "fera", "anopheles"]
TABELLA = {"amoeba": (0.0, 0.0, 0.62, 0.37), "nilbog": (0.0, 0.0, 0.50, 0.40)}  # tabelle stampate sopra il disegno

src = sys.argv[1]
dest = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "grafica", "originale", "creature")
os.makedirs(dest, exist_ok=True)
for i, ident in enumerate(ORDINE):
    im = Image.open(os.path.join(src, "p-%02d.png" % (i + 1))).convert("L")
    w, h = im.size
    # zona del disegno: sotto il bordo, sopra il nome; a destra in alto c'e' il riferimento (1/1 ecc.)
    im = im.crop((int(w * 0.04), int(h * 0.025), int(w * 0.955), int(h * 0.62)))
    cw, ch = im.size
    # pulizia: la carta grigia e le righe verticali chiare diventano bianche, il tratto resta nero
    im = sfondo_bianco(im)
    lut = [0 if v < 95 else 255 if v > 215 else int((v - 95) * 255 / 120) for v in range(256)]
    im = im.point(lut)
    # copre il riferimento in alto a destra e le eventuali tabelle
    from PIL import ImageDraw
    d = ImageDraw.Draw(im)
    d.rectangle((int(cw * 0.74), 0, cw, int(ch * 0.15)), fill=255)
    if ident in TABELLA:
        x0, y0, x1, y1 = TABELLA[ident]
        d.rectangle((int(cw * x0), int(ch * y0), int(cw * x1), int(ch * y1)), fill=255)
    # taglia il bianco attorno (ignorando puntini isolati)
    mask = ImageOps.invert(im).point(lambda v: 255 if v > 90 else 0).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(9))
    box = mask.getbbox() or (0, 0, cw, ch)
    m = 14
    box = (max(0, box[0] - m), max(0, box[1] - m), min(cw, box[2] + m), min(ch, box[3] + m))
    im = im.crop(box)
    if im.height > 760:
        im = im.resize((int(im.width * 760 / im.height), 760), Image.LANCZOS)
    im.convert("RGB").save(os.path.join(dest, ident + ".webp"), quality=82)
    print(ident, im.size)
