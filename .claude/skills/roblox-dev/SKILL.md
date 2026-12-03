---
name: roblox-dev
description: Workflow para desenvolver o jogo de escalada/terror em Roblox deste repositório (pasta roblox-game). Use ao escrever ou alterar código Luau, mexer no mapa, testar no Roblox Studio via Studio MCP, ou configurar Rojo/Rokit.
---

# Desenvolvimento Roblox (projeto `roblox-game/`)

## Fonte da verdade
- Todo código vive em `roblox-game/src/` como arquivos `.luau` e entra no Studio via **Rojo** (`rojo serve` + plugin do Rojo no Studio). Nunca edite scripts direto no Studio: a próxima sincronização sobrescreve.
- Mapeamento (ver `roblox-game/default.project.json`):
  - `src/shared`  -> `ReplicatedStorage.Shared` (ModuleScripts usados por cliente e servidor)
  - `src/server`  -> `ServerScriptService.Server`
  - `src/client`  -> `StarterPlayer.StarterPlayerScripts.Client`
- Sufixos: `*.server.luau` = Script, `*.client.luau` = LocalScript, `*.luau` = ModuleScript.
- Geometria grande do mapa (peças, modelos, sons) fica no arquivo `.rbxl` do Studio ou é gerada por código; não vai para o git.

## Regras de Luau
- `--!strict` no topo de todo arquivo novo; tipar tabelas com `type`.
- Ajustes de gameplay (números) ficam em módulos de config em `src/shared`, nunca hard-coded na lógica.
- Cliente decide o *feel* (input, câmera, física do próprio personagem); servidor decide *verdade* (checkpoints, morte, progresso, DataStore). Nunca confie em RemoteEvent sem validar no servidor.
- Use `task.wait/task.spawn/task.delay`, nunca `wait/spawn/delay`.
- Use `workspace:Raycast` com `RaycastParams`, nunca as APIs `FindPartOnRay`.

## Antes de entregar uma mudança
1. `stylua src` e `selene src` (dentro de `roblox-game/`) sem erros.
2. Se o Studio MCP estiver conectado: rode um playtest e confira o Output (sem erros vermelhos). Descreva o que testou.
3. Se não houver Studio disponível (ex.: sessão na nuvem), diga explicitamente que não foi testado no Studio.

## Studio MCP
- O servidor MCP é embutido no Roblox Studio (Assistant -> Manage MCP Servers -> "Enable Studio as MCP server", com quick-connect para Claude Code). Só funciona na máquina onde o Studio está aberto.
- Ele pode ler e alterar o place aberto: prefira mudar código pelos arquivos do Rojo e use o MCP para inspecionar a hierarquia, rodar código de teste e playtest.
