"""Gera docs/imagens-itens.md: a lista de itens com o tamanho da imagem de cada um.

Uso (na raiz do projeto):  python tools/content/list_item_images.py

Para cada item: nome, id, tipo, casas (largura x altura), tamanho da imagem a 64 px por casa,
o formato (quando não é um retângulo cheio), o arquivo sugerido e se a imagem já existe.
Inclui os itens do jogo base (content/base) e dos mods em tools/mods/<mod>/content.py.
Rode de novo sempre que entrarem itens novos ou imagens novas.
"""
import csv, glob, importlib.util, json, os

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
CELL = 64
OUT = os.path.join(ROOT, "docs", "imagens-itens.md")
KIND = {"item": "item", "gem": "gema", "gold": "moeda", "relic": "relíquia"}


def size_of(shape):
    return max(c[0] for c in shape) + 1, max(c[1] for c in shape) + 1


def drawing(shape):
    """Formato em texto, só quando há casas vazias no retângulo: ■ ocupada, · vazia."""
    w, h = size_of(shape)
    cells = {tuple(c) for c in shape}
    if len(cells) == w * h:
        return ""
    return "<br>".join("".join("■" if (x, y) in cells else "·" for x in range(w)) for y in range(h))


def row(item, name, pack_dir):
    w, h = size_of(item["shape"])
    file = item.get("image") or f"art/items/{item['id'].split(':', 1)[1]}.png"
    done = "✔" if os.path.exists(os.path.join(pack_dir, file)) else ""
    group = KIND.get(item.get("kind", "item"), "item")
    tags = ", ".join(item.get("tags", []))
    return (group, name, item["id"], tags, f"{w}×{h}", f"{w * CELL}×{h * CELL}",
            drawing(item["shape"]), f"`{file}`", done)


def table(rows):
    order = list(KIND.values())
    rows = sorted(rows, key=lambda r: (order.index(r[0]), r[4], r[1].lower()))
    lines = ["| Tipo | Item | id | Tags | Casas | Imagem (px) | Formato | Arquivo | Feito |",
             "|---|---|---|---|---|---|---|---|---|"]
    lines += ["| " + " | ".join(r) + " |" for r in rows]
    return lines, rows


def base_rows():
    names = {r[0]: r[1] for r in csv.reader(open(f"{ROOT}/localization/items.csv", encoding="utf-8"))}
    items = json.load(open(f"{ROOT}/content/base/items.json", encoding="utf-8"))
    return [row(i, names.get(f"items.{i['id']}", i.get("name", i["id"])), f"{ROOT}/content/base") for i in items]


def mod_rows(mod_dir):
    spec = importlib.util.spec_from_file_location("content", f"{mod_dir}/content.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return [row(i, n[0], mod_dir) for i, n in module.ITEMS]


def main():
    out = ["# Imagens dos itens", "",
           "Gerado por `tools/content/list_item_images.py`; rode de novo quando entrarem itens ou imagens.", "",
           f"- **{CELL} px por casa**: um item de 1×3 casas é uma imagem de {CELL}×{CELL * 3}.",
           "- PNG com fundo transparente, desenhado na posição do JSON (o jogo gira a imagem junto com o item).",
           "- Formato: ■ casa ocupada, · casa vazia (deixe transparente). Vazio = retângulo cheio.",
           "- Para usar: salve no **Arquivo** indicado (relativo à pasta do pack) e ponha `\"image\": \"art/items/<arquivo>.png\"` no item.", ""]
    lines, rows = table(base_rows())
    sizes = {}
    for r in rows:
        sizes[r[5]] = sizes.get(r[5], 0) + 1
    out += [f"## Jogo base ({len(rows)} itens)", "",
            "Por tamanho: " + ", ".join(f"{k} px: {v}" for k, v in sorted(sizes.items(), key=lambda kv: -kv[1])), ""]
    out += lines
    for mod_dir in sorted(glob.glob(f"{ROOT}/tools/mods/*/")):
        mod_dir = mod_dir.rstrip("/\\")
        if os.path.exists(f"{mod_dir}/content.py"):
            lines, rows = table(mod_rows(mod_dir))
            out += ["", f"## Mod {os.path.basename(mod_dir)} ({len(rows)} itens)", "",
                    f"Arquivos em `tools/mods/{os.path.basename(mod_dir)}/art/items/`.", ""] + lines
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")
    print(f"gravado em {OUT}")


if __name__ == "__main__":
    main()
