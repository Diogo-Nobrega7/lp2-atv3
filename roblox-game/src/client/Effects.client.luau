--!strict
-- Atmosfera e sustos (tudo local, só quem joga vê):
--   * clima por zona (luz ambiente e neblina mudam suavemente com a altura; amanhecer na superfície)
--   * pós-processamento reage à stamina e à proximidade do Breu (dessatura, escurece, treme)
--   * soco de FOV ao dar impulso
--   * reação a inimigos: ataques (flash, tremor), "encarada" num Pendurado (distorção crescente),
--     Rastejante caçando por perto (guincho), Maré do Breu (terremoto)
-- A IA em si roda no servidor (server/AI); aqui só existe o que o jogador sente.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Zones = require(Shared:WaitForChild("Zones"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- IDs de som (vazio = sem som). Escolha na Creator Store.
local SOUND_IDS = {
	Scream = "", -- grito do Pendurado
	Grab = "", -- agarrão do Pendurado
	Bite = "", -- mordida do Rastejante
	Screech = "", -- Rastejante começou a caçar por perto
	Rumble = "", -- Maré do Breu chegando
	Drone = "", -- zumbido grave em loop, sobe quando o Breu está perto
}

local BASE_FOV = 75
local STARE_EFFECT_RANGE = 70
local SCREECH_RANGE = 45

-- Iluminação base ---------------------------------------------------------------------------------
Lighting.ClockTime = 0
Lighting.Brightness = 0.4
Lighting.EnvironmentDiffuseScale = 0.2
Lighting.EnvironmentSpecularScale = 0.2
Lighting.GlobalShadows = true
Lighting.FogStart = 8

local cc = Instance.new("ColorCorrectionEffect")
cc.Name = "ClimbCC"
cc.Parent = camera
local blur = Instance.new("BlurEffect")
blur.Name = "ClimbBlur"
blur.Size = 0
blur.Parent = camera

local function sound(id: string, looped: boolean): Sound?
	if id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Looped = looped
	s.Volume = 0
	s.Parent = SoundService
	return s
end
local sfx = {
	grito = sound(SOUND_IDS.Scream, false),
	agarrao = sound(SOUND_IDS.Grab, false),
	mordida = sound(SOUND_IDS.Bite, false),
	screech = sound(SOUND_IDS.Screech, false),
	rumble = sound(SOUND_IDS.Rumble, false),
}
local drone = sound(SOUND_IDS.Drone, true)
if drone then
	drone:Play()
end

-- Clima da superfície (amanhecer)
local SURFACE = {
	ambient = Color3.fromRGB(90, 80, 90),
	fogColor = Color3.fromRGB(150, 120, 120),
	fogEnd = 600,
	clock = 5.8,
}

local function damp(current: number, target: number, speed: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-speed * dt))
end

local function dampColor(current: Color3, target: Color3, speed: number, dt: number): Color3
	return current:Lerp(target, 1 - math.exp(-speed * dt))
end

local function playSfx(s: Sound?, volume: number)
	if s then
		s.Volume = volume
		s.PlaybackSpeed = 0.9 + math.random() * 0.2
		s:Play()
	end
end

local flash = 0 -- 0..1, flash vermelho do susto
local fovKick = 0
local quake = 0 -- 0..1, terremoto da Maré

-- Ataques -----------------------------------------------------------------------------------------
Remotes.get(Remotes.Names.EnemyHit).OnClientEvent:Connect(function(kind: string)
	if kind == "grito" then
		flash = math.max(flash, 0.7)
		fovKick = math.max(fovKick, 8)
	else
		flash = 1
		fovKick = math.max(fovKick, 14)
	end
	playSfx(sfx[kind], 1)
end)

-- Maré do Breu --------------------------------------------------------------------------------------
local surgePhase = "end"
Remotes.get(Remotes.Names.Surge).OnClientEvent:Connect(function(phase: string)
	surgePhase = phase
	if phase == "warn" then
		playSfx(sfx.rumble, 1)
	end
end)

-- Inimigos por perto ----------------------------------------------------------------------------------
-- Pendurado: o servidor publica "Stare" (0..1) = quanto falta para ele gritar. A tela distorce junto.
local function stareLevel(camPos: Vector3): number
	local m = 0
	for _, model in CollectionService:GetTagged("Pendurado") do
		if model:IsA("Model") and model.PrimaryPart then
			local stare = (model:GetAttribute("Stare") :: number?) or 0
			if stare > m and (model.PrimaryPart.Position - camPos).Magnitude < STARE_EFFECT_RANGE then
				m = stare
			end
		end
	end
	return m
end

-- Rastejante: guincho quando começa a caçar perto de você
local function hookCrawler(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local model = inst
	model:GetAttributeChangedSignal("State"):Connect(function()
		if model:GetAttribute("State") ~= "Hunt" or not model.PrimaryPart then
			return
		end
		if (model.PrimaryPart.Position - camera.CFrame.Position).Magnitude < SCREECH_RANGE then
			playSfx(sfx.screech, 0.9)
			fovKick = math.max(fovKick, 5)
		end
	end)
end
CollectionService:GetInstanceAddedSignal("Rastejante"):Connect(hookCrawler)
for _, inst in CollectionService:GetTagged("Rastejante") do
	hookCrawler(inst)
end

-- Loop --------------------------------------------------------------------------------------------
local lastLaunchSeen = 0

-- roda depois do script de câmera padrão, para o tremor não ser sobrescrito
RunService:BindToRenderStep("ClimbEffects", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	local camCF = camera.CFrame
	local camPos = camCF.Position
	local y = camPos.Y

	-- clima por zona
	local topY = (workspace:GetAttribute("TopY") :: number?) or Zones.topY()
	local targetAmbient: Color3, targetFog: Color3, targetFogEnd: number, targetClock: number
	if y > topY + 2 then
		targetAmbient, targetFog, targetFogEnd, targetClock =
			SURFACE.ambient, SURFACE.fogColor, SURFACE.fogEnd, SURFACE.clock
	else
		local zone = Zones.at(y)
		targetAmbient, targetFog, targetFogEnd, targetClock = zone.ambient, zone.fogColor, zone.fogEnd, 0
	end
	Lighting.Ambient = dampColor(Lighting.Ambient, targetAmbient, 1.5, dt)
	Lighting.OutdoorAmbient = Lighting.Ambient
	Lighting.FogColor = dampColor(Lighting.FogColor, targetFog, 1.5, dt)
	Lighting.FogEnd = damp(Lighting.FogEnd, targetFogEnd, 1.5, dt)
	Lighting.ClockTime = damp(Lighting.ClockTime, targetClock, 0.5, dt)

	-- perigo: Breu perto
	local threatY = workspace:GetAttribute("ThreatY") :: number?
	local active = workspace:GetAttribute("ThreatActive") == true
	local danger = 0
	if active and threatY then
		danger = math.clamp(1 - (y - threatY) / GameConfig.Threat.DangerDistance, 0, 1)
	end
	if drone then
		drone.Volume = damp(drone.Volume, 0.15 + danger * 0.85, 3, dt)
	end

	-- cansaço
	local stamina = (player:GetAttribute("Stamina") :: number?) or 1
	local tired = math.clamp(1 - stamina / 0.35, 0, 1)

	-- Pendurados
	local stare = stareLevel(camPos)

	-- Maré: tremor crescente no aviso, forte durante a arrancada
	local quakeTarget = if surgePhase == "warn" then 0.5 elseif surgePhase == "start" then 0.8 else 0
	quake = damp(quake, quakeTarget, 3, dt)

	-- pós-processamento
	flash = math.max(0, flash - dt * 2.5)
	cc.Saturation = damp(cc.Saturation, -0.15 - tired * 0.5 - danger * 0.3 - stare * 0.4, 6, dt)
	cc.Contrast = damp(cc.Contrast, 0.1 + danger * 0.25 + stare * 0.3, 6, dt)
	cc.Brightness = damp(cc.Brightness, -tired * 0.08 - stare * 0.1, 6, dt)
	cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 120, 120), math.max(danger * 0.6, flash))
	blur.Size = damp(blur.Size, tired * 6 + flash * 10, 8, dt)

	-- FOV: soco no impulso e no susto
	local launchedAt = (player:GetAttribute("LaunchedAt") :: number?) or 0
	if launchedAt ~= lastLaunchSeen then
		lastLaunchSeen = launchedAt
		fovKick = math.max(fovKick, 10)
	end
	fovKick = damp(fovKick, 0, 4, dt)
	camera.FieldOfView = BASE_FOV + fovKick + danger * 6

	-- tremor de câmera quando o Breu está muito perto ou no susto
	local shake = danger * danger * 0.35 + flash * 0.6 + quake * 0.5
	if shake > 0.01 then
		local t = os.clock() * 30
		camera.CFrame = camCF
			* CFrame.Angles(math.rad(math.noise(t, 0) * shake * 2), math.rad(math.noise(0, t) * shake * 2), 0)
	end
end)
