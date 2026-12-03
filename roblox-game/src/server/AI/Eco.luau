--!strict
-- ECO: algo no poço aprendeu a imitar o rádio. Fala com a "voz" da Celina, mas mente.
-- Regra para o jogador (ficha 6): toda fala verdadeira termina com "câmbio". O Eco nunca diz câmbio.
-- Sem modelo: escolhe um jogador nas zonas de cima, durante o BuildUp, e manda uma fala falsa só para ele.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AIConfig = require(Shared:WaitForChild("AIConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Story = require(Shared:WaitForChild("Story"))
local Zones = require(Shared:WaitForChild("Zones"))

local AIUtil = require(script.Parent:WaitForChild("AIUtil"))
local Director = require(script.Parent:WaitForChild("Director"))

local cfg = AIConfig.Eco
local rng = Random.new()

local Eco = {}

local remote: RemoteEvent? = nil
local timer = 0
local used: { [number]: boolean } = {}

function Eco.reset()
	timer = rng:NextNumber(cfg.IntervalMin, cfg.IntervalMax)
	table.clear(used)
end

local function pickLine(): string
	-- evita repetir até esgotar as falas
	local free = {}
	for i = 1, #Story.EcoLines do
		if not used[i] then
			table.insert(free, i)
		end
	end
	if #free == 0 then
		table.clear(used)
		return Eco.pickAgain()
	end
	local i = free[rng:NextInteger(1, #free)]
	used[i] = true
	return Story.EcoLines[i]
end

function Eco.pickAgain(): string
	return Story.EcoLines[rng:NextInteger(1, #Story.EcoLines)]
end

function Eco.step(dt: number)
	if not workspace:GetAttribute("ThreatActive") then
		return
	end
	timer -= dt
	if timer > 0 then
		return
	end
	if Director.getPhase() ~= "BuildUp" then
		timer = 10
		return
	end
	local targets = {}
	for _, c in AIUtil.candidates() do
		if Zones.indexAt(c.root.Position.Y) >= cfg.MinZone then
			table.insert(targets, c.player)
		end
	end
	if #targets == 0 then
		timer = 15
		return
	end
	timer = rng:NextNumber(cfg.IntervalMin, cfg.IntervalMax)
	local target = targets[rng:NextInteger(1, #targets)]
	if not remote then
		remote = Remotes.get(Remotes.Names.StoryEvent)
	end
	(remote :: RemoteEvent):FireClient(target, "eco", pickLine())
end

return Eco
