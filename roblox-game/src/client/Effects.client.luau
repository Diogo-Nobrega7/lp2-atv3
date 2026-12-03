--!strict
-- Atmosfera e sustos (tudo local, só quem joga vê):
--   * clima por zona (luz ambiente e neblina mudam suavemente com a altura; amanhecer na superfície)
--   * pós-processamento reage à stamina e à proximidade do Breu (dessatura, escurece, treme)
--   * soco de FOV ao dar impulso
--   * "Pendurados": viram para você; se você encarar por muito tempo ou chegar perto, eles somem com um susto

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Zones = require(Shared:WaitForChild("Zones"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- IDs de som dos sustos (vazio = sem som)
local SCARE_SOUND_ID = ""
local DRONE_SOUND_ID = "" -- zumbido grave em loop, sobe quando o Breu está perto

local BASE_FOV = 75
local STARE_TIME = 2.5 -- segundos encarando um Pendurado até ele "reagir"
local STARE_DOT = 0.985
local STARE_RANGE = 60
local VANISH_RANGE = 14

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
local scareSound = sound(SCARE_SOUND_ID, false)
local drone = sound(DRONE_SOUND_ID, true)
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

-- Pendurados --------------------------------------------------------------------------------------
type Watcher = { model: Model, home: CFrame, stare: number, gone: boolean }
local watchers: { [Model]: Watcher } = {}

local function addWatcher(inst: Instance)
	if inst:IsA("Model") and inst.PrimaryPart then
		watchers[inst] = { model = inst, home = inst:GetPivot(), stare = 0, gone = false }
	end
end
CollectionService:GetInstanceAddedSignal("Pendurado"):Connect(addWatcher)
CollectionService:GetInstanceRemovedSignal("Pendurado"):Connect(function(inst)
	watchers[inst :: Model] = nil
end)
for _, inst in CollectionService:GetTagged("Pendurado") do
	addWatcher(inst)
end

local flash = 0 -- 0..1, flash vermelho do susto
local fovKick = 0

local function vanish(w: Watcher, scare: boolean)
	w.gone = true
	for _, d in w.model:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1
			d.Transparency = 1
		end
	end
	if scare then
		flash = 1
		fovKick = math.max(fovKick, 12)
		if scareSound then
			scareSound.Volume = 1
			scareSound.PlaybackSpeed = 0.9 + math.random() * 0.2
			scareSound:Play()
		end
		player:SetAttribute("ScareAt", os.clock())
	end
end

local function updateWatchers(dt: number, camPos: Vector3, look: Vector3): number
	local maxStare = 0
	for _, w in watchers do
		if w.gone or not w.model.Parent then
			continue
		end
		local pos = w.home.Position
		local offset = camPos - pos
		local dist = offset.Magnitude
		if dist > 120 then
			continue
		end
		-- vira o corpo para o jogador (só no eixo vertical, continua "grudado" na parede)
		local flat = Vector3.new(offset.X, 0, offset.Z)
		if flat.Magnitude > 0.1 then
			w.model:PivotTo(CFrame.lookAt(pos, pos + flat))
		end
		if dist < VANISH_RANGE then
			vanish(w, true)
			continue
		end
		-- encarar
		local toWatcher = (pos - camPos).Unit
		if dist < STARE_RANGE and look:Dot(toWatcher) > STARE_DOT then
			w.stare += dt
			if w.stare >= STARE_TIME then
				vanish(w, true)
				continue
			end
		else
			w.stare = math.max(0, w.stare - dt * 2)
		end
		maxStare = math.max(maxStare, w.stare / STARE_TIME)
	end
	return maxStare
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
	local stare = updateWatchers(dt, camPos, camCF.LookVector)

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
	local shake = danger * danger * 0.35 + flash * 0.6
	if shake > 0.01 then
		local t = os.clock() * 30
		camera.CFrame = camCF
			* CFrame.Angles(math.rad(math.noise(t, 0) * shake * 2), math.rad(math.noise(0, t) * shake * 2), 0)
	end
end)
