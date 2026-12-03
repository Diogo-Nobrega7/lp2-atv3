# POÇO-7: IA dos inimigos

Design e plano de todas as ameaças do jogo. Números em `src/shared/AIConfig.luau`; código em `src/server/AI/`.

---

## 1. Princípios (valem para todo inimigo)

1. **Só o Breu mata.** Inimigos derrubam mãos, tiram fôlego e empurram. A queda (e o Breu lá embaixo) faz o resto. Assim todo ataque é assustador, mas recuperável se você reagir rápido.
2. **Toda ameaça avisa antes.** Som, luz, tremor ou texto. Morrer sem entender o porquê é frustrante, não assustador.
3. **Cada inimigo tem UMA regra clara** que o jogador descobre jogando e que vira estratégia:
   - Pendurado: *"olhe de relance"*.
   - Rastejante: *"suba com calma"*.
   - Breu: *"não pare"*.
4. **Luz = segurança.** Patamares iluminados são zonas seguras (o Rastejante não entra, e nenhum inimigo nasce perto).
5. **O ritmo é do Diretor, não do acaso.** Tensão sobe, chega no pico, depois vem alívio garantido.
6. **Co-op muda as regras a favor do grupo.** Um jogador olhando congela o Pendurado para todos; o barulho de um atrai o Rastejante para todos. Cooperar (e atrapalhar) é parte do jogo.

---

## 2. Arquitetura

```
 CLIENTE (cada jogador)                         SERVIDOR (server/AI)
 ───────────────────────                        ─────────────────────────────────────────────
 ClimbController ──AIReport (10x/s)──────────▶  Senses   olhar de cada jogador + ruídos no ar
   olhar da câmera, ruído 0..1                      │
                                                    ▼
                                                Director  intensidade por jogador -> fase
                                                    │      BuildUp / Peak / Relax, Maré do Breu
                                                    ▼
                                                Pendurado, Rastejante (máquinas de estado)
                                                    │      andam em coordenadas de parede (u, y)
 ClimbController ◀──EnemyHit──────────────────── AIUtil.hit (solta mão, fôlego, empurrão)
 Effects / HUD   ◀──Surge, atributos State/Stare  (sons, flash, tremor, distorção, avisos)
```

- **Decisão no servidor, sensação no cliente.** O servidor decide quem ataca quem e quando. O cliente aplica no próprio corpo (ele é dono da física do personagem) e cuida de som e tela.
- **Coordenadas de parede (`WallSpace`).** Inimigos não usam pathfinding: andam em `(u, y)` sobre as 4 paredes, onde `u` dá a volta no perímetro. Isso é barato e sempre "grudado" na parede, que é exatamente onde os jogadores estão.
- **Custo.** Decisões a 10 Hz, movimento suave todo frame, e inimigos a mais de 110 studs de todos os jogadores **dormem**. Visão = 1 raycast por jogador por Pendurado acordado.
- **Segurança.** O cliente só relata sobre si mesmo (olhar e barulho). Mentir só muda como os inimigos tratam aquele jogador. O servidor valida formato e taxa.

---

## 3. O Diretor (`AI/Director.luau`) ✅

Controla o **ritmo**, no estilo dos "diretores de IA" de jogos cooperativos de terror.

| Fase | Quando | Efeito |
|---|---|---|
| **BuildUp** | padrão | Velocidade dos inimigos sobe de 0,7x a 1,35x em ~75 s. A Maré do Breu pode acontecer. |
| **Peak** | intensidade de algum jogador ≥ 0,85 | Pressão máxima por 6 s. Sem Maré nova. |
| **Relax** | depois do pico | 22 s: inimigos **não atacam**, ficam lentos (0,35x), Rastejantes recuam. Hora de respirar. |

**Intensidade por jogador (0..1):** sobe com ataque (+0,35), grito (+0,2) e Breu perto (+0,12/s); cai 0,04/s sozinha. O Diretor olha para o jogador **mais estressado**.

**Maré do Breu:** a cada 50–95 s em BuildUp, o Breu dá uma arrancada (2,4x por 5 s).
- Aviso de 3 s antes: tremor crescente, som de estrondo e o texto "O poço treme...".
- **Justiça:** só acontece se o jogador mais baixo estiver ≥ 45 studs acima do Breu. Senão espera.

**Escala por número de jogadores:** +8% de velocidade dos inimigos por jogador extra.

---

## 4. Pendurado (`AI/Pendurado.luau`) ✅

**Conceito:** ex-operário do turno da noite, preso às paredes. Silhueta magra, olhos pálidos.
**Zonas:** Alojamentos (9), Duto (3), 1 na Usina (primeira aparição).

### Regras
1. **Só se mexe quando ninguém está olhando.** Visto por qualquer jogador (cone de 38° + linha de visada + alcance), ele congela.
2. **Encarar demais é punido:** ~2,5 s de olhar contínuo e ele **grita**. Todos num raio de 30 studs perdem 18 de fôlego. Ele some e reaparece **14–34 studs acima de quem o encarou**, no seu caminho.
3. **Se chegar perto sem ser visto, agarra:** solta 1 mão, −30 de fôlego. Depois some e reaparece acima.
4. **Só vira o rosto quando ninguém vê:** quando você olha de novo, ele já está te encarando.

### Máquina de estados
```
Dormant ──jogador a <110──▶ Watching ──alvo a <60 e ninguém olha──▶ Creeping ──a <4,5──▶ [agarra] ─▶ Gone
   ▲                          ▲   │                                   │                                 │
   └──────todos longe─────────┘   └─────────alguém olhando───────▶ Frozen ──encarado 2,5 s──▶ [grito] ─▶ Gone
                                                                                                        │
                                          reaparece acima do alvo depois de 2–4 s ◀────────────────────┘
```

### Estratégia que emerge
- **Solo:** olhar de relance para os Pendurados enquanto sobe; nunca fixar.
- **Co-op:** um jogador "vigia" (olha de relance, alternando) enquanto o outro sobe. Mas se o vigia encarar demais, o grito pega os dois.

### Feedback
- Distorção de tela crescente enquanto você encara (atributo `Stare`, publicado pelo servidor).
- Grito e agarrão: flash vermelho, soco de FOV, tremor e som.

---

## 5. Rastejante (`AI/Rastejante.luau`) ✅

**Conceito:** coisa magra de quatro patas, barriga colada na parede, boca vermelha. **Cego.**
**Zonas:** Galerias (2), Usina (3), Alojamentos (1), Duto (2).

### Regras
1. **Caça pelo som.** Raios de ruído:

| Ação | Raio (studs) |
|---|---|
| agarrar com calma | 10 |
| agarrar com pressa (< 0,6 s depois da outra mão) | 26 |
| queda forte num apoio | 22 |
| impulso (Espaço) | 38 |
| agarra de madeira quebrando | 45 |
| grito de Pendurado | 60 |

2. **Perde o rastro** se não ouvir o alvo por 3,5 s (e ele estiver a mais de 6 studs).
3. **Não entra na luz** dos patamares (raio de 16 studs). Patamar = abrigo.
4. **Mordida:** solta 1 mão, −25 de fôlego e **empurrão** para longe da parede. Depois ele recua por 3 s.

### Máquina de estados
```
Dormant ─▶ Idle (vaga, 3 studs/s) ──ouviu ruído──▶ Investigate (9 studs/s, até o local do som, 7 s máx.)
              ▲                                         │
              │                          ouviu um jogador a <12 studs
              │                                         ▼
           Retreat ◀──mordeu / alvo na luz / Relax── Hunt (14 studs/s, segue o jogador)
              (3 s)                                     │
                                    3,5 s sem ouvir ────┘──▶ Investigate (último local)
```

### Estratégia que emerge
- Subir "de mansinho": espaçar as agarras, evitar impulsos perto dele.
- Usar o barulho como isca: um jogador faz barulho longe enquanto o outro passa.
- Agarras que quebram viram armadilha dupla (queda + barulho).

### Feedback
- Guincho quando um Rastejante a menos de 45 studs começa a caçar.
- Debug no Studio mostra o estado (ver seção 8).

---

## 6. O Breu (`Threat.luau` + Diretor) ✅ (base) / ⏳ (evoluções)

Feito: sobe acelerando, alcança quem ficou para trás (catch-up), Maré controlada pelo Diretor.

Feito também:
- **Gavinhas** (`AI/Gavinhas.luau`) ✅: em toda Maré, 4 tentáculos escuros crescem (2 s) de 12 a 24 studs acima da superfície, perto dos jogadores. Agarras a até 2,2 studs de uma gavinha ficam pretas (atributo `Tainted`): a mão escorrega devagar (5 studs/s). Somem quando a Maré acaba. Rádio: *"Não segura no que está preto!"*
- **Respiração** ✅: a superfície do Breu sobe e desce alguns studs (só visual, em `Threat.place`).

Planejado:
- **Fome:** se um jogador passa muito tempo parado (ex.: lendo fichas), o Breu acelera só um pouco na coluna dele (visual), sem quebrar a justiça.

---

## 7. Inimigos novos

### 7.1 Eco ✅ (`AI/Eco.luau`): da Usina em diante
**Conceito:** algo no poço aprendeu a imitar o rádio. Fala com a voz da Celina, mas mente.
**Comportamento:** durante o BuildUp do Diretor, a cada 70–130 s, escolhe um jogador nas zonas 3+ e manda só para ele uma fala falsa de `Story.EcoLines` (sem repetir na rodada): "Desce um pouquinho, tem um patamar logo abaixo de você."
**Regra para o jogador:** a Celina de verdade sempre termina com **"Câmbio."** O Eco nunca. A ficha 6 ensina; o texto do Eco sai com letras trocadas; 25 s depois a Celina avisa: *"Se não termina com câmbio... não fui eu."*
**Implementação:** sem modelo; usa o remote `StoryEvent` ("eco"). O cliente (`Radio.client.luau`) mostra na mesma caixa de rádio.

### 7.2 O Capataz ✅ (`AI/Capataz.luau`): Usina
**Conceito:** figura enorme, de capacete, presa a um carrinho num trilho vertical de uma parede, com um holofote no peito.
**Comportamento:** segue a altura dos jogadores pelo trilho (4,5 studs/s) e varre o poço com o holofote num vai-e-vem previsível (±55°). Exposição sobe enquanto o jogador está dentro do cone (11°, alcance 75, com linha de visão) e cai fora dele; o feixe fica **vermelho** quando a exposição passa da metade. Com 1 s de exposição: **sirene** (Maré curta de 4 s a 2,2×, perda de 10 de fôlego, evento `sirene` no rádio) e 25 s de recarga.
**Regra:** furtividade por tempo: esperar o feixe passar, ou subir pelo outro lado da viga.
**Animação (cliente):** respiração pesada, cabeça balançando e tremendo no alerta (`EnemyAnimator.client.luau`).

### 7.3 Enxame ✅ (`Swarm.client.luau`): Duto de Ventilação
**Conceito:** mariposas pálidas atraídas pela lanterna (**F** liga/desliga).
**Comportamento:** com a lanterna acesa numa zona `swarm`, a densidade sobe em ~9 s até cobrir a tela (mariposas na tela + partículas em volta da lanterna). Apagar dispersa em ~2,5 s, mas você escala no escuro. Durante o Relax do Diretor, a densidade máxima cai para 50%.
**Implementação:** só no cliente; publica `Swarm` (0–1) no `LocalPlayer`.

### 7.4 Animações no cliente ✅ (`EnemyAnimator.client.luau`)
Cada peça é recolocada a cada quadro a partir da peça principal (pose de descanso + deslocamento), só para inimigos a até 120 studs da câmera. Nada é replicado.
- **Pendurado:** respira, dá trancos de cabeça a cada 0,6–3 s, mexe os dedos; quando você encara, a cabeça treme e **a boca abre** (aviso do grito). Rastejando, os braços alternam como quem escala. **Congelado, fica totalmente imóvel**: a regra continua legível.
- **Rastejante:** cabeça e mandíbula tremem, espinha ondula; muito mais agitado em `Hunt`.
- **Capataz:** ver 7.2.

---

## 8. Ferramentas de teste e ajuste

- **Ver o cérebro dos inimigos:** no Studio, durante o Play, rode na barra de comandos (do servidor):
  ```lua
  workspace:SetAttribute("DebugAI", true)
  ```
  Aparece sobre cada inimigo: estado, % de "encarada" e a fase/velocidade do Diretor.
- **Fase do Diretor:** atributo `DirectorPhase` no `workspace` (visível na janela Properties).
- **Ajuste fino:** todos os números estão em `AIConfig.luau`. Os primeiros a mexer:
  1. `Pendurado.StareTime`: tempo de encarar até o grito (1,8 = tenso, 3,5 = tranquilo).
  2. `Rastejante.HuntSpeed` vs. a velocidade de escalada real medida no Play.
  3. `Director.RelaxDuration`: se o jogo cansa, aumente.
  4. Quantidade por zona: `pendurados` / `rastejantes` em `Zones.luau`.

### Roteiro de teste manual (Studio)
1. Solo, zona 2: fique parado no meio da parede e agarre rápido 3 vezes. O Rastejante mais próximo deve passar para `Investigate` → `Hunt`.
2. Pare de agarrar por 4 s pendurado. Ele deve voltar para `Investigate`.
3. Suba até um patamar com ele caçando. Ele deve parar na borda da luz e entrar em `Retreat`.
4. Zona 5 (Alojamentos): encare um Pendurado. A tela distorce e em ~2,5 s vem o grito.
5. Vire de costas para um Pendurado a ~20 studs. Ele deve se aproximar (`Creeping`). Olhe: `Frozen`.
6. 2 jogadores (Test → Clients and Servers): um olha para o Pendurado, o outro sobe. Ele não deve se mexer.
7. Leve 2 ataques seguidos: o Diretor deve entrar em `Peak` e depois `Relax` (inimigos param de atacar por ~22 s).
8. Zona 3: fique parado no feixe do Capataz. Ele avermelha e, em ~1 s, toca a sirene (Maré curta).
9. Provoque uma Maré (ou espere): gavinhas pretas crescem acima do Breu; agarras perto delas escurecem e a mão escorrega.
10. Zona 7 com a lanterna acesa (F): as mariposas cobrem a tela em ~9 s. Apague: elas somem.

---

## 9. Roteiro de implementação

| Etapa | Conteúdo | Status |
|---|---|---|
| 1 | Sentidos (olhar + ruído), Diretor, Maré, coordenadas de parede | ✅ |
| 2 | Pendurado e Rastejante com máquinas de estado, ataques, feedback no cliente | ✅ |
| 3 | Debug visual e números em config | ✅ |
| 4 | Testar no Studio e ajustar (seção 8) | ⏳ você, no PC |
| 5 | Sons dos inimigos (IDs em `Effects.client.luau`, tabela `SOUND_IDS`) | ⏳ |
| 6 | Movimento suavizado no cliente (hoje o servidor move e a replicação pode "picotar"; para o Pendurado isso até ajuda o clima) | ⏳ |
| 7 | Animação: pernas do Rastejante (servidor) + respiração, trancos e boca (cliente) | ✅ |
| 8 | Eco | ✅ |
| 9 | Gavinhas do Breu | ✅ |
| 10 | Capataz | ✅ |
| 11 | Enxame + lanterna (F) | ✅ |
| 12 | Testar os novos no Studio: feixe do Capataz (zona 3), Eco no rádio, gavinhas na Maré, enxame com F | ⏳ você, no PC |
