# Changelog

Versões no formato `MAIOR.MENOR.CORREÇÃO` (SemVer adaptado para jogo):

- **0.x.y** até o lançamento: tudo pode mudar (saves, formato dos mods, balanceamento).
- **MENOR** sobe quando entra um bloco de funcionalidades; **CORREÇÃO**, com bugs e ajustes de balanceamento.
- **1.0.0** é o lançamento. Depois dele, **MAIOR** só sobe se quebrar saves ou o formato dos mods.
- Mudança no formato JSON dos mods vem marcada com **[mods]**.

A versão fica em Project Settings → Application → Config → Version e aparece no canto do menu principal.

As versões até 0.5.1 foram reconstruídas em 2026-12-05 a partir das notas de desenvolvimento; antes disso o projeto não tinha versão.

## [0.5.2] — 2026-12-04

### Adicionado
- Prévia de dano na barra de vida: arrastando uma carta sobre um inimigo, a barra pisca o pedaço que sairia — branco se errar, amarelo (atrás) se acertar. Conta golpes, bloqueio, perfurar e Erosão.
- Multiplicador elemental no inimigo durante o arrasto (×2 verde, ×0,5 vermelho, ×1 cinza; um por elemento nas cartas multielementais).
- Versão do jogo no canto do menu principal.

### Removido
- O texto "Dano X (até Y)" no inimigo (o dano ao vivo fica na carta).

## [0.5.1] — 2026-11-29

### Alterado
- Bônus percentuais de dano (elemento, ciclo, pergunta, skills, status) passam a **somar** em vez de multiplicar. Motivo: um beta tester deu 419 de dano no turno 1 num chefe de 250.
- Conta centralizada em `Battle.damage_calc()`; o log mostra a conta completa.

### Adicionado
- Dano ao vivo na carta (na mão e arrastando sobre o inimigo, verde/vermelho), carta inteira segue o mouse.
- Tooltip de item alta demais rola pela roda do mouse e sozinha.

## [0.5.0] — 2026-11-28

### Adicionado
- Salvar e continuar a run; menu de pausa.
- Aba de estatísticas da run e do jogador; classes vindas de mods, com requisito próprio.
- Zonas por tema e subtema (Veneno, Sangramento, Caos, Fúria Elemental…); zona no mapa só com o símbolo e pontos de elemento.
- Cartas multielementais.
- Exóticos únicos, inclusive os que só caem de um inimigo (`drops_from`). **[mods]**
- Imagens de item com ícones provisórios; tela de créditos.
- Música e efeitos sonoros.
- Menu de mods com interruptor (vale ao reiniciar).

## [0.4.0] — 2026-11-27

### Adicionado
- Status por elemento (dano por turno, buffs e debuffs) e motor de status em JSON. **[mods]**
- Orçamento de itens por raridade, tipos de item e tags. **[mods]**
- Ranks de inimigo (Comum, Veterano, Ancestral) e elites opcionais. **[mods]**
- Relíquias, raridade Exótico, lojas por tipo, 5 builds iniciais.
- Simulação automática nova, com perfis de jogador.
- Arte pixelada opcional.

## [0.3.0] — 2026-11-26

### Adicionado
- Mapa global de zonas e mapa da zona, com loja, descanso e ouro.
- Encontros gerados pela zona, com escala por nível.
- Chão livre e recompensa flutuantes; tooltip flutuante.
- Dificuldade pessoal das perguntas (histórico do jogador) e rotação sem repetição.
- Wu Xing entre itens vizinhos na mochila; requisitos de skills e afixos. **[mods]**
- 1015 perguntas em pt_BR e en.

## [0.2.0] — até 2026-11-24

### Adicionado
- Suporte a mods (o jogo base carrega como um mod) e traduções.
- Run de 5 lutas.

## [0.1.0]

### Adicionado
- Protótipo: mochila, deck gerado pelos itens, batalha com cartas e perguntas.
