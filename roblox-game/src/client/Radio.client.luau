--!strict
-- O rádio da Celina: falas por gatilho (altura, zona, primeira vez de cada mecânica, inimigos, eventos).
-- Textos em shared/Story.luau. Cada gatilho toca uma vez por rodada (Story.Repeatable = exceções).
-- O servidor manda eventos de roteiro pelo remote StoryEvent:
--   "blackout", "silencio" (início, dado = duração), "eco" (dado = texto falso), "cabine_cai", "helice", "radio" (dado = gatilho)
--
-- O Eco usa a MESMA caixa de rádio, mas a fala nunca termina com "câmbio" e tem um leve chiado no texto.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Typewriter = require(script.Parent:WaitForChild("Typewriter"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Story = require(Shared:WaitForChild("Story"))
local Zones = require(Shared:WaitForChild("Zones"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- Som de chiado (vazio = sem som). Cole um ID de estática curta de rádio.
local STATIC_ID = ""
local staticSound: Sound? = nil
if STATIC_ID ~= "" then
	local s = Instance.new("Sound")
	s.SoundId = STATIC_ID
	s.Volume = 0.35
	s.Parent = SoundService
	staticSound = s
end

-- UI ----------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "Radio"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local box = Instance.new("Frame")
box.AnchorPoint = Vector2.new(0, 1)
box.Position = UDim2.new(0, 28, 1, -90)
box.Size = UDim2.fromOffset(440, 86)
box.BackgroundColor3 = Color3.fromRGB(10, 10, 9)
box.BackgroundTransparency = 1
box.BorderSizePixel = 0
box.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 4)
corner.Parent = box
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(120, 110, 90)
stroke.Thickness = 1
stroke.Transparency = 1
stroke.Parent = box

local dot = Instance.new("Frame")
dot.Position = UDim2.fromOffset(12, 12)
dot.Size = UDim2.fromOffset(8, 8)
dot.BackgroundColor3 = Color3.fromRGB(220, 40, 30)
dot.BackgroundTransparency = 1
dot.BorderSizePixel = 0
dot.Parent = box
local dotCorner = Instance.new("UICorner")
dotCorner.CornerRadius = UDim.new(1, 0)
dotCorner.Parent = dot

local header = Instance.new("TextLabel")
header.Position = UDim2.fromOffset(28, 6)
header.Size = UDim2.new(1, -36, 0, 20)
header.BackgroundTransparency = 1
header.Font = Enum.Font.Code
header.TextSize = 14
header.TextXAlignment = Enum.TextXAlignment.Left
header.TextColor3 = Color3.fromRGB(200, 170, 110)
header.TextTransparency = 1
header.Text = "▮ RÁDIO · " .. Story.RadioName
header.Parent = box

local body = Instance.new("TextLabel")
body.Position = UDim2.fromOffset(14, 28)
body.Size = UDim2.new(1, -28, 1, -34)
body.BackgroundTransparency = 1
body.Font = Enum.Font.SpecialElite
body.TextSize = 19
body.TextWrapped = true
body.TextXAlignment = Enum.TextXAlignment.Left
body.TextYAlignment = Enum.TextYAlignment.Top
body.TextColor3 = Color3.fromRGB(230, 222, 200)
body.TextTransparency = 1
body.Text = ""
body.Parent = box

local function setVisible(alpha: number)
	-- alpha 1 = visível
	box.BackgroundTransparency = 1 - alpha * 0.55
	stroke.Transparency = 1 - alpha * 0.6
	header.TextTransparency = 1 - alpha
	body.TextTransparency = 1 - alpha
	dot.BackgroundTransparency = 1 - alpha
end

-- Estilo do Eco: caixa tremendo e cor esverdeada, desafinada
local BOX_POS = box.Position
local ecoActive = false
local function ecoStyle(on: boolean)
	ecoActive = on
	body.TextColor3 = if on then Color3.fromRGB(190, 215, 185) else Color3.fromRGB(230, 222, 200)
	if not on then
		box.Position = BOX_POS
	end
end
RunService.Heartbeat:Connect(function()
	if ecoActive then
		box.Position = BOX_POS + UDim2.fromOffset(math.random(-2, 2), math.random(-1, 1))
	end
end)

-- Fila de falas ------------------------------------------------------------------------------------
type Line = { text: string, eco: boolean, priority: number }
local queue: { Line } = {}
local playing = false
local silencedUntil = 0
local roundToken = 0


local function playLine(line: Line)
	playing = true
	local myToken = roundToken
	-- O Eco não "sintoniza direito": a caixa treme e a cor desafina (o texto em si fica intacto para poder
	-- ser traduzido; a pista para o jogador continua sendo a falta do "Câmbio.")
	local text = line.text
	ecoStyle(line.eco)
	if staticSound then
		staticSound.PlaybackSpeed = if line.eco then 0.8 else 1
		staticSound:Play()
	end
	body.MaxVisibleGraphemes = 0
	body.Text = text
	for a = 0, 1, 0.2 do
		setVisible(a)
		task.wait(0.03)
	end
	setVisible(1)
	-- máquina de escrever
	local len = Typewriter.play(body, text, if line.eco then 0.045 else 0.03, function()
		return roundToken == myToken
	end)
	task.wait(math.clamp(len * 0.045, 2.5, 6))
	for a = 1, 0, -0.1 do
		setVisible(a)
		task.wait(0.03)
	end
	setVisible(0)
	ecoStyle(false)
	task.wait(0.4)
	playing = false
end

task.spawn(function()
	while true do
		if not playing and #queue > 0 and os.clock() >= silencedUntil then
			table.sort(queue, function(a, b)
				return a.priority > b.priority
			end)
			local line = table.remove(queue, 1) :: Line
			playLine(line)
		else
			task.wait(0.2)
		end
	end
end)

-- pisca o ponto vermelho enquanto fala
RunService.RenderStepped:Connect(function()
	if playing then
		dot.BackgroundColor3 = if math.floor(os.clock() * 3) % 2 == 0
			then Color3.fromRGB(220, 40, 30)
			else Color3.fromRGB(80, 15, 10)
	end
end)

-- Gatilhos -----------------------------------------------------------------------------------------
local fired: { [string]: number } = {}
local lastZone = 1
local zoneEnteredAt = 0

local function say(trigger: string, priority: number?)
	local text = (Story.Radio :: { [string]: string })[trigger]
	if not text then
		return
	end
	local now = os.clock()
	local last = fired[trigger]
	if last then
		local interval = (Story.Repeatable :: { [string]: number })[trigger]
		if not interval or now - last < interval then
			return
		end
	end
	fired[trigger] = now
	-- não empilha muitas falas: as antigas de baixa prioridade caem
	if #queue >= 3 then
		table.remove(queue, #queue)
	end
	table.insert(queue, { text = text, eco = false, priority = priority or 1 })
end

local function eco(text: string)
	table.insert(queue, { text = text, eco = true, priority = 2 })
	-- a Celina corrige depois (só na primeira vez)
	task.delay(25, function()
		say("eco_depois", 3)
	end)
end

local function resetRound()
	roundToken += 1
	table.clear(fired)
	table.clear(queue)
	silencedUntil = 0
	lastZone = 1
	setVisible(0)
end

-- Eventos do servidor
Remotes.get(Remotes.Names.StoryEvent).OnClientEvent:Connect(function(name: string, data: any)
	if name == "blackout" then
		say("blackout", 3)
	elseif name == "silencio" then
		table.clear(queue)
		silencedUntil = os.clock() + (tonumber(data) or 20)
		task.delay((tonumber(data) or 20) + 0.5, function()
			say("silencio_fim", 2)
		end)
	elseif name == "eco" and typeof(data) == "string" then
		eco(data)
	elseif name == "radio" and typeof(data) == "string" then
		say(data, 2)
	elseif name == "cabine_cai" or name == "helice" or name == "sirene" then
		say(name, 3)
	end
end)

Remotes.get(Remotes.Names.Announce).OnClientEvent:Connect(function(_text: string, _duration: number, style: string)
	if style == "intro" then
		resetRound()
		task.delay(7.5, function()
			say("inicio", 5)
		end)
	end
end)

Remotes.get(Remotes.Names.FichaRead).OnClientEvent:Connect(function(id: number)
	if id == 13 then
		task.delay(4, function()
			say("cracha", 3)
		end)
	end
end)

Remotes.get(Remotes.Names.Surge).OnClientEvent:Connect(function(phase: string)
	if phase == "warn" then
		say("mare", 3)
	end
end)

Remotes.get(Remotes.Names.EnemyHit).OnClientEvent:Connect(function(kind: string)
	if kind == "grito" then
		say("grito", 3)
	end
end)

player:GetAttributeChangedSignal("GripEventAt"):Connect(function()
	local kind = player:GetAttribute("GripEvent")
	if kind == "tainted" then
		say("gavinha", 4)
	elseif kind == "crumble" then
		say("agarra_quebra", 3)
	elseif kind == "wet" then
		say("agarra_molhada")
	elseif kind == "cable" then
		say("cabo")
	elseif kind == "pendulum" then
		say("corrente")
	elseif kind == "cabin" then
		say("cabine")
	elseif kind == "moving" then
		say("agarra_movel")
	end
end)

player:GetAttributeChangedSignal("HandsHeld"):Connect(function()
	if ((player:GetAttribute("HandsHeld") :: number?) or 0) > 0 then
		say("primeira_agarra")
	end
end)

workspace:GetAttributeChangedSignal("ThreatActive"):Connect(function()
	if workspace:GetAttribute("ThreatActive") then
		say("breu_desperta", 4)
	end
end)

-- morte com vidas sobrando: renasce no patamar
local lastLives: number? = nil
player:GetAttributeChangedSignal("Lives"):Connect(function()
	local lives = player:GetAttribute("Lives") :: number?
	if lastLives and lives and lives < lastLives then
		say("morte", 4)
	end
	lastLives = lives
end)

-- Checagens contínuas (zona, viga, stamina, inimigos por perto, Breu, cachoeira)
local check = 0
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude

local function nearbyState(tag: string, states: { [string]: boolean }, range: number, pos: Vector3): boolean
	for _, model in CollectionService:GetTagged(tag) do
		if model:IsA("Model") and model.PrimaryPart and states[model:GetAttribute("State") :: string] then
			if (model.PrimaryPart.Position - pos).Magnitude < range then
				return true
			end
		end
	end
	return false
end

RunService.Heartbeat:Connect(function(dt)
	check -= dt
	if check > 0 then
		return
	end
	check = 0.25
	if player:GetAttribute("Practicing") then
		return -- na parede de treino o rádio fica quieto
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (humanoid and root) or humanoid.Health <= 0 or workspace:GetAttribute("RoundState") ~= "Climbing" then
		return
	end
	local y = root.Position.Y

	-- zona nova
	local zi = Zones.indexAt(y)
	if zi > lastZone then
		lastZone = zi
		zoneEnteredAt = os.clock()
		say("zona_" .. Zones.list()[zi].id, 3)
		if zi == 2 then
			say("patamar")
		end
	end
	-- dica do impulso depois de um tempo nas Galerias
	if Zones.list()[zi].id == "galerias" and os.clock() - zoneEnteredAt > 25 then
		say("impulso")
	end
	-- reta final do duto
	local topY = (workspace:GetAttribute("TopY") :: number?) or Zones.topY()
	if y > topY - 110 then
		say("reta_final", 2)
	end

	-- de pé numa viga
	if humanoid.FloorMaterial ~= Enum.Material.Air then
		floorParams.FilterDescendantsInstances = { character, camera }
		local hit = workspace:Raycast(root.Position, Vector3.new(0, -4, 0), floorParams)
		if hit and hit.Instance.Name == "Beam" then
			say("primeira_viga")
		end
	end

	-- stamina baixa
	if ((player:GetAttribute("Stamina") :: number?) or 1) < 0.25 then
		say("stamina_baixa", 2)
	end

	-- enxame
	if ((player:GetAttribute("Swarm") :: number?) or 0) > 0.3 then
		say("enxame", 3)
	end

	-- cachoeira
	if player:GetAttribute("UnderWater") then
		say("cachoeira", 3)
	end

	-- inimigos
	if nearbyState("Pendurado", { Creeping = true }, 60, root.Position) then
		say("pendurado_move", 3)
	end
	if nearbyState("Rastejante", { Hunt = true, Investigate = true }, 70, root.Position) then
		say("rastejante", 3)
	end

	-- Breu muito perto
	local threatY = workspace:GetAttribute("ThreatY") :: number?
	if threatY and workspace:GetAttribute("ThreatActive") and (y - threatY) * GameConfig.MetersPerStud < 8 then
		say("breu_perto", 4)
	end
end)
