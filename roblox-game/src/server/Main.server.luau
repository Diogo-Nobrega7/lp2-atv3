--!strict
-- Loop de rodadas: gera o poço, solta os jogadores no fundo, acorda o Breu e decide quem escapou.
--
-- Atributos replicados (lidos pelo cliente):
--   workspace: RoundState ("Waiting" | "Climbing" | "Ended"), ThreatY, ThreatActive, TopY
--   Player:    Alive (bool), Lives (number), Finished (bool), Checkpoint (number = índice da zona)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Zones = require(Shared:WaitForChild("Zones"))
local Conquistas = require(Shared:WaitForChild("Conquistas"))

local AIManager = require(script.Parent:WaitForChild("AI"):WaitForChild("AIManager"))
local CoOp = require(script.Parent:WaitForChild("CoOp"))
local Ending = require(script.Parent:WaitForChild("Ending"))
local Events = require(script.Parent:WaitForChild("Events"))
local Fichas = require(script.Parent:WaitForChild("Fichas"))
local Hazards = require(script.Parent:WaitForChild("Hazards"))
local LevelGenerator = require(script.Parent:WaitForChild("LevelGenerator"))
local Perfil = require(script.Parent:WaitForChild("Perfil"))
local Progress = require(script.Parent:WaitForChild("Progress"))
local Threat = require(script.Parent:WaitForChild("Threat"))
local Treino = require(script.Parent:WaitForChild("Treino"))

local announce = Remotes.get(Remotes.Names.Announce)
local resultRemote = Remotes.get(Remotes.Names.RoundResult)

Players.CharacterAutoLoads = false
Progress.init()
Perfil.init()
Hazards.init()
Fichas.init()
Events.init()
Ending.init()
AIManager.init()
Threat.reset()
Treino.build()
CoOp.init()

local level: LevelGenerator.Level? = nil
local roundId = 0
local roundStart = 0 -- os.clock() quando a escalada começou
local roundPlayers = 0 -- quantos começaram a rodada (conquista "sozinho")

-- Resumo de cada jogador nesta rodada (vira o cartão de resultado)
type Summary = { escaped: boolean, time: number?, rank: number?, deaths: number, fichas0: number }
local summaries: { [Player]: Summary } = {}

local onEscaped: (Player, number) -> ()

local function setState(state: string)
	workspace:SetAttribute("RoundState", state)
end
setState("Waiting")

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function spawnAt(player: Player, position: Vector3)
	if not player.Parent then
		return
	end
	player:LoadCharacter()
	local character = player.Character
	if character then
		character:PivotTo(CFrame.new(position))
	end
end

local function checkpointPosition(player: Player): Vector3
	local index = (player:GetAttribute("Checkpoint") :: number?) or 1
	if level then
		return level.checkpoints[index] or level.spawnPosition
	end
	return Vector3.new(0, 5, 0)
end

-- Treino: quem está esperando sobe a parede de treino (morrer lá só te põe de volta no chão)
local function sendToPractice(player: Player)
	if not player.Parent or player:GetAttribute("Alive") then
		return
	end
	player:SetAttribute("Practicing", true)
	spawnAt(player, Treino.spawnPosition())
end

local function onDied(player: Player)
	local myRound = roundId
	if player:GetAttribute("Practicing") and not player:GetAttribute("Alive") then
		task.delay(GameConfig.RespawnDelay, function()
			if player:GetAttribute("Practicing") and not player:GetAttribute("Alive") then
				spawnAt(player, Treino.spawnPosition())
			end
		end)
		return
	end
	if workspace:GetAttribute("LidClosed") then
		player:SetAttribute("Alive", false)
		return
	end
	local state = workspace:GetAttribute("RoundState")
	if state ~= "Climbing" then
		task.delay(GameConfig.RespawnDelay, function()
			if roundId == myRound and level then
				spawnAt(player, level.spawnPosition)
			end
		end)
		return
	end

	local summary = summaries[player]
	if summary then
		summary.deaths += 1
	end
	local lives = (player:GetAttribute("Lives") :: number?) or 0
	local checkpoint = checkpointPosition(player)
	local safe = checkpoint.Y > Threat.getY() + GameConfig.CheckpointSafetyMargin
	if lives > 0 and safe then
		player:SetAttribute("Lives", lives - 1)
		announce:FireClient(player, "Você acorda no último patamar...", 3, "danger")
		task.delay(GameConfig.RespawnDelay, function()
			if roundId ~= myRound or workspace:GetAttribute("RoundState") ~= "Climbing" then
				return
			end
			-- o Breu pode ter passado do patamar enquanto esperávamos
			if checkpoint.Y > Threat.getY() + 5 then
				spawnAt(player, checkpoint)
			else
				player:SetAttribute("Alive", false)
				announce:FireClient(player, "O Breu chegou antes de você.", 4, "danger")
			end
		end)
	else
		player:SetAttribute("Alive", false)
		announce:FireClient(player, "O BREU TE ALCANÇOU", 4, "danger")
	end
end

local function hookCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Connect(function()
		onDied(player)
	end)
end

local function prepareForRound(player: Player)
	player:SetAttribute("Alive", true)
	player:SetAttribute("Finished", false)
	player:SetAttribute("Lives", GameConfig.LivesPerRound)
	player:SetAttribute("Checkpoint", 1)
	player:SetAttribute("Practicing", nil)
	player:SetAttribute("Rescued", nil)
	player:SetAttribute("Helps", 0)
	player:SetAttribute("Rescues", 0)
	player:SetAttribute("RoundJoined", roundId)
	Progress.resetRound(player)
	summaries[player] = { escaped = false, deaths = 0, fichas0 = (player:GetAttribute("FichasCount") :: number?) or 0 }
end

-- Patamar mais alto que ainda está seguro (acima do Breu), sem passar do que o time já alcançou.
-- Usado para quem entra no meio da rodada e para o resgate: você volta JUNTO dos amigos.
local teamCheckpoint = 1
local function safeCheckpoint(maxIndex: number): number?
	if not level then
		return nil
	end
	for index = maxIndex, 1, -1 do
		local pos = level.checkpoints[index]
		if pos and pos.Y > Threat.getY() + GameConfig.CheckpointSafetyMargin then
			return index
		end
	end
	return nil
end

-- Quem já morreu de vez volta quando um amigo chega a um patamar novo.
local function rescueDead(index: number, rescuer: Player)
	if not level or workspace:GetAttribute("LidClosed") or workspace:GetAttribute("RoundState") ~= "Climbing" then
		return
	end
	local pos = level.checkpoints[index]
	if not pos or pos.Y <= Threat.getY() + GameConfig.CheckpointSafetyMargin then
		return
	end
	local saved = {}
	for _, other in Players:GetPlayers() do
		if other ~= rescuer and not other:GetAttribute("Alive") and not other:GetAttribute("Finished") then
			other:SetAttribute("Alive", true)
			other:SetAttribute("Practicing", nil)
			other:SetAttribute("Lives", 0)
			other:SetAttribute("Checkpoint", index)
			other:SetAttribute("Rescued", true)
			task.spawn(spawnAt, other, pos + Vector3.new(math.random(-2, 2), 0, math.random(-2, 2)))
			announce:FireClient(other, rescuer.DisplayName .. " te achou no patamar. Sobe!", 4, "win")
			table.insert(saved, other.DisplayName)
		end
	end
	if #saved > 0 then
		rescuer:SetAttribute("Rescues", ((rescuer:GetAttribute("Rescues") :: number?) or 0) + #saved)
		Perfil.award(rescuer, "resgate")
		announce:FireAllClients(rescuer.DisplayName .. " resgatou " .. table.concat(saved, ", "), 4, "win")
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		hookCharacter(player, character)
	end)
	local state = workspace:GetAttribute("RoundState")
	if state == "Waiting" then
		return -- a próxima rodada já vai incluir este jogador
	end
	-- entrou com a rodada em andamento: nunca deixar ninguém só olhando
	if state == "Climbing" and level then
		if not workspace:GetAttribute("ThreatActive") then
			prepareForRound(player)
			spawnAt(player, level.spawnPosition)
			return
		end
		-- o Breu já acordou: entra no patamar seguro mais alto que o time alcançou (ótimo para quem foi convidado)
		local index = safeCheckpoint(teamCheckpoint)
		if index then
			prepareForRound(player)
			player:SetAttribute("Lives", 1)
			player:SetAttribute("Rescued", true) -- entrou no meio: não vale "Mão firme"
			player:SetAttribute("Checkpoint", index)
			spawnAt(player, level.checkpoints[index])
			announce:FireClient(player, "Você desceu atrasado. O time está logo acima!", 4, "info")
			return
		end
	end
	player:SetAttribute("Alive", false)
	announce:FireClient(player, "Treine enquanto a próxima descida não começa.", 4, "info")
	task.delay(1, sendToPractice, player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Remotes.get(Remotes.Names.Practice).OnServerEvent:Connect(function(player)
	if workspace:GetAttribute("RoundState") ~= "Waiting" then
		sendToPractice(player)
	end
end)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

-- Saiu do poço: conquistas + tempo no placar do dia
onEscaped = function(player: Player, seconds: number)
	local summary = summaries[player]
	Perfil.award(player, "superficie")
	if player:GetAttribute("Lives") == GameConfig.LivesPerRound and not player:GetAttribute("Rescued") then
		Perfil.award(player, "sem_cair")
	end
	if roundPlayers == 1 and #Players:GetPlayers() == 1 then
		Perfil.award(player, "sozinho")
	end
	if seconds < GameConfig.FastEscapeSeconds then
		Perfil.award(player, "rapido")
	end
	local rank: number? = nil
	-- só tempos "limpos" entram no placar: começou no fundo e com o poço do dia
	if GameConfig.DailyLayout and not player:GetAttribute("Rescued") then
		rank = Perfil.submitTime(player, seconds)
	end
	if summary then
		summary.escaped = true
		summary.time = seconds
		summary.rank = rank
	end
end

local lastAIWarn = 0

-- Verificações por frame: altura, checkpoints, morte pelo Breu, chegada à superfície
RunService.Heartbeat:Connect(function(dt)
	if workspace:GetAttribute("RoundState") ~= "Climbing" or not level then
		return
	end
	local threatY = Threat.getY()
	local lowest: number? = nil
	local heights: { [Player]: number } = {}
	for _, player in Players:GetPlayers() do
		if not player:GetAttribute("Alive") or player:GetAttribute("Finished") then
			continue
		end
		local root = rootOf(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (root and humanoid) or humanoid.Health <= 0 then
			continue
		end
		local y = root.Position.Y
		Progress.report(player, y)

		local zoneIndex = Zones.indexAt(y)
		if zoneIndex > ((player:GetAttribute("Checkpoint") :: number?) or 1) then
			player:SetAttribute("Checkpoint", zoneIndex)
			if zoneIndex >= 3 then
				Perfil.award(player, "usina")
			end
			if zoneIndex >= 5 then
				Perfil.award(player, "alojamentos")
			end
			if zoneIndex > teamCheckpoint then
				teamCheckpoint = zoneIndex
				rescueDead(zoneIndex, player)
			end
		end

		if y < threatY then
			humanoid.Health = 0
		elseif y > level.topY + 1.5 then
			player:SetAttribute("Finished", true)
			announce:FireAllClients(player.DisplayName .. " chegou à superfície!", 4, "win")
			Ending.onFinished(player)
			task.spawn(onEscaped, player, os.clock() - roundStart)
		else
			lowest = if lowest then math.min(lowest, y) else y
			heights[player] = y
		end
	end
	Threat.step(dt, lowest, level.topY + 4)

	-- eventos de roteiro (protegidos como a IA)
	local okEvents, errEvents = pcall(Events.step, heights)
	if not okEvents then
		warn("[Events] erro:", errEvents)
	end

	-- IA por último e protegida: um erro num inimigo não pode travar o Breu nem as checagens acima
	local ok, err = pcall(AIManager.step, dt, lowest, heights)
	if not ok then
		local now = os.clock()
		if now - lastAIWarn > 5 then
			lastAIWarn = now
			warn("[AI] erro:", err)
		end
	end
end)

local function anyoneClimbing(): boolean
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Alive") and not player:GetAttribute("Finished") then
			return true
		end
	end
	return false
end

local function escapedPlayers(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Finished") then
			table.insert(list, player)
		end
	end
	return list
end

local function runRound()
	roundId += 1
	local myRound = roundId
	setState("Waiting")
	workspace:SetAttribute("ThreatActive", false)

	teamCheckpoint = 1
	local seed = if GameConfig.DailyLayout then Conquistas.today() * 7919 + 13 else math.random(1, 2 ^ 30)
	level = LevelGenerator.build(seed)
	workspace:SetAttribute("TopY", (level :: LevelGenerator.Level).topY)
	Fichas.spawn((level :: LevelGenerator.Level).folder, (level :: LevelGenerator.Level).fichaSpots)
	Events.reset((level :: LevelGenerator.Level).folder)
	Ending.reset((level :: LevelGenerator.Level).folder, (level :: LevelGenerator.Level).topY)
	Threat.reset()
	AIManager.reset(level)

	for _, player in Players:GetPlayers() do
		prepareForRound(player)
		task.spawn(spawnAt, player, (level :: LevelGenerator.Level).spawnPosition)
	end
	setState("Climbing")
	roundStart = os.clock()
	roundPlayers = #Players:GetPlayers()
	announce:FireAllClients("POÇO-7", 7, "intro") -- o HUD toca a abertura

	task.delay(GameConfig.GracePeriod, function()
		if roundId == myRound and workspace:GetAttribute("RoundState") == "Climbing" then
			Threat.start()
			workspace:SetAttribute("ThreatActive", true)
			announce:FireAllClients("O BREU DESPERTOU. SUBA.", 4, "danger")
		end
	end)

	-- espera um pouco para os personagens nascerem antes de checar o fim
	task.wait(2)
	while anyoneClimbing() do
		task.wait(0.5)
	end

	Threat.stop()
	workspace:SetAttribute("ThreatActive", false)
	setState("Ended")
	local escaped = escapedPlayers()
	if #escaped > 0 then
		local names = {}
		for _, p in escaped do
			table.insert(names, p.DisplayName)
		end
		announce:FireAllClients("Escaparam: " .. table.concat(names, ", "), GameConfig.RoundEndDelay, "win")
	else
		announce:FireAllClients("Ninguém escapou do Poço-7.", GameConfig.RoundEndDelay, "danger")
	end
	Progress.saveAll()
	-- conquistas de fim de rodada + cartão de resultado de cada um
	for _, player in Players:GetPlayers() do
		local summary = summaries[player]
		if not summary or player:GetAttribute("RoundJoined") ~= myRound then
			continue
		end
		Perfil.award(player, "primeira_descida")
		Perfil.playedToday(player)
		local ls = player:FindFirstChild("leaderstats")
		local height = ls and ls:FindFirstChild("Altura") :: IntValue?
		local record = ls and ls:FindFirstChild("Recorde") :: IntValue?
		resultRemote:FireClient(player, {
			escaped = summary.escaped,
			time = summary.time,
			rank = summary.rank,
			meters = if height then height.Value else 0,
			record = if record then record.Value else 0,
			deaths = summary.deaths,
			fichas = ((player:GetAttribute("FichasCount") :: number?) or 0) - summary.fichas0,
			helps = (player:GetAttribute("Helps") :: number?) or 0,
			rescues = (player:GetAttribute("Rescues") :: number?) or 0,
			day = workspace:GetAttribute("DayNumber"),
			daily = GameConfig.DailyLayout,
			escapedCount = #escaped,
		})
	end
	task.wait(GameConfig.RoundEndDelay)
	-- cena do final escolhido na superfície (se alguém escolheu)
	local endingTime = Ending.play()
	if endingTime > 0 then
		task.wait(endingTime)
	end

	for t = GameConfig.IntermissionTime, 1, -1 do
		announce:FireAllClients(string.format("Próxima descida em %d", t), 1.1, "info")
		task.wait(1)
	end
end

task.spawn(function()
	while true do
		if #Players:GetPlayers() == 0 then
			Players.PlayerAdded:Wait()
			task.wait(1)
		end
		local ok, err = pcall(runRound)
		if not ok then
			warn("[Main] erro na rodada:", err)
			task.wait(3)
		end
	end
end)
