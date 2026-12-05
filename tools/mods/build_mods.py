"""Monta mods completos a partir das fontes em tools/mods/<mod>/ e instala na pasta de mods do jogo.

Uso (na raiz do projeto):
  python tools/mods/build_mods.py                 # todos os mods
  python tools/mods/build_mods.py blackout        # só um
  python tools/mods/build_mods.py --out <pasta>   # grava em outra pasta (padrão: %APPDATA%/QuestionsQuest/mods)

Cada mod tem:
  tools/mods/<mod>/content.py       META, THEMES, SUBTHEMES, SKILLS, CARDS, AFFIXES, ITEMS, ENEMIES, ENCOUNTERS
                                    e, opcionais, BUILDS (classes iniciais do mod: (build, nome, descrição))
                                    e ZONE_THEMES (temas/subtemas de zona: (tema, nome))
  tools/mods/<mod>/questions/*.txt  mesmo formato de tools/questions (ver README de tools/),
                                    com o cabeçalho "# <mod>:<subtema>"

O mod é regerado do zero a cada build (a pasta de destino do mod é apagada antes).
Os ids das perguntas seguem a ordem das linhas: "<mod>:<subtema>_<n>". Acrescente perguntas
no FIM de cada bloco para não mudar os ids das que já existem.
O script para sem gravar nada se encontrar problemas (campos faltando, opções repetidas,
referências a cartas/skills/inimigos que não existem...).
"""
import csv, glob, importlib.util, json, os, random, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
ELEMENTS = {"wood", "fire", "earth", "metal", "water"}
TRIGGERS = {"passive", "build_deck", "battle_start", "turn_start", "calc_damage",
            "answer_correct", "answer_wrong", "enemy_attack"}
EFFECTS = {"add_stat", "add_damage", "mult_damage", "heal", "gain_block", "gain_energy",
           "reduce_damage", "keep_combo", "add_card", "power_self", "power_adjacent"}
STATS = {"power", "max_hp", "armor", "max_combo", "energy"}


def base_ids(kind):
    path = f"{ROOT}/content/base/{kind}.json"
    return {e["id"] for e in json.load(open(path, encoding="utf-8"))} if os.path.exists(path) else set()


def load_content(mod_dir):
    spec = importlib.util.spec_from_file_location("content", f"{mod_dir}/content.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def read_questions(mod_id, mod_dir, subthemes, problems):
    questions, rows, seen, counters = [], [], set(), {}
    for path in sorted(glob.glob(f"{mod_dir}/questions/*.txt")):
        sub = None
        for line_no, raw in enumerate(open(path, encoding="utf-8"), 1):
            line = raw.strip()
            if not line:
                continue
            where = f"{os.path.basename(path)}:{line_no}"
            if line.startswith("#"):
                sub = line[1:].strip()
                if sub not in subthemes:
                    problems.append(f"{where}: subtema '{sub}' não está em SUBTHEMES")
                continue
            parts = [p.strip() for p in line.split("@@")]
            if len(parts) != 5:
                problems.append(f"{where}: {len(parts)} campos (precisa de 5)")
                continue
            diff, pt_q, pt_opts, en_q, en_opts = parts
            pt = [o.strip() for o in pt_opts.split("^^")]
            en = pt if en_opts == "=" else [o.strip() for o in en_opts.split("^^")]
            if diff not in ("1", "2", "3", "4", "5"):
                problems.append(f"{where}: dificuldade '{diff}' (use 1 a 5)")
                continue
            if len(pt) != 4 or len(en) != 4:
                problems.append(f"{where}: precisa de 4 opções ({len(pt)}/{len(en)})")
                continue
            if len(set(pt)) != 4 or len(set(en)) != 4:
                problems.append(f"{where}: opções repetidas")
                continue
            if pt_q.lower() in seen:
                problems.append(f"{where}: pergunta repetida: {pt_q}")
                continue
            seen.add(pt_q.lower())
            if not sub:
                problems.append(f"{where}: falta a linha '# {mod_id}:subtema' antes das perguntas")
                continue
            short = sub.split(":", 1)[1]
            counters[short] = counters.get(short, 0) + 1
            qid = f"{mod_id}:{short}_{counters[short]}"
            order = list(range(4))
            random.Random(qid).shuffle(order)          # posição da certa varia, mas é fixa por id
            questions.append({"id": qid, "subthemes": [sub], "difficulty": int(diff),
                              "question": pt_q, "options": [pt[i] for i in order],
                              "answer": order.index(0)})
            rows.append([f"questions.{qid}", pt_q, en_q])
            for k, i in enumerate(order):
                rows.append([f"questions.{qid}.opt{k}", pt[i], en[i]])
    return questions, rows


def check(mod_id, c, problems):
    """Confere as referências entre as listas (e com o pack base)."""
    ids = {k: {e["id"] for e, *_ in getattr(c, k.upper())} for k in
           ("themes", "subthemes", "skills", "cards", "affixes", "items", "enemies")}
    known = {k: ids[k] | base_ids(k) for k in ids}
    known["rarities"] = base_ids("rarities")
    for kind, entries in ids.items():
        for eid in entries:
            if not eid.startswith(mod_id + ":"):
                problems.append(f"{kind}: '{eid}' deveria começar com '{mod_id}:'")

    def ref_skills(owner, refs):
        for r in refs:
            sid = r if isinstance(r, str) else r.get("skill")
            if sid not in known["skills"]:
                problems.append(f"{owner}: skill '{sid}' não existe")

    def ref_cards(owner, refs):
        for cid in refs:
            if cid not in known["cards"]:
                problems.append(f"{owner}: carta '{cid}' não existe")

    def ref_rarity(entry):
        if "rarity" in entry and entry["rarity"] not in known["rarities"]:
            problems.append(f"{entry['id']}: raridade '{entry['rarity']}' não existe")

    def ref_stats(entry):
        for k in entry.get("stats", {}):
            if k not in STATS:
                problems.append(f"{entry['id']}: atributo '{k}' não existe")

    for s, *_ in c.SUBTHEMES:
        if s["theme"] not in known["themes"]:
            problems.append(f"{s['id']}: tema '{s['theme']}' não existe")
    for s, *_ in c.SKILLS:
        if s["trigger"] not in TRIGGERS or s["effect"] not in EFFECTS:
            problems.append(f"{s['id']}: gatilho/efeito inválido")
        if s["effect"] == "add_stat" and s.get("stat") not in STATS:
            problems.append(f"{s['id']}: atributo inválido")
        if s.get("effect") == "add_card" and s.get("card") not in known["cards"]:
            problems.append(f"{s['id']}: carta '{s.get('card')}' não existe")
        ref_rarity(s)
    for card, *_ in c.CARDS:
        if card["element"] not in ELEMENTS:
            problems.append(f"{card['id']}: elemento inválido")
    for a, *_ in c.AFFIXES:
        if a["slot"] not in ("prefix", "suffix"):
            problems.append(f"{a['id']}: slot inválido")
        ref_rarity(a); ref_skills(a["id"], a.get("skills", [])); ref_cards(a["id"], a.get("cards", [])); ref_stats(a)
    for i, *_ in c.ITEMS:
        ref_rarity(i); ref_skills(i["id"], i.get("skills", [])); ref_cards(i["id"], i.get("cards", [])); ref_stats(i)
        for eid in i.get("drops_from", []):
            if eid not in known["enemies"]:
                problems.append(f"{i['id']}: drops_from cita o inimigo '{eid}', que não existe")
        if not i.get("shape"):
            problems.append(f"{i['id']}: sem shape")
    for e, *_ in c.ENEMIES:
        if "variant_of" in e:                          # variante de rank: herda do inimigo base
            if e["variant_of"] not in known["enemies"]:
                problems.append(f"{e['id']}: variant_of '{e['variant_of']}' não existe")
            continue
        if e["element"] not in ELEMENTS:
            problems.append(f"{e['id']}: elemento inválido")
        moves = [m["id"] for m in e["moves"]]
        if "opener" in e and e["opener"] not in moves:
            problems.append(f"{e['id']}: opener '{e['opener']}' não é um move")
    for enc in c.ENCOUNTERS:
        if not enc["id"].startswith(mod_id + ":"):
            problems.append(f"encounters: '{enc['id']}' deveria começar com '{mod_id}:'")
        for eid in enc["enemies"]:
            if eid not in known["enemies"]:
                problems.append(f"{enc['id']}: inimigo '{eid}' não existe")
    for z, *_ in getattr(c, "ZONE_THEMES", []):
        for key in ("boss", "miniboss"):
            if key in z and z[key] not in known["enemies"]:
                problems.append(f"{z['id']}: {key} '{z[key]}' não existe")
        tags = set(z.get("enemy_tags", []))
        if tags and not any(tags & set(e.get("tags", [])) for e, *_ in c.ENEMIES):
            problems.append(f"{z['id']}: nenhum inimigo do mod tem as tags {sorted(tags)}")
    for b, *_ in getattr(c, "BUILDS", []):
        for iid in b.get("items", []) + ([b["relic"]] if "relic" in b else []):
            if iid not in known["items"]:
                problems.append(f"{b['id']}: item '{iid}' não existe")
        unlock = b.get("unlock", {})
        for u in unlock.get("all", unlock.get("any", [unlock] if unlock else [])):
            stat = u.get("stat", "")
            if stat.startswith("kills:") and stat[6:] not in known["enemies"]:
                problems.append(f"{b['id']}: unlock cita o inimigo '{stat[6:]}', que não existe")


def write_json(path, data):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("[\n" + ",\n".join("\t" + json.dumps(e, ensure_ascii=False) for e in data) + "\n]\n")


def build(mod_name, out_root):
    mod_dir = f"{HERE}/{mod_name}"
    c = load_content(mod_dir)
    mod_id = c.META["id"]
    problems = []
    check(mod_id, c, problems)
    subthemes = {s["id"] for s, *_ in c.SUBTHEMES}
    questions, q_rows = read_questions(mod_id, mod_dir, subthemes, problems)
    if problems:
        print(f"[{mod_name}] PROBLEMAS:\n  " + "\n  ".join(problems))
        return False

    rows = [["keys", "pt_BR", "en"]]
    rows += [[f"themes.{t['id']}", *n] for t, n in c.THEMES]
    rows += [[f"subthemes.{s['id']}", *n] for s, n in c.SUBTHEMES]
    for s, n, d in c.SKILLS:
        rows += [[f"skills.{s['id']}", *n], [f"skills.{s['id']}.desc", *d]]
    rows += [[f"cards.{x['id']}", *n] for x, n in c.CARDS]
    rows += [[f"affixes.{x['id']}", *n] for x, n in c.AFFIXES]
    rows += [[f"items.{x['id']}", *n] for x, n in c.ITEMS]
    rows += [[f"enemies.{x['id']}", *n] for x, n in c.ENEMIES]
    for b, n, d in getattr(c, "BUILDS", []):
        rows += [[f"builds.{b['id']}", *n], [f"builds.{b['id']}.desc", *d]]
    rows += [[f"zone_themes.{z['id']}", *n] for z, n in getattr(c, "ZONE_THEMES", [])]
    rows += q_rows

    out = os.path.join(out_root, mod_name)
    if os.path.isdir(out):
        shutil.rmtree(out)
    os.makedirs(f"{out}/localization")
    with open(f"{out}/mod.json", "w", encoding="utf-8", newline="\n") as f:
        json.dump(c.META, f, ensure_ascii=False, indent="\t")
        f.write("\n")
    for kind, data in [("themes", [t for t, _ in c.THEMES]), ("subthemes", [s for s, _ in c.SUBTHEMES]),
                       ("skills", [s for s, _, _ in c.SKILLS]), ("cards", [x for x, _ in c.CARDS]),
                       ("affixes", [x for x, _ in c.AFFIXES]), ("items", [x for x, _ in c.ITEMS]),
                       ("enemies", [x for x, _ in c.ENEMIES]), ("encounters", c.ENCOUNTERS),
                       ("questions", questions), ("builds", [b for b, *_ in getattr(c, "BUILDS", [])]),
                       ("zone_themes", [z for z, _ in getattr(c, "ZONE_THEMES", [])])]:
        if data or kind not in ("builds", "zone_themes"):
            write_json(f"{out}/{kind}.json", data)
    with open(f"{out}/localization/{mod_id}.csv", "w", encoding="utf-8", newline="") as f:
        csv.writer(f, lineterminator="\n").writerows(rows)
    if os.path.isdir(f"{mod_dir}/art"):                # imagens: "image": "art/..." nos itens
        shutil.copytree(f"{mod_dir}/art", f"{out}/art")

    print(f"[{mod_name}] gravado em {out}")
    per_sub = {}
    for q in questions:
        key = (q["subthemes"][0], q["difficulty"])
        per_sub[key] = per_sub.get(key, 0) + 1
    for s in sorted(subthemes):
        d = [per_sub.get((s, k), 0) for k in (1, 2, 3, 4, 5)]
        print(f"  {s}: {sum(d)} perguntas (nível 1/2/3/4/5: {d[0]}/{d[1]}/{d[2]}/{d[3]}/{d[4]})")
    print(f"  {len(c.SKILLS)} skills, {len(c.CARDS)} cartas, {len(c.AFFIXES)} afixos, {len(c.ITEMS)} itens, "
          f"{len(c.ENEMIES)} inimigos, {len(c.ENCOUNTERS)} encontros")
    return True


if __name__ == "__main__":
    args = sys.argv[1:]
    out_root = os.path.join(os.environ.get("APPDATA", os.path.expanduser("~/.local/share")), "QuestionsQuest", "mods")
    if "--out" in args:
        i = args.index("--out")
        out_root = args[i + 1]
        del args[i:i + 2]
    mods = args or sorted(d for d in os.listdir(HERE) if os.path.isfile(f"{HERE}/{d}/content.py"))
    ok = all([build(m, out_root) for m in mods])
    sys.exit(0 if ok else 1)
