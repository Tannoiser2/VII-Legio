#!/usr/bin/env python3
"""Importa una serie di grafica (per esempio la Reborn a colori) e rigenera grafica/indice.json.

Uso:
  python3 tools/importa_grafica.py <cartella> [serie]      (serie predefinita: reborn)
  python3 tools/importa_grafica.py --indice                (solo l'indice delle serie gia' presenti)

La cartella puo' avere sottocartelle o no: il nome del file basta a capire cosa e'.
  creature: il nome della razza (Hydra.png, liana nigra.jpg, nubis_arenae.webp, oz, secor)
            oppure il riferimento della Guida Incontri (3-15.png, 3_15.png, 3.15.png)
  navi:     frombola, gladium, spatha, hasta
  pianeti:  pianeta_A ... pianeta_H, oppure tellus, sine atmosphaera, mercurius, venus;
            per i due Mars e i due Juppiter serve la lettera (pianeta_D, pianeta_E, pianeta_G, pianeta_H)
  altro:    copertina, sfondo (immagine di sfondo del menu)
Formati: png, jpg, webp. Le immagini vengono ridotte (lato lungo 1000 px) e salvate in webp in
grafica/<serie>/<categoria>/<nome>.webp. Le immagini che non esistono nella serie vengono prese
dall'originale, quindi la serie si puo' completare un po' alla volta.
"""
import json, os, re, sys, unicodedata
from PIL import Image

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GRAFICA = os.path.join(R, "grafica")


def norm(s):
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode().lower()
    return re.sub(r"[^a-z0-9]", "", s)


def tabella_nomi():
    dati = json.load(open(os.path.join(R, "dati", "regole.json"), encoding="utf-8"))
    t = {}
    for cid, c in dati["creature"].items():
        t[norm(cid)] = ("creature", cid)
        t[norm(c["nome"])] = ("creature", cid)
        t[norm(c["rif"])] = ("creature", cid)
    for x in ["oz", "mineralidioz", "minerali", "19"]:
        t[x] = ("creature", "oz")
    for x in ["secor", "piantesecor", "213"]:
        t[x] = ("creature", "secor")
    for n in ["frombola", "gladium", "spatha", "hasta"]:
        t[n] = ("navi", n)
        t["nave" + n] = ("navi", n)
    for lettera, nome in [("A", "tellus"), ("B", "sineatmosphaera"), ("C", "mercurius"), ("F", "venus")]:
        t[nome] = ("pianeti", lettera)
    for lettera in "ABCDEFGH":
        t["pianeta" + lettera.lower()] = ("pianeti", lettera)
        t["tipo" + lettera.lower()] = ("pianeti", lettera)
    for x in ["copertina", "sfondo"]:
        t[x] = ("altro", x)
    return t


def indice():
    out = {}
    for serie in sorted(os.listdir(GRAFICA)):
        p = os.path.join(GRAFICA, serie)
        if not os.path.isdir(p):
            continue
        out[serie] = {}
        for cat in sorted(os.listdir(p)):
            q = os.path.join(p, cat)
            if os.path.isdir(q):
                out[serie][cat] = sorted(f[:-5] for f in os.listdir(q) if f.endswith(".webp"))
    json.dump(out, open(os.path.join(GRAFICA, "indice.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    for serie, cats in out.items():
        print(serie + ":", ", ".join("%s %d" % (c, len(v)) for c, v in cats.items()))


def importa(cartella, serie):
    nomi = tabella_nomi()
    fatti, ignoti = 0, []
    for radice, _, files in os.walk(cartella):
        for f in sorted(files):
            base, est = os.path.splitext(f)
            if est.lower() not in (".png", ".jpg", ".jpeg", ".webp"):
                continue
            chiave = norm(base)
            trovato = nomi.get(chiave)
            if not trovato:  # "Hydra colore 2" -> prova con il prefisso piu' lungo che si riconosce
                for k in sorted(nomi, key=len, reverse=True):
                    if len(k) >= 3 and chiave.startswith(k):
                        trovato = nomi[k]
                        break
            if not trovato:
                ignoti.append(os.path.join(radice, f))
                continue
            cat, ident = trovato
            im = Image.open(os.path.join(radice, f))
            im = im.convert("RGBA" if im.mode in ("RGBA", "LA", "P") else "RGB")
            im.thumbnail((1000, 1000), Image.LANCZOS)
            dest = os.path.join(GRAFICA, serie, cat)
            os.makedirs(dest, exist_ok=True)
            im.save(os.path.join(dest, ident + ".webp"), quality=84)
            fatti += 1
    print("importate %d immagini nella serie '%s'" % (fatti, serie))
    if ignoti:
        print("non riconosciute (rinominale):")
        for x in ignoti:
            print("  " + x)


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] != "--indice":
        importa(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "reborn")
    indice()
