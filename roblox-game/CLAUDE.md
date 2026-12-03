# POÇO-7: jogo de escalada + terror para Roblox

- `ROTEIRO.md`: história, zonas, falas, colecionáveis, finais. É a referência de conteúdo.
- `PLANO.md`: setup, arquitetura, fases e próximos passos.
- `ARTE.md`: bíblia visual (paleta por zona, linguagem visual, props substituíveis, sons pendentes).
- `IA_INIMIGOS.md`: design das IAs (Diretor, Pendurado, Rastejante, Breu) e dos inimigos planejados.
- Convenções e fluxo de teste: skill `roblox-dev` (`.claude/skills/roblox-dev/SKILL.md`).

Comandos (rodar dentro de `roblox-game/`):
- `rojo serve`: sincroniza `src/` com o Studio (abra o plugin do Rojo no Studio e clique Connect)
- `rojo build -o poco-7.rbxl`: gera um place a partir do código
- `stylua src` / `selene src`: formatação e lint

Mapa dos sistemas:
- `src/shared/`: `ClimbConfig` (feel da escalada), `GameConfig` (rodada/Breu), `AIConfig` (inimigos/Diretor), `Zones` (dados das 5 zonas), `WallSpace` (coordenadas (u, y) nas paredes), `Remotes`
- `src/server/`: `Main.server` (loop de rodadas, morte, checkpoints), `LevelGenerator` (poço por seed), `Decor` (cenário por zona, superfície, patamares), `Threat` (o Breu), `Hazards` (agarras que quebram, canos), `Progress` (leaderstats + DataStore), `AI/` (`AIManager`, `Senses`, `Director`, `Pendurado`, `Rastejante`, `AIUtil`)
- `src/client/`: `ClimbController` (mãos), `HandRig` (modelo das mãos), `CameraFeel` (inclinação, tranco, passos, respiração), `HUD` (UI + espectador), `Effects` (clima, pós-processamento, lanterna, reação a inimigos e à Maré), `Ambience` (luzes piscando, peças girando, poeira, vento de velocidade, névoa do Breu)

Comunicação entre scripts do cliente: atributos locais no `LocalPlayer` (`Stamina`, `HandsHeld`, `LaunchedAt`, `LaunchPower`, `LaunchCharge`, `GripTarget`, `GripSide`, `Resting`, `Slipping`, `ImpactAt`/`ImpactStrength`, `MantledAt`).
Inimigos publicam `State` (e `Stare` no Pendurado) como atributos do próprio modelo.
Estado global: atributos no `workspace` (`RoundState`, `ThreatY`, `ThreatActive`, `ThreatSurging`, `TopY`, `DirectorPhase`, `DebugAI`) e no `Player` (`Alive`, `Lives`, `Finished`, `Checkpoint`).

Identidade: o jogo é ORIGINAL. Inspiramo-nos no gênero (escalada com mãos independentes + terror vertical), mas não usamos nome, personagens, arte, sons, mapas ou visual de nenhum jogo existente.
