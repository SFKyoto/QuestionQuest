"""Junta os créditos da arte em content/base/credits.json, que a tela de Créditos lê.

Uso (na raiz do projeto):  python tools/art/make_credits.py
Rode depois de make_item_icons.py ou make_zone_icons.py.

Lê os CREDITS.md de content/base/art/*/ (escritos por aqueles scripts) e conta quantos
ícones cada autor do game-icons.net fez. O jogo exportado não leva arquivos .md, por
isso o JSON.
"""
import glob, json, os, re

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
# nome de cada autor como aparece no game-icons.net
AUTHOR_NAMES = {"lorc": "Lorc", "delapouite": "Delapouite", "sbed": "sbed", "skoll": "Skoll",
                "carl-olsen": "Carl Olsen", "caro-asercion": "Caro Asercion", "cathelineau": "Cathelineau"}


def main():
    authors = {}
    paths = glob.glob(os.path.join(ROOT, "content/base/art/*/CREDITS.md"))
    paths += glob.glob(os.path.join(ROOT, "tools/mods/*/art/*/CREDITS.md"))   # mods prontos que vêm com o jogo
    for path in sorted(paths):
        for line in open(path, encoding="utf-8"):
            m = re.match(r"- \*\*(.+?)\*\*: (.*)", line.strip())
            if m:
                authors[m.group(1)] = authors.get(m.group(1), 0) + len(m.group(2).split("), "))
    # Música e sons (content/base/audio): todos CC0, crédito por gentileza.
    audio = [
        {"name": "Juhani Junkala", "works": ["The Essential Retro Video Game Sound Effects Collection",
                                             "Chiptune Adventures", "5 Action Chiptunes"]},
        {"name": "RandomMind", "works": ["[Chiptune] Medieval: The Old Tower Inn"]},
    ]
    data = {"audio": {"license": "CC0", "license_url": "https://creativecommons.org/publicdomain/zero/1.0/",
                      "authors": audio},
            "icons": {
        "source": "game-icons.net", "source_url": "https://game-icons.net",
        "license": "CC BY 3.0", "license_url": "https://creativecommons.org/licenses/by/3.0/",
        "authors": [{"name": AUTHOR_NAMES.get(a, a), "icons": n}
                    for a, n in sorted(authors.items(), key=lambda kv: -kv[1])],
    }}
    out = os.path.join(ROOT, "content/base/credits.json")
    open(out, "w", encoding="utf-8", newline="\n").write(json.dumps(data, ensure_ascii=False, indent="\t") + "\n")
    print(f"gravado em {out}: " + ", ".join(f"{a['name']} {a['icons']}" for a in data["icons"]["authors"]))


if __name__ == "__main__":
    main()
