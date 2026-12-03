--!strict
-- Leaderstats (altura nesta rodada e recorde) + salvamento do recorde no DataStore.
-- Em Studio, o DataStore só funciona com "Enable Studio Access to API Services" ligado; sem isso, só não salva.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local Progress = {}

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(GameConfig.DataStoreName)
	end)
	if ok then
		store = result
	else
		warn("[Progress] DataStore indisponível:", result)
	end
end

local function meters(studs: number): number
	return math.floor(math.max(studs, 0) * GameConfig.MetersPerStud)
end

local function stat(player: Player, name: string): IntValue?
	local ls = player:FindFirstChild("leaderstats")
	return ls and ls:FindFirstChild(name) :: IntValue?
end

local function save(player: Player)
	local best = stat(player, "Recorde")
	if not (store and best) then
		return
	end
	local value = best.Value
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(tostring(player.UserId), function(old: number?)
			return math.max(old or 0, value)
		end)
	end)
	if not ok then
		warn("[Progress] falha ao salvar", player.Name, err)
	end
end

local function setup(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local height = Instance.new("IntValue")
	height.Name = "Altura"
	height.Parent = ls
	local best = Instance.new("IntValue")
	best.Name = "Recorde"
	best.Parent = ls
	ls.Parent = player

	if store then
		local ok, value = pcall(function()
			return (store :: DataStore):GetAsync(tostring(player.UserId))
		end)
		if ok and typeof(value) == "number" then
			best.Value = value
		end
	end
end

-- Chamado todo frame pelo loop principal com a altura atual (studs) do jogador
function Progress.report(player: Player, studs: number)
	local m = meters(studs)
	local height = stat(player, "Altura")
	local best = stat(player, "Recorde")
	if height and m > height.Value then
		height.Value = m
	end
	if best and m > best.Value then
		best.Value = m
	end
end

function Progress.resetRound(player: Player)
	local height = stat(player, "Altura")
	if height then
		height.Value = 0
	end
end

function Progress.saveAll()
	for _, player in Players:GetPlayers() do
		task.spawn(save, player)
	end
end

function Progress.init()
	Players.PlayerAdded:Connect(setup)
	for _, player in Players:GetPlayers() do
		task.spawn(setup, player)
	end
	Players.PlayerRemoving:Connect(save)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			save(player)
		end
	end)
end

return Progress
