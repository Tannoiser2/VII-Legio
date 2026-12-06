#!/usr/bin/env python3
"""Sagome scontornate per gli stendee del diorama dello sbarco.

Per ogni illustrazione di creatura (serie originale e serie nuove, per esempio reborn) toglie lo
sfondo carta e il piccolo legionario di riferimento in basso a destra, e salva un PNG trasparente
in grafica/<serie>/sagome/<id>.webp. Dal regolamento ritaglia il legionario degli Equipaggi.

Uso: python3 tools/ritaglia_sagome.py [pagina del regolamento con il legionario (png)]
"""
import os, sys
import numpy as np
import cv2
from PIL import Image
from scipy import ndimage

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
G = os.path.join(R, "grafica")


def sfondo_da_bordi(rgb, toll):
    """Maschera dello sfondo: i pixel simili al colore dei bordi, collegati al bordo."""
    h, w, _ = rgb.shape
    lab = cv2.cvtColor(rgb, cv2.COLOR_RGB2LAB).astype(np.float32)
    # colore di sfondo stimato zona per zona (lo sfondo carta ha sfumature)
    bordo = np.concatenate([lab[:6].reshape(-1, 3), lab[-6:].reshape(-1, 3), lab[:, :6].reshape(-1, 3), lab[:, -6:].reshape(-1, 3)])
    ref = np.median(bordo, axis=0)
    fondo = cv2.GaussianBlur(lab, (0, 0), 25)
    d_ref = np.linalg.norm(lab - ref, axis=2)
    d_loc = np.linalg.norm(lab - fondo, axis=2)
    simile = (d_ref < toll) | ((d_loc < toll * 0.55) & (d_ref < toll * 1.8))
    # niente fughe attraverso le linee sottili: chiudo i tratti scuri
    linee = ~simile
    linee = ndimage.binary_dilation(linee, iterations=2)
    aperto = ~linee
    etich, _ = ndimage.label(aperto)
    bordi = set(np.unique(np.concatenate([etich[0], etich[-1], etich[:, 0], etich[:, -1]]))) - {0}
    sfondo = np.isin(etich, list(bordi))
    sfondo = ndimage.binary_dilation(sfondo, iterations=2) & simile
    return sfondo


def ritaglia(rgb, toll, togli_riferimento=True):
    h, w, _ = rgb.shape
    sf = sfondo_da_bordi(rgb, toll)
    figura = ~sf
    figura = ndimage.binary_opening(figura, iterations=1)
    etich, n = ndimage.label(figura)
    if n == 0:
        return None
    dimensioni = ndimage.sum(figura, etich, range(1, n + 1))
    grande = int(np.argmax(dimensioni)) + 1
    tenere = np.zeros(n + 1, bool)
    # tengo i pezzi grandi (almeno l'1,5% della figura principale) che non stanno nell'angolo del
    # legionario di riferimento, in basso a destra
    oggetti = ndimage.find_objects(etich)
    for k in range(1, n + 1):
        if dimensioni[k - 1] < dimensioni[grande - 1] * 0.015:
            continue
        sl = oggetti[k - 1]
        cy = (sl[0].start + sl[0].stop) / 2 / h
        cx = (sl[1].start + sl[1].stop) / 2 / w
        alto = (sl[0].stop - sl[0].start) / h
        if togli_riferimento and k != grande and cx > 0.72 and cy > 0.62 and alto < 0.45:
            continue
        tenere[k] = True
    tenere[grande] = True
    maschera = tenere[etich]
    maschera = ndimage.binary_fill_holes(maschera)
    alfa = cv2.GaussianBlur(maschera.astype(np.float32), (0, 0), 0.8)
    rgba = np.dstack([rgb, (alfa * 255).astype(np.uint8)])
    ys, xs = np.where(maschera)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    m = 4
    return rgba[max(0, y0 - m):y1 + m, max(0, x0 - m):x1 + m]


def salva(rgba, percorso, lato=560):
    im = Image.fromarray(rgba, "RGBA")
    im.thumbnail((lato, lato), Image.LANCZOS)
    os.makedirs(os.path.dirname(percorso), exist_ok=True)
    im.save(percorso, quality=86, method=6)


def main():
    for serie in sorted(os.listdir(G)):
        cartella = os.path.join(G, serie, "creature")
        if not os.path.isdir(cartella):
            continue
        toll = 14 if serie == "originale" else 22
        for f in sorted(os.listdir(cartella)):
            if not f.endswith(".webp"):
                continue
            rgb = np.array(Image.open(os.path.join(cartella, f)).convert("RGB"))
            out = ritaglia(rgb, toll)
            if out is not None:
                salva(out, os.path.join(G, serie, "sagome", f[:-5] + ".webp"))
        print(serie, "fatto")
    if len(sys.argv) > 1:
        pag = np.array(Image.open(sys.argv[1]).convert("RGB"))
        h, w, _ = pag.shape
        # il legionario sta nella colonna destra della pagina 15 del regolamento
        zona = pag[int(h * 0.29):int(h * 0.92), int(w * 0.52):int(w * 0.88)]
        g = cv2.cvtColor(zona, cv2.COLOR_RGB2GRAY)
        # carta grigia -> bianca, per uno stendee pulito
        g2 = np.clip((g.astype(np.float32) - 60) * 255.0 / (200 - 60), 0, 255).astype(np.uint8)
        zona2 = np.dstack([g2, g2, g2])
        out = ritaglia(zona2, 30, togli_riferimento=False)
        salva(out, os.path.join(G, "originale", "sagome", "legionario.webp"), 700)
        print("legionario fatto")


if __name__ == "__main__" and "--scale" not in sys.argv:
    main()


def scale():
    """Proporzioni delle creature rispetto a un legionario, misurate sulle tavole originali: in basso a
    destra c'e' sempre il legionario (la figura piu' a destra) e, accanto, la creatura alla stessa scala."""
    import json
    out = {}
    cartella = os.path.join(G, "originale", "creature")
    for f in sorted(os.listdir(cartella)):
        if not f.endswith(".webp"):
            continue
        rgb = np.array(Image.open(os.path.join(cartella, f)).convert("RGB"))
        h, w, _ = rgb.shape
        fig = ~sfondo_da_bordi(rgb, 14)
        et, n = ndimage.label(fig)
        dim = ndimage.sum(fig, et, range(1, n + 1))
        g = int(np.argmax(dim)) + 1
        angolo = []
        for k, sl in enumerate(ndimage.find_objects(et), 1):
            if k == g or dim[k - 1] < 150:
                continue
            cx = (sl[1].start + sl[1].stop) / 2 / w
            cy = (sl[0].start + sl[0].stop) / 2 / h
            if cx > 0.55 and cy > 0.5:
                angolo.append({"cx": cx, "h": sl[0].stop - sl[0].start, "w": sl[1].stop - sl[1].start, "a": dim[k - 1]})
        leg = [c for c in angolo if 1.6 <= c["h"] / max(1, c["w"]) <= 3.6]
        if not leg:
            continue
        leg = max(leg, key=lambda c: c["cx"])
        altri = [c for c in angolo if c is not leg and c["cx"] < leg["cx"]]
        if not altri:
            continue
        cr = max(altri, key=lambda c: c["a"])
        out[f[:-5]] = round(cr["h"] / leg["h"], 2)
    return out


if __name__ == "__main__" and "--scale" in sys.argv:
    import json
    s = scale()
    vecchio = {}
    p = os.path.join(R, "dati", "scala.json")
    if os.path.exists(p):
        vecchio = json.load(open(p))
    vecchio.update({k: v for k, v in s.items() if k not in vecchio.get("_a_mano", [])})
    json.dump(vecchio, open(p, "w"), indent=1, sort_keys=True)
    print(json.dumps(s, sort_keys=True))
