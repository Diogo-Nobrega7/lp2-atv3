--!strict
-- Perfil do jogador: conquistas, luva escolhida, sequência de dias e o placar da "descida do dia".
-- Tudo o que faz a pessoa VOLTAR amanhã (o algoritmo do Roblox mede retenção em até 28 dias; ver VIRAL.md).
--
-- Replicado para o cliente como atributos do Player:
--   Conquistas ("a,b,c"), Luva (id), Streak (dias seguidos), BestToday (segundos, melhor tempo de hoje)
-- workspace: DayNumber (número da descida do dia), DailyTop (JSON com o top 10 de hoje)

local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Conquistas = require(Shared:WaitForChild("Conquistas"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Story = require(Shared:WaitForChild("Story"))

local Perfil = {}

type Data = {
	c: { [string]: boolean },
	luva: string,
	lastDay: number,
	streak: number,
}

local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore("PocoSete_Perfil_v1")
end)

local profiles: { [Player]: Data } = {}
local storyRemote: RemoteEvent

local function replicate(player: Player, data: Data)
	local ids = {}
	for id in data.c do
		table.insert(ids, id)
	end
	player:SetAttribute("Conquistas", table.concat(ids, ","))
	player:SetAttribute("Luva", data.luva)
	player:SetAttribute("Streak", data.streak)
end

local function save(player: Player)
	local data = profiles[player]
	if not (store and data) then
		return
	end
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(tostring(player.UserId), function(old: any)
			-- união das conquistas (nunca perder nada salvo por outro servidor)
			local merged = table.clone(data.c)
			if typeof(old) == "table" and typeof(old.c) == "table" then
				for id, v in old.c do
					if v then
						merged[id] = true
					end
				end
			end
			return { c = merged, luva = data.luva, lastDay = data.lastDay, streak = data.streak }
		end)
	end)
	if not ok then
		warn("[Perfil] falha ao salvar", player.Name, err)
	end
end

function Perfil.award(player: Player, id: string)
	local data = profiles[player]
	local info = Conquistas.get(id)
	if not (data and info) or data.c[id] then
		return
	end
	data.c[id] = true
	replicate(player, data)
	storyRemote:FireClient(player, "conquista", id)
	if info.badge > 0 then
		task.spawn(function()
			pcall(function()
				if not BadgeService:UserHasBadgeAsync(player.UserId, info.badge) then
					BadgeService:AwardBadge(player.UserId, info.badge)
				end
			end)
		end)
	end
	-- luva nova liberada? avisa junto
	for _, luva in Conquistas.luvas do
		if luva.requer == id then
			storyRemote:FireClient(player, "luva", luva.id)
		end
	end
	task.spawn(save, player)
end

function Perfil.has(player: Player, id: string): boolean
	local data = profiles[player]
	return data ~= nil and data.c[id] == true
end

-- Sequência de dias: conta quando a pessoa joga uma descida no dia (não precisa vencer)
function Perfil.playedToday(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	local today = Conquistas.today()
	if data.lastDay == today then
		return
	end
	data.streak = if data.lastDay == today - 1 then data.streak + 1 else 1
	data.lastDay = today
	replicate(player, data)
	if data.streak >= 2 then
		storyRemote:FireClient(player, "sequencia", data.streak)
	end
	if data.streak >= 3 then
		Perfil.award(player, "sequencia_3")
	end
	if data.streak >= 7 then
		Perfil.award(player, "sequencia_7")
	end
	task.spawn(save, player)
end

-- Placar da descida do dia (menor tempo primeiro) -----------------------------------------------------
local function dailyStore(): OrderedDataStore?
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore("PocoSete_Dia_" .. Conquistas.today())
	end)
	return if ok then result else nil
end

local nameCache: { [number]: string } = {}
local function nameOf(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	local name = if p then p.DisplayName else nil
	if not name then
		local ok, result = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		name = if ok then result else "?"
	end
	nameCache[userId] = name :: string
	return name :: string
end

local function refreshTop()
	local ods = dailyStore()
	if not ods then
		return
	end
	local ok, pages = pcall(function()
		return (ods :: OrderedDataStore):GetSortedAsync(true, 10)
	end)
	if not ok then
		return
	end
	local top = {}
	for _, entry in (pages :: DataStorePages):GetCurrentPage() do
		local userId = tonumber(entry.key) or 0
		table.insert(top, { n = nameOf(userId), t = entry.value / 10 })
	end
	workspace:SetAttribute("DailyTop", HttpService:JSONEncode(top))
end

-- Registra o tempo de quem saiu. Retorna a posição aproximada no placar de hoje (ou nil).
function Perfil.submitTime(player: Player, seconds: number): number?
	local ods = dailyStore()
	if not ods then
		return nil
	end
	local tenths = math.floor(seconds * 10)
	local best = (player:GetAttribute("BestToday") :: number?) or math.huge
	if seconds < best then
		player:SetAttribute("BestToday", seconds)
	end
	pcall(function()
		(ods :: OrderedDataStore):UpdateAsync(tostring(player.UserId), function(old: number?)
			return if old and old <= tenths then old else tenths
		end)
	end)
	-- posição: quantos do top 100 são mais rápidos
	local ok, pages = pcall(function()
		return (ods :: OrderedDataStore):GetSortedAsync(true, 100)
	end)
	task.spawn(refreshTop)
	if not ok then
		return nil
	end
	local rank = 1
	for _, entry in (pages :: DataStorePages):GetCurrentPage() do
		if entry.value < tenths then
			rank += 1
		end
	end
	return rank
end

-- Carregar / salvar ---------------------------------------------------------------------------------
local function load(player: Player)
	local data: Data = { c = {}, luva = "padrao", lastDay = 0, streak = 0 }
	if store then
		local ok, value = pcall(function()
			return (store :: DataStore):GetAsync(tostring(player.UserId))
		end)
		if ok and typeof(value) == "table" then
			if typeof(value.c) == "table" then
				for id, v in value.c do
					if v then
						data.c[id] = true
					end
				end
			end
			data.luva = if typeof(value.luva) == "string" then value.luva else "padrao"
			data.lastDay = if typeof(value.lastDay) == "number" then value.lastDay else 0
			data.streak = if typeof(value.streak) == "number" then value.streak else 0
		end
	end
	-- sequência quebrada (pulou um dia): mostra 0 até jogar hoje
	if data.lastDay < Conquistas.today() - 1 then
		data.streak = 0
	end
	if not player.Parent then
		return
	end
	profiles[player] = data
	replicate(player, data)
	-- leu todas as fichas (o contador vem do módulo Fichas)
	local function checkFichas()
		if ((player:GetAttribute("FichasCount") :: number?) or 0) >= Story.FichaCount then
			Perfil.award(player, "arquivista")
		end
	end
	player:GetAttributeChangedSignal("FichasCount"):Connect(checkFichas)
	checkFichas()
end

local function setLuva(player: Player, id: any)
	local data = profiles[player]
	if not data or typeof(id) ~= "string" then
		return
	end
	local luva = Conquistas.luva(id)
	if luva.id ~= id or (luva.requer and not data.c[luva.requer]) then
		return
	end
	data.luva = id
	player:SetAttribute("Luva", id)
	task.spawn(save, player)
end

function Perfil.init()
	storyRemote = Remotes.get(Remotes.Names.StoryEvent)
	Remotes.get(Remotes.Names.SetLuva).OnServerEvent:Connect(setLuva)
	workspace:SetAttribute("DayNumber", Conquistas.today() - Conquistas.LAUNCH_DAY + 1)
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player)
		profiles[player] = nil
	end)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			save(player)
		end
	end)
	-- top do dia: atualiza de tempos em tempos (e vira o dia sozinho)
	task.spawn(function()
		while true do
			workspace:SetAttribute("DayNumber", Conquistas.today() - Conquistas.LAUNCH_DAY + 1)
			refreshTop()
			task.wait(90)
		end
	end)
end

return Perfil
