"""Arte provisória dos itens a partir dos ícones do game-icons.net (CC BY 3.0).

Uso (na raiz do projeto):
  python tools/art/make_item_icons.py <pasta icons-master> --preview <saida.png>
      só monta uma folha de prévia com todos os itens (não mexe no jogo)
  python tools/art/make_item_icons.py <pasta icons-master> --apply
      grava content/base/art/items/<id>.png, põe "image" nos itens e atualiza
      content/base/art/items/CREDITS.md (autor de cada ícone, exigido pela licença)

<pasta icons-master> = o repositório github.com/game-icons/icons descompactado.
Qual ícone vai em cada item: tools/art/item_icons.json.

Cada ícone (silhueta branca de uma cor) é:
  - girado no ângulo que deixa ele MAIOR dentro do retângulo do item (espada na diagonal
    vira em pé num item 1×3); sem esticar;
  - pintado com a cor do item ("color" do JSON), com contorno escuro;
  - salvo a 64 px por casa (o tamanho da tabela docs/imagens-itens.md).
Itens que já têm "image" apontando para outro arquivo não são tocados, e um PNG que não
foi gerado por este script (desenho seu) também não é sobrescrito: vai para a prévia mas
o --apply pula e avisa.
"""
import json, os, re, subprocess, sys, tempfile
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
GODOT = r"E:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe"
CELL = 64
SS = 4                      # supersampling: desenha 4x maior e reduz no fim
RASTER = 768                # tamanho em que o SVG é rasterizado
MARGIN = 5                  # px de folga em volta, no tamanho final
OUTLINE = 3                 # espessura do contorno, no tamanho final
ART_DIR = os.path.join(ROOT, "content", "base", "art", "items")
MARK = "game-icons.net"     # marca gravada no PNG gerado (para não sobrescrever desenho seu)


def load_items():
    return {i["id"]: i for i in json.load(open(f"{ROOT}/content/base/items.json", encoding="utf-8"))}


def load_mapping():
    m = json.load(open(os.environ.get("ITEM_ICONS", f"{ROOT}/tools/art/item_icons.json"), encoding="utf-8"))
    m.pop("_comment", None)
    return m


def find_icons(icons_dir):
    found = {}
    for author in os.listdir(icons_dir):
        d = os.path.join(icons_dir, author)
        if os.path.isdir(d):
            for f in os.listdir(d):
                if f.endswith(".svg"):
                    found.setdefault(f[:-4], (author, os.path.join(d, f)))
    return found


def rasterize(svgs, tmp):
    """{nome: caminho.svg} -> {nome: Image L (máscara)}, via Godot headless."""
    lines = []
    for name, path in svgs.items():
        svg = open(path, encoding="utf-8").read()
        svg = re.sub(r'<path d="M0 0h512v512H0z"\s*/>', "", svg)       # fundo preto do repositório
        src = os.path.join(tmp, name + ".svg")
        open(src, "w", encoding="utf-8").write(svg)
        lines.append(f"{src}|{os.path.join(tmp, name + '.png')}")
    listing = os.path.join(tmp, "list.txt")
    open(listing, "w", encoding="utf-8").write("\n".join(lines))
    subprocess.run([GODOT, "--headless", "--path", ROOT, "-s", "res://tools/art/rasterize_svg.gd",
                    "--", listing, str(RASTER)], check=True, capture_output=True)
    return {n: Image.open(os.path.join(tmp, n + ".png")).getchannel("A") for n in svgs}


def item_size(item):
    return (max(c[0] for c in item["shape"]) + 1, max(c[1] for c in item["shape"]) + 1)


def inner_rect(item):
    """Maior retângulo CHEIO dentro do formato (casas): (x, y, largura, altura).
    Em itens em L o ícone vai nele, para não invadir a casa vazia."""
    cells = {tuple(c) for c in item["shape"]}
    cw, ch = item_size(item)
    best = (0, 0, 1, 1)
    for x in range(cw):
        for y in range(ch):
            for w in range(1, cw - x + 1):
                for h in range(1, ch - y + 1):
                    full = all((x + i, y + j) in cells for i in range(w) for j in range(h))
                    if full and (w * h, max(w, h)) > (best[2] * best[3], max(best[2], best[3])):
                        best = (x, y, w, h)
    return best


def best_rotation(mask, box):
    """Ângulo (múltiplo de 45°) em que a silhueta fica maior dentro de `box`; prefere 0°."""
    best = None
    for angle in (0, 45, -45, 90, 135, -135, 180, -90):
        m = mask.rotate(angle, resample=Image.BICUBIC, expand=True)
        bbox = m.getbbox()
        w, h = bbox[2] - bbox[0], bbox[3] - bbox[1]
        scale = min(box[0] / w, box[1] / h)
        if best is None or scale > best[0] * 1.08:       # só troca se ganhar 8% de tamanho
            best = (scale, angle, m.crop(bbox))
    return best


def place(shape, scale, size, rect):
    """Máscara do tamanho `size` com `shape` reduzido por `scale` e centralizado em `rect`."""
    shape = shape.resize((max(1, int(shape.width * scale)), max(1, int(shape.height * scale))), Image.LANCZOS)
    m = Image.new("L", size, 0)
    m.paste(shape, (rect[0] + (rect[2] - shape.width) // 2, rect[1] + (rect[3] - shape.height) // 2))
    return m


def fit_clipped(item, mask, size, pad, max_lost=0.05):
    """Item em L: o ícone no retângulo inteiro, apagando o que cai nas casas vazias; só vale
    se perder no máximo `max_lost` do desenho. Devolve (escala, máscara) ou None."""
    cells = Image.new("L", size, 0)
    d = ImageDraw.Draw(cells)
    for c in item["shape"]:
        x, y = c[0] * CELL * SS, c[1] * CELL * SS
        d.rectangle([x, y, x + CELL * SS - 1, y + CELL * SS - 1], fill=255)
    cells = cells.filter(ImageFilter.MinFilter(pad * 2 + 1))       # folga nas bordas das casas
    best = None
    for angle in (0, 45, -45, 90, 135, -135, 180, -90):
        r = mask.rotate(angle, resample=Image.BICUBIC, expand=True)
        r = r.crop(r.getbbox())
        for shrink in (1.0, 0.9, 0.8):
            scale = min((size[0] - 2 * pad) / r.width, (size[1] - 2 * pad) / r.height) * shrink
            w, h = int(r.width * scale), int(r.height * scale)
            for ax in (0.0, 0.5, 1.0):               # encostado à esquerda, centro, direita
                for ay in (0.0, 0.5, 1.0):           # em cima, centro, embaixo
                    x = pad + int((size[0] - 2 * pad - w) * ax)
                    y = pad + int((size[1] - 2 * pad - h) * ay)
                    m = place(r, scale, size, (x, y, w, h))
                    kept = ImageChops.multiply(m, cells)
                    total = sum(i * n for i, n in enumerate(m.histogram()))
                    lost = 1 - sum(i * n for i, n in enumerate(kept.histogram())) / max(total, 1)
                    if lost <= max_lost and (best is None or scale > best[0]):
                        best = (scale, kept)
    return best


def darker(rgb, f):
    return tuple(int(c * f) for c in rgb)


def render(item, mask):
    cw, ch = item_size(item)
    W, H = cw * CELL * SS, ch * CELL * SS
    pad = (MARGIN + OUTLINE) * SS
    rx, ry, rw, rh = (v * CELL * SS for v in inner_rect(item))
    scale, _angle, shape = best_rotation(mask, (rw - 2 * pad, rh - 2 * pad))
    m = place(shape, scale, (W, H), (rx, ry, rw, rh))
    if len(item["shape"]) < cw * ch:           # formato em L: tenta o retângulo todo, cortando a casa vazia
        wide = fit_clipped(item, mask, (W, H), pad)
        if wide and wide[0] > scale * 1.15:
            m = wide[1]
    color = tuple(int(item.get("color", "#888888").lstrip("#")[i:i + 2], 16) for i in (0, 2, 4))
    if sum(color) < 200:                       # cor quase preta (ônix): clareia, senão some no fundo
        color = tuple(c + (150 - c) * 2 // 3 for c in color)
    ring = m.filter(ImageFilter.MaxFilter(OUTLINE * SS * 2 + 1))
    out = Image.new("RGBA", (W, H), darker(color, 0.22) + (0,))
    out.putalpha(ring)
    body = Image.new("RGBA", (W, H), color + (255,))
    # luz simples: metade de cima um pouco mais clara
    light = Image.linear_gradient("L").resize((W, H)).point(lambda v: 255 - v)
    body = Image.composite(Image.new("RGBA", (W, H), tuple(min(255, c + 40) for c in color) + (255,)), body,
                           light.point(lambda v: int(v * 0.5)))
    body.putalpha(m)
    out = Image.alpha_composite(out, body)
    return out.resize((cw * CELL, ch * CELL), Image.LANCZOS)


def preview(items, renders, path):
    cols, slot_w, slot_h = 8, 4 * CELL, 3 * CELL + 30
    rows = (len(renders) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * slot_w, rows * slot_h), (24, 24, 30, 255))
    d = ImageDraw.Draw(sheet)
    font = ImageFont.load_default(13)
    for n, (iid, (icon, img)) in enumerate(renders.items()):
        x, y = (n % cols) * slot_w, (n // cols) * slot_h
        cw, ch = item_size(items[iid])
        for c in items[iid]["shape"]:      # as casas do item, como na mochila
            d.rectangle([x + 8 + c[0] * CELL, y + 4 + c[1] * CELL, x + 8 + (c[0] + 1) * CELL - 2,
                         y + 4 + (c[1] + 1) * CELL - 2], fill=(45, 45, 55), outline=(90, 90, 105))
        sheet.alpha_composite(img, (x + 8, y + 4))
        d.text((x + 8, y + 3 * CELL + 8), f"{iid[5:]} ({icon})"[:38], fill=(220, 220, 230), font=font)
    sheet.save(path)
    print(f"prévia: {path}")


def is_generated(path):
    try:
        return Image.open(path).info.get("Source") == MARK
    except OSError:
        return False


def apply(items, renders, icons):
    from PIL.PngImagePlugin import PngInfo
    os.makedirs(ART_DIR, exist_ok=True)
    text = open(f"{ROOT}/content/base/items.json", encoding="utf-8").read()
    skipped, credits = [], {}
    for iid, (icon, img) in renders.items():
        rel = f"art/items/{iid.split(':', 1)[1]}.png"
        dest = os.path.join(ROOT, "content", "base", rel)
        own = items[iid].get("image")
        if (own and own != rel) or (os.path.exists(dest) and not is_generated(dest)):
            skipped.append(iid)
            continue
        info = PngInfo()
        info.add_text("Source", MARK)
        img.save(dest, pnginfo=info)
        credits.setdefault(icons[icon][0], []).append(f"{icon} ({iid})")
        if not own:
            pattern = re.compile(r'(\{\s*"id":\s*"' + re.escape(iid) + r'",)')
            assert len(pattern.findall(text)) == 1, iid
            text = pattern.sub(lambda mt: f'{mt.group(1)} "image": "{rel}",', text)
    open(f"{ROOT}/content/base/items.json", "w", encoding="utf-8", newline="").write(text)
    lines = ["# Créditos das imagens de item", "",
             "Arte provisória: ícones de [game-icons.net](https://game-icons.net), licença",
             "[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/), recoloridos e girados por",
             "tools/art/make_item_icons.py. Autores:", ""]
    for author in sorted(credits):
        lines.append(f"- **{author}**: " + ", ".join(sorted(credits[author])))
    open(os.path.join(ART_DIR, "CREDITS.md"), "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
    print(f"{len(renders) - len(skipped)} imagens gravadas em {ART_DIR}")
    if skipped:
        print("não sobrescritos (desenho seu ou outra imagem):", ", ".join(skipped))


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(1)
    icons = find_icons(sys.argv[1])
    items, mapping = load_items(), load_mapping()
    missing = [f"{i} -> {n}" for i, n in mapping.items() if n not in icons or i not in items]
    if missing:
        sys.exit("ícone ou item que não existe: " + ", ".join(missing))
    with tempfile.TemporaryDirectory() as tmp:
        masks = rasterize({n: icons[n][1] for n in set(mapping.values())}, tmp)
    renders = {iid: (icon, render(items[iid], masks[icon])) for iid, icon in mapping.items()}
    if sys.argv[2] == "--preview":
        preview(items, renders, sys.argv[3])
    elif sys.argv[2] == "--apply":
        apply(items, renders, icons)


if __name__ == "__main__":
    main()
