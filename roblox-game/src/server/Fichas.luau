--!strict
-- Fichas de turno: 3 por zona, num desvio da rota (o gerador escolhe os lugares; ver LevelGenerator.fichaSpots).
-- Pegar = ProximityPrompt (tecla E). Cada jogador tem a sua coleção, salva no DataStore entre sessões.
-- Ler não pausa o jogo: o Breu continua subindo e a mão continua cansando.
--
-- Atributos no Player: FichasMask (string de "0"/"1", uma posição por ficha), FichasCount (número).

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Story = require(Shared:WaitForChild("Story"))

local Fichas = {}

local STORE_NAME = "PocoSete_Fichas_v1"
local MAX_DISTANCE = 12 -- validação no servidor (o prompt alcança 7)

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[Fichas] DataStore indisponível:", result)
	end
end

local collected: { [Player]: { [number]: boolean } } = {}
local readRemote: RemoteEvent

local function publish(player: Player)
	local set = collected[player] or {}
	local mask = table.create(Story.FichaCount, "0")
	local count = 0
	for id in set do
		if id >= 1 and id <= Story.FichaCount then
			mask[id] = "1"
			count += 1
		end
	end
	player:SetAttribute("FichasMask", table.concat(mask))
	player:SetAttribute("FichasCount", count)
end

local function load(player: Player)
	collected[player] = {}
	if store then
		local ok, value = pcall(function()
			return (store :: DataStore):GetAsync(tostring(player.UserId))
		end)
		if ok and typeof(value) == "table" then
			for _, id in value :: { any } do
				if typeof(id) == "number" then
					(collected[player] :: { [number]: boolean })[id] = true
				end
			end
		end
	end
	publish(player)
end

local function save(player: Player)
	local set = collected[player]
	if not (store and set) then
		return
	end
	local list = {}
	for id in set do
		table.insert(list, id)
	end
	task.spawn(function()
		local ok, err = pcall(function()
			(store :: DataStore):UpdateAsync(tostring(player.UserId), function(old: any)
				-- união: nunca perde uma ficha lida em outro servidor
				local merged: { [number]: boolean } = {}
				if typeof(old) == "table" then
					for _, id in old do
						if typeof(id) == "number" then
							merged[id] = true
						end
					end
				end
				for _, id in list do
					merged[id] = true
				end
				local out = {}
				for id in merged do
					table.insert(out, id)
				end
				return out
			end)
		end)
		if not ok then
			warn("[Fichas] falha ao salvar", player.Name, err)
		end
	end)
end

function Fichas.count(player: Player): number
	return (player:GetAttribute("FichasCount") :: number?) or 0
end

function Fichas.hasAll(player: Player): boolean
	return Fichas.count(player) >= Story.FichaCount
end

local function onTriggered(player: Player, id: number, part: BasePart)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - part.Position).Magnitude > MAX_DISTANCE then
		return
	end
	local set = collected[player]
	if not set then
		return
	end
	local isNew = not set[id]
	if isNew then
		set[id] = true
		publish(player)
		save(player)
	end
	readRemote:FireClient(player, id, isNew, Fichas.count(player))
end

-- Prancheta presa na parede com a ficha (luz fraca para ser vista no escuro)
local function makeFicha(parent: Instance, id: number, cf: CFrame)
	local info = Story.Fichas[id]
	local m = Instance.new("Model")
	m.Name = "Ficha" .. id
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local board = Instance.new("Part")
	board.Name = "Board"
	board.Size = Vector3.new(1.1, 1.5, 0.08)
	board.CFrame = cf * CFrame.new(0, 0, -0.06) * CFrame.Angles(0, 0, math.rad(math.random(-8, 8)))
	board.Color = Color3.fromRGB(110, 80, 50)
	board.Material = Enum.Material.Wood
	board.Anchored = true
	board.CanCollide = false
	board.CanQuery = false
	board.CanTouch = false
	board.Parent = m
	local paper = board:Clone()
	paper.Name = "Paper"
	paper.Size = Vector3.new(0.95, 1.2, 0.02)
	paper.CFrame = board.CFrame * CFrame.new(0, -0.08, -0.05)
	paper.Color = Color3.fromRGB(225, 215, 180)
	paper.Material = Enum.Material.SmoothPlastic
	paper.Parent = m
	local clip = board:Clone()
	clip.Name = "Clip"
	clip.Size = Vector3.new(0.5, 0.15, 0.08)
	clip.CFrame = board.CFrame * CFrame.new(0, 0.68, -0.07)
	clip.Color = Color3.fromRGB(150, 150, 150)
	clip.Material = Enum.Material.Metal
	clip.Parent = m
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 220, 160)
	glow.Range = 6
	glow.Brightness = 0.6
	glow.Parent = paper

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Ler ficha"
	prompt.ObjectText = info.title
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Default
	prompt.Parent = paper
	prompt.Triggered:Connect(function(who)
		onTriggered(who, id, paper)
	end)

	m.PrimaryPart = board
	m:SetAttribute("FichaId", id)
	CollectionService:AddTag(m, "Ficha")
	m.Parent = parent
end

-- Chamado a cada rodada com os lugares do gerador
function Fichas.spawn(parent: Instance, spots: { { cframe: CFrame, zoneIndex: number, slot: number } })
	local folder = Instance.new("Folder")
	folder.Name = "Fichas"
	folder.Parent = parent
	for _, spot in spots do
		local id = (spot.zoneIndex - 1) * 3 + spot.slot
		if Story.Fichas[id] then
			makeFicha(folder, id, spot.cframe)
		end
	end
end

function Fichas.init()
	readRemote = Remotes.get(Remotes.Names.FichaRead)
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		collected[player] = nil
	end)
end

return Fichas
