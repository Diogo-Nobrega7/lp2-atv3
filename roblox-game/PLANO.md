# Plano: jogo de escalada + terror para Roblox

## 1. Conceito
Jogo **original** de escalada vertical em primeira pessoa: você controla cada mão separadamente para subir um poço/estrutura gigantesca enquanto algo sobe atrás de você. Pegamos o **gênero e as mecânicas** (mãos independentes, stamina, parkour vertical, terror), não o nome, a arte, os personagens nem os mapas de nenhum jogo existente.

Nome provisório: **Abismo**. Pilares:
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
5. Rode `rojo serve` em `roblox-game/`, clique **Connect** no plugin do Rojo, dê Play. Deve aparecer um poço escuro com agarras.
6. VS Code (opcional): extensões *Rojo* e *Luau Language Server*.

### Skills
- Já criamos a skill do projeto `roblox-dev` (`.claude/skills/roblox-dev/`) com as convenções e o fluxo de teste.
- Existem skills da comunidade (ex.: *roblox-brain*, *gamedev-skills/roblox-luau*, pacotes de Rojo). **Não instalei** nenhuma: são de terceiros e não foram revisadas. Se quiser, eu leio uma por uma e incorporo o que for útil.

## 3. Arquitetura
```
roblox-game/
  default.project.json   mapeamento Rojo
  src/shared/            configs e módulos comuns (ClimbConfig)
  src/client/            input, câmera, mãos, HUD, efeitos de terror locais
  src/server/            geração do mapa, ameaça, checkpoints, morte, dados
```
- **Cliente** é dono da física do próprio personagem → as mãos rodam no cliente (resposta instantânea).
- **Servidor** valida progresso (altura máxima, checkpoints), controla a ameaça e salva dados (DataStore).
- Partes com a tag `NoGrip` não podem ser agarradas.

### Como o controle de mãos funciona (protótipo atual)
- Raycast da câmera até `Reach` studs; se acertar uma peça agarrável, a mão "prende" naquele ponto (no espaço local da peça, para funcionar com peças que se movem).
- Com mão presa, o corpo é movido por `AlignPosition` para que a câmera fique a `distância de agarre` do ponto, na direção em que você olha. Resultado: **olhar para baixo puxa o corpo para cima**; duas mãos = média das duas.
- `Espaço` segurando = impulso na direção da câmera (salto entre agarras).
- Stamina: drena por mão presa, regenera no chão.

## 4. Fases
**Fase 0: setup (você, no PC)**: passos da seção 2. Pronto quando o protótipo roda no Play.

**Fase 1: feel das mãos (o mais importante)**
- [x] Protótipo: agarrar/soltar por mão, puxar olhando, stamina, impulso (`src/client/ClimbController.client.luau`)
- [ ] Ajustar números no Studio até ficar gostoso (`ClimbConfig`)
- [ ] Mãos de verdade na tela (viewmodel com dedos, animação de agarrar) via IKControl / modelo próprio
- [ ] Sons de agarrar/escorregar, respiração ofegante quando a stamina cai
- [ ] Mobile/controle: decidir agora se terá suporte (muda o design do input)

**Fase 2: nível**
- [ ] Kit de módulos (salas/trechos de ~50 studs) feitos à mão no Studio, guardados em `ServerStorage`
- [ ] Gerador que empilha módulos aleatórios por seed
- [ ] Tipos de superfície: agarra normal, que quebra, que se move, escorregadia (`NoGrip`), escada/cano
- [ ] Checkpoints e itens (ex.: pitons, corda)

**Fase 3: terror**
- [ ] Ameaça que sobe (velocidade aumenta com o tempo) e mata ao tocar
- [ ] Iluminação dinâmica, lanterna, sons ambientes, eventos assustadores por script
- [ ] Criatura(s) com IA simples em alguns andares

**Fase 4: meta e multiplayer**
- [ ] Altura recorde, leaderboard (OrderedDataStore), estatísticas
- [ ] Co-op (2–4 jogadores) e/ou corrida
- [ ] Anti-exploit básico no servidor (velocidade/altura impossíveis)

**Fase 5: lançamento**
- [ ] Thumbnail, ícone, descrição, classificação de conteúdo (terror → verificar a classificação de maturidade exigida pela Roblox)
- [ ] Teste com amigos, ajustes, publicação

## 5. Como vamos trabalhar
- **No PC (Claude Code local + Studio MCP)**: tudo que precisa ver o jogo rodando: ajustar feel, montar módulos do mapa, playtest.
- **Na nuvem (sessões como esta)**: código Luau, sistemas, refatoração, planejamento. Sem Studio aqui: mudanças são revisadas e testadas depois no PC.
- O projeto hoje está numa subpasta do repositório `lp2-atv3` (que é um trabalho de Java). Recomendo mover para um **repositório próprio** quando quiser.

## 6. Próximo passo imediato
Fazer a Fase 0 no PC, dar Play no poço de teste e me dizer como está o feel (lento? pesado? mão escorrega?). A partir daí ajustamos números e partimos para as mãos visuais.
