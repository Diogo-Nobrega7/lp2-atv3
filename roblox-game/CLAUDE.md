# POÇO-7: jogo de escalada + terror para Roblox

- `ROTEIRO.md`: história, zonas, falas, colecionáveis, finais. É a referência de conteúdo.
- `PLANO.md`: setup, arquitetura, fases e próximos passos.
- `ARTE.md`: bíblia visual (paleta por zona, linguagem visual, props substituíveis, sons pendentes).
- `VIRAL.md`: o que o Roblox mede para recomendar jogos, o que já aplicamos (primeiro minuto, co-op, retenção, clipes, idiomas) e o plano de lançamento.
- `IA_INIMIGOS.md`: design das IAs (Diretor, Pendurado, Rastejante, Breu, Eco, Capataz, Gavinhas, Enxame).
- Convenções e fluxo de teste: skill `roblox-dev` (`.claude/skills/roblox-dev/SKILL.md`).

Comandos (rodar dentro de `roblox-game/`):
- `rojo serve`: sincroniza `src/` com o Studio (abra o plugin do Rojo no Studio e clique Connect)
- `rojo build -o poco-7.rbxl`: gera um place a partir do código
- `stylua src` / `selene src`: formatação e lint

Mapa dos sistemas:
- `src/shared/`: `ClimbConfig` (feel da escalada), `GameConfig` (rodada/Breu), `AIConfig` (inimigos/Diretor), `Zones` (dados das 7 zonas), `WallSpace` (coordenadas (u, y) nas paredes), `Motion` (movimento determinístico de correntes e cabine pelo relógio do servidor), `Story` (todo o texto: rádio, Eco, fichas, finais), `Conquistas` (conquistas, luvas, dia da descida), `Remotes`
- `src/server/`: `Main.server` (loop de rodadas, morte, checkpoints), `LevelGenerator` (poço por seed + pontos de ficha), `Decor` (cenário por zona), `Threat` (o Breu), `Hazards` (agarras que quebram, canos, correntes/cabine a 10 Hz), `Progress` (leaderstats + DataStore), `Fichas` (colecionáveis + DataStore), `Events` (eventos roteirizados por zona), `Ending` (torre, tampa, finais), `CoOp` (gritar, dar a mão), `Perfil` (conquistas/insígnias, luva, sequência, placar do dia), `Treino` (parede de treino para quem espera), `AI/` (`AIManager`, `Senses`, `Director`, `Pendurado`, `Rastejante`, `Capataz`, `Eco`, `Gavinhas`, `AIUtil`)
- `src/client/`: `ClimbController` (mãos), `HandRig` (modelo das mãos), `CameraFeel` (inclinação, tranco, passos, respiração), `HUD` (UI + espectador), `Effects` (clima, pós-processamento, lanterna F, reação a inimigos, água, Maré), `Ambience` (luzes piscando, peças girando, poeira, vento, blackout), `Movers` (correntes/cabine suaves), `EnemyAnimator` (respiração/trancos dos inimigos), `Radio` (caixa de rádio), `Fichas` (tela de leitura), `Swarm` (mariposas), `Ending` (cena da torre e finais), `TouchControls` (botões de celular), `CoOp` (gritar, dar a mão, nomes, convidar, treinar), `Dicas` (dicas para novatos), `Perfil` (avisos, luvas, relatório de turno), `QuedaCam` (câmera da queda, "por um fio"), `Typewriter` (máquina de escrever compatível com tradução automática: nunca monte texto letra por letra)

Idiomas: o texto do jogo é em português; `localization/Textos.csv` traz o inglês (vira LocalizationTable). Ao mudar uma frase no código, atualize a linha correspondente no CSV (a origem tem que ser idêntica).

Remotes: `Announce`, `GripPart`, `AIReport`, `EnemyHit`, `Surge`, `StoryEvent` (nome, dados), `FichaRead` (id, nova?, total), `Ending` (escolha, nome, verdadeiro?), `Practice`, `Shout`, `OfferHand`, `RoundResult`, `SetLuva`, `Ping`.
Comunicação entre scripts do cliente: atributos locais no `LocalPlayer` (`Stamina`, `HandsHeld`, `LaunchedAt`, `LaunchPower`, `LaunchCharge`, `GripTarget`, `GripSide`, `Resting`, `Slipping`, `ImpactAt`/`ImpactStrength`, `MantledAt`, `GripEvent`/`GripEventAt`, `UnderWater`, `LampOn`, `Swarm`, `ActionShoutAt`, `ActionOfferAt`).
Inimigos publicam `State` (e `Stare` no Pendurado, `Alert` no Capataz) como atributos do próprio modelo. Agarras: atributos `Wet`, `Tainted`, `Crumble`.
Estado global: atributos no `workspace` (`RoundState`, `ThreatY`, `ThreatActive`, `ThreatSurging`, `TopY`, `DirectorPhase`, `DebugAI`, `Blackout`, `FanBoost`, `EndingChoice`, `LidClosed`) e no `Player` (`Alive`, `Lives`, `Finished`, `Checkpoint`, `FichasMask`, `FichasCount`, `Practicing`, `Rescued`, `RoundJoined`, `Helps`, `Rescues`, `OfferingHand`, `Conquistas`, `Luva`, `Streak`, `BestToday`). workspace também: `DayNumber`, `DailyTop`.
Controles: mouse esquerdo/direito = mãos, Espaço segurado = impulso, E = ler ficha / interagir, F = lanterna, G = gritar, Q = dar a mão, R = marcar ponto (assistindo: clique), T = treinar (esperando), L = luvas. Controle: L2/R2 mãos, A impulso, Y lanterna, D-pad ↓ gritar, ← dar a mão, ↑ marcar, → treinar. Celular: botões na tela (`TouchControls`).

Identidade: o jogo é ORIGINAL. Inspiramo-nos no gênero (escalada com mãos independentes + terror vertical), mas não usamos nome, personagens, arte, sons, mapas ou visual de nenhum jogo existente.
