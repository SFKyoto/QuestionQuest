# Changelog

## Como escrever

Cada linha começa com o tipo da mudança, sempre um destes, nesta ordem dentro da versão:

- `added:` coisa nova no jogo
- `changed:` algo que já existia e passou a funcionar diferente
- `balance:` só números (dano, vida, preço, chance, dificuldade)
- `fixed:` bug corrigido
- `removed:` algo que saiu

Linha que muda o formato JSON dos mods termina com **[mods]**. As mensagens de commit usam os mesmos prefixos, então as linhas de uma versão podem ser copiadas do `git log` desde a última tag.

## Versões

Formato `MAIOR.MENOR.CORREÇÃO` (SemVer adaptado para jogo):

- **0.x.y** até o lançamento: tudo pode mudar (saves, formato dos mods, balanceamento).
- **MENOR** sobe quando entra um bloco de funcionalidades; **CORREÇÃO**, com bugs e ajustes de balanceamento.
- **1.0.0** é o lançamento. Depois dele, **MAIOR** só sobe se quebrar saves ou o formato dos mods.

A versão fica em Project Settings → Application → Config → Version e aparece no canto do menu principal. Cada versão ganha uma tag `vX.Y.Z` no git.

As versões até 0.5.1 foram reconstruídas em 2026-12-05 a partir das notas de desenvolvimento; antes disso o projeto não tinha versão.

## 0.7.0 — 2026-12-29

- added: New Game+ com **Pacto de Punição** (caveiras estilo Hades) na escolha de build — 8 modificadores com ranks (até ☠ 25): Trabalho Árduo (+dano inimigo), Calistenia (+vida inimiga), Consequências Duradouras (−cura, mín. 25%), Taxa de Conveniência (+preço na loja), Prova Difícil (+★ exigido sem bônus de +15%), Prazo de Prova (20s/12s no popup), Correção Severa (−3/−6 HP ao errar) e Menos Escolha (−1 opção de recompensa, mín. 2); salvo na run, exibido no mapa/combate/estatísticas e com recorde `best_heat` no perfil
- added: visual de combate redesenhado — cenário atmosférico dinâmico por tema/elementos da zona com partículas suaves e piso em perspectiva, barra de HUD superior com orbe de energia, badges visuais de intenção no topo dos inimigos, avatares procedurais (jogador com mochila e 9 arquétipos de inimigo, incl. Mercador) com idle bob, hit-shake/flash e investida ao atacar
- added: placas contínuas e contornos externos nos itens (sem linhas internas cortando itens multi-casa ou em L) com sombra suave atrás dos ícones
- added: arte própria (`tools/art/make_custom_item_icons.py`) para os 5 itens em L (`first_mountain_hammer`, `stone_hammer`, `quarry_maul`, `tide_jar`, `grimoire`) e para o `wanted_poster`, respeitando 100% de transparência nas casas vazias
- added: atacar o vendedor na loja para roubar o estoque não vendido e o ouro do caixa — luta difícil contra o Mercador (e Guarda da Guilda no 2º roubo), com consequências crescentes na run: Cartaz de Procurado preso na mochila (−3 de vida ao errar), inimigos +10% mais fortes por roubo, lojas futuras +75% mais caras sem serviços após o 1º roubo e virando Emboscadas da Guilda a partir do 2º
- added: cartas redesenhadas no estilo Slay the Spire — medalhão de custo, janela de arte com ícone do item, moldura por elemento (dupla nas multielementais), cor de raridade, estrelas do tier, brilho dourado no ciclo Wu Xing, leque na mão com sobreposição automática e dicas de palavras-chave ao passar o mouse
- added: dano ao vivo na carta também para cartas multielementais

## 0.6.1 — 2026-12-29

- changed: Avareza passa a escalar pela quantidade de moedas vizinhas (+1 de poder a cada 20 moedas) em vez do número de pilhas
- fixed: não é mais possível encerrar o turno (nem abrir a mochila por cima) enquanto uma pergunta está aberta
- fixed: prévia de dano na barra de vida do inimigo não aplica mais +15% extras no acerto
- fixed: tooltip de item não fica mais presa quando o mouse sai da mochila ou move um item com botão direito (e dica de zona no mapa fecha ao sair do botão)
- fixed: tooltip rolável não sai mais da borda da tela (incluindo a barra de rolagem e as listas de Compra/Descarte na batalha) e mantém o painel principal visível enquanto as palavras-chave rolam
- fixed: tooltip de Wu Xing em cartas multielementais exibe os dois elementos da carta

## 0.6.0 — 2026-12-05

- added: **temporário** — registro de playtest para balanceamento: cada run grava um arquivo em `playtest/` na pasta de dados do jogo (mapa, lutas carta a carta com pergunta, acerto e tempo de resposta, turnos, recompensas, loja, descanso, mochila). Botão "Dados do playtest" no menu principal abre a pasta. Nada é enviado pela internet. Sai antes do lançamento
- added: 98 perguntas difíceis (★★★★ e ★★★★★), em pt_BR e en: todo tópico tem agora pelo menos 5 de ★★★★ e 3 de ★★★★★
- added: mod Pinguim (em tools/mods/pinguim) com Sonic, NieR Replicant, Kingdom Hearts, Mega Man X, Mega Man Zero e Inazuma Eleven (Super Onze): 257 perguntas de ★ a ★★★★★ em pt_BR e en, 14 cartas (uma épica multielemental), 6 skills, 15 itens (a Esmeralda do Caos é exótica e cai do Dr. Eggman), 22 inimigos com chefes e elites, a classe Artilheiro (liberada ao derrotar o Kidou) e a zona South Island
- changed: tirar gema virou um botão só, na loja e no descanso — clique nele, escolha o item na mochila ou no chão (contorno roxo) e, se o item tiver mais de uma gema, escolha qual no menu. Botão direito, Esc ou o próprio botão cancelam
- changed: a simulação (`teste.tscn`) joga com 7 arquétipos de jogador (`sim_bots.gd`): Randy (aleatório), Fernando (um elemento), Bia (dois elementos que se ajudam), Mat (números e combos), Jack (5 elementos e Wu Xing), Duda (defensiva) e Olga (ousada); fecha com uma tabela comparando os bots. Opções: `--bots=`, `--bots-only`, `--verbose`
- changed: HUD de combate — botão de encerrar turno menor e, embaixo dele, contadores de cartas na compra e no descarte (passar o mouse lista as cartas; a compra em ordem alfabética). Os números saíram da barra do topo, e as cartas da mão ficam centralizadas na tela
- changed: perguntas em 5 tiers (★ a ★★★★★) em vez de 3. A carta pede a raridade + 1: comum ★, incomum ★★, rara ★★★, épica ★★★★, lendária e exótica ★★★★★. O campo `difficulty` vai de 1 a 5 **[mods]**
- changed: a dificuldade da pergunta não dá mais bônus de dano por si só; o poder vem da carta (cartas melhores têm números melhores e perguntas mais difíceis). Sem pergunta nova no tier da carta, vem uma de um tier acima ou abaixo: acima dá +15% de dano por tier, abaixo −15%. O popup avisa quando isso acontece
- balance: acerto esperado por nível 85/70/55/40/25% (antes 80/55/30%)
- balance: as 1015 perguntas antigas foram relidas e reclassificadas de 1 a 5 (362/361/217/61/14); muitas que eram "médias" ficaram fáceis
- balance: mods Blackout e Drake nas regras novas — as 565 perguntas reclassificadas de 1 a 5, mais 30 perguntas ★★★★/★★★★★ (todo subtema tem pelo menos 5 de ★★★★ e 3 de ★★★★★); Nitro, Bolha Protetora, Contra-ataque Mikiri, Estupefaça e Camuflagem passam de comum a incomum, porque os números estavam acima das comuns do jogo base
- fixed: com muitas gemas encaixadas, os botões de serviço empurravam o painel da loja (e o botão de sair) para fora da tela
- fixed: na escolha de recompensa, um item comprido devolvido voltava girado e ficava por cima do vizinho; agora volta sempre no lugar e no giro originais

## 0.5.2 — 2026-12-04

- added: prévia de dano na barra de vida — arrastando uma carta sobre um inimigo, a barra pisca o pedaço que sairia: branco se errar, amarelo (atrás) se acertar. Conta golpes, bloqueio, perfurar e Erosão
- added: multiplicador elemental no inimigo durante o arrasto (×2 verde, ×0,5 vermelho, ×1 cinza; um por elemento nas cartas multielementais)
- added: versão do jogo no canto do menu principal
- removed: texto "Dano X (até Y)" no inimigo (o dano ao vivo fica na carta)

## 0.5.1 — 2026-11-29

- added: dano ao vivo na carta, na mão e arrastando sobre o inimigo (verde acima do impresso, vermelho abaixo); a carta inteira segue o mouse
- added: tooltip de item alta demais rola pela roda do mouse e sozinha
- changed: a conta de dano fica em `Battle.damage_calc()` e o log mostra a conta completa
- balance: bônus percentuais de dano (elemento, ciclo, pergunta, skills, status) passam a somar em vez de multiplicar — um beta tester tinha dado 419 de dano no turno 1 num chefe de 250

## 0.5.0 — 2026-11-28

- added: salvar e continuar a run
- added: menu de pausa
- added: aba de estatísticas da run e do jogador
- added: classes vindas de mods, com requisito próprio (ex.: derrotar um chefe do mod) **[mods]**
- added: zonas por tema e subtema (Veneno, Sangramento, Caos, Fúria Elemental…) **[mods]**
- added: cartas multielementais **[mods]**
- added: exóticos únicos, inclusive os que só caem de um inimigo (`drops_from`) **[mods]**
- added: imagens de item, com ícones provisórios **[mods]**
- added: tela de créditos
- added: música e efeitos sonoros
- added: menu de mods com interruptor (vale ao reiniciar)
- changed: zona no mapa mostra só o símbolo do tema e pontos com os elementos

## 0.4.0 — 2026-11-27

- added: status por elemento (dano por turno, buffs e debuffs) num motor de status em JSON **[mods]**
- added: orçamento de itens por raridade, tipos de item e tags **[mods]**
- added: ranks de inimigo (Comum, Veterano, Ancestral) e elites opcionais **[mods]**
- added: relíquias
- added: raridade Exótico
- added: lojas por tipo (equipamento, gemas, relíquias, misto)
- added: 5 builds iniciais
- added: arte pixelada opcional
- changed: simulação automática refeita, com perfis de jogador

## 0.3.0 — 2026-11-26

- added: mapa global de zonas e mapa da zona, com loja, descanso e ouro
- added: encontros gerados pela zona, com escala por nível
- added: dificuldade pessoal das perguntas (histórico do jogador) e rotação sem repetição
- added: Wu Xing entre itens vizinhos na mochila
- added: requisitos de skills e afixos **[mods]**
- added: gemas guardadas na mochila e remoção de gema do socket
- added: 1015 perguntas em pt_BR e en
- changed: a run de 5 lutas virou o mapa de zonas
- changed: chão livre e recompensa flutuantes, no lugar da grade e dos cartões
- changed: tooltip flutuante, que segue o mouse
- fixed: vida atual sobe junto com a vida máxima, em vez de encher

## 0.2.0 — até 2026-11-24

- added: suporte a mods (o jogo base carrega como um mod) e traduções
- added: run de 5 lutas

## 0.1.0

- added: protótipo com mochila, deck gerado pelos itens e batalha com cartas e perguntas
