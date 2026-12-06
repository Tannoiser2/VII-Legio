#!/usr/bin/env python3
"""Genera il panorama equirettangolare del cielo per le viste 3D (grafica/cielo/universo.webp).

Tutto procedurale e senza cuciture: il rumore e' campionato sulla sfera delle direzioni, quindi
nessuna giuntura a 0/360 gradi e niente stiramenti ai poli. Toni morbidi: nessun bianco bruciato.
Uso: python3 tools/genera_cielo.py [larghezza]
"""
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, gaussian_filter

W = int(sys.argv[1]) if len(sys.argv) > 1 else 4096
H = W // 2
rng = np.random.default_rng(1977)

# direzione di ogni pixel
lon = (np.arange(W) + 0.5) / W * 2 * np.pi - np.pi
lat = np.pi / 2 - (np.arange(H) + 0.5) / H * np.pi
LON, LAT = np.meshgrid(lon, lat)
D = np.stack([np.cos(LAT) * np.sin(LON), np.sin(LAT), np.cos(LAT) * np.cos(LON)], axis=-1)

GRIGLIA = 48
_griglie = [rng.random((GRIGLIA, GRIGLIA, GRIGLIA)) for _ in range(8)]


def quota(n, q):
    """riscala il rumore in modo che solo la frazione piu' alta (1 - q) superi lo zero."""
    a, b = np.quantile(n[::7, ::7], q), np.quantile(n[::7, ::7], 0.9995)
    return np.clip((n - a) / (b - a), 0, 1)


def rumore(d, scala, ottave=5, seme=0):
    """fbm 3D campionato lungo le direzioni d (H, W, 3)."""
    tot = np.zeros(d.shape[:2])
    amp, norm = 1.0, 0.0
    for o in range(ottave):
        g = _griglie[(seme + o) % len(_griglie)]
        p = d * scala * (2 ** o) + 7.3 * (o + seme)
        tot += amp * map_coordinates(g, [p[..., 0], p[..., 1], p[..., 2]], order=3, mode="grid-wrap")
        norm += amp
        amp *= 0.5
    return tot / norm


def ruota(d, asse, ang):
    asse = np.asarray(asse, float) / np.linalg.norm(asse)
    c, s = np.cos(ang), np.sin(ang)
    return d * c + np.cross(asse, d) * s + asse * (d @ asse)[..., None] * (1 - c)


img = np.zeros((H, W, 3))
img += np.array([0.010, 0.011, 0.020])  # fondo blu notte

# --- Via Lattea: una fascia lungo un grande cerchio inclinato
Dm = ruota(D, [1, 0, 0.35], np.radians(62))
h = Dm[..., 1]                       # distanza (seno) dal piano della galassia
band = np.exp(-(h / 0.17) ** 2)
nucleo = np.exp(-((Dm[..., 2] - 1.0) ** 2) / 0.35) * np.exp(-(h / 0.12) ** 2)
n1 = rumore(D, 3.0, 6, 0)
n2 = rumore(D, 9.0, 5, 3)
nube = quota(n1, 0.35) ** 0.9
polvere = quota(rumore(D, 6.0, 5, 5), 0.55) ** 0.7   # bande scure di polvere
luce_mw = (band * (0.35 + 0.9 * nube) + nucleo * 0.9) * (1 - 0.75 * polvere * band)
colore_mw = np.stack([0.70 + 0.30 * nucleo, 0.68 + 0.14 * nucleo, 0.92 - 0.35 * nucleo], -1)
img += luce_mw[..., None] * colore_mw * 0.26
img += (band * quota(n2, 0.5) ** 2)[..., None] * np.array([0.25, 0.22, 0.30]) * 0.5

# --- nebulose colorate, tenui, sparse
for k, (col, scala, soglia, forza) in enumerate([
        ([0.62, 0.14, 0.30], 2.2, 0.93, 0.75),   # rossa (idrogeno)
        ([0.10, 0.34, 0.62], 2.6, 0.94, 0.70),   # azzurra
        ([0.42, 0.16, 0.62], 1.8, 0.95, 0.65),   # viola
        ([0.10, 0.45, 0.40], 2.4, 0.965, 0.5)]):  # verde acqua
    n = rumore(D, scala, 6, 10 + k * 2)
    m = quota(n, soglia - 0.05) ** 1.9
    dett = 0.4 + 1.2 * quota(rumore(D, scala * 5, 4, 20 + k), 0.2)
    img += (m * dett * forza)[..., None] * np.array(col)

img = gaussian_filter(img, sigma=(1.0, 1.0, 0))


def punto(img, x, y, r, col, alone=0.0):
    """stella morbida (gaussiana), con alone opzionale; x avvolge orizzontalmente."""
    R = int(max(2, r * 4 + alone * 10))
    ys = np.arange(max(0, int(y) - R), min(H, int(y) + R + 1))
    xs = np.arange(int(x) - R, int(x) + R + 1)
    if len(ys) == 0:
        return
    X, Y = np.meshgrid(xs, ys)
    d2 = (X - x) ** 2 + (Y - y) ** 2
    v = np.exp(-d2 / (2 * r * r))
    if alone > 0:
        v = v + alone * 0.08 * np.exp(-d2 / (2 * (r * 6) ** 2))
    img[Y, X % W] += v[..., None] * np.array(col)


def colore_stella():
    t = rng.random()
    if t < 0.12:
        return np.array([0.62, 0.72, 1.0])   # blu-bianca
    if t < 0.55:
        return np.array([0.95, 0.95, 1.0])
    if t < 0.80:
        return np.array([1.0, 0.92, 0.75])   # gialla
    if t < 0.94:
        return np.array([1.0, 0.75, 0.55])   # arancio
    return np.array([1.0, 0.58, 0.45])       # rossa


def direzione_casuale(n, piu_nella_fascia=0.0):
    v = rng.normal(size=(n, 3))
    v /= np.linalg.norm(v, axis=1, keepdims=True)
    return v


def a_pixel(v):
    lo = np.arctan2(v[:, 0], v[:, 2])
    la = np.arcsin(np.clip(v[:, 1], -1, 1))
    return (lo + np.pi) / (2 * np.pi) * W, (np.pi / 2 - la) / np.pi * H, la


# --- stelle: polvere fittissima (anche addensata nella Via Lattea) + stelle vere
k = W / 4096
dens = band  # le stelle si addensano nella fascia
n_polvere = int(160000 * k * k)
yy = rng.integers(0, H, n_polvere * 3)
xx = rng.integers(0, W, n_polvere * 3)
p_acc = np.cos(lat[yy]) * (0.35 + 0.65 * dens[yy, xx])
tieni = rng.random(len(yy)) < p_acc
yy, xx = yy[tieni][:n_polvere], xx[tieni][:n_polvere]
lum = rng.random(len(yy)) ** 3 * 0.55 + 0.05
img[yy, xx] += lum[:, None] * np.array([0.9, 0.9, 1.0])

v = direzione_casuale(int(5000 * k))
xs, ys, la = a_pixel(v)
for x, y, l in zip(xs, ys, la):
    m = rng.random() ** 4
    r = (0.55 + 1.1 * m) * k / max(np.cos(l), 0.25) ** 0.0
    punto(img, x, y, r, colore_stella() * (0.35 + 1.0 * m))

# poche stelle brillanti con alone e piccole punte di diffrazione
v = direzione_casuale(int(55 * k) + 20)
xs, ys, la = a_pixel(v)
for x, y, l in zip(xs, ys, la):
    c = colore_stella()
    r = (1.3 + rng.random() * 1.0) * k
    punto(img, x, y, r, c * 1.2, alone=1.0)
    L = int(18 * k * (0.6 + rng.random()))
    for dx in range(-L, L + 1):
        f = (1 - abs(dx) / (L + 1)) ** 2 * 0.25
        img[int(y) % H, (int(x) + dx) % W] += c * f
        if 0 <= int(y) + dx < H:
            img[int(y) + dx, int(x) % W] += c * f

# --- galassie lontane: spirali ed ellittiche, piccole e inclinate
def galassia(img, cx, cy, R, incl, ang, col, bracci=2, spirale=True):
    S = int(R * 1.6)
    ys = np.arange(max(0, int(cy) - S), min(H, int(cy) + S + 1))
    xs = np.arange(int(cx) - S, int(cx) + S + 1)
    X, Y = np.meshgrid(xs, ys)
    dx, dy = X - cx, Y - cy
    ca, sa = np.cos(ang), np.sin(ang)
    u = dx * ca + dy * sa
    w = (-dx * sa + dy * ca) / incl
    r = np.sqrt(u * u + w * w) / R
    th = np.arctan2(w, u)
    disco = np.exp(-r * 3.2)
    bulbo = np.exp(-(r / 0.13) ** 2)
    if spirale:
        braccio = 0.5 + 0.5 * np.cos(bracci * (th - 4.2 * np.log(r + 0.05)))
        v = disco * (0.25 + 0.95 * braccio ** 3) + bulbo * 1.4
    else:
        v = np.exp(-r * 4.5) * 1.3
    v = v * (r < 1.25)
    tinta = np.stack([np.full_like(v, col[0]), np.full_like(v, col[1]), np.full_like(v, col[2])], -1)
    tinta = tinta * (1 - bulbo[..., None]) + np.array([1.0, 0.9, 0.7]) * bulbo[..., None]
    img[Y, X % W] += v[..., None] * tinta * 0.55


for i in range(9):
    while True:
        cx, cy = rng.random() * W, (0.18 + 0.64 * rng.random()) * H
        if band[int(cy), int(cx) % W] < 0.3:   # fuori dalla Via Lattea, dove si vedono meglio
            break
    R = (14 + rng.random() * 34) * k * (2.2 if i == 0 else 1)
    col = [np.array([0.7, 0.78, 1.0]), np.array([1.0, 0.85, 0.7]), np.array([0.85, 0.75, 1.0])][i % 3]
    galassia(img, cx, cy, R, 0.25 + rng.random() * 0.7, rng.random() * np.pi, col,
             bracci=2 if i % 3 else 3, spirale=(i % 4 != 3))

# compressione morbida dei toni: niente bianchi bruciati
img = 1 - np.exp(-img * 1.35)
img = np.clip(img * 0.97, 0, 0.96) ** 0.95
out = (img * 255).astype(np.uint8)
Image.fromarray(out).save("grafica/cielo/universo.webp", quality=88, method=6)
print("scritto grafica/cielo/universo.webp", W, "x", H)
