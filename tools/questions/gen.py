"""Gera perguntas a partir dos arquivos .txt desta pasta e acrescenta ao jogo.

Uso (na raiz do projeto):  python tools/questions/gen.py

Formato de cada arquivo:
  # base:subtema
  dificuldade @@ pergunta pt @@ CERTA ^^ errada ^^ errada ^^ errada @@ question en @@ RIGHT ^^ wrong ^^ wrong ^^ wrong
  (opções em inglês "=" quando são iguais às em português)
A resposta certa vem sempre primeiro; a posição é embaralhada aqui (sorteio fixo por id).

Perguntas que já estão no questions.json (mesmo texto em pt) são puladas, então dá para
acrescentar linhas novas aos .txt e rodar de novo: só as novas entram.
Para CORRIGIR uma pergunta que já está no jogo, edite direto o questions.json e o questions.csv.
"""
import csv, glob, json, os, random, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.normpath(os.path.join(HERE, "..", ".."))
Q_JSON = f"{ROOT}/content/base/questions.json"
Q_CSV = f"{ROOT}/localization/questions.csv"

questions = json.load(open(Q_JSON, encoding="utf-8"))
in_game = {q["question"].strip().lower() for q in questions}   # já no jogo: pula
seen = set()                                                   # repetida nos .txt: erro
skipped = 0
next_n = {}
for q in questions:
    m = re.match(r"base:(.+)_(\d+)$", q["id"])
    if m:
        next_n[m.group(1)] = max(next_n.get(m.group(1), 0), int(m.group(2)))

new_questions, csv_rows, problems = [], [], []
for path in sorted(glob.glob(f"{HERE}/*.txt")):
    sub = None
    for line_no, raw in enumerate(open(path, encoding="utf-8"), 1):
        line = raw.strip()
        if not line:
            continue
        if line.startswith("#"):
            sub = line[1:].strip()
            continue
        parts = [p.strip() for p in line.split("@@")]
        where = f"{os.path.basename(path)}:{line_no}"
        if len(parts) != 5:
            problems.append(f"{where}: {len(parts)} campos")
            continue
        diff, pt_q, pt_opts, en_q, en_opts = parts
        pt = [o.strip() for o in pt_opts.split("^^")]
        en = pt if en_opts == "=" else [o.strip() for o in en_opts.split("^^")]
        if len(pt) != 4 or len(en) != 4:
            problems.append(f"{where}: precisa de 4 opções ({len(pt)}/{len(en)})")
            continue
        if len(set(pt)) != 4 or len(set(en)) != 4:
            problems.append(f"{where}: opções repetidas")
            continue
        if pt_q.lower() in seen:
            problems.append(f"{where}: pergunta repetida nos .txt: {pt_q}")
            continue
        seen.add(pt_q.lower())
        if pt_q.lower() in in_game:
            skipped += 1
            continue
        if not sub:
            problems.append(f"{where}: falta a linha '# base:subtema' antes das perguntas")
            continue
        short = sub.split(":", 1)[1]
        next_n[short] = next_n.get(short, 0) + 1
        qid = f"base:{short}_{next_n[short]}"
        order = list(range(4))
        random.Random(qid).shuffle(order)          # posição da certa varia, mas é sempre a mesma por id
        new_questions.append({
            "id": qid, "subthemes": [sub], "difficulty": float(int(diff)),
            "question": pt_q, "options": [pt[i] for i in order], "answer": order.index(0),
        })
        csv_rows.append([f"questions.{qid}", pt_q, en_q])
        for k, i in enumerate(order):
            csv_rows.append([f"questions.{qid}.opt{k}", pt[i], en[i]])

if problems:
    print("PROBLEMAS:")
    print("\n".join(problems))
    sys.exit(1)

questions.extend(new_questions)
with open(Q_JSON, "w", encoding="utf-8", newline="\n") as f:
    json.dump(questions, f, ensure_ascii=False, indent="\t")
    f.write("\n")
with open(Q_CSV, "a", encoding="utf-8", newline="") as f:
    csv.writer(f, lineterminator="\n").writerows(csv_rows)

count = {}
for q in questions:
    for s in q.get("subthemes", []):
        count[s] = count.get(s, 0) + 1
print(len(new_questions), "perguntas novas;", skipped, "já estavam no jogo; total", len(questions))
for s in sorted(count):
    print(f"  {s}: {count[s]}")
