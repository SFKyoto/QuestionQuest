"""Arte própria para os 5 itens em L e o Cartaz de Procurado (64 px por casa).

Gera PNGs em content/base/art/items/ com supersampling 4×, contornos escuros,
sombras/luzes em múltiplas camadas e garantia matemática de transparência total
nas casas vazias dos itens em L.

Não grava a marca "Source: game-icons.net", então tools/art/make_item_icons.py
trata estes arquivos como desenho próprio e nunca os sobrescreve.

Uso:
  python tools/art/make_custom_item_icons.py
"""
import os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT_DIR = os.path.join(ROOT, "content", "base", "art", "items")
CELL = 64
SS = 4  # supersampling 4×


def new_canvas(cw: int, ch: int) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (cw * CELL * SS, ch * CELL * SS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def add_outline(img: Image.Image, width_px: int = 3, color=(20, 14, 14, 255)) -> Image.Image:
    alpha = img.getchannel("A")
    ring = alpha.filter(ImageFilter.MaxFilter(width_px * SS * 2 + 1))
    bg = Image.new("RGBA", img.size, color[:3] + (0,))
    bg.putalpha(ring)
    return Image.alpha_composite(bg, img)


def finalize(img: Image.Image, cw: int, ch: int, occupied: list[tuple[int, int]], name: str) -> Image.Image:
    out = add_outline(img, width_px=3, color=(18, 13, 13, 255))
    # Garante transparência absoluta nas casas vazias do formato em L
    occ_set = set(occupied)
    px = out.load()
    cs = CELL * SS
    for cy in range(ch):
        for cx in range(cw):
            if (cx, cy) not in occ_set:
                for y in range(cy * cs, (cy + 1) * cs):
                    for x in range(cx * cs, (cx + 1) * cs):
                        px[x, y] = (0, 0, 0, 0)
    final = out.resize((cw * CELL, ch * CELL), Image.LANCZOS)
    # Verifica no arquivo final que as casas vazias têm 0 pixels visíveis
    fpx = final.load()
    for cy in range(ch):
        for cx in range(cw):
            if (cx, cy) not in occ_set:
                for y in range(cy * CELL, (cy + 1) * CELL):
                    for x in range(cx * CELL, (cx + 1) * CELL):
                        assert fpx[x, y][3] == 0, f"{name}: pixel não transparente em casa vazia ({cx},{cy}) [{x},{y}]"
    dest = os.path.join(OUT_DIR, f"{name}.png")
    final.save(dest)
    print(f"gerado: {dest} ({cw * CELL}x{ch * CELL})")
    return final


def make_first_mountain_hammer():
    # shape [[0,0],[1,0],[0,1],[0,2]] -> 128x192
    cw, ch = 2, 3
    img, d = new_canvas(cw, ch)
    s = SS

    # Cabo reforçado descendo por [0,0] -> [0,1] -> [0,2]
    d.rounded_rectangle([24 * s, 40 * s, 40 * s, 168 * s], radius=4 * s, fill=(92, 62, 42, 255))
    d.rectangle([24 * s, 40 * s, 29 * s, 168 * s], fill=(122, 86, 58, 255))
    d.rectangle([36 * s, 40 * s, 40 * s, 168 * s], fill=(64, 42, 28, 255))
    # Faixas de couro cruzadas no cabo
    for y in range(74, 152, 16):
        d.polygon([(22 * s, y * s), (42 * s, (y + 8) * s), (42 * s, (y + 13) * s), (22 * s, (y + 5) * s)],
                  fill=(56, 38, 28, 255))
    # Pomo dourado na base [0,2]
    d.polygon([(20 * s, 166 * s), (44 * s, 166 * s), (48 * s, 175 * s), (32 * s, 184 * s), (16 * s, 175 * s)],
              fill=(206, 158, 62, 255))
    d.polygon([(20 * s, 166 * s), (32 * s, 166 * s), (32 * s, 184 * s), (16 * s, 175 * s)],
              fill=(238, 198, 96, 255))
    # Anel de colar dourado sob a cabeça
    d.rounded_rectangle([18 * s, 54 * s, 46 * s, 63 * s], radius=2 * s, fill=(212, 164, 68, 255))

    # Cabeça monumental de pedra esculpida ocupando [0,0] e [1,0]
    head = [(10 * s, 16 * s), (18 * s, 9 * s), (108 * s, 9 * s), (118 * s, 18 * s),
            (118 * s, 46 * s), (108 * s, 55 * s), (18 * s, 55 * s), (10 * s, 48 * s)]
    d.polygon(head, fill=(116, 98, 86, 255))
    # Chanfro iluminado no topo
    d.polygon([(14 * s, 18 * s), (19 * s, 12 * s), (107 * s, 12 * s), (114 * s, 19 * s),
               (106 * s, 25 * s), (20 * s, 25 * s)], fill=(158, 136, 120, 255))
    # Sombra inferior
    d.polygon([(14 * s, 46 * s), (114 * s, 46 * s), (107 * s, 53 * s), (19 * s, 53 * s)],
              fill=(78, 62, 54, 255))
    # Faixas douradas e runas
    d.rectangle([20 * s, 9 * s, 28 * s, 55 * s], fill=(218, 172, 72, 255))
    d.rectangle([98 * s, 9 * s, 106 * s, 55 * s], fill=(218, 172, 72, 255))
    d.rectangle([20 * s, 9 * s, 23 * s, 55 * s], fill=(248, 214, 120, 255))
    d.rectangle([98 * s, 9 * s, 101 * s, 55 * s], fill=(248, 214, 120, 255))
    # Emblema de montanha rúnico brilhante no centro
    d.polygon([(46 * s, 44 * s), (63 * s, 20 * s), (80 * s, 44 * s)], fill=(255, 218, 106, 255))
    d.polygon([(54 * s, 44 * s), (63 * s, 28 * s), (72 * s, 44 * s)], fill=(104, 82, 68, 255))
    # Pino dourado no topo do cabo
    d.rounded_rectangle([24 * s, 7 * s, 40 * s, 14 * s], radius=2 * s, fill=(238, 194, 86, 255))
    finalize(img, cw, ch, [(0, 0), (1, 0), (0, 1), (0, 2)], "first_mountain_hammer")


def make_stone_hammer():
    # shape [[0,0],[1,0],[0,1]] -> 128x128
    cw, ch = 2, 2
    img, d = new_canvas(cw, ch)
    s = SS

    # Cabo de madeira robusto descendo em [0,1]
    d.rounded_rectangle([24 * s, 46 * s, 40 * s, 114 * s], radius=4 * s, fill=(138, 92, 54, 255))
    d.rectangle([24 * s, 48 * s, 29 * s, 112 * s], fill=(176, 122, 76, 255))
    d.rectangle([36 * s, 48 * s, 40 * s, 112 * s], fill=(96, 62, 34, 255))
    # Base do cabo
    d.rounded_rectangle([21 * s, 108 * s, 43 * s, 119 * s], radius=3 * s, fill=(106, 70, 42, 255))

    # Cabeça chanfrada de pedra ocupando [0,0] e [1,0]
    head = [(11 * s, 17 * s), (20 * s, 11 * s), (108 * s, 13 * s), (118 * s, 22 * s),
            (116 * s, 44 * s), (104 * s, 53 * s), (18 * s, 54 * s), (10 * s, 44 * s)]
    d.polygon(head, fill=(166, 140, 102, 255))
    # Luz superior e sombra inferior
    d.polygon([(13 * s, 19 * s), (21 * s, 13 * s), (107 * s, 15 * s), (114 * s, 22 * s),
               (106 * s, 28 * s), (18 * s, 28 * s)], fill=(208, 182, 140, 255))
    d.polygon([(13 * s, 44 * s), (112 * s, 44 * s), (103 * s, 51 * s), (19 * s, 52 * s)],
              fill=(116, 94, 66, 255))
    # Rachaduras de pedra
    d.line([(68 * s, 15 * s), (63 * s, 29 * s), (70 * s, 36 * s)], fill=(86, 68, 48, 255), width=2 * s)
    d.line([(92 * s, 48 * s), (86 * s, 36 * s)], fill=(86, 68, 48, 255), width=2 * s)
    # Amarração de couro em X na junção [0,0]
    d.polygon([(18 * s, 14 * s), (26 * s, 14 * s), (44 * s, 53 * s), (36 * s, 53 * s)], fill=(112, 68, 38, 255))
    d.polygon([(38 * s, 14 * s), (46 * s, 14 * s), (26 * s, 53 * s), (18 * s, 53 * s)], fill=(96, 56, 30, 255))
    d.rounded_rectangle([19 * s, 50 * s, 45 * s, 58 * s], radius=2 * s, fill=(132, 82, 44, 255))
    finalize(img, cw, ch, [(0, 0), (1, 0), (0, 1)], "stone_hammer")


def make_quarry_maul():
    # shape [[0,0],[1,0],[0,1]] -> 128x128
    cw, ch = 2, 2
    img, d = new_canvas(cw, ch)
    s = SS

    # Cabo reforçado com chapas de ferro em [0,1]
    d.rounded_rectangle([25 * s, 44 * s, 39 * s, 114 * s], radius=3 * s, fill=(98, 66, 46, 255))
    d.rectangle([25 * s, 44 * s, 29 * s, 114 * s], fill=(136, 94, 66, 255))
    for y in (68, 88, 108):
        d.rounded_rectangle([22 * s, y * s, 42 * s, (y + 6) * s], radius=2 * s, fill=(118, 124, 134, 255))
    # Ponta inferior de ferro
    d.polygon([(23 * s, 112 * s), (41 * s, 112 * s), (32 * s, 121 * s)], fill=(144, 150, 160, 255))

    # Lado esquerdo: marreta quadrada pesada em [0,0]
    d.rounded_rectangle([9 * s, 11 * s, 56 * s, 52 * s], radius=4 * s, fill=(122, 102, 92, 255))
    d.rectangle([12 * s, 14 * s, 54 * s, 24 * s], fill=(166, 146, 134, 255))
    d.rectangle([12 * s, 42 * s, 54 * s, 50 * s], fill=(82, 66, 58, 255))
    # Rebites metálicos
    for rx, ry in [(16, 28), (16, 36), (48, 28), (48, 36)]:
        d.ellipse([(rx - 2.5) * s, (ry - 2.5) * s, (rx + 2.5) * s, (ry + 2.5) * s], fill=(208, 200, 184, 255))

    # Lado direito: picareta afiada estendendo-se para [1,0]
    d.polygon([(54 * s, 19 * s), (116 * s, 26 * s), (119 * s, 32 * s), (104 * s, 40 * s), (54 * s, 44 * s)],
              fill=(136, 144, 156, 255))
    d.polygon([(54 * s, 19 * s), (116 * s, 26 * s), (119 * s, 32 * s), (54 * s, 32 * s)],
              fill=(188, 196, 208, 255))
    # Faixa de bronze/ouro na junção
    d.rounded_rectangle([46 * s, 14 * s, 58 * s, 49 * s], radius=2 * s, fill=(192, 146, 78, 255))
    finalize(img, cw, ch, [(0, 0), (1, 0), (0, 1)], "quarry_maul")


def make_tide_jar():
    # shape [[0,0],[1,0],[0,1]] -> 128x128
    cw, ch = 2, 2
    img, d = new_canvas(cw, ch)
    s = SS

    # Jorro luminoso de água arqueando do gargalo [0,0] para [1,0]
    stream = [(36 * s, 22 * s), (56 * s, 10 * s), (86 * s, 12 * s), (114 * s, 24 * s),
              (118 * s, 38 * s), (108 * s, 48 * s), (94 * s, 42 * s), (84 * s, 30 * s),
              (62 * s, 28 * s), (42 * s, 34 * s)]
    d.polygon(stream, fill=(56, 156, 232, 255))
    # Espuma/brilho na crista da onda
    crest = [(46 * s, 21 * s), (62 * s, 14 * s), (88 * s, 16 * s), (106 * s, 24 * s),
             (98 * s, 28 * s), (80 * s, 22 * s), (58 * s, 23 * s)]
    d.polygon(crest, fill=(166, 228, 255, 255))
    # Gotículas dentro de [1,0]
    d.ellipse([76 * s, 40 * s, 85 * s, 49 * s], fill=(120, 206, 255, 255))
    d.ellipse([108 * s, 46 * s, 117 * s, 54 * s], fill=(184, 236, 255, 255))
    d.ellipse([90 * s, 47 * s, 96 * s, 53 * s], fill=(150, 222, 255, 255))

    # Alça esquerda da ânfora
    d.arc([7 * s, 38 * s, 28 * s, 72 * s], 90, 270, fill=(36, 104, 178, 255), width=6 * s)
    # Corpo principal da ânfora azul em [0,0] e [0,1]
    body = [(21 * s, 24 * s), (43 * s, 24 * s), (40 * s, 40 * s), (53 * s, 56 * s),
            (54 * s, 84 * s), (45 * s, 106 * s), (41 * s, 116 * s), (23 * s, 116 * s),
            (19 * s, 106 * s), (10 * s, 84 * s), (11 * s, 56 * s), (24 * s, 40 * s)]
    d.polygon(body, fill=(42, 128, 212, 255))
    # Iluminação esquerda / sombra direita
    d.polygon([(24 * s, 40 * s), (33 * s, 40 * s), (31 * s, 112 * s), (21 * s, 104 * s),
               (13 * s, 82 * s), (14 * s, 58 * s)], fill=(78, 168, 244, 255))
    d.ellipse([18 * s, 54 * s, 25 * s, 78 * s], fill=(162, 224, 255, 255))
    # Faixa ondulada dourada/clara na barriga do jarro
    d.rectangle([12 * s, 74 * s, 52 * s, 82 * s], fill=(224, 194, 112, 255))
    d.rectangle([12 * s, 76 * s, 52 * s, 80 * s], fill=(246, 224, 154, 255))
    # Borda do gargalo e base
    d.rounded_rectangle([16 * s, 18 * s, 48 * s, 28 * s], radius=4 * s, fill=(76, 164, 238, 255))
    d.ellipse([20 * s, 20 * s, 44 * s, 26 * s], fill=(22, 72, 134, 255))
    d.rounded_rectangle([19 * s, 110 * s, 45 * s, 119 * s], radius=3 * s, fill=(32, 92, 162, 255))
    finalize(img, cw, ch, [(0, 0), (1, 0), (0, 1)], "tide_jar")


def make_grimoire():
    # shape [[0,0],[1,0],[1,1]] -> 128x128 (casa [0,1] vazia!)
    cw, ch = 2, 2
    img, d = new_canvas(cw, ch)
    s = SS

    # Fita marcadora carmesim e sigilo arcano descendo em [1,1]
    d.polygon([(82 * s, 46 * s), (98 * s, 46 * s), (98 * s, 112 * s), (90 * s, 102 * s), (82 * s, 114 * s)],
              fill=(196, 48, 62, 255))
    d.polygon([(84 * s, 46 * s), (90 * s, 46 * s), (90 * s, 102 * s), (84 * s, 110 * s)],
              fill=(232, 82, 92, 255))
    # Selo dourado na ponta da fita em [1,1] (opaco para o contorno ficar limpo)
    d.polygon([(91 * s, 68 * s), (105 * s, 86 * s), (91 * s, 104 * s), (77 * s, 86 * s)],
              fill=(248, 208, 104, 255))
    d.polygon([(91 * s, 74 * s), (98 * s, 86 * s), (91 * s, 98 * s), (84 * s, 86 * s)],
              fill=(198, 56, 78, 255))
    # Pequena estrela arcana
    d.polygon([(111 * s, 64 * s), (114 * s, 70 * s), (120 * s, 73 * s), (114 * s, 76 * s),
               (111 * s, 82 * s), (108 * s, 76 * s), (102 * s, 73 * s), (108 * s, 70 * s)],
              fill=(255, 224, 130, 255))

    # Capa aberta vermelha escura com cantoneiras douradas em [0,0] e [1,0]
    d.rounded_rectangle([10 * s, 13 * s, 118 * s, 53 * s], radius=4 * s, fill=(146, 36, 44, 255))
    d.rounded_rectangle([10 * s, 13 * s, 118 * s, 19 * s], radius=2 * s, fill=(214, 168, 68, 255))
    d.rounded_rectangle([10 * s, 47 * s, 118 * s, 53 * s], radius=2 * s, fill=(192, 144, 52, 255))
    # Páginas de pergaminho abertas
    left_page = [(16 * s, 16 * s), (62 * s, 19 * s), (62 * s, 48 * s), (16 * s, 45 * s)]
    right_page = [(66 * s, 19 * s), (112 * s, 16 * s), (112 * s, 45 * s), (66 * s, 48 * s)]
    d.polygon(left_page, fill=(238, 224, 192, 255))
    d.polygon(right_page, fill=(224, 206, 170, 255))
    # Lombada central
    d.rectangle([60 * s, 16 * s, 68 * s, 51 * s], fill=(104, 26, 34, 255))
    # Linhas de texto rúnico na página esquerda
    for y in (24, 30, 36):
        d.line([(23 * s, y * s), (54 * s, (y + 1) * s)], fill=(96, 68, 52, 255), width=2 * s)
    # Runa geométrica vermelha na página direita
    d.ellipse([78 * s, 21 * s, 100 * s, 43 * s], outline=(182, 42, 54, 255), width=2 * s)
    d.polygon([(89 * s, 23 * s), (97 * s, 38 * s), (81 * s, 38 * s)], outline=(182, 42, 54, 255), width=2 * s)
    finalize(img, cw, ch, [(0, 0), (1, 0), (1, 1)], "grimoire")


def make_wanted_poster():
    # shape [[0,0]] -> 64x64
    cw, ch = 1, 1
    img, d = new_canvas(cw, ch)
    s = SS

    # Pergaminho envelhecido
    d.rounded_rectangle([10 * s, 7 * s, 54 * s, 57 * s], radius=3 * s, fill=(224, 196, 146, 255))
    d.rectangle([10 * s, 7 * s, 54 * s, 15 * s], fill=(242, 218, 170, 255))
    d.rectangle([13 * s, 10 * s, 51 * s, 54 * s], outline=(112, 72, 42, 255), width=2 * s)
    # Faixa vermelha "PROCURADO"
    d.rectangle([16 * s, 13 * s, 48 * s, 20 * s], fill=(178, 36, 40, 255))
    # Silhueta escura no centro com X vermelho por cima
    d.ellipse([25 * s, 24 * s, 39 * s, 37 * s], fill=(64, 42, 36, 255))
    d.polygon([(20 * s, 46 * s), (25 * s, 37 * s), (39 * s, 37 * s), (44 * s, 46 * s)], fill=(64, 42, 36, 255))
    d.line([(21 * s, 24 * s), (43 * s, 46 * s)], fill=(216, 42, 46, 255), width=4 * s)
    d.line([(43 * s, 24 * s), (21 * s, 46 * s)], fill=(216, 42, 46, 255), width=4 * s)
    # Selo de cera vermelho no canto inferior direito
    d.ellipse([39 * s, 44 * s, 53 * s, 58 * s], fill=(196, 36, 40, 255))
    d.ellipse([42 * s, 47 * s, 50 * s, 55 * s], fill=(230, 68, 68, 255))
    finalize(img, cw, ch, [(0, 0)], "wanted_poster")


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    make_first_mountain_hammer()
    make_stone_hammer()
    make_quarry_maul()
    make_tide_jar()
    make_grimoire()
    make_wanted_poster()


if __name__ == "__main__":
    main()
