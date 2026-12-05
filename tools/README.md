# Ferramentas de conteúdo

Scripts em Python usados para alimentar o pack base. O Godot ignora esta pasta (arquivo `.gdignore`).
Rode sempre a partir da raiz do projeto e, depois, reimporte os CSVs no Godot (ou abra o editor, que reimporta sozinho).

## Perguntas — `tools/questions/`

Um arquivo `.txt` por tema. Cada linha é uma pergunta:

```
# base:subtema
dificuldade @@ pergunta pt @@ CERTA ^^ errada ^^ errada ^^ errada @@ question en @@ RIGHT ^^ wrong ^^ wrong ^^ wrong
```

- A resposta certa vem **sempre primeiro**; o script embaralha a posição (sempre igual para o mesmo id).
- Se as opções em inglês forem iguais às em português, escreva só `=` no lugar delas.
- Dificuldade: 1 a 5 (acerto esperado 85/70/55/40/25%). A carta pede a raridade dela + 1: comum → 1, incomum → 2,
  rara → 3, épica → 4, lendária e exótica → 5. Sem pergunta nova no tier da carta, vem uma de um tier vizinho,
  que dá ±15% de dano por tier.

Para acrescentar perguntas, escreva linhas novas no `.txt` e rode:

```
python tools/questions/gen.py
```

Perguntas que já estão no jogo (mesmo texto em português) são puladas; só as novas entram no
`content/base/questions.json` e no `localization/questions.csv`. Para **corrigir** uma pergunta que
já está no jogo, edite direto esses dois arquivos (a chave no CSV é `questions.<id>` e `questions.<id>.optN`).

O script para com uma lista de problemas, sem gravar nada, se encontrar linha com campos faltando,
opções repetidas ou a mesma pergunta duas vezes nos `.txt`.

## Itens, skills, inimigos… — `tools/content/add_content.py`

Listas em Python com skills, cartas, afixos, itens, inimigos e encontros, cada um com os nomes em pt_BR e en.
Acrescente entradas às listas e rode:

```
python tools/content/add_content.py
```

Entradas cujo id já existe são puladas. Para mudar algo que já está no jogo, edite direto o JSON em `content/base/`.

## Mods prontos — `tools/mods/`

Fontes de mods completos (hoje: `blackout`, `drake` e `pinguim`). Cada mod tem um `content.py` (manifesto, temas,
subtemas, skills, cartas, afixos, itens, inimigos e encontros, com nomes em pt_BR e en) e uma pasta
`questions/` com `.txt` no mesmo formato acima, mas com cabeçalho `# <mod>:<subtema>`.

```
python tools/mods/build_mods.py              # monta todos e instala em %APPDATA%/QuestionsQuest/mods
python tools/mods/build_mods.py drake        # só um
python tools/mods/build_mods.py --out pasta  # grava em outra pasta (para compartilhar)
```

O mod é regerado do zero a cada build. Os ids das perguntas seguem a ordem das linhas, então acrescente
perguntas novas no **fim** de cada bloco. O script para sem gravar nada se achar algum problema
(campos faltando, opções repetidas, referência a carta/skill/inimigo inexistente).
