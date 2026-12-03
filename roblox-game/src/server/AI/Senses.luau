--!strict
-- Sentidos compartilhados pelas IAs:
--   * VISÃO DOS JOGADORES: para onde cada jogador está olhando (relatado pelo cliente ~10x/s).
--     Usado pelo Pendurado ("só anda quando ninguém olha").
--   * RUÍDO: eventos de som com posição e raio (agarrar com pressa, impulso, agarra quebrando).
--     Usado pelo Rastejante (cego, caça pelo som).
--
-- O cliente só pode relatar sobre SI MESMO: mentir sobre o olhar ou o ruído só muda como os inimigos
-- tratam aquele jogador. Mesmo assim validamos formato e taxa.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AIConfig = require(Shared:WaitForChild("AIConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local cfg = AIConfig.Senses
local COS_CONE = math.cos(math.rad(cfg.ViewConeDegrees))
local MIN_REPORT_INTERVAL = 1 / (cfg.ReportRate * 2) -- tolera o dobro da taxa, descarta o resto

export type Noise = {
	position: Vector3,
	radius: number,
	time: number,
	source: Player?,
}

type PlayerSense = {
	look: Vector3,
	lastReport: number,
}

local Senses = {}

local sensed: { [Player]: PlayerSense } = {}
local noises: { Noise } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function headOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("Head") :: BasePart?
end

function Senses.emitNoise(position: Vector3, radius: number, source: Player?)
	table.insert(noises, { position = position, radius = radius, time = os.clock(), source = source })
end

-- Ruído mais "forte" (mais perto relativo ao raio) que alcança `position`. Retorna nil se nada for ouvido.
function Senses.loudestNoise(position: Vector3, hearingMultiplier: number): Noise?
	local now = os.clock()
	local best: Noise? = nil
	local bestScore = 0
	for _, n in noises do
		if now - n.time <= cfg.NoiseMemory then
			local dist = (n.position - position).Magnitude
			local radius = n.radius * hearingMultiplier
			if dist <= radius then
				local score = 1 - dist / radius
				if score > bestScore then
					best, bestScore = n, score
				end
			end
		end
	end
	return best
end

-- Este jogador está olhando para `position` (cone + alcance + linha de visada)?
-- `extraIgnore`: instâncias que não bloqueiam a visão (o próprio inimigo, outros personagens).
function Senses.canSee(player: Player, position: Vector3, range: number, extraIgnore: { Instance }): boolean
	local s = sensed[player]
	local head = headOf(player)
	if not (s and head) or os.clock() - s.lastReport > cfg.ReportStale then
		return false
	end
	local offset = position - head.Position
	local dist = offset.Magnitude
	if dist > math.min(range, cfg.SightRange) or dist < 0.01 then
		return false
	end
	if s.look:Dot(offset / dist) < COS_CONE then
		return false
	end
	rayParams.FilterDescendantsInstances = extraIgnore
	local hit = workspace:Raycast(head.Position, offset, rayParams)
	return hit == nil or (hit.Position - position).Magnitude < 2
end

-- Lista de instâncias que não devem bloquear a visão: todos os personagens.
function Senses.characterList(): { Instance }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

function Senses.step()
	-- limpa ruídos velhos
	local now = os.clock()
	local i = 1
	while i <= #noises do
		if now - noises[i].time > cfg.NoiseMemory then
			noises[i] = noises[#noises]
			noises[#noises] = nil
		else
			i += 1
		end
	end
end

local function onReport(player: Player, look: unknown, noise: unknown)
	if typeof(look) ~= "Vector3" or typeof(noise) ~= "number" then
		return
	end
	local lookVec = look :: Vector3
	local mag = lookVec.Magnitude
	if mag < 0.9 or mag > 1.1 or (noise :: number) ~= (noise :: number) then -- NaN
		return
	end
	local now = os.clock()
	local s = sensed[player]
	if s and now - s.lastReport < MIN_REPORT_INTERVAL then
		return
	end
	if not s then
		s = { look = lookVec, lastReport = now }
		sensed[player] = s
	end
	local entry = s :: PlayerSense
	entry.look = lookVec.Unit
	entry.lastReport = now

	local level = math.clamp(noise :: number, 0, 1)
	if level > 0 then
		local head = headOf(player)
		if head then
			Senses.emitNoise(head.Position, level * cfg.NoiseRadius.Launch, player)
		end
	end
end

function Senses.init()
	Remotes.getUnreliable(Remotes.Names.AIReport).OnServerEvent:Connect(onReport)
	Players.PlayerRemoving:Connect(function(player)
		sensed[player] = nil
	end)
end

function Senses.reset()
	table.clear(noises)
end

return Senses
