# POÇO-7: como fazer o jogo crescer no Roblox

Pesquisa de dezembro de 2026 aplicada ao jogo. Fontes no fim.

---

## 1. O que o Roblox mede (e por isso recomenda)

A recomendação da página inicial ("Recommended For You") e as listas de gênero ("Trending in Horror") olham principalmente para:

| Sinal | O que é | O que derruba |
|---|---|---|
| **Play-through rate** | De quem vê o ícone, quantos entram e jogam de verdade | Ícone/thumbnail que promete uma coisa e o jogo mostra outra |
| **Bounce na 1ª vez** | Quem sai em menos de **60 s** e entre **61–180 s** | Tela de espera, tutorial longo, não saber os controles, celular sem controle |
| **Dias jogados por pessoa** | Voltar em outros dias. Desde junho/2026 a janela é de **28 dias** (antes eram 7) | Nada de novo amanhã, nenhum motivo para voltar |
| **Tempo jogado por pessoa** | Sessões longas e de qualidade | Morrer e ficar só olhando |
| **Co-play** | Jogar junto com amigos | Jogo que não dá vantagem de estar em grupo |
| **Gasto** (depois da retenção) | Compras | (vem por último; primeiro reter) |

Regras práticas:
- **Thumbnail personalizada é obrigatória** para aparecer na página inicial. O teste de várias thumbnails do próprio Roblox ajuda a achar a melhor.
- O crescimento **se alimenta**: engajamento → mais exibição → mais jogadores → mais engajamento. O começo quase sempre vem **de fora** (TikTok, YouTube Shorts, Reels, streamers).
- **Terror tem a curva mais íngreme**: pico no lançamento ou num clipe viral e depois perde 70–80% dos jogadores em ~60 dias. Precisa de motivo para voltar (conquistas, desafio diário, atualizações).
- Jogos de terror que estouraram no Roblox têm em comum: **grupos de amigos**, **criador de conteúdo reagindo**, **entidades com regra clara** que o grupo aprende junto e **momentos de susto que viram clipe**.

---

## 2. O que já aplicamos no POÇO-7

### Primeiro minuto (bounce)
- **Ninguém fica esperando.** Quem entra com o Breu já acordado **nasce no patamar seguro mais alto que o time alcançou** (`Main.server`, `safeCheckpoint`). Quem foi convidado cai perto do amigo.
- **Resgate:** quem morreu de vez **volta quando um amigo chega ao próximo patamar** (`rescueDead`). Morrer não é mais sinônimo de 10 minutos olhando.
- **Parede de treino** (`server/Treino.luau`) para quem ainda precisa esperar: 5 faixas (normal, podre, móvel, molhada, longe), vigas e o placar do dia. Botão **TREINAR [T]**.
- **Dicas contextuais** para novatos (`client/Dicas.client.luau`): mãos → trocar de mão → impulso → co-op. Somem assim que a pessoa faz a ação, e o texto muda para teclado, controle ou toque.
- **Abertura curta** da segunda rodada em diante (só o título).

### Celular e controle (metade do público)
- `client/TouchControls.luau`: botões **MÃO ESQ / MÃO DIR** (toque fecha, toque abre, para poder mirar com o outro polegar), **IMPULSO** (segurar e soltar), **LUZ**, **GRITO**, **DAR A MÃO**.
- Controle: **L2/R2** (ou L1/R1) = mãos, **A** = impulso, **Y** = lanterna, **D-pad ↓** = gritar, **← ** = dar a mão, **→** = treinar.

### Co-op (co-play)
- **Gritar (G):** todo mundo vê "SOCORRO! ↑ 23 m" sobre você por 4 s... e os **Rastejantes ouvem** (`CoOp.luau`). Gera o momento "PARA DE GRITAR!" que todo clipe de terror em grupo tem.
- **Dar a mão (Q):** uma mão com a cor da sua luva aparece abaixo de você; um amigo agarra como se fosse uma agarra. Conta para a conquista "Mão amiga".
- **Marcar ponto (R / botão MARCAR):** uma bolinha brilhante com seu nome aparece onde você mira, por 5 s. **Quem morreu também marca** (clique ou toque curto), então continua ajudando o time em vez de só assistir. Funciona sem voz e no celular.
- **Nomes dos amigos** no escuro com distância e seta (↑/↓), discretos de perto.
- **Convidar amigos:** botão fixo "+ AMIGOS" e botão grande quando você está esperando (`SocialService:PromptGameInvite`).

### Retenção (voltar amanhã)
- **Descida do dia** (`GameConfig.DailyLayout`): o poço muda **uma vez por dia** e é igual para todo mundo. Tempo de quem sai vai para o **placar do dia** (OrderedDataStore). "Poço do dia #12" aparece no canto.
- **Sequência de noites**: jogar em dias seguidos aumenta a sequência (conquistas de 3 e 7 dias).
- **15 conquistas** (`shared/Conquistas.luau`) que também podem virar **insígnias** do Roblox: aparecem no perfil do jogador e na página do jogo (propaganda grátis).
- **12 luvas** desbloqueadas por conquistas (tecla **L**). Você vê as próprias mãos o tempo todo, então a luva é o cosmético mais visível do jogo.
- **Relatório de turno** no fim da rodada: altura, tempo, posição no dia, quedas, fichas, mãos dadas, resgates, sequência. Pensado para print.

### Clipes
- **Câmera da queda**: ao morrer, a câmera sobe e mostra o corpo caindo, com **"CAIU DE 312 m · Levado por um Rastejante"**.
- **"POR UM FIO"** quando você agarra no meio de uma queda com o Breu logo abaixo.
- Já existiam: grito do Pendurado, sirene do Capataz, Eco mentindo no rádio, cabine despencando, blackout com aparição, a escolha da tampa (que pode trancar o amigo lá embaixo).

### Idiomas
- A máquina de escrever agora coloca a frase inteira em `Text` e só revela as letras (`client/Typewriter.luau`). Assim a **tradução automática do Roblox** funciona em todo o texto (rádio, fichas, finais, avisos).
- **Inglês revisado à mão:** `localization/Textos.csv` (218 frases: rádio, Eco, 21 fichas, finais, zonas, avisos, dicas, botões, conquistas, luvas). O Rojo vira isso numa LocalizationTable no `LocalizationService`, e o Roblox troca o texto sozinho para quem joga em inglês. "Câmbio." virou **"Over."** em todas as falas (a regra do Eco continua valendo). Frases montadas com nomes/números (ex.: "Fulano resgatou...") ficam para a tradução automática.
- Para regenerar depois de mudar `Story.luau`: as frases de origem precisam ser **idênticas** às do código (o Roblox compara o texto inteiro).
- **No Creator Hub (você):** Localization → idioma de origem **Português**, ligar **Automatic Text Capture** e **Automatic Translation** (inglês, espanhol, indonésio, tailandês...). Depois revise à mão as falas mais importantes do rádio (a tradução de "Câmbio." deve ficar igual em todas, ex.: "Over.").

---

## 3. O que falta fazer (por impacto)

1. **Testar no Studio** e jogar com 2–4 amigos (`Test → Clients and Servers`). Medir: quanto tempo até a primeira agarra? Alguém ficou sem entender os controles?
2. **Sons** (ver `ARTE.md`). Terror sem som não vira clipe.
3. **Ícone e thumbnails** (seção 4) + descrição.
4. **Criar as insígnias** no Creator Hub e colar os números em `Conquistas.luau` (`badge = 0` → número).
5. **Ligar o chat de voz por proximidade** nas configurações do jogo (Communication → Voice). Em terror cooperativo é metade da graça.
6. **Lançar com um evento** e manter uma atualização pequena a cada 1–2 semanas (seção 6).
7. Depois de reter bem: **monetização só cosmética** (pacotes de luvas, lanternas coloridas, efeitos de grito). Nada que compre vantagem (vidas, stamina).

---

## 4. Página do jogo

**Título** (curto, buscável, com emoji discreto):
- `POÇO-7 🖐️ Climb or Die [CO-OP HORROR]`
- `POÇO-7: Escale ou o Breu te pega`

**Descrição (primeiras linhas aparecem na busca):**
> Você acorda no fundo de um poço de 616 metros. Algo escuro está subindo. Suas mãos são tudo o que você tem.
> 🖐️ Cada botão é uma mão · 👥 Co-op até 6 · 🌑 O Breu não para · 📻 Não confie em quem não diz "câmbio"
> NOVO POÇO TODO DIA. Quem sai mais rápido?

**Ícone:** uma mão de luva laranja agarrada numa borda, fundo preto, um brilho vermelho embaixo. Legível em 50 px. Nada de texto pequeno.

**Thumbnails** (testar 3–4 com o teste automático do Roblox):
1. Visão em primeira pessoa olhando para BAIXO: as duas mãos agarradas, o Breu vermelho subindo lá no fundo.
2. Um Pendurado na parede encarando a câmera, olhos claros, a lanterna iluminando só metade.
3. Quatro jogadores pendurados na parede, um estendendo a mão para outro, Breu embaixo ("NÃO SOLTA!").
4. A tampa de lacre fechando com uma mão saindo pela fresta.

Regra: **mostre o que o jogador vai ver no primeiro minuto**. Thumbnail que promete outra coisa derruba o play-through.

---

## 5. Roteiro de clipes (TikTok / Shorts / Reels)

Formato: vertical, 10–25 s, gancho no primeiro segundo, texto grande na tela. Gravar com amigos e **voz ligada**.

| Clipe | Gancho (1º segundo) |
|---|---|
| O amigo grita, o Rastejante vem | "Ele gritou." |
| Encarar o Pendurado até ele gritar | "Não encara." |
| Eco no rádio mandando soltar a mão | "O rádio mandou soltar..." |
| Agarrar no último segundo ("POR UM FIO") | Câmera lenta no grito do grupo |
| Primeiro a sair fecha a tampa com os amigos dentro | "Eu fechei a tampa." |
| Câmera da queda "CAIU DE 598 m" | "18 metros da saída." |
| Relatório de turno do dia | "Poço do dia #12 em 6:41. Bate?" |

Oferecer o jogo a criadores pequenos de terror no Roblox (PT-BR e inglês). Eles precisam de jogo novo toda semana.

---

## 6. Calendário de atualizações (sugestão)

| Quando | O quê |
|---|---|
| Lançamento | 7 zonas, 21 fichas, 3 finais, descida do dia |
| +1 semana | Sons novos + correções do que os jogadores reclamarem |
| +2 semanas | Uma conquista/luva nova + ajuste de dificuldade pelo placar do dia |
| +1 mês | **Evento**: "Noite sem luz" (lanterna fraca, tempo limitado, luva exclusiva do evento) |
| Halloween / férias | Zona-evento temporária |
| Temporada 2 | Poço-8 (o gancho do final verdadeiro) |

Cada atualização: mudar o ícone/thumbnail e escrever o que há de novo no título por alguns dias (ex.: `[NOVO EVENTO]`).

---

## Fontes

- [Roblox: Optimizing Discovery (jun/2026)](https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox)
- [Roblox Creator Docs: Discovery](https://create.roblox.com/docs/discovery) e [Discovery FAQ](https://create.roblox.com/docs/discovery-faq)
- [Recommended for you algorithm Q&A](https://create.roblox.com/docs/videos/recommended-for-you-algorithm-q-a)
- [GameAnalytics: Dead Rails and the hit makers formula](https://gameanalytics.com/blog/dead-rails-and-the-hit-makers-formula)
- [Endsights: Horror game design on Roblox](https://endsights.com/horror-game-design)
- [RoWatcher: retention by genre](https://rowatcher.com/news/roblox-retention-by-genre-which-games-keep-players-longest) e [the compounding loop](https://rowatcher.com/news/the-compounding-loop-how-roblox-games-engineer-viral-word-of-mouth)
- [Dubit: What makes a new Roblox game take off?](https://dubit.io/library/what-makes-a-new-roblox-game-take-off)
- [Game Developer: Why are horror games so popular on Roblox?](https://gamedeveloper.com/design/why-are-horror-games-so-popular-on-roblox-)

Algumas fontes são blogs de terceiros: trate números específicos como estimativas e confira o painel de Analytics do próprio jogo.
