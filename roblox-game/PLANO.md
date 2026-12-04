# Plano: jogo de escalada + terror para Roblox

## 1. Conceito
Jogo **original** de escalada vertical em primeira pessoa: você controla cada mão separadamente para subir um poço/estrutura gigantesca enquanto algo sobe atrás de você. Pegamos o **gênero e as mecânicas** (mãos independentes, stamina, parkour vertical, terror), não o nome, a arte, os personagens nem os mapas de nenhum jogo existente.

Nome: **POÇO-7** (história completa em `ROTEIRO.md`). Pilares:
1. **Mãos são tudo**: botão esquerdo/direito = mão esquerda/direita. Segurar = agarrar onde a mira aponta. Olhar para baixo com a mão presa = puxar o corpo para cima.
2. **Cansaço**: stamina cai enquanto você está pendurado e só volta em chão firme. Força o ritmo e cria pânico.
3. **Algo está subindo**: uma ameaça (fluido, criatura, escuridão) sobe com velocidade crescente. Parar = morrer.
4. **Sempre diferente**: andares gerados proceduralmente a partir de módulos feitos à mão.

## 2. Ferramentas (stack)
| Ferramenta | Para quê |
|---|---|
| Roblox Studio | Engine, mapa, playtest (só Windows/Mac) |
| **Studio MCP** (embutido no Studio) | Deixa o Claude Code ler o place, rodar código e playtest |
| **Rojo** | Sincroniza `src/*.luau` do disco para o Studio, para versionar no git e o Claude editar arquivos |
| **Rokit** | Instala/fixa versões das ferramentas de linha de comando |
| StyLua / selene / luau-lsp | Formatação, lint, autocomplete/tipos |
| Lune (opcional) | Rodar scripts Luau fora do Studio (testes de lógica pura) |

### Configuração no seu PC (uma vez)
1. Instale o Roblox Studio e o Claude Code no PC (o Claude Code precisa estar na mesma máquina que o Studio para o MCP).
2. Instale o Rokit (instruções em github.com/rojo-rbx/rokit). Depois, dentro de `roblox-game/`:
   ```bash
   rokit init
   ```
   ```bash
   rokit add rojo-rbx/rojo
   ```
   ```bash
   rokit add JohnnyMorganz/StyLua
   ```
   ```bash
   rokit add Kampfkarren/selene
   ```
   ```bash
   rokit add JohnnyMorganz/luau-lsp
   ```
   Isso cria o `rokit.toml` com as versões atuais. Commite ele.
3. Instale o plugin do Rojo no Studio:
   ```bash
   rojo plugin install
   ```
4. No Studio: abra um Baseplate, vá em **Assistant → Manage MCP Servers**, ligue **Enable Studio as MCP server** e use o *quick connect* para **Claude Code**. Reinicie o Claude Code e confira com `/mcp` que o servidor do Studio aparece.
5. Rode `rojo serve` em `roblox-game/`, clique **Connect** no plugin do Rojo, dê Play. O poço é gerado, aparece "POÇO-7" na tela e, depois de 15 s, o Breu começa a subir.
   - Para o recorde salvar no Studio: Game Settings → Security → **Enable Studio Access to API Services**.
   - Para testar multiplayer: aba Test → Clients and Servers → 2 jogadores.
6. VS Code (opcional): extensões *Rojo* e *Luau Language Server*.

### Skills
- Já criamos a skill do projeto `roblox-dev` (`.claude/skills/roblox-dev/`) com as convenções e o fluxo de teste.
- Existem skills da comunidade (ex.: *roblox-brain*, *gamedev-skills/roblox-luau*, pacotes de Rojo). **Não instalei** nenhuma: são de terceiros e não foram revisadas. Se quiser, eu leio uma por uma e incorporo o que for útil.

## 3. Arquitetura
```
roblox-game/
  default.project.json      mapeamento Rojo
  src/shared/               ClimbConfig, GameConfig, Zones, Remotes
  src/server/               Main (rodadas), LevelGenerator, Threat, Hazards, Progress
  src/client/               ClimbController (mãos), HUD, Effects
```
- **Cliente** é dono da física do próprio personagem → as mãos rodam no cliente (resposta instantânea).
- **Servidor** decide a verdade: altura, checkpoint, morte pelo Breu, quem escapou, recorde.
- Partes com a tag `NoGrip` não podem ser agarradas. Tags `CrumbleHold`, `MovingHold`, `HotPipe`, `Pendurado` marcam os elementos especiais.
- Todos os números de gameplay ficam em `src/shared/*Config.luau` e `Zones.luau`.

### Loop de uma rodada
1. Servidor gera o poço com uma seed nova e solta todo mundo no fundo.
2. 15 s de graça → "O BREU DESPERTOU".
3. O Breu sobe acelerando; se todos estiverem muito acima, ele acelera mais (não há espera chata).
4. Morreu? Se ainda tem vida e o último patamar está acima do Breu, renasce lá. Senão vira espectador.
5. Rodada acaba quando ninguém mais está escalando. Mostra quem escapou, salva recordes, 8 s, nova descida.

### Como o controle de mãos funciona
- Raycast da câmera até `Reach` studs; se acertar uma peça agarrável, a mão "prende" naquele ponto (no espaço local da peça, para funcionar com peças que se movem).
- Com mão presa, o corpo é movido por `AlignPosition` para que a câmera fique à distância de agarre do ponto, na direção em que você olha. Resultado: **olhar para baixo puxa o corpo para cima**; duas mãos = média das duas.
- A mão leva `ReachTime` (~0,09 s) para chegar ao ponto; o puxão entra junto, sem tranco seco.
- **Segurar o botão** com a mão solta = tenta agarrar a cada quadro: pega a agarra que passar pela mira no meio da queda (custa stamina extra conforme a velocidade: o "tranco").
- Mira com perdão: se o raio central errar, uma esfera fina (`GrabAssistRadius`) tenta de novo.
- **Uma mão** = mola mais solta e o corpo pende (balança); **duas mãos** = firme.
- **Soltar subindo** preserva o embalo (`ReleaseFling`): dá para encadear agarras num movimento contínuo.
- **Subir no patamar**: mão no topo de uma superfície larga + cabeça acima da borda = o corpo sobe e passa por cima.
- `Espaço` segurando a parede = impulso na direção da câmera. **Segure para carregar** (toque = pulo curto, carregado = longo). Soltar as mãos carregando também pula. Logo depois de soltar ainda dá para impulsionar (`LaunchGrace`).
- Stamina: drena por mão presa (menos com as duas; bem menos com as duas e o corpo parado = **descanso**), regenera em chão firme. Perto de zero a mão **escorrega** pela superfície; em zero solta e fica `ExhaustedLockout` sem conseguir agarrar.
- Queda: velocidade terminal, tranco de câmera, poeira e barulho ao aterrissar.
- Câmera (`CameraFeel`): inclina para a mão que segura e para o lado do movimento, afunda no tranco, balança nos passos, respira pesado no cansaço. FOV abre com velocidade e fecha ao carregar o impulso.

## 4. Fases
**Fase 0: setup (você, no PC)**: passos da seção 2.

**Fase 1: núcleo jogável** ✅ (código pronto, falta testar no Studio)
- [x] Mãos com visual, agarrar/soltar, puxar olhando, stamina, impulso
- [x] 7 zonas geradas por seed (616 m), patamares, vigas, agarras que quebram/deslizam, canos quentes
- [x] O Breu, rodadas, vidas, espectador, leaderstats + recorde salvo
- [x] HUD (mira, stamina, altímetro, títulos de zona, alerta do Breu) e efeitos (clima por zona, tremor, sustos)
- [ ] **Testar no Studio e ajustar os números** (`ClimbConfig`, `GameConfig`, `Zones`)
- [ ] Escolher sons na Creator Store e preencher os IDs

**Fase 1.5: IA dos inimigos** ✅ código (ver `IA_INIMIGOS.md`)
- [x] Sentidos (olhar + ruído), Diretor de ritmo, Maré do Breu
- [x] Pendurado (anda quando ninguém olha) e Rastejante (cego, caça pelo som)
- [x] Debug visual (`workspace:SetAttribute("DebugAI", true)`)
- [ ] Testar com o roteiro de teste da seção 8 do `IA_INIMIGOS.md` e ajustar `AIConfig`
- [x] Eco (rádio falso), Gavinhas do Breu, Capataz (holofote), Enxame (lanterna)
- [x] Animações dos inimigos no cliente (`EnemyAnimator`)

**Fase 2: história** (ver `ROTEIRO.md`)
- [x] Sistema de rádio da Celina (falas por gatilho) + regra do "câmbio" contra o Eco
- [x] 21 fichas de turno colecionáveis + tela de leitura + DataStore
- [x] Duas zonas novas: Cisterna (água, correntes) e Poço do Elevador (cabos, cabine)
- [x] Eventos roteirizados: carrinho, blackout com aparição, batidas, silêncio, cabine caindo, hélice
- [x] Cena da torre de rádio + escolha da tampa (2 finais + final verdadeiro)
- [ ] Testar a rodada inteira no Studio (duração total, dificuldade das zonas novas)

**Fase 3: arte** (bíblia visual em `ARTE.md`)
- [x] Cenário procedural por zona (`Decor`): rocha, madeira de mina, usina, alojamentos, dutos; superfície com cerca, barracos e torre de luz
- [x] Agarras com forma e material por zona + linguagem visual (podre = quebra, amarelo = mexe)
- [x] Mãos articuladas com luva e manga (`HandRig`), dedos fecham ao agarrar
- [x] Iluminação Future, gradação de cor por zona, bloom, profundidade, lanterna de capacete, poeira, névoa do Breu (`Ambience`)
- [x] Pendurado e Rastejante redesenhados (Rastejante com pernas animadas)
- [x] Abertura com data/local e vinheta dinâmica na HUD
- [ ] Testar custo no Studio (partes, luzes, sombras) e ajustar
- [ ] Sons (IDs vazios em `ClimbConfig.Sounds` e `SOUND_IDS` do `Effects`)
- [ ] Trocar props procedurais por modelos feitos à mão (`ServerStorage/Props/<nome>`)

**Fase 3.5: crescer no Roblox** (ver `VIRAL.md`)
- [x] Primeiro minuto: entrar no meio da rodada junto do time, resgate em patamar, parede de treino, dicas para novatos
- [x] Celular (botões na tela) e controle
- [x] Co-op: gritar, dar a mão, nomes dos amigos, convidar
- [x] Retenção: descida do dia + placar, sequência de noites, 15 conquistas (insígnias), 12 luvas, relatório de turno
- [x] Clipes: câmera da queda, "por um fio"
- [x] Texto pronto para a tradução automática do Roblox
- [ ] Criar as insígnias no Creator Hub e colar os IDs em `Conquistas.luau`
- [ ] Ligar tradução automática e chat de voz nas configurações do jogo
- [ ] Ícone, thumbnails e descrição (roteiro em `VIRAL.md`)

**Fase 4: polimento e publicação**
- [x] Correntes e cabine animadas no cliente (movimento determinístico pelo relógio do servidor, `Motion.luau`)
- [ ] Agarras móveis da Usina no mesmo esquema
- [x] Suporte a celular/controle
- [ ] Anti-exploit básico (altura/velocidade impossíveis)
- [ ] Ícone, thumbnails, descrição, questionário de maturidade (terror → provavelmente 13+)
- [ ] Teste com amigos e lançamento

## 5. Como vamos trabalhar
- **No PC (Claude Code local + Studio MCP)**: tudo que precisa ver o jogo rodando: ajustar feel, montar módulos do mapa, playtest.
- **Na nuvem (sessões como esta)**: código Luau, sistemas, refatoração, planejamento. Sem Studio aqui: mudanças são revisadas e testadas depois no PC.
- O projeto hoje está numa subpasta do repositório `lp2-atv3` (que é um trabalho de Java). Recomendo mover para um **repositório próprio** quando quiser.

## 6. Próximo passo imediato
Fazer a Fase 0 no PC e jogar uma rodada inteira. Anote: a escalada está lenta, pesada, escorregadia? O Breu está rápido demais? Alguma zona ficou impossível? Com isso ajustamos os números. O conteúdo (7 zonas, 6 inimigos, história completa com 3 finais) já está todo em código; o que falta é testar, pôr sons e trocar a arte procedural.
