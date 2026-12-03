--!strict
-- Vida do cenário, toda local e só perto da câmera (custo baixo):
--   * "Flicker": luzes que piscam (estilos: candle, pulse, broken, buzz, beacon)
--   * "Spin": engrenagens e hélices girando em torno do eixo X do pivô
--   * poeira suspensa em volta da câmera, com a cor da zona
--   * o Breu ganha tentáculos e camadas de névoa sobre a superfície

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local WallSpace = require(Shared:WaitForChild("WallSpace"))
local Zones = require(Shared:WaitForChild("Zones"))

local camera = workspace.CurrentCamera

local ACTIVE_RANGE = 130 -- só anima o que está perto
local SCAN_INTERVAL = 0.5 -- de quanto em quanto tempo reavalia o que está perto

-- Luzes que piscam ------------------------------------------------------------------------------------
type Flicker = {
	part: BasePart,
	lights: { Light },
	baseBrightness: { number },
	baseColor: Color3,
	style: string,
	seed: number,
	-- estado do estilo "broken"
	off: boolean,
	timer: number,
}

local flickers: { [BasePart]: Flicker } = {}
local nearFlickers: { Flicker } = {}

local function addFlicker(inst: Instance)
	if not inst:IsA("BasePart") or flickers[inst] then
		return
	end
	local lights = {}
	local base = {}
	for _, child in inst:GetChildren() do
		if child:IsA("Light") then
			table.insert(lights, child)
			table.insert(base, child.Brightness)
		end
	end
	flickers[inst] = {
		part = inst,
		lights = lights,
		baseBrightness = base,
		baseColor = inst.Color,
		style = (inst:GetAttribute("FlickerStyle") :: string?) or "candle",
		seed = math.random() * 100,
		off = false,
		timer = math.random() * 4,
	}
end

local function flickerFactor(f: Flicker, t: number, dt: number): number
	local style = f.style
	if style == "candle" then
		return 0.82 + 0.18 * math.noise(t * 2.5, f.seed)
	elseif style == "pulse" then
		return 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 2.2 + f.seed))
	elseif style == "buzz" then
		local dip = if math.noise(t * 0.7, f.seed) > 0.42 then 0.4 else 1
		return (0.93 + 0.07 * math.noise(t * 40, f.seed)) * dip
	elseif style == "beacon" then
		return if (t + f.seed) % 1.6 < 0.35 then 1 else 0.05
	elseif style == "broken" then
		f.timer -= dt
		if f.timer <= 0 then
			f.off = not f.off
			f.timer = if f.off then math.random() * 0.5 + 0.05 else math.random() * 5 + 0.5
		end
		if f.off then
			return if math.random() < 0.3 then 0.6 else 0.03
		end
		return 1
	end
	return 1
end

-- Peças que giram -------------------------------------------------------------------------------------
type Spinner = { model: Model, home: CFrame, speed: number, angle: number }
local spinners: { [Model]: Spinner } = {}
local nearSpinners: { Spinner } = {}

local function addSpinner(inst: Instance)
	if not inst:IsA("Model") or spinners[inst] then
		return
	end
	spinners[inst] = {
		model = inst,
		home = inst:GetPivot(),
		speed = (inst:GetAttribute("SpinSpeed") :: number?) or 0.5,
		angle = 0,
	}
end

for _, tag in { "Flicker", "Spin" } do
	local add = if tag == "Flicker" then addFlicker else addSpinner
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
		flickers[inst :: BasePart] = nil
		spinners[inst :: Model] = nil
	end)
	for _, inst in CollectionService:GetTagged(tag) do
		add(inst)
	end
end

-- Poeira ------------------------------------------------------------------------------------------
local dustAnchor = Instance.new("Part")
dustAnchor.Name = "DustAnchor"
dustAnchor.Size = Vector3.new(36, 24, 36)
dustAnchor.Transparency = 1
dustAnchor.Anchored = true
dustAnchor.CanCollide = false
dustAnchor.CanQuery = false
dustAnchor.CanTouch = false
dustAnchor.Parent = camera
local dust = Instance.new("ParticleEmitter")
dust.Shape = Enum.ParticleEmitterShape.Box
dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
dust.Rate = 40
dust.Lifetime = NumberRange.new(5, 9)
dust.Speed = NumberRange.new(0.1, 0.4)
dust.SpreadAngle = Vector2.new(180, 180)
dust.Acceleration = Vector3.new(0, -0.05, 0)
dust.Size = NumberSequence.new(0.06)
dust.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.3, 0.55),
	NumberSequenceKeypoint.new(0.7, 0.55),
	NumberSequenceKeypoint.new(1, 1),
})
dust.LightInfluence = 1
dust.LightEmission = 0.2
dust.RotSpeed = NumberRange.new(-30, 30)
dust.Parent = dustAnchor

-- Vento de velocidade: partículas paradas no mundo, nascendo À FRENTE do movimento; a câmera passa por
-- elas e viram riscos. Só aparece em quedas/arremessos rápidos.
local windAnchor = Instance.new("Part")
windAnchor.Name = "WindAnchor"
windAnchor.Size = Vector3.new(14, 14, 6)
windAnchor.Transparency = 1
windAnchor.Anchored = true
windAnchor.CanCollide = false
windAnchor.CanQuery = false
windAnchor.CanTouch = false
windAnchor.Parent = camera
local wind = Instance.new("ParticleEmitter")
wind.Shape = Enum.ParticleEmitterShape.Box
wind.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
wind.Rate = 0
wind.Lifetime = NumberRange.new(0.35, 0.6)
wind.Speed = NumberRange.new(0, 0)
wind.Size = NumberSequence.new(0.05)
wind.Squash = NumberSequence.new(-2.5) -- esticadas
wind.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.3, 0.75),
	NumberSequenceKeypoint.new(1, 1),
})
wind.LightInfluence = 0.6
wind.LightEmission = 0.3
wind.Color = ColorSequence.new(Color3.fromRGB(200, 195, 185))
wind.Parent = windAnchor

-- Breu: tentáculos e névoa (só visual, local) -------------------------------------------------------
local breuFolder = Instance.new("Folder")
breuFolder.Name = "BreuVisual"
breuFolder.Parent = camera

local function breuPart(name: string, size: Vector3, color: Color3, material: Enum.Material, transparency: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Transparency = transparency
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = breuFolder
	return p
end

local hazeLayers = {}
for i, spec in { { 1.2, 0.45 }, { 3.5, 0.7 }, { 7, 0.85 }, { 12, 0.93 } } do
	hazeLayers[i] = {
		offset = spec[1],
		part = breuPart(
			"Haze" .. i,
			Vector3.new(GameConfig.ShaftWidth, 0.2, GameConfig.ShaftWidth),
			Color3.fromRGB(12, 0, 6),
			Enum.Material.SmoothPlastic,
			spec[2]
		),
	}
end

type Tendril = { u: number, phase: number, height: number, stalk: Part, tip: Part }
local tendrils: { Tendril } = {}
for i = 1, 14 do
	local stalk = breuPart("Tendril", Vector3.new(0.7, 1, 0.7), Color3.fromRGB(6, 2, 4), Enum.Material.SmoothPlastic, 0)
	local tip = breuPart("TendrilTip", Vector3.new(0.55, 0.55, 0.55), Color3.fromRGB(90, 0, 20), Enum.Material.Neon, 0.2)
	tip.Shape = Enum.PartType.Ball
	tendrils[i] = {
		u = (i / 14) * WallSpace.PERIMETER + math.random() * 6,
		phase = math.random() * 10,
		height = 4 + math.random() * 8,
		stalk = stalk,
		tip = tip,
	}
end

-- Blackout (evento da Usina): apaga todas as luzes da pasta da zona por alguns segundos, com estalos
local blackoutLights: { [Light]: boolean } = {}

local function zoneFolder(id: string): Instance?
	local poco = workspace:FindFirstChild("Poco")
	if not poco then
		return nil
	end
	for _, child in poco:GetChildren() do
		if string.match(child.Name, "^%d+_(.+)$") == id then
			return child
		end
	end
	return nil
end

workspace:GetAttributeChangedSignal("Blackout"):Connect(function()
	local id = workspace:GetAttribute("Blackout") :: string?
	if id then
		local f = zoneFolder(id)
		if not f then
			return
		end
		for _, d in f:GetDescendants() do
			if d:IsA("Light") and d.Enabled then
				blackoutLights[d] = true
			end
		end
		-- estalos antes de apagar
		task.spawn(function()
			for k = 1, 4 do
				for light in blackoutLights do
					light.Enabled = k % 2 == 0
				end
				task.wait(0.07 + math.random() * 0.08)
			end
			for light in blackoutLights do
				light.Enabled = false
			end
		end)
	else
		task.spawn(function()
			for k = 1, 3 do
				for light in blackoutLights do
					light.Enabled = k % 2 == 1
				end
				task.wait(0.1)
			end
			for light in blackoutLights do
				light.Enabled = true
			end
			table.clear(blackoutLights)
		end)
	end
end)

-- Loop --------------------------------------------------------------------------------------------
local scan = 0
local breuY = (workspace:GetAttribute("ThreatY") :: number?) or -15

RunService.RenderStepped:Connect(function(dt)
	local camPos = camera.CFrame.Position
	local t = os.clock()

	-- reavalia o que está perto de vez em quando
	scan -= dt
	if scan <= 0 then
		scan = SCAN_INTERVAL
		table.clear(nearFlickers)
		for part, f in flickers do
			if not part.Parent then
				flickers[part] = nil
			elseif (part.Position - camPos).Magnitude < ACTIVE_RANGE then
				table.insert(nearFlickers, f)
			end
		end
		table.clear(nearSpinners)
		for model, sp in spinners do
			if not model.Parent then
				spinners[model] = nil
			elseif (sp.home.Position - camPos).Magnitude < ACTIVE_RANGE + 30 then
				table.insert(nearSpinners, sp)
			end
		end
		-- poeira com a cor da luz da zona
		local zone = Zones.at(camPos.Y)
		dust.Color = ColorSequence.new(zone.lightColor:Lerp(Color3.new(1, 1, 1), 0.6))
		dust.Rate = if zone.id == "ventilacao"
			then 70
			elseif zone.id == "alojamentos" or zone.id == "cisterna" then 20
			elseif zone.id == "elevador" then 50
			else 40
	end

	for _, f in nearFlickers do
		local k = math.clamp(flickerFactor(f, t, dt), 0, 1.2)
		for i, light in f.lights do
			light.Brightness = f.baseBrightness[i] * k
		end
		f.part.Color = f.baseColor:Lerp(Color3.new(0.05, 0.05, 0.05), math.clamp(1 - k, 0, 0.95))
	end

	-- hélice que volta a girar sozinha (evento do Duto): acelera e desacelera devagar
	local boost = (workspace:GetAttribute("FanBoost") :: number?) or 1
	for _, sp in nearSpinners do
		local target = ((sp.model:GetAttribute("SpinSpeed") :: number?) or 0.5)
			* (if sp.model.Name == "Fan" then boost else 1)
		sp.speed += (target - sp.speed) * math.min(1, dt * 0.8)
		sp.angle = (sp.angle + sp.speed * dt) % (math.pi * 2)
		sp.model:PivotTo(sp.home * CFrame.Angles(sp.angle, 0, 0))
	end

	dustAnchor.CFrame = CFrame.new(camPos)

	local character = Players.LocalPlayer.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local vel = if rootPart then rootPart.AssemblyLinearVelocity else Vector3.zero
	local speed = vel.Magnitude
	if speed > 40 then
		local dir = vel / speed
		windAnchor.CFrame = CFrame.lookAt(camPos + dir * 9, camPos + dir * 20)
		wind.Rate = math.clamp((speed - 40) / 60, 0, 1) * 160
	else
		wind.Rate = 0
	end

	-- Breu: segue a altura publicada pelo servidor, suavizada
	local threatY = workspace:GetAttribute("ThreatY") :: number?
	if threatY then
		breuY += (threatY - breuY) * (1 - math.exp(-6 * dt))
	end
	local near = math.abs(camPos.Y - breuY) < 160
	breuFolder.Parent = if near then camera else nil
	if near then
		local surging = workspace:GetAttribute("ThreatSurging") == true
		for _, layer in hazeLayers do
			local wobble = math.sin(t * 0.8 + layer.offset) * 0.4
			layer.part.CFrame = CFrame.new(0, breuY + layer.offset + wobble, 0)
		end
		for _, td in tendrils do
			local reach = td.height * (0.55 + 0.45 * math.sin(t * 0.9 + td.phase)) * (if surging then 1.8 else 1)
			local base = WallSpace.point(td.u + math.sin(t * 0.3 + td.phase) * 2, breuY, 0.8)
			local top = base + Vector3.new(math.sin(t * 1.7 + td.phase) * 0.6, reach, math.cos(t * 1.3 + td.phase) * 0.6)
			td.stalk.Size = Vector3.new(0.7, reach, 0.7)
			td.stalk.CFrame = CFrame.lookAt((base + top) / 2, top) * CFrame.Angles(math.pi / 2, 0, 0)
			td.tip.CFrame = CFrame.new(top)
		end
	end
end)
