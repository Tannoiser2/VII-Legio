#!/usr/bin/env python3
"""Converte i settori pronti (fogli Excel della Tana dei Goblin) in dati/settori/*.json.

Uso: python3 tools/importa_settori.py <cartella con i .xls>
Ogni foglio ha 4 piani da 40 x 26 caselle: numeri = pianeti, B = base, R = reti magneto-
gravitazionali, D = distorsioni Nullius. I rischi inventati dall'autore dei fogli (T fratture
temporali, M meteoriti, E e N mine) non sono nel regolamento e vengono tralasciati.
"""
import json, os, sys
import xlrd

NOMI = {"Alderan": "Settore Alderan", "BalderJones": "Settore Balder Jones", "MagnaPericula": "Settore Magna Pericula"}
BLOCCHI = [((1, 1), 3), ((1, 42), 2), ((28, 1), 1), ((28, 42), 0)]  # piano 1 = il piu' basso
cartella = sys.argv[1]
dest = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "dati", "settori")
os.makedirs(dest, exist_ok=True)
elenco = []
for f in sorted(os.listdir(cartella)):
    if not f.startswith("Settore") or not f.endswith(".xls"):
        continue
    chiave = f.split()[1]
    sh = xlrd.open_workbook(os.path.join(cartella, f)).sheet_by_index(0)
    pianeti, reti, dist = [], [[] for _ in range(4)], [[] for _ in range(4)]
    for (r0, c0), l in BLOCCHI:
        for r in range(26):
            for c in range(40):
                v = str(sh.cell_value(r0 + r, c0 + c)).strip().replace(".0", "")
                if v.isdigit():
                    pianeti.append({"x": c, "y": r, "l": l, "base": False})
                elif v == "B":
                    pianeti.append({"x": c, "y": r, "l": l, "base": True})
                elif v == "R":
                    reti[l].append([c, r])
                elif v == "D":
                    dist[l].append([c, r])
    esterno = any(reti) or any(dist)
    d = {"nome": NOMI.get(chiave, chiave), "larg": 40, "alt": 26, "esterno": esterno,
         "pianeti": pianeti, "bn": [], "reti": reti, "dist": dist,
         "fonte": "Foglio spaziale della Tana dei Goblin (%s)" % f}
    nome_file = chiave.lower() + ".json"
    json.dump(d, open(os.path.join(dest, nome_file), "w", encoding="utf-8"), ensure_ascii=False)
    elenco.append({"file": nome_file, "nome": d["nome"], "pianeti": len(pianeti)})
    print(nome_file, len(pianeti), "pianeti, base:", sum(p["base"] for p in pianeti))
json.dump(elenco, open(os.path.join(dest, "elenco.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
