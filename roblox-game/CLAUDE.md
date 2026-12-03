# POÇO-7: jogo de escalada + terror para Roblox

- `ROTEIRO.md`: história, zonas, falas, colecionáveis, finais. É a referência de conteúdo.
- `PLANO.md`: setup, arquitetura, fases e próximos passos.
- Convenções e fluxo de teste: skill `roblox-dev` (`.claude/skills/roblox-dev/SKILL.md`).

Comandos (rodar dentro de `roblox-game/`):
- `rojo serve`: sincroniza `src/` com o Studio (abra o plugin do Rojo no Studio e clique Connect)
- `rojo build -o poco-7.rbxl`: gera um place a partir do código
- `stylua src` / `selene src`: formatação e lint

Mapa dos sistemas:
- `src/shared/`: `ClimbConfig` (feel da escalada), `GameConfig` (rodada/Breu), `Zones` (dados das 5 zonas), `Remotes`
- `src/server/`: `Main.server` (loop de rodadas, morte, checkpoints), `LevelGenerator` (poço por seed), `Threat` (o Breu), `Hazards` (agarras que quebram, canos), `Progress` (leaderstats + DataStore)
- `src/client/`: `ClimbController` (mãos), `HUD` (UI + espectador), `Effects` (clima, pós-processamento, Pendurados)

Comunicação entre scripts do cliente: atributos locais no `LocalPlayer` (`Stamina`, `HandsHeld`, `LaunchedAt`, `GripTarget`, `ScareAt`).
Estado global: atributos no `workspace` (`RoundState`, `ThreatY`, `ThreatActive`, `TopY`) e no `Player` (`Alive`, `Lives`, `Finished`, `Checkpoint`).

Identidade: o jogo é ORIGINAL. Inspiramo-nos no gênero (escalada com mãos independentes + terror vertical), mas não usamos nome, personagens, arte, sons, mapas ou visual de nenhum jogo existente.
