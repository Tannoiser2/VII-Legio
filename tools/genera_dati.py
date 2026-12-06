#!/usr/bin/env python3
"""Genera dati/regole.json: tabelle operazioni, navi, scheda informazioni e
Guida Incontri di VII Legio (International Team, 1982).

Uso: python3 tools/genera_dati.py [cartella_testi_guida]
La cartella dei testi (facoltativa) contiene i .txt della Guida Incontri
trascritta; se manca, le descrizioni restano vuote ma le schede tecniche,
scritte qui sotto a mano, ci sono comunque.
"""
import json, os, re, sys

# ---------------------------------------------------------------- tabelle
# Colonne delle tabelle A, B, M: differenza ..-4, -3, -2/-1, 0, +1/+2, +3/+5, +6..
def col7(d):
    if d <= -4: return 0
    if d == -3: return 1
    if d <= -1: return 2
    if d == 0: return 3
    if d <= 2: return 4
    if d <= 5: return 5
    return 6

TAB_A = [  # righe = dado 1..6 ; "" nulla, F ferito, U ucciso
    ["", "", "", "", "", "", "F"],
    ["", "", "", "", "", "F", "F"],
    ["", "", "", "F", "F", "F", "U"],
    ["", "", "F", "F", "F", "U", "U"],
    ["", "F", "F", "F", "U", "U", "U"],
    ["F", "F", "F", "U", "U", "U", "U"],
]
TAB_B = [
    [0, 0, 0, 0, 0, 0, 0],
    [0, 0, 0, 0, 0, 1, 1],
    [0, 0, 0, 1, 1, 1, 2],
    [0, 0, 1, 1, 2, 2, 3],
    [0, 1, 1, 2, 2, 2, 3],
    [1, 1, 2, 2, 3, 3, 4],
]
TAB_C = ["scudo", "laser", "radar", "computer", "serbatoio", "scafo"]
# D cattura: colonne ..-4, -3, -2/-1, 0, +1..   valori: "no", "", "si"
TAB_D = [
    ["no", "no", "no", "no", ""],
    ["no", "no", "", "", "si"],
    ["no", "", "", "si", "si"],
    ["", "", "si", "si", "si"],
    ["", "si", "si", "si", "si"],
    ["si", "si", "si", "si", "si"],
]
# E alleanze: colonne fattore alleanza 4, 3, 2, 1
TAB_E = [
    ["", "", "no", "no"],
    ["si", "", "", "no"],
    ["si", "si", "si", ""],
    ["si", "si", "si", "si"],
    ["si", "si", "si", "si"],
    ["si", "si", "si", "si"],
]
# F intimidazione: colonne ..-1, 0, +1, +2, +3/+5, +6..
TAB_F = [
    ["no", "no", "no", "no", "", ""],
    ["no", "no", "no", "", "", "si"],
    ["no", "no", "", "", "si", "si"],
    ["no", "", "", "si", "si", "si"],
    ["", "", "si", "si", "si", "si"],
    ["si", "si", "si", "si", "si", "si"],
]
TAB_G = [2, 2, 3, 3, 4, 4]            # punti venerazione
TAB_H = [-2, -1, 0, 0, 2, 3]          # mercantile, spazio interno
# I mercantile con personalita': colonne personalita' 0..5 ; None = nulla
TAB_I = [
    [-1, -1, -1, -2, -3, -3],
    [None, 0, 0, -1, -2, -2],
    [None, 1, 1, 0, None, -1],
    [1, 2, 2, 0, 2, None],
    [2, 3, 2, 2, 3, 4],
    [2, 4, 3, 3, 4, 5],
]
# L lancio Tot 100%: colonne personalita' 0..5 ; True = si puo' lanciare
TAB_L = [
    [False] * 6,
    [False] * 6,
    [False, False, False, False, True, True],
    [False, False, False, True, True, True],
    [False, True, True, True, True, True],
    [True] * 6,
]
TAB_M = [  # attacco contro navi aliene: "", R ridotto, D distrutto
    ["", "", "", "", "", "", "R"],
    ["", "", "", "", "", "R", "R"],
    ["", "", "", "R", "R", "R", "D"],
    ["", "", "R", "R", "R", "D", "D"],
    ["", "R", "R", "R", "D", "D", "D"],
    ["R", "R", "R", "D", "D", "D", "D"],
]
# N attacco contro navi Legio: colonne ..-4,-3,-2/-1,0,+1/+2,+3/+5,+6/+8,+9..
TAB_N = [
    [0, 0, 0, 0, 0, 0, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 1],
    [0, 0, 0, 0, 0, 1, 1, 2],
    [0, 0, 0, 1, 1, 1, 2, 3],
    [0, 1, 1, 1, 2, 2, 3, 4],
    [1, 1, 2, 2, 3, 3, 3, 4],
]
TAB_O = {"A": 2, "B": 1, "C": 0, "D": 1, "E": 0, "F": 1, "G": 3, "H": 4}
TAB_P = ["deserto", "piramide", "villaggio", "palude", "foresta", "acqua",
         "ghiaccio", "scelta", "scelta", "scelta"]  # dado 1..9,0
TAB_Q = [  # dado 1..6
    {"nome": "Knox", "att": 5, "dif": 5, "mov": 4},
    {"nome": "Tablin", "att": 10, "dif": 8, "mov": 3},
    {"nome": "Tablin", "att": 10, "dif": 8, "mov": 3},
    {"nome": "Brucel", "att": 15, "dif": 15, "mov": 3},
    {"nome": "Atnaf", "att": 25, "dif": 25, "mov": 3},
    {"nome": "Atnaf", "att": 25, "dif": 25, "mov": 3},
]
TAB_R = ["nord", "est", "sud", "ovest", "", ""]   # ingresso navi aliene

# ------------------------------------------------------------------- navi
NAVI = [
    {"nome": "Frombola", "livello": 0, "grado": "Decurio", "spazi": 10,
     "min_e": 1, "max_radar": 2, "max_serb": 3, "spinta": 5, "promozione": 6, "tot": False},
    {"nome": "Gladium", "livello": 1, "grado": "Centurio", "spazi": 16,
     "min_e": 2, "max_radar": 3, "max_serb": 4, "spinta": 4, "promozione": 6, "tot": False},
    {"nome": "Spatha", "livello": 2, "grado": "Proconsul", "spazi": 19,
     "min_e": 4, "max_radar": 3, "max_serb": 4, "spinta": 5, "promozione": 7, "tot": True},
    {"nome": "Hasta", "livello": 3, "grado": "Consul", "spazi": 21,
     "min_e": 6, "max_radar": 3, "max_serb": 5, "spinta": 4, "promozione": 8, "tot": True},
]
ARMI = {  # F.C.Att. contro forme di vita minerali, vegetali, animali
    "zip3": {"nome": "Laser ZIP 3", "M": 5, "V": 5, "A": 5, "laser": True},
    "ho12": {"nome": "Arma ad aria HO 12", "M": 3, "V": 4, "A": 6, "laser": False},
    "sil4": {"nome": "Arma ai siliconi SIL 4", "M": 6, "V": 3, "A": 3, "laser": False},
}

# ------------------------------------------------------ scheda informazioni
# Dado da 10: lo 0 vale 10 (indice 9).
PIANETI = {
    "A": {"nome": "Tellus", "radio": ["0", "0", "0", "0", "alfa", "alfa"],
          "vita": ["M", "V", "A", "A", "A", "DNS"]},
    "B": {"nome": "Sine Atmosphaera", "radio": ["0", "0", "0", "alfa", "alfa", "alfa"],
          "vita": ["M", "M", "M", "SV", "DNS", "DNS"]},
    "C": {"nome": "Mercurius", "radio": ["alfa", "alfa", "alfa", "beta", "beta", "beta"],
          "vita": ["M", "M", "V", "A", "SV", "DNS"]},
    "D": {"nome": "Mars", "radio": ["0", "0", "0", "0", "alfa", "alfa"],
          "vita": ["M", "M", "V", "V", "A", "DNS"]},
    "E": {"nome": "Mars", "radio": ["alfa", "alfa", "beta", "beta", "beta", "0"],
          "vita": ["M", "A", "A", "V", "V", "DNS"]},
    "F": {"nome": "Venus", "radio": ["0", "0", "0", "0", "alfa", "alfa"],
          "vita": ["M", "V", "A", "A", "A", "DNS"]},
    "G": {"nome": "Juppiter", "radio": ["0", "0", "0", "0", "alfa", "alfa"],
          "vita": ["V", "V", "M", "M", "DNS", "DNS"]},
    "H": {"nome": "Juppiter", "radio": ["beta", "beta", "beta", "alfa", "alfa", "alfa"],
          "vita": ["M", "M", "V", "SV", "SV", "DNS"]},
}
LIV1 = ["A", "B", "C", "D", "E", "F", "G", "H", "DNS", "DNS"]      # dado 10
LIV3 = {  # dado 10 (indice 0 = dado 1 ... indice 9 = dado 0)
    "A": ["NS", "NS", "NS", "S", "S", "S", "S", "S", "DNS", "DNS"],
    "M": ["NS", "NS", "NS", "NS", "OZ", "OZ", "OZ", "NS+", "NS+", "DNS"],
    "V": ["SECOR", "S", "S", "NS", "NS", "NS", "NS+", "NS+", "DNS", "DNS"],
}
LIV4 = {  # dado 6
    "A_S": ["sub", "sub", "civ", "civ", "super", "super"],
    "V_S": ["sub", "sub", "civ", "civ", "civ", "super"],
    "A_NS": ["monstra", "monstra", "monstra", "monstra", "velenosi", "velenosi"],
    "M_NS": ["monstra", "monstra", "monstra", "invisibili", "invisibili", "DNS"],
    "V_NS": ["velenosi", "velenosi", "velenosi", "monstra", "monstra", "monstra"],
}
LIV5 = {
    "S": ["aggressiva", "aggressiva", "aggressiva", "pacifica", "pacifica",
          "mercantile", "mercantile", "DNS", "DNS", "DNS"],          # dado 10
    "NS": ["aggressiva", "aggressiva", "pacifica", "pacifica", "DNS", "DNS"],  # dado 6
}
LIV6 = {  # dado 10
    "A_S_sub": ["elph"] * 4 + ["nilbog"] * 3 + ["tarils"] * 3,
    "A_S_civ": ["skin"] * 3 + ["pelasgi"] * 2 + ["tulii"] * 3 + ["napos"] * 2,
    "A_S_super": ["sipco"] * 3 + ["attlers"] * 3 + ["cronos"] * 4,
    "A_NS_velenosi": ["aspis"] * 3 + ["scorpio"] * 3 + ["manta"] * 4,
    "A_NS_monstra": ["tyrannosaurus"] * 2 + ["hydra"] * 2 + ["minos"] * 2 + ["fera"] * 2 + ["anopheles"] * 2,
    "M_NS_monstra": ["amoeba"] * 2 + ["cerberus"] * 2 + ["litofagus"] * 2 + ["sphaerae"] * 2 + ["nubis"] * 2,
    "M_NS_invisibili": ["subterranei"] * 3 + ["aeriformi"] * 3 + ["mimesis"] * 2 + ["DNS"] * 2,
    "V_NS_velenosi": ["liana"] * 4 + ["bavosus"] * 3 + ["radicales"] * 3,
    "V_NS_monstra": ["sevolventes"] * 6 + ["gigans"] * 4,
    "V_S_sub": ["primitis"] * 5 + ["upomedi"] * 5,
    # sulla scheda lo 0 sta con Alghidi (0-1-2-3-4) e con Psico (0-1-2-3-4-5)
    "V_S_civ": ["alghidi"] * 4 + ["troncidi"] * 3 + ["ipnotici"] * 2 + ["alghidi"],
    "V_S_super": ["psico"] * 5 + ["normo"] * 4 + ["psico"],
}

# ---------------------------------------------------------- guida incontri
def t6(spec):
    """'1-4:1 5:2 6:3' -> lista di 6 valori (dado 1..6)."""
    out = [0] * 6
    for pezzo in spec.split():
        dadi, val = pezzo.split(":")
        if "-" in dadi:
            a, b = dadi.split("-")
        else:
            a = b = dadi
        for d in range(int(a), int(b) + 1):
            out[d - 1] = int(val)
    return out

def c(id, nome, regno, classe, rif, fc, miss, pref, bonus, non_vit, pres, arr,
      elim=0, catt=0, tec=0, fall=0, vall=0, **extra):
    d = {"id": id, "nome": nome, "regno": regno, "classe": classe, "rif": rif,
         "fc": fc, "missioni": miss.split(), "amb_pref": pref.split(), "bonus": bonus,
         "amb_no": non_vit.split(), "presenze": t6(pres), "arrivi": t6(arr),
         "val_elim": elim, "val_catt": catt, "tec": tec, "f_all": fall, "val_all": vall}
    d.update(extra)
    return d

CREATURE = [
  # --- animales
  c("elph", "Elph", "A", "S_sub", "3/1", 1, "intimidazione ricerca", "foresta", 1, "acqua",
    "1-4:3 5:5 6:7", "1-2:0 3-4:2 5-6:4", tec=9, mercante_come="pacifica"),
  c("nilbog", "Nilbog", "A", "S_sub", "3/2", 1, "ricerca commercio rotsa", "piramide", 3, "",
    "1-4:3 5-6:6", "1-3:0 4-6:3", tec=9),
  c("tarils", "Tarils", "A", "S_sub", "3/3", 2, "intimidazione ricerca", "deserto", 1, "",
    "1:1 2:2 3:3 4:4 5:5 6:6", "1-4:0 5:3 6:6", tec=8),
  c("skin", "Skin", "A", "S_civ", "3/4", 2, "alleanza commercio ricerca", "villaggio", 3, "acqua",
    "1-4:2 5:4 6:6", "1-3:0 4:2 5-6:4", tec=9, fall=4, vall=4, diserzione=True),
  c("pelasgi", "Pelasgi", "A", "S_civ", "3/5", 3, "commercio alleanza ricerca", "deserto", 2, "",
    "1-3:2 4-5:4 6:10", "1:0 2-5:2 6:10", tec=7, fall=3, vall=4, diserzione=True),
  c("tulii", "Tulii", "A", "S_civ", "3/6", 4, "alleanza commercio ricerca", "acqua", 2, "deserto",
    "1-4:2 5:4 6:8", "1-2:0 3-4:2 5-6:4", tec=4, fall=2, vall=6, diserzione=True),
  c("napos", "Napos", "A", "S_civ", "3/7", 5, "commercio alleanza ricerca", "foresta", 3, "acqua",
    "1-3:2 4-5:5 6:8", "1-3:0 4:1 5-6:10", tec=9, fall=1, vall=8, diserzione=True,
    scudi_immuni=True),
  c("sipco", "Sipco", "A", "S_super", "3/8", 0, "alleanza", "", 0, "",
    "1-5:1 6:2", "1-5:0 6:1", fall=2, vall=8, fc_speciale="sipco", mercante_come="pacifica"),
  c("attlers", "Attlers", "A", "S_super", "3/9", 0, "alleanza", "", 0, "",
    "1-6:1", "1-4:0 5-6:1", fall=1, vall=10, fc_speciale="attlers", mercante_come="aggressiva"),
  c("cronos", "Cronos", "A", "S_super", "3/10", 0, "alleanza", "", 0, "",
    "1-6:1", "1-4:0 5:1 6:2", fall=1, vall=12, fc_speciale="cronos", mercante_come="pacifica"),
  c("aspis", "Aspis", "A", "NS_velenosi", "3/11", 8, "eliminazione cattura", "deserto", 2, "villaggio",
    "1-5:1 6:2", "1-4:0 5-6:1", elim=4, catt=12, velenoso=True, no_nave=True),
  c("scorpio", "Scorpio", "A", "NS_velenosi", "3/12", 12, "eliminazione cattura", "deserto", 2, "ghiaccio",
    "1-4:1 5:2 6:3", "1-5:0 6:1", elim=6, catt=18, velenoso=True),
  c("manta", "Manta", "A", "NS_velenosi", "3/13", 2, "eliminazione cattura", "foresta", 1, "acqua",
    "1-4:1 5-6:2", "1-4:0 5-6:1", elim=3, catt=7, velenoso=True, ricontrolla_indole=True),
  c("tyrannosaurus", "Tyrannosaurus", "A", "NS_monstra", "3/14", 10, "eliminazione cattura", "palude", 3, "ghiaccio",
    "1:1 2-5:2 6:3", "1-3:0 4-6:1", elim=8, catt=14),
  c("hydra", "Hydra", "A", "NS_monstra", "3/15", 3, "eliminazione cattura", "deserto", 1, "acqua",
    "1-2:1 3-5:2 6:4", "1-2:0 3-5:1 6:4", elim=4, catt=10, velenoso=True),
  c("minos", "Minos", "A", "NS_monstra", "3/16", 2, "eliminazione cattura", "piramide", 4, "palude",
    "1:1 2-3:3 4-5:5 6:7", "1-2:0 3-4:3 5-6:7", elim=5, catt=11),
  c("fera", "Fera", "A", "NS_monstra", "3/17", 4, "eliminazione", "ghiaccio", 4, "deserto",
    "1-5:1 6:3", "1-5:0 6:1", elim=3),
  c("anopheles", "Anopheles", "A", "NS_monstra", "3/18", 1, "eliminazione", "palude", 1, "piramide",
    "1-3:5 4-6:10", "1-3:0 4-6:10", elim=3, no_nave=True),
  # --- minerales
  c("amoeba", "Amoeba", "M", "NS_monstra", "1/1", 10, "eliminazione", "deserto", 2, "acqua",
    "1-3:1 4-5:2 6:4", "1-4:0 5:1 6:3", elim=0, speciale="amoeba"),
  c("cerberus", "Cerberus", "M", "NS_monstra", "1/2", 6, "eliminazione cattura", "ghiaccio", 4, "palude",
    "1:1 2-3:2 4-5:3 6:4", "1-2:0 3-5:2 6:5", elim=3, catt=12),
  c("litofagus", "Litofagus", "M", "NS_monstra", "1/3", 5, "eliminazione", "piramide", 1, "foresta acqua palude",
    "1-4:2 5:4 6:6", "1-3:0 4-6:12", elim=3),
  c("sphaerae", "Sphaerae", "M", "NS_monstra", "1/4", 1, "eliminazione", "deserto ghiaccio", 0, "acqua piramide",
    "1-2:6 3-5:10 6:20", "1-3:0 4-5:4 6:10", elim=5, speciale="sphaerae", prima_nave=True,
    immune=["ho12"]),
  c("nubis", "Nubis Arenae", "M", "NS_monstra", "1/5", 0, "eliminazione", "deserto", 0, "acqua foresta",
    "1-2:1 3-4:2 5-6:3", "1-3:0 4-5:1 6:2", elim=6, speciale="nubis", solo_nave=True),
  c("subterranei", "Subterranei", "M", "NS_invisibili", "1/6", 8, "eliminazione cattura", "palude", 2, "acqua ghiaccio",
    "1-2:1 3-5:2 6:3", "1-3:0 4-6:1", elim=3, catt=16, invisibile=True, prima_nave=True),
  c("aeriformi", "Aeriformi", "M", "NS_invisibili", "1/7", 2, "eliminazione", "foresta", 3, "villaggio acqua",
    "1-2:1 3:2 4:3 5-6:5", "1-3:0 4-5:1 6:3", elim=5, invisibile=True, speciale="aeriformi",
    immune=["ho12"]),
  c("mimesis", "Mimesis", "M", "NS_invisibili", "1/8", 6, "eliminazione", "ghiaccio deserto", 1, "foresta",
    "1-4:1 5-6:2", "1-4:0 5:1 6:3", elim=5, invisibile=True),
  # --- vegetales
  c("liana", "Liana Nigra", "V", "NS_velenosi", "2/1", 2, "eliminazione cattura", "foresta palude", 3, "piramide",
    "1-2:1 3-5:2 6:3", "1-3:0 4:1 5:2 6:3", elim=2, catt=6, velenoso=True, no_nave=True),
  c("bavosus", "Bavosus", "V", "NS_velenosi", "2/2", 15, "eliminazione cattura", "deserto", 2, "foresta palude",
    "1-4:1 5-6:2", "1-4:0 5:1 6:2", elim=6, catt=20, velenoso=True, prima_nave=True,
    laser_zero="pari"),
  c("radicales", "Radicales", "V", "NS_velenosi", "2/3", 10, "eliminazione cattura", "foresta palude", 8, "deserto ghiaccio",
    "1-4:1 5-6:2", "1-3:0 4:1 5:2 6:3", elim=5, catt=15, velenoso=True, laser_zero="pari"),
  c("sevolventes", "Sevolventes", "V", "NS_monstra", "2/4", 2, "eliminazione", "ghiaccio", 1, "foresta acqua",
    "1-2:2 3-4:4 5-6:6", "1-2:1 3-5:3 6:5", elim=5, no_nave=True),
  c("gigans", "Gigans", "V", "NS_monstra", "2/5", 20, "eliminazione", "foresta", 5, "deserto acqua",
    "1-4:1 5:2 6:3", "1-6:0", elim=15, fc_att_e=10, laser_zero="dispari"),
  c("primitis", "Primitis", "V", "S_sub", "2/6", 1, "intimidazione commercio ricerca", "villaggio", 1, "acqua",
    "1-2:4 3-4:5 5:7 6:10", "1-3:2 4-6:8", tec=8, no_nave=True),
  c("upomedi", "Upomedi", "V", "S_sub", "2/7", 2, "intimidazione commercio", "ghiaccio deserto", 1, "foresta",
    "1-3:4 4-6:8", "1-3:0 4-6:4"),
  c("alghidi", "Alghidi", "V", "S_civ", "2/8", 5, "eliminazione alleanza", "acqua", 2, "deserto",
    "1-3:1 4-5:2 6:3", "1-3:1 4-6:3", elim=4, fall=3, vall=6, mercante_come="pacifica"),
  c("troncidi", "Troncidi", "V", "S_civ", "2/9", 12, "alleanza commercio ricerca", "piramide", 4, "acqua ghiaccio",
    "1-4:1 5:2 6:3", "1-4:0 5-6:1", tec=7, fall=2, vall=6, laser_doppio=True),
  c("ipnotici", "Ipnotici", "V", "S_civ", "2/10", 5, "eliminazione alleanza commercio", "villaggio", 2, "ghiaccio",
    "1:1 2-4:2 5:3 6:4", "1-3:0 4:1 5-6:3", elim=4, fall=2, vall=8, diserzione=True,
    no_nave=True, perdite_pari=True),
  c("psico", "Psico", "V", "S_super", "2/11", 15, "alleanza", "villaggio", 5, "deserto ghiaccio",
    "1-6:1", "1-5:1 6:3", fall=4, vall=6),
  c("normo", "Normo", "V", "S_super", "2/12", 0, "alleanza ricerca", "foresta", 5, "",
    "1-5:1 6:2", "1-3:0 4-6:1", tec=5, fall=2, vall=10, fc_speciale="normo",
    mercante_come="pacifica"),
]

# Tabelle particolari della Guida Incontri
AMOEBA_KG = [  # righe dado 1..6 ; colonne rapporto Legio:Amoeba 1-3, 1-2, 1-1, 2-1, 3-1, 4-1
    [3, 1, 0, 0, 0, 0], [4, 2, 1, 1, 0, 0], [5, 3, 2, 1, 1, 0],
    [6, 4, 3, 2, 1, 1], [7, 5, 4, 3, 2, 1], [7, 6, 5, 4, 3, 2],
]
NUBIS_RADAR = [  # righe dado 1..6 ; colonne numero di Nubis 1, 2, 3 o piu'
    [1, 1, 1], [1, 1, 1], [1, 1, 1], [1, 1, 2], [2, 2, 3], [2, 3, 4],
]
ROTSA = [  # righe dado 1..6 ; colonne equipaggi 1..5 ; -1 = "nn": nessun punto, i Nilbog attaccano
    [-1] * 5, [-1] * 5, [-1] * 5, [5, 3, 3, -1, -1], [10, 5, 5, 5, -1], [15, 10, 10, 10, 10],
]

NOMI_FILE = {  # nome nel testo della Guida -> id
    "ELPH": "elph", "NILBOG": "nilbog", "TARILS": "tarils", "SKIN": "skin",
    "PELASGI": "pelasgi", "TULII": "tulii", "NAPOS": "napos", "SIPCO": "sipco",
    "ATTLERS": "attlers", "CRONOS": "cronos", "ASPIS": "aspis", "SCORPIO": "scorpio",
    "MANTA": "manta", "TYRANNOSAURUS": "tyrannosaurus", "HYDRA": "hydra", "MINOS": "minos",
    "FERA": "fera", "ANOPHELES": "anopheles", "AMOEBA": "amoeba", "CERBERUS": "cerberus",
    "LITOFAGUS": "litofagus", "SPHAERAE": "sphaerae", "NUBIS ARENAE": "nubis",
    "SUBTERRANEI": "subterranei", "AERIFORMI": "aeriformi", "MIMESIS": "mimesis",
    "LIANA NIGRA": "liana", "BAVOSUS": "bavosus", "RADICALES": "radicales",
    "SEVOLVENTES": "sevolventes", "GIGANS": "gigans", "PRIMITIS": "primitis",
    "UPOMEDI": "upomedi", "ALGHIDI": "alghidi", "TRONCIDI": "troncidi",
    "IPNOTICI": "ipnotici", "PSICO": "psico", "NORMO": "normo",
    "MINERALI DI OZ": "oz", "PIANTE SECOR": "secor",
}

def leggi_descrizioni(cartella):
    """Ricava il testo descrittivo di ogni voce dai .txt della Guida trascritta."""
    out = {}
    if not cartella or not os.path.isdir(cartella):
        return out
    for radice, _, files in os.walk(cartella):
        for f in sorted(files):
            if not f.endswith(".txt"):
                continue
            righe = [r.strip() for r in open(os.path.join(radice, f), encoding="utf-8-sig", errors="replace")]
            righe = [re.sub(r"\s+", " ", r.replace("\u00ad", "").replace("\u00ac ", "")) for r in righe if r.strip()]
            corrente, buf = None, []
            for r in righe:
                if r in NOMI_FILE:
                    if corrente:
                        out[corrente] = " ".join(buf)
                    corrente, buf = NOMI_FILE[r], []
                    continue
                if corrente is None:
                    continue
                if re.match(r"^(POSS.BILI MISSIONI|AMBIENT|F\.?C\. -|FC\. -|TAB|VALORE|LIVELLO|F\. ALLEANZA|NOTE|NOTA|\.$|-$)", r):
                    if corrente:
                        out[corrente] = " ".join(buf)
                    corrente = None
                    continue
                if re.match(r"^(ANIMALES|MINERALES|VEGETALES) ", r):
                    continue
                buf.append(r)
            if corrente:
                out[corrente] = " ".join(buf)
    return out

def main():
    cartella = sys.argv[1] if len(sys.argv) > 1 else ""
    desc = leggi_descrizioni(cartella)
    for cr in CREATURE:
        cr["testo"] = desc.get(cr["id"], "")
    dati = {
        "tab": {"A": TAB_A, "B": TAB_B, "C": TAB_C, "D": TAB_D, "E": TAB_E, "F": TAB_F,
                "G": TAB_G, "H": TAB_H, "I": TAB_I, "L": TAB_L, "M": TAB_M, "N": TAB_N,
                "O": TAB_O, "P": TAB_P, "Q": TAB_Q, "R": TAB_R},
        "navi": NAVI, "armi": ARMI,
        "info": {"pianeti": PIANETI, "liv1": LIV1, "liv3": LIV3, "liv4": LIV4,
                 "liv5": LIV5, "liv6": LIV6},
        "creature": {cr["id"]: cr for cr in CREATURE},
        "speciali": {"amoeba_kg": AMOEBA_KG, "nubis_radar": NUBIS_RADAR, "rotsa": ROTSA,
                     "oz": {"punti": 2, "testo": desc.get("oz", "")},
                     "secor": {"punti": 4, "testo": desc.get("secor", "")}},
    }
    dest = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "dati", "regole.json")
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    with open(dest, "w", encoding="utf-8") as fh:
        json.dump(dati, fh, ensure_ascii=False, indent=1)
    senza = [cr["id"] for cr in CREATURE if not cr["testo"]]
    print("scritto", dest, "- creature:", len(CREATURE), "- senza testo:", senza)

if __name__ == "__main__":
    main()
