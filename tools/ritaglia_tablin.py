#!/usr/bin/env python3
"""Illustrazioni della II Guida Incontri (C.A.A. Tablin) dalle foto delle pagine del regolamento.

Uso: python3 tools/ritaglia_tablin.py <cartella con p-000.jpg ... estratte con pdfimages -j da Tablin.pdf>
Salva grafica/originale/creature/<id>.webp (poi: tools/ritaglia_sagome.py e --scale, importa_grafica --indice).
"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ritaglia_tecnica as rt

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PAGINE = {24: "duel", 25: "nummos", 26: "fagan", 28: "folii", 29: "alas", 30: "mag", 32: "lucrii", 33: "ecques",
          34: "morions", 35: "storrii", 36: "celtes", 37: "amon", 38: "bork", 39: "koron", 40: "reus",
          41: "kontrol", 42: "afor", 43: "mesos", 44: "edites", 45: "nores", 46: "sures", 48: "nonons",
          49: "balts", 50: "insulae"}


def main(cartella):
    dest = os.path.join(R, "grafica", "originale", "creature")
    for pag, ident in PAGINE.items():
        rgb = np.array(Image.open(os.path.join(cartella, "p-%03d.jpg" % (pag - 1))).convert("RGB"))
        g = rt.pulisci(rgb)
        h, w = g.shape
        zona = g[int(h * 0.035):int(h * 0.6), int(w * 0.07):int(w * 0.95)].copy()
        zh, zw = zona.shape
        zona[:int(zh * 0.16), int(zw * 0.72):] = 255       # riferimento (T/01, A/05...) in alto a destra
        zona[:, :int(zw * 0.03)] = 255                      # bordo della pagina
        # le righe della carta millimetrata sotto i disegni sparivano gia' con la pulizia; via i grigi chiari
        zona = np.where(zona > 200, 255, zona).astype(np.uint8)
        im = Image.fromarray(rt.stringi(zona, 8))
        im.thumbnail((900, 760), Image.LANCZOS)
        im.convert("RGB").save(os.path.join(dest, ident + ".webp"), quality=84)
        print(ident, im.size)


if __name__ == "__main__":
    main(sys.argv[1])
