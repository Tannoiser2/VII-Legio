#!/usr/bin/env python3
"""Tavole tecniche dalla scansione della Guida Incontri (parte "00": equipaggiamento della Legio).

Ritaglia i disegni (legionario STAN-203, armi, moduli, impianti, navi, Princeps), pulisce la carta,
salva grafica/originale/tecnica/<id>.webp e le sagome delle navi in grafica/originale/navi/, legge il
testo con l'OCR e scrive dati/tecnica.json per la Guida Incontri.

Uso: python3 tools/ritaglia_tecnica.py <cartella con img-000.jpg ... estratte con pdfimages -j>
"""
import json, os, subprocess, sys, tempfile
import numpy as np
import cv2
from PIL import Image

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# id, pagina (da 1), riquadro del disegno, colonna del testo (0 sinistra, 1 destra), rif, nome
VOCI = [
    ("stan203", 2, (0.12, 0.06, 0.53, 0.61), 0, "00/1", "STAN-203", "Tenuta da combattimento del legionario"),
    ("bimber", 2, (0.52, 0.06, 0.86, 0.61), 1, "00/2", "BIMBER E LEGGY", "Tute supplementari anti-radio"),
    ("non20", 3, (0.06, 0.0, 0.86, 0.19), 0, "00/3", "NON-20", "Scudo"),
    ("zip1a", 3, (0.04, 0.21, 0.95, 0.6), 1, "00/4", "ZIP-1A", "Pistola laser"),
    ("pt", 4, (0.04, 0.02, 0.96, 0.31), 0, "00/5", "P.T.", "Pugnale plasma ionizzato"),
    ("modulo", 4, (0.04, 0.38, 0.96, 0.61), 1, "00/5", "MODULO GENERALE", "Trasporti"),
    ("ho12", 5, (0.04, 0.02, 0.96, 0.29), 0, "00/6", "HO-12", "Armi ad aria"),
    ("zip3", 5, (0.04, 0.37, 0.96, 0.61), 1, "00/7", "ZIP-3", "Armi laser"),
    ("sil4", 6, (0.04, 0.0, 0.96, 0.31), 0, "00/8", "SIL-4", "Armi ai siliconi"),
    ("zip11", 6, (0.04, 0.38, 0.96, 0.61), 1, "00/9", "ZIP-11", "Fisso laser"),
    ("sok9", 7, (0.04, 0.02, 0.96, 0.31), 0, "00/10", "SOK-9", "Scudo difesa di bordo"),
    ("mater", 7, (0.04, 0.3, 0.96, 0.6), 1, "00/11", "MATER", "Computer di bordo Univac 7025"),
    ("jna", 8, (0.04, 0.02, 0.96, 0.33), 0, "00/12", "J.NA", "Serbatoio"),
    ("visus", 8, (0.04, 0.33, 0.96, 0.61), 1, "00/13", "VISUS", "Radar"),
    ("scafo", 9, (0.04, 0.02, 0.96, 0.62), -1, "", "SCAFO", "Frombola, Gladium, Spatha, Hasta"),
    ("robur", 11, (0.06, 0.02, 0.96, 0.6), -1, "", "PRINCEPS ROBUR", "Alieno da combattimento"),
    ("psi", 12, (0.06, 0.0, 0.96, 0.6), -1, "", "PRINCEPS PSI", "Alieno sensitivo"),
]
NAVI = {"frombola": (0.22, 0.02, 0.68, 0.122), "gladium": (0.18, 0.118, 0.75, 0.232),
        "spatha": (0.07, 0.28, 0.93, 0.437), "hasta": (0.07, 0.437, 0.93, 0.6)}


def pulisci(rgb):
    g = cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY).astype(np.float32)
    # la carta si stima con una dilatazione larga: le grandi campiture nere restano nere
    piccola = cv2.resize(g, None, fx=0.25, fy=0.25, interpolation=cv2.INTER_AREA)
    piccola = cv2.dilate(piccola, np.ones((41, 41), np.uint8))
    fondo = cv2.GaussianBlur(cv2.resize(piccola, (g.shape[1], g.shape[0])), (0, 0), 20)
    n = np.clip(g / np.maximum(fondo, 1) * 255, 0, 255)
    n = np.clip((n - 70) * 255.0 / (225 - 70), 0, 255)
    return n.astype(np.uint8)


def ritaglia(img, box):
    h, w = img.shape[:2]
    x0, y0, x1, y1 = box
    return img[int(h * y0):int(h * y1), int(w * x0):int(w * x1)]


def stringi(g, m=10):
    ys, xs = np.where(g < 140)
    if len(ys) == 0:
        return g
    return g[max(0, ys.min() - m):ys.max() + m, max(0, xs.min() - m):xs.max() + m]


def ocr(g):
    with tempfile.NamedTemporaryFile(suffix=".png") as f:
        Image.fromarray(g).save(f.name)
        out = subprocess.run(["tesseract", f.name, "-", "-l", "ita", "--psm", "6"], capture_output=True, text=True).stdout
    righe = [r.strip() for r in out.splitlines() if r.strip()]
    testo = " ".join(righe)
    return testo.replace("- ", "").replace("  ", " ")


def main(cartella):
    pagine = sorted(f for f in os.listdir(cartella) if f.startswith("img-") and f.endswith(".jpg"))
    dest = os.path.join(R, "grafica", "originale", "tecnica")
    os.makedirs(dest, exist_ok=True)
    voci = []
    for ident, pag, box, col, rif, nome, sotto in VOCI:
        rgb = np.array(Image.open(os.path.join(cartella, pagine[pag - 1])).convert("RGB"))
        g = pulisci(rgb)
        dis = stringi(ritaglia(g, box))
        im = Image.fromarray(dis)
        im.thumbnail((1100, 1100), Image.LANCZOS)
        im.convert("RGB").save(os.path.join(dest, ident + ".webp"), quality=84)
        testo = ""
        if col >= 0:
            testo = ocr(ritaglia(g, (0.05 + 0.455 * col, 0.655, 0.505 + 0.455 * col, 0.97)))
        elif ident in ("robur", "psi"):
            testo = ocr(ritaglia(g, (0.05, 0.64, 0.95, 0.97)))
        elif ident == "scafo":
            testo = ocr(ritaglia(g, (0.05, 0.64, 0.95, 0.85)))
        voci.append({"id": ident, "rif": rif, "nome": nome, "sotto": sotto, "testo": testo})
        print(ident, im.size, len(testo))
    rgb = np.array(Image.open(os.path.join(cartella, pagine[8])).convert("RGB"))
    g = pulisci(rgb)
    # le quattro sagome si trovano da sole: le quattro macchie nere piu' grandi, dall'alto in basso
    from scipy import ndimage
    zona = ritaglia(g, (0.03, 0.0, 0.97, 0.63))
    nero = ndimage.binary_dilation(zona < 110, iterations=9)
    et, nn = ndimage.label(nero)
    dim = ndimage.sum(nero, et, range(1, nn + 1))
    oggetti = ndimage.find_objects(et)
    grandi = sorted([int(k) + 1 for k in np.argsort(dim)[-4:]], key=lambda k: oggetti[k - 1][0].start)
    for nave, k in zip(["frombola", "gladium", "spatha", "hasta"], grandi):
        sl = oggetti[k - 1]
        n = zona[max(0, sl[0].start - 4):sl[0].stop + 4, max(0, sl[1].start - 4):sl[1].stop + 4].copy()
        fuori = ~(et[max(0, sl[0].start - 4):sl[0].stop + 4, max(0, sl[1].start - 4):sl[1].stop + 4] == k)
        n[fuori] = 255
        # via le scritte dentro la sagoma e la linea della scheda: resta la silhouette nera
        im = Image.fromarray(n)
        im.thumbnail((900, 900), Image.LANCZOS)
        im.convert("RGB").save(os.path.join(R, "grafica", "originale", "navi", nave + ".webp"), quality=86)
    json.dump(voci, open(os.path.join(R, "dati", "tecnica.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main(sys.argv[1])
