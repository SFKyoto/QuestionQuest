"""Símbolos dos temas de zona (mapa global), a partir dos ícones do game-icons.net (CC BY 3.0).

Uso (na raiz do projeto):
  python tools/art/make_zone_icons.py <pasta icons-master>

Lê tools/art/zone_icons.json ({id do tema: [ícone, cor, pasta de saída]}) e grava
<pasta>/<nome do id>.png (64×64, mesma pintura e contorno dos itens: make_item_icons.py).
Temas do jogo base vão para content/base/art/zones; os de mods, para tools/mods/<mod>/art/zones
(o build_mods.py copia). O campo "image" do tema aponta para o arquivo ("art/zones/x.png").
Os créditos (autor de cada ícone) vão em content/base/art/zones/CREDITS.md.
"""
import importlib.util, json, os, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
spec = importlib.util.spec_from_file_location("mk", os.path.join(HERE, "make_item_icons.py"))
mk = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mk)


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    icons = mk.find_icons(sys.argv[1])
    mapping = json.load(open(os.path.join(HERE, "zone_icons.json"), encoding="utf-8"))
    mapping.pop("_comment", None)
    missing = [f"{z} -> {v[0]}" for z, v in mapping.items() if v[0] not in icons]
    if missing:
        sys.exit("ícone que não existe: " + ", ".join(missing))
    with tempfile.TemporaryDirectory() as tmp:
        masks = mk.rasterize({v[0]: icons[v[0]][1] for v in mapping.values()}, tmp)
    credits = {}
    for zone_id, (icon, color, out_dir) in mapping.items():
        img = mk.render({"shape": [[0, 0]], "color": color}, masks[icon])
        dest = os.path.join(ROOT, out_dir)
        os.makedirs(dest, exist_ok=True)
        img.save(os.path.join(dest, zone_id.split(":", 1)[1] + ".png"))
        credits.setdefault(icons[icon][0], []).append(f"{icon} ({zone_id})")
    lines = ["# Créditos dos símbolos de zona", "",
             "Ícones de [game-icons.net](https://game-icons.net), licença",
             "[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/), recoloridos por",
             "tools/art/make_zone_icons.py. Autores:", ""]
    for author in sorted(credits):
        lines.append(f"- **{author}**: " + ", ".join(sorted(credits[author])))
    open(os.path.join(ROOT, "content/base/art/zones/CREDITS.md"), "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
    print(f"{len(mapping)} símbolos gravados")


if __name__ == "__main__":
    main()
