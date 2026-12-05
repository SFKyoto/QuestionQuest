"""TEMPORÁRIO (playtest). Resume os registros de core/playtest.gd e compara grupos.

Uso:
    python tools/playtest_resumo.py <pasta> [<pasta> ...]

Cada pasta é um grupo (ex.: a pasta playtest de cada tester). Registros de bots
(teste.tscn -- --playtest, em user://playtest_bots/) viram um grupo por bot.
No Windows, os dados do jogo ficam em %APPDATA%/QuestionsQuest/.
"""
import collections
import json
import statistics
import sys
from pathlib import Path


def load_runs(folder):
    runs = collections.defaultdict(list)
    for path in sorted(Path(folder).glob("*.jsonl")):
        for line in path.open(encoding="utf-8"):
            line = line.strip()
            if line:
                ev = json.loads(line)
                runs[ev["run"]].append(ev)
    return runs


def mean(values):
    values = [v for v in values if v is not None]
    return statistics.mean(values) if values else None


def median(values):
    values = [v for v in values if v is not None]
    return statistics.median(values) if values else None


def pct(part, whole):
    return 100.0 * part / whole if whole else None


def summarize(name, runs):
    s = collections.defaultdict(list)
    c = collections.Counter()
    acc_q = collections.defaultdict(lambda: [0, 0])      # tier da pergunta -> [certas, total]
    acc_card = collections.defaultdict(lambda: [0, 0])   # tier da carta -> [certas, total]
    shifts = collections.Counter()
    deaths = collections.Counter()
    for events in runs.values():
        c["runs"] += 1
        fights = [e for e in events if e["ev"] == "fight_end"]
        last = fights[-1] if fights else None
        won = any(e["ev"] == "run_end" and e.get("won") for e in events)
        lost = (last is not None and last["result"] == "lost") or any(
            e["ev"] == "run_end" and not e.get("won") for e in events)
        if won:
            c["wins"] += 1
        elif lost:
            deaths["zona %s" % (last or {}).get("zone", "?")] += 1
        else:
            c["unfinished"] += 1
        s["zone_reached"].append(max((e.get("zone", 0) for e in events), default=0))
        for e in events:
            ev = e["ev"]
            zone = e.get("zone", 0)
            if ev == "card":
                c["cards"] += 1
                acc_q[e["q_tier"]][0] += e["correct"]
                acc_q[e["q_tier"]][1] += 1
                acc_card[e["card_tier"]][0] += e["correct"]
                acc_card[e["card_tier"]][1] += 1
                shifts[e["q_shift"]] += 1
                if "answer_ms" in e:
                    s["answer_s"].append(e["answer_ms"] / 1000)
                if e["correct"] and e["dealt"] > 0:
                    s["mult_hit"].append(e["mult"])
                s["dealt_per_card"].append(e["dealt"])
            elif ev == "turn_end":
                s["energy_unused"].append(e["energy_unused"])
                s["cards_left"].append(e["cards_left"])
            elif ev == "fight_end":
                c["fights"] += 1
                key = "z1-2" if zone <= 2 else ("z3-5" if zone <= 5 else "z6+")
                s["taken_" + key].append(e["taken"])
                s["dealt_" + key].append(e["dealt"])
                s["turns_" + key].append(e["turns"])
                s["hp_lost_pct_" + key].append(pct(e["hp_start"] - e["min_hp"], e["max_hp"]))
                s["cards_per_turn"].append(e["cards"] / max(e["turns"], 1))
            elif ev == "node":
                c["nodes"] += 1
                c["node_" + e["kind"]] += 1
                if "elite" in e.get("options", []):
                    c["elite_offered"] += 1
                    c["elite_taken"] += e["kind"] == "elite"
            elif ev == "rest":
                c["rest_" + e["option"]] += 1
            elif ev == "shop_buy":
                c["shop_buys"] += 1
                c["gold_spent"] += e["price"]
            elif ev == "shop_sell":
                c["shop_sells"] += 1
            elif ev == "shop_service":
                c["service_" + e["service"]] += 1
            elif ev == "reward_offered":
                c["rewards"] += 1
                c["reward_picks"] += e["picks"]
            elif ev == "reward_taken":
                c["reward_taken"] += len(e["taken"])
                bp = e["backpack"]["items"]
                s["bp_items"].append(len(bp))
                s["bp_gems"].append(sum(len(i.get("gems", [])) for i in bp))
                s["bp_cards"].append(sum(len(i.get("cards", [])) for i in bp))
    return {"name": name, "s": s, "c": c, "acc_q": acc_q, "acc_card": acc_card,
            "shifts": shifts, "deaths": deaths}


def fmt(v, spec="{:.1f}"):
    return "-" if v is None else spec.format(v)


def report(groups):
    rows = [
        ("runs", lambda g: g["c"]["runs"], "{:d}"),
        ("vitórias %", lambda g: pct(g["c"]["wins"], g["c"]["runs"] - g["c"]["unfinished"]), "{:.0f}%"),
        ("runs sem fim", lambda g: g["c"]["unfinished"], "{:d}"),
        ("zona alcançada (média)", lambda g: mean(g["s"]["zone_reached"]), None),
        ("lutas", lambda g: g["c"]["fights"], "{:d}"),
        ("acerto geral %", lambda g: pct(sum(v[0] for v in g["acc_q"].values()), sum(v[1] for v in g["acc_q"].values())), "{:.0f}%"),
    ]
    for t in range(1, 6):
        rows.append(("  acerto pergunta ★%d %%" % t, lambda g, t=t: pct(*g["acc_q"][t]) if g["acc_q"][t][1] else None, "{:.0f}%"))
        rows.append(("    respostas ★%d" % t, lambda g, t=t: g["acc_q"][t][1], "{:d}"))
    rows += [
        ("pergunta fora do tier da carta %", lambda g: pct(sum(v for k, v in g["shifts"].items() if k), sum(g["shifts"].values())), "{:.0f}%"),
        ("tempo de resposta (mediana, s)", lambda g: median(g["s"]["answer_s"]), None),
        ("multiplicador no acerto (média)", lambda g: mean(g["s"]["mult_hit"]), "{:.2f}"),
        ("dano por carta jogada", lambda g: mean(g["s"]["dealt_per_card"]), None),
        ("cartas por turno", lambda g: mean(g["s"]["cards_per_turn"]), None),
        ("energia sobrando por turno", lambda g: mean(g["s"]["energy_unused"]), "{:.2f}"),
        ("cartas na mão ao encerrar", lambda g: mean(g["s"]["cards_left"]), None),
    ]
    for key in ["z1-2", "z3-5", "z6+"]:
        rows += [
            ("%s: dano levado por luta" % key, lambda g, k=key: mean(g["s"]["taken_" + k]), None),
            ("%s: dano causado por luta" % key, lambda g, k=key: mean(g["s"]["dealt_" + k]), None),
            ("%s: turnos por luta" % key, lambda g, k=key: mean(g["s"]["turns_" + k]), None),
            ("%s: maior perda de vida (%% da máxima)" % key, lambda g, k=key: mean(g["s"]["hp_lost_pct_" + k]), "{:.0f}%"),
        ]
    rows += [
        ("elite escolhida quando havia %", lambda g: pct(g["c"]["elite_taken"], g["c"]["elite_offered"]), "{:.0f}%"),
        ("descanso: curar / treinar / gema", lambda g: "%d / %d / %d" % (g["c"]["rest_heal"], g["c"]["rest_train"], g["c"]["rest_remove_gem"]), "{}"),
        ("lojas visitadas", lambda g: g["c"]["node_shop"], "{:d}"),
        ("compras / vendas", lambda g: "%d / %d" % (g["c"]["shop_buys"], g["c"]["shop_sells"]), "{}"),
        ("ouro gasto por run", lambda g: g["c"]["gold_spent"] / max(g["c"]["runs"], 1), None),
        ("curas e expansões compradas", lambda g: "%d / %d" % (g["c"]["service_heal"], g["c"]["service_expansion"]), "{}"),
        ("recompensas pegas / possíveis %", lambda g: pct(g["c"]["reward_taken"], g["c"]["reward_picks"]), "{:.0f}%"),
        ("itens na mochila (média)", lambda g: mean(g["s"]["bp_items"]), None),
        ("cartas no deck (média)", lambda g: mean(g["s"]["bp_cards"]), None),
        ("gemas encaixadas (média)", lambda g: mean(g["s"]["bp_gems"]), None),
        ("mortes", lambda g: ", ".join("%s: %d" % kv for kv in sorted(g["deaths"].items())) or "-", "{}"),
    ]
    width = max(len(r[0]) for r in rows) + 2
    col = max(12, max(len(g["name"]) for g in groups) + 2)
    print("".ljust(width) + "".join(g["name"].rjust(col) for g in groups))
    for label, getter, spec in rows:
        cells = []
        for g in groups:
            v = getter(g)
            cells.append((v if isinstance(v, str) else fmt(v, spec or "{:.1f}")).rjust(col))
        print(label.ljust(width) + "".join(cells))


def main(folders):
    groups = []
    for folder in folders:
        runs = load_runs(folder)
        by_bot = collections.defaultdict(dict)
        for run_id, events in runs.items():
            by_bot[events[0].get("bot", "")][run_id] = events
        for bot, bot_runs in sorted(by_bot.items()):
            groups.append(summarize("bot:" + bot if bot else Path(folder).name, bot_runs))
    if not groups:
        sys.exit("nenhum registro .jsonl nas pastas dadas")
    report(groups)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1:])
