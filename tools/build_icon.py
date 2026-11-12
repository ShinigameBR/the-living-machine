"""Gera o icone pixel art (32x32) em SVG e ICO.

O desenho e feito numa grade de 32x32 e ampliado com vizinho mais proximo,
garantindo blocos nitidos em qualquer tamanho. Saidas:
  icon.svg  - usado pelo projeto (config/icon)
  icon.ico  - usado pelo executavel Windows
"""

from __future__ import annotations

import io
import math
import struct
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
W = H = 32
CX, CY = 15.5, 15.5

# Paleta curta, terrosa e PSX.
CLEAR = (0, 0, 0, 0)
DEEP = (6, 9, 7, 255)
BG0 = (10, 15, 11, 255)
BG1 = (13, 20, 15, 255)
BG2 = (17, 25, 19, 255)
FRAME = (44, 54, 44, 255)
FRAME_HI = (76, 90, 70, 255)
FRAME_LO = (24, 31, 25, 255)
RUST = (122, 86, 44, 255)
RING = (122, 132, 109, 255)
RING_HI = (160, 168, 139, 255)
RING_LO = (74, 88, 70, 255)
RING_DARK = (50, 61, 48, 255)
EMBER2 = (96, 57, 22, 255)
ORANGE = (162, 94, 33, 255)
AMBER = (219, 144, 52, 255)
GOLD = (247, 190, 100, 255)
HOT = (255, 230, 167, 255)
TEAL = (123, 226, 208, 255)
TEAL_HI = (198, 255, 243, 255)
TEAL_DIM = (54, 103, 95, 255)
LEAF = (95, 125, 75, 255)
LEAF_HI = (122, 153, 92, 255)

grid = [[CLEAR for _ in range(W)] for _ in range(H)]


def put(x: int, y: int, color: tuple[int, int, int, int]) -> None:
    if 0 <= x < W and 0 <= y < H:
        grid[y][x] = color


def get(x: int, y: int) -> tuple[int, int, int, int]:
    if 0 <= x < W and 0 <= y < H:
        return grid[y][x]
    return CLEAR


def corner_cut(x: int, y: int) -> bool:
    """Cantos em degraus: leitura de pixel art, nao de vetor arredondado."""
    if x + y < 3:
        return True
    if (W - 1 - x) + y < 3:
        return True
    if x + (H - 1 - y) < 3:
        return True
    if (W - 1 - x) + (H - 1 - y) < 3:
        return True
    return False


# --- Chassi com moldura em relevo -------------------------------------------
for y in range(H):
    for x in range(W):
        if corner_cut(x, y):
            continue
        edge = min(x, y, W - 1 - x, H - 1 - y)
        if edge < 2:
            if x <= 2 or y <= 2:
                color = FRAME_HI
            elif x >= W - 3 or y >= H - 3:
                color = FRAME_LO
            else:
                color = FRAME
            put(x, y, color)

# Interior: gradiente escuro com dither ordenado.
for y in range(2, H - 2):
    for x in range(2, W - 2):
        if corner_cut(x, y):
            continue
        t = (y - 2) / (H - 5)
        checker = (x + y) % 2 == 0
        if t < 0.28:
            color = BG2 if checker else BG1
        elif t < 0.7:
            color = BG1 if checker else BG0
        else:
            color = BG0 if checker else DEEP
        put(x, y, color)

# Estrelas / sujeira quadrada, bem espacadas.
for sx, sy, color in (
    (5, 4, FRAME_HI),
    (26, 5, FRAME),
    (27, 10, TEAL_DIM),
    (8, 12, FRAME),
    (24, 23, FRAME),
    (5, 24, FRAME_LO),
    (27, 21, FRAME_HI),
    (13, 4, FRAME_LO),
):
    put(sx, sy, color)

# --- Anel de concreto quebrado (4 arcos com falhas nas diagonais) ----------
for y in range(H):
    for x in range(W):
        if get(x, y)[3] == 0:
            continue
        dx = x - CX
        dy = y - CY
        r = math.hypot(dx, dy)
        if not (9.4 <= r <= 12.4):
            continue
        ang = math.degrees(math.atan2(dy, dx))
        gap = min(abs(((ang - base + 180.0) % 360.0) - 180.0) for base in (45.0, 135.0, -45.0, -135.0))
        if gap < 11.0:
            continue
        light = -dx - dy
        if r < 10.1:
            color = RING_DARK
        elif light > 3.0:
            color = RING_HI
        elif light < -4.0:
            color = RING_LO
        else:
            color = RING
        if (x * 7 + y * 3) % 23 == 0:
            color = RUST
        put(x, y, color)

# --- Nucleo de diamante -----------------------------------------------------
for y in range(H):
    for x in range(W):
        if get(x, y)[3] == 0:
            continue
        d = abs(x - CX) + abs(y - CY)
        if d > 9.2:
            continue
        if d > 8.2:
            # Contorno escuro com bisel quente em cima/na esquerda.
            if (x - CX) + (y - CY) < -2.0:
                color = GOLD
            elif (x - CX) + (y - CY) > 3.0:
                color = EMBER2
            else:
                color = (43, 30, 14, 255)
            put(x, y, color)
            continue
        # Gradiente vertical com dither: quente em cima, ferrugem embaixo.
        checker = (x + y) % 2 == 0
        t = (y - (CY - 8.2)) / 16.4
        if t < 0.28:
            color = HOT if not checker else GOLD
        elif t < 0.55:
            color = GOLD if not checker else AMBER
        elif t < 0.8:
            color = AMBER if not checker else ORANGE
        else:
            color = ORANGE if not checker else EMBER2
        put(x, y, color)

# Bisel interno do diamante.
for y in range(H):
    for x in range(W):
        if get(x, y)[3] == 0:
            continue
        d = abs(x - CX) + abs(y - CY)
        if 6.0 <= d <= 6.35 and (x + y) % 2 == 0:
            put(x, y, (120, 71, 26, 255))

# --- Slit vivo --------------------------------------------------------------
for y in range(9, 24):
    for x in range(14, 18):
        put(x, y, (16, 12, 7, 255))
for y in range(10, 23):
    for x in range(15, 17):
        put(x, y, TEAL_DIM)
for y in range(11, 22):
    put(15, y, TEAL)
for y in range(12, 18):
    put(15, y, TEAL_HI)
put(16, 12, (168, 240, 226, 255))

# Brilho curto do slit sobre o diamante.
for x, y, color in ((13, 12, (255, 214, 140, 255)), (18, 20, (255, 196, 110, 255))):
    if get(x, y)[3] != 0:
        put(x, y, color)

# --- Vegetacao teimosa e indicadores ---------------------------------------
for x, y, color in (
    (2, 28, LEAF),
    (3, 27, LEAF_HI),
    (4, 26, LEAF),
    (4, 29, LEAF),
    (5, 28, LEAF),
    (3, 25, LEAF_HI),
    (28, 4, LEAF),
    (29, 5, LEAF),
    (28, 6, LEAF_HI),
    (2, 4, RUST),
    (2, 5, (74, 55, 30, 255)),
    (28, 27, TEAL_DIM),
    (29, 27, TEAL_DIM),
):
    put(x, y, color)

# --- Exporta SVG (runs horizontais, bordas nitidas) -------------------------
rects: list[str] = []
for y in range(H):
    x = 0
    while x < W:
        color = grid[y][x]
        if color[3] == 0:
            x += 1
            continue
        start = x
        while x < W and grid[y][x] == color:
            x += 1
        hex_color = "#{:02x}{:02x}{:02x}".format(*color[:3])
        rects.append(
            f'  <rect x="{start}" y="{y}" width="{x - start}" height="1" fill="{hex_color}"/>'
        )

svg = (
    '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" '
    'viewBox="0 0 32 32" shape-rendering="crispEdges">\n'
    "  <!-- Pixel art 32x32; ampliado em blocos de 4px. -->\n"
    + "\n".join(rects)
    + "\n</svg>\n"
)
(ROOT / "icon.svg").write_text(svg, encoding="utf-8")

# --- Exporta ICO com PNGs em vizinho mais proximo ---------------------------
base = Image.new("RGBA", (W, H))
base.putdata([grid[y][x] for y in range(H) for x in range(W)])

sizes = [16, 24, 32, 48, 64, 128, 256]
payloads: list[tuple[int, bytes]] = []
for size in sizes:
    img = base.resize((size, size), Image.Resampling.NEAREST)
    buf = io.BytesIO()
    img.save(buf, format="PNG", optimize=True)
    payloads.append((size, buf.getvalue()))

header = struct.pack("<HHH", 0, 1, len(payloads))
offset = 6 + 16 * len(payloads)
entries = bytearray()
blobs = bytearray()
for size, data in payloads:
    dim = 0 if size >= 256 else size
    entries += struct.pack("<BBBBHHII", dim, dim, 0, 0, 1, 32, len(data), offset)
    blobs += data
    offset += len(data)
(ROOT / "icon.ico").write_bytes(header + bytes(entries) + bytes(blobs))

# --- Previa ASCII no terminal ----------------------------------------------
glyphs = {
    CLEAR: " ",
    DEEP: ".",
    BG0: ",",
    BG1: ":",
    BG2: ";",
    FRAME: "F",
    FRAME_HI: "H",
    FRAME_LO: "f",
    RUST: "r",
    RING: "C",
    RING_HI: "D",
    RING_LO: "c",
    RING_DARK: "d",
    (43, 30, 14, 255): "k",
    (16, 12, 7, 255): "b",
    (120, 71, 26, 255): "u",
    (255, 214, 140, 255): "y",
    (255, 196, 110, 255): "Y",
    (74, 55, 30, 255): "e",
    (168, 240, 226, 255): "w",
    EMBER2: "=",
    ORANGE: "o",
    AMBER: "*",
    GOLD: "@",
    HOT: "%",
    TEAL: "T",
    TEAL_HI: "W",
    TEAL_DIM: "t",
    LEAF: "v",
    LEAF_HI: "V",
}
print("\n".join("".join(glyphs.get(grid[y][x], "?") for x in range(W)) for y in range(H)))
print(f"\nicon.svg: {(ROOT / 'icon.svg').stat().st_size} bytes")
print(f"icon.ico: {(ROOT / 'icon.ico').stat().st_size} bytes ({', '.join(map(str, sizes))})")
