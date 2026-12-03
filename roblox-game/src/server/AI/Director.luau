--!strict
-- O Diretor: controla o RITMO do medo, não os inimigos diretamente.
--
--   BuildUp  -> a agressividade dos inimigos cresce aos poucos; a Maré do Breu pode acontecer
--   Peak     -> alguém chegou no limite (levou ataque, Breu colado): segura a pressão por alguns segundos
--   Relax    -> inimigos recuam e ficam lentos; é a hora de respirar, ler uma ficha, descansar numa viga
--
-- A "intensidade" é medida por jogador (sobe com ataques, gritos e Breu perto; desce sozinha).
-- O Diretor olha para o jogador MAIS estressado: ninguém é empurrado além do limite enquanto outro descansa.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AIConfig = require(Shared:WaitForChild("AIConfig"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local Threat = require(script.Parent.Parent:WaitForChild("Threat"))

local cfg = AIConfig.Director

export type Phase = "BuildUp" | "Peak" | "Relax"

local Director = {}

local intensity: { [Player]: number } = {}
local phase: Phase = "BuildUp"
local phaseTime = 0
local nextSurge = 0
local surgeRemote: RemoteEvent? = nil
local rng = Random.new()

local function setPhase(p: Phase)
	phase = p
	phaseTime = 0
	workspace:SetAttribute("DirectorPhase", p) -- útil para depurar e para música dinâmica
end

local function scheduleSurge()
	nextSurge = rng:NextNumber(cfg.SurgeIntervalMin, cfg.SurgeIntervalMax)
end

function Director.reset()
	table.clear(intensity)
	setPhase("BuildUp")
	scheduleSurge()
end

function Director.addIntensity(player: Player, amount: number)
	intensity[player] = math.clamp((intensity[player] or 0) + amount, 0, 1)
end

function Director.onHit(player: Player)
	Director.addIntensity(player, cfg.HitIntensity)
end

function Director.onScream(player: Player)
	Director.addIntensity(player, cfg.ScreamIntensity)
end

function Director.getPhase(): Phase
	return phase
end

function Director.maxIntensity(): number
	local m = 0
	for _, v in intensity do
		m = math.max(m, v)
	end
	return m
end

-- Inimigos podem iniciar ataques agora?
function Director.canAttack(): boolean
	return phase ~= "Relax"
end

-- Multiplicador de velocidade dos inimigos
function Director.speedMultiplier(): number
	local players = #Players:GetPlayers()
	local crowd = 1 + cfg.PlayerCountBonus * math.max(0, players - 1)
	if phase == "Relax" then
		return cfg.RelaxSpeed
	elseif phase == "Peak" then
		return cfg.SpeedMax * crowd
	end
	local ramp = math.clamp(phaseTime / cfg.BuildUpRamp, 0, 1)
	return (cfg.SpeedMin + (cfg.SpeedMax - cfg.SpeedMin) * ramp) * crowd
end

local function trySurge(lowestY: number?)
	if not (lowestY and workspace:GetAttribute("ThreatActive")) then
		return
	end
	-- justiça: só arranca se todo mundo tem folga
	if lowestY - Threat.getY() < cfg.SurgeMinClearance then
		nextSurge = 8 -- tenta de novo daqui a pouco
		return
	end
	scheduleSurge()
	local remote = surgeRemote :: RemoteEvent
	remote:FireAllClients("warn")
	task.delay(cfg.SurgeWarning, function()
		if workspace:GetAttribute("RoundState") ~= "Climbing" then
			return
		end
		Threat.surge(cfg.SurgeDuration, cfg.SurgeMultiplier)
		remote:FireAllClients("start")
		task.delay(cfg.SurgeDuration, function()
			remote:FireAllClients("end")
		end)
	end)
end

-- ctx.lowestY: altura do jogador vivo mais baixo; ctx.threatY: altura do Breu
function Director.step(dt: number, lowestY: number?, playerHeights: { [Player]: number })
	phaseTime += dt

	-- intensidade
	local threatY = Threat.getY()
	local dangerDist = GameConfig.Threat.DangerDistance
	for player, value in intensity do
		if not player.Parent then
			intensity[player] = nil
		else
			intensity[player] = math.max(0, value - cfg.IntensityDecay * dt)
		end
	end
	for player, y in playerHeights do
		if workspace:GetAttribute("ThreatActive") and y - threatY < dangerDist then
			Director.addIntensity(player, cfg.ThreatNearIntensity * dt)
		end
	end

	-- fases
	if phase == "BuildUp" then
		if Director.maxIntensity() >= cfg.PeakThreshold then
			setPhase("Peak")
		else
			nextSurge -= dt
			if nextSurge <= 0 then
				trySurge(lowestY)
			end
		end
	elseif phase == "Peak" then
		if phaseTime >= cfg.PeakDuration then
			setPhase("Relax")
		end
	elseif phase == "Relax" then
		if phaseTime >= cfg.RelaxDuration then
			-- começa o próximo ciclo um pouco "aquecido": a intensidade não zera, só a fase
			setPhase("BuildUp")
		end
	end
end

function Director.init()
	surgeRemote = Remotes.get(Remotes.Names.Surge)
	Director.reset()
end

return Director
