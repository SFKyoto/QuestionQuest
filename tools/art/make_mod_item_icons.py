"""Imagens dos itens dos mods prontos (tools/mods/<mod>/), a partir do game-icons.net (CC BY 3.0).

Uso (na raiz do projeto):
  python tools/art/make_mod_item_icons.py <pasta icons-master>

Lê tools/art/mod_item_icons.json ({id do item: ícone}), pinta como os itens do jogo base
(make_item_icons.py: giro, cor do item, contorno, formato em L) e grava
tools/mods/<mod>/art/items/<nome>.png; põe "image": "art/items/<nome>.png" no item do
content.py e escreve os créditos em tools/mods/<mod>/art/items/CREDITS.md.
Depois: python tools/mods/build_mods.py (copia art/ para o mod) e tools/art/make_credits.py.
"""
import importlib.util, json, os, re, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
spec = importlib.util.spec_from_file_location("mk", os.path.join(HERE, "make_item_icons.py"))
mk = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mk)


def mod_items(mod):
    s = importlib.util.spec_from_file_location("content_" + mod, f"{ROOT}/tools/mods/{mod}/content.py")
    m = importlib.util.module_from_spec(s)
    s.loader.exec_module(m)
    return {i["id"]: i for i, _ in m.ITEMS}


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    icons = mk.find_icons(sys.argv[1])
    mapping = json.load(open(os.path.join(HERE, "mod_item_icons.json"), encoding="utf-8"))
    mapping.pop("_comment", None)
    missing = [f"{i} -> {n}" for i, n in mapping.items() if n not in icons]
    if missing:
        sys.exit("ícone que não existe: " + ", ".join(missing))
    with tempfile.TemporaryDirectory() as tmp:
        masks = mk.rasterize({n: icons[n][1] for n in set(mapping.values())}, tmp)
    by_mod = {}
    for iid in mapping:
        by_mod.setdefault(iid.split(":", 1)[0], []).append(iid)
    for mod, ids in by_mod.items():
        items = mod_items(mod)
        out_dir = f"{ROOT}/tools/mods/{mod}/art/items"
        os.makedirs(out_dir, exist_ok=True)
        path = f"{ROOT}/tools/mods/{mod}/content.py"
        text = open(path, encoding="utf-8").read()
        credits = {}
        for iid in ids:
            if iid not in items:
                print(f"  {iid}: item não existe no content.py (pulado)")
                continue
            name = iid.split(":", 1)[1]
            mk.render(items[iid], masks[mapping[iid]]).save(f"{out_dir}/{name}.png")
            credits.setdefault(icons[mapping[iid]][0], []).append(f"{mapping[iid]} ({iid})")
            if '"image"' not in re.search(r'\{"id": "%s",[^\n]*' % re.escape(iid), text).group(0):
                text = text.replace('{"id": "%s", ' % iid, '{"id": "%s", "image": "art/items/%s.png", ' % (iid, name), 1)
        open(path, "w", encoding="utf-8", newline="\n").write(text)
        lines = [f"# Créditos das imagens de item do mod {mod}", "",
                 "Ícones de [game-icons.net](https://game-icons.net), licença",
                 "[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/), recoloridos e girados por",
                 "tools/art/make_mod_item_icons.py. Autores:", ""]
        for author in sorted(credits):
            lines.append(f"- **{author}**: " + ", ".join(sorted(credits[author])))
        open(f"{out_dir}/CREDITS.md", "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
        print(f"[{mod}] {sum(len(v) for v in credits.values())} imagens")


if __name__ == "__main__":
    main()
