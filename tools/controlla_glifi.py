#!/usr/bin/env python3
"""Controlla che ogni carattere usato nei testi del gioco esista nei font (niente quadratini).

Uso: python3 tools/controlla_glifi.py
Legge le stringhe di motore/*.gd e ui/*.gd e tutti i testi di dati/regole.json e li confronta
con Archivo Black (titoli) e Poppins (testi). Esce con errore se manca qualcosa.
"""
import glob, json, os, re, sys
from fontTools.ttLib import TTFont

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
testi = []
for f in glob.glob(R + '/motore/*.gd') + glob.glob(R + '/ui/*.gd'):
    src = open(f, encoding='utf-8').read()
    src = '\n'.join(l for l in src.splitlines() if not l.strip().startswith('#'))
    testi += re.findall(r'"((?:[^"\\]|\\.)*)"', src)

def raccogli(x):
    if isinstance(x, str):
        testi.append(x)
    elif isinstance(x, dict):
        for k, v in x.items():
            testi.append(k)
            raccogli(v)
    elif isinstance(x, list):
        for v in x:
            raccogli(v)

raccogli(json.load(open(R + '/dati/regole.json', encoding='utf-8')))
for f in [R + '/web/js/telefono.js', R + '/web/shell.html', R + '/web/telefono.html']:
    src = open(f, encoding='utf-8').read()
    src = re.sub(r'//[^\n]*', '', src)
    testi += re.findall(r"'((?:[^'\\]|\\.)*)'", src)
    testi += re.findall(r'`([^`]*)`', src, re.S)
    testi += re.findall(r'>([^<>{}]+)<', src)
caratteri = set(''.join(testi)) - set('\n\t\r')
errori = 0
for font in ['ArchivoBlack-Regular.ttf', 'Poppins-Medium.ttf', 'Poppins-Bold.ttf']:
    cmap = TTFont(R + '/fonts/' + font).getBestCmap()
    manca = sorted(ch for ch in caratteri if ord(ch) not in cmap and ord(ch) > 31)
    if manca:
        print(f'{font}: mancano {"".join(manca)!r} ' + ' '.join(f'U+{ord(c):04X}' for c in manca))
        errori += 1
    else:
        print(f'{font}: tutti i {len(caratteri)} caratteri presenti')
sys.exit(1 if errori else 0)
