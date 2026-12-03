--!strict
-- Gera o Poço-7 por zonas a partir de uma seed.
-- Garante uma rota escalável (passeio aleatório pelas paredes) e espalha agarras extras, vigas de descanso,
-- canos quentes, agarras que quebram/deslizam e os "Pendurados".

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClimbConfig = require(Shared:WaitForChild("ClimbConfig"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local WallSpace = require(Shared:WaitForChild("WallSpace"))
local Zones = require(Shared:WaitForChild("Zones"))

local Motion = require(Shared:WaitForChild("Motion"))

local Decor = require(script.Parent:WaitForChild("Decor"))

export type EnemySpawn = {
	kind: string, -- "Pendurado" | "Rastejante"
	u: number,
	y: number,
	zoneIndex: number,
}

export type FichaSpot = {
	cframe: CFrame, -- na parede: -Z para dentro do poço
	zoneIndex: number,
	slot: number, -- 1..3 dentro da zona
}

export type Level = {
	folder: Folder,
	fichaSpots: { FichaSpot },
	enemyFolder: Folder,
	enemySpawns: { EnemySpawn },
	lights: { Vector3 }, -- patamares iluminados (o Rastejante evita)
	checkpoints: { Vector3 }, -- posição de renascimento por zona (índice = zona)
	topY: number,
	spawnPosition: Vector3,
}

local LevelGenerator = {}

local W = GameConfig.ShaftWidth
local HALF = W / 2
local WALL_THICKNESS = 2
local PERIMETER = WallSpace.PERIMETER

local function newPart(parent: Instance, name: string, size: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local perimeterPoint = WallSpace.point

local function holdCFrame(pos: Vector3, inward: Vector3): CFrame
	return CFrame.lookAt(pos, pos + inward)
end

-- Forma de cada estilo de agarra: tamanho e rotação ao redor do eixo da parede (ver Zones.holdStyle)
local function holdShape(style: string, rng: Random): (Vector3, CFrame)
	if style == "rock" then
		return Vector3.new(rng:NextNumber(1.3, 2.3), rng:NextNumber(0.75, 1.15), 1.3),
			CFrame.Angles(rng:NextNumber(-0.15, 0.15), 0, rng:NextNumber(-0.45, 0.45))
	elseif style == "plank" then
		return Vector3.new(rng:NextNumber(2, 2.8), 0.5, 1.25), CFrame.Angles(0, 0, rng:NextNumber(-0.12, 0.12))
	elseif style == "plate" then
		return Vector3.new(rng:NextNumber(1.6, 2.1), 0.55, 1.2), CFrame.identity
	elseif style == "concrete" then
		return Vector3.new(rng:NextNumber(1.4, 2.2), rng:NextNumber(0.7, 0.9), 1.3),
			CFrame.Angles(0, 0, rng:NextNumber(-0.25, 0.25))
	elseif style == "rung" then
		return Vector3.new(rng:NextNumber(1.9, 2.4), 0.6, 1.1), CFrame.identity
	elseif style == "valve" then
		return Vector3.new(rng:NextNumber(1.6, 2.2), 0.75, 0.75), CFrame.identity
	elseif style == "bracket" then
		return Vector3.new(rng:NextNumber(1.7, 2.3), 0.45, 1.35), CFrame.Angles(0, 0, rng:NextNumber(-0.06, 0.06))
	end
	return Vector3.new(rng:NextNumber(1.3, 2.1), 0.7, 1.3), CFrame.identity
end

local function shadeColor(c: Color3, rng: Random, amount: number): Color3
	local t = rng:NextNumber(-amount, amount)
	return if t < 0 then c:Lerp(Color3.new(0, 0, 0), -t) else c:Lerp(Color3.new(1, 1, 1), t)
end

local function makeHold(parent: Instance, zone: Zones.Zone, u: number, y: number, rng: Random, allowSpecial: boolean)
	local pos, inward = perimeterPoint(u, y, 0.55)
	local size, twist = holdShape(zone.holdStyle, rng)
	local hold = newPart(parent, "Hold", size, holdCFrame(pos, inward) * twist)
	hold.Material = zone.holdMaterial
	hold.Color = shadeColor(zone.holdColor, rng, 0.12)
	if zone.holdStyle == "rung" then
		-- degrau de duto: barra cilíndrica
		hold.Shape = Enum.PartType.Cylinder
		hold.Size = Vector3.new(size.X, 0.6, 0.6)
		hold.CFrame = holdCFrame(pos + inward * 0.25, inward)
	elseif zone.holdStyle == "valve" then
		-- registro de cano: tubo curto saindo da parede
		hold.Shape = Enum.PartType.Cylinder
		hold.Size = Vector3.new(size.X, 0.75, 0.75)
		hold.CFrame = holdCFrame(pos + inward * 0.2, inward)
	end

	if not allowSpecial then
		return hold
	end
	local roll = rng:NextNumber()
	if roll < zone.crumbleChance then
		hold:SetAttribute("Crumble", true)
		-- madeira podre: sempre a mesma "linguagem visual", em qualquer zona
		hold.Shape = Enum.PartType.Block
		hold.Size = Vector3.new(size.X, 0.55, 1.25)
		hold.Color = shadeColor(Color3.fromRGB(62, 46, 32), rng, 0.1)
		hold.Material = Enum.Material.Wood
		hold.CFrame = holdCFrame(pos, inward) * CFrame.Angles(0, 0, rng:NextNumber(-0.1, 0.1))
		hold:SetAttribute("HomeCFrame", hold.CFrame)
		CollectionService:AddTag(hold, "CrumbleHold")
	elseif roll < zone.crumbleChance + zone.movingChance then
		hold.Color = Color3.fromRGB(205, 170, 55) -- amarelo de máquina: "isto se mexe"
		hold.Material = Enum.Material.Metal
		local tangent = inward:Cross(Vector3.yAxis)
		local travel = GameConfig.MovingHoldTravel / 2
		hold.CFrame = holdCFrame(pos - tangent * travel, inward)
		local tween = TweenService:Create(
			hold,
			TweenInfo.new(
				GameConfig.MovingHoldPeriod,
				Enum.EasingStyle.Sine,
				Enum.EasingDirection.InOut,
				-1,
				true,
				rng:NextNumber(0, 1.5)
			),
			{ CFrame = holdCFrame(pos + tangent * travel, inward) }
		)
		tween:Play()
		CollectionService:AddTag(hold, "MovingHold")
	elseif zone.wetChance and rng:NextNumber() < zone.wetChance then
		-- molhada: escura e brilhante; cansa mais (ver ClimbConfig.WetDrainMultiplier)
		hold:SetAttribute("Wet", true)
		hold.Color = hold.Color:Lerp(Color3.fromRGB(20, 40, 40), 0.35)
		hold.Reflectance = 0.18
		hold.Material = Enum.Material.Glass
		if rng:NextNumber() < 0.4 then
			local drip = Instance.new("ParticleEmitter")
			drip.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			drip.Color = ColorSequence.new(Color3.fromRGB(170, 220, 220))
			drip.Size = NumberSequence.new(0.08)
			drip.Lifetime = NumberRange.new(0.8, 1.2)
			drip.Rate = 1.5
			drip.Speed = NumberRange.new(0, 0)
			drip.Acceleration = Vector3.new(0, -40, 0)
			drip.LightInfluence = 1
			drip.EmissionDirection = Enum.NormalId.Bottom
			drip.Parent = hold
		end
	end
	return hold
end

local function makeWalls(parent: Instance, zone: Zones.Zone)
	local height = zone.endY - zone.startY
	local midY = zone.startY + height / 2
	local offset = HALF + WALL_THICKNESS / 2
	local specs = {
		{ Vector3.new(offset, midY, 0), Vector3.new(WALL_THICKNESS, height, W + WALL_THICKNESS * 2) },
		{ Vector3.new(-offset, midY, 0), Vector3.new(WALL_THICKNESS, height, W + WALL_THICKNESS * 2) },
		{ Vector3.new(0, midY, offset), Vector3.new(W, height, WALL_THICKNESS) },
		{ Vector3.new(0, midY, -offset), Vector3.new(W, height, WALL_THICKNESS) },
	}
	for i, spec in specs do
		local wall = newPart(parent, "Wall" .. i, spec[2], CFrame.new(spec[1]))
		wall.Material = zone.wallMaterial
		wall.Color = zone.wallColor
		CollectionService:AddTag(wall, ClimbConfig.NoGripTag)
	end
end

local function makeLedge(parent: Instance, zone: Zones.Zone, u: number, y: number): Vector3
	local pos, inward = perimeterPoint(u, y, 0)
	local depth = 7
	local center = pos + inward * (depth / 2)
	local ledge = newPart(parent, "Ledge", Vector3.new(12, 1, depth), CFrame.lookAt(center, center + inward))
	ledge.Material = Enum.Material.Concrete
	ledge.Color = Color3.fromRGB(70, 68, 64)
	-- faixa de sinalização: o jogador reconhece o patamar como "lugar seguro"
	local stripe = newPart(
		parent,
		"LedgeStripe",
		Vector3.new(12, 0.05, 0.6),
		ledge.CFrame * CFrame.new(0, 0.525, -depth / 2 + 0.4)
	)
	stripe.Material = Enum.Material.Neon
	stripe.Color = Color3.fromRGB(200, 160, 40)
	stripe.CanCollide = false
	stripe.CanQuery = false
	local lamp = Instance.new("PointLight")
	lamp.Color = Color3.fromRGB(255, 190, 120)
	lamp.Range = 18
	lamp.Brightness = 1.2
	lamp.Parent = stripe
	-- placa com o nome da zona
	local sign = Instance.new("SurfaceGui")
	sign.Face = Enum.NormalId.Top
	sign.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sign.PixelsPerStud = 40
	sign.Parent = ledge
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(160, 150, 130)
	label.Font = Enum.Font.SpecialElite
	label.TextScaled = true
	label.Text = zone.title
	label.Parent = sign
	Decor.ledge(parent, ledge, zone)
	return center + Vector3.new(0, 3.5, 0)
end

local function makeBeam(parent: Instance, zone: Zones.Zone, y: number, rng: Random)
	local alongX = rng:NextNumber() < 0.5
	local offset = rng:NextNumber(-HALF + 6, HALF - 6)
	local size = if alongX then Vector3.new(W, 1.2, 1.6) else Vector3.new(1.6, 1.2, W)
	local pos = if alongX then Vector3.new(0, y, offset) else Vector3.new(offset, y, 0)
	local beam = newPart(parent, "Beam", size, CFrame.new(pos))
	beam.Material = if zone.id == "galerias"
		then Enum.Material.WoodPlanks
		elseif zone.id == "cisterna" then Enum.Material.Concrete
		else Enum.Material.Metal
	beam.Color = zone.holdColor:Lerp(Color3.new(0, 0, 0), 0.3)
end

local function makePipe(parent: Instance, zone: Zones.Zone, rng: Random)
	local height = rng:NextNumber(20, 45)
	local y = rng:NextNumber(zone.startY + 10, zone.endY - height - 5) + height / 2
	local pos = perimeterPoint(rng:NextNumber(0, PERIMETER), y, 0.9)
	local pipe = newPart(parent, "HotPipe", Vector3.new(height, 1.6, 1.6), CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2))
	pipe.Shape = Enum.PartType.Cylinder
	pipe.Material = Enum.Material.Neon
	pipe.Color = Color3.fromRGB(255, 90, 20)
	CollectionService:AddTag(pipe, ClimbConfig.NoGripTag)
	CollectionService:AddTag(pipe, "HotPipe")
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 110, 40)
	glow.Range = 14
	glow.Brightness = 2
	glow.Parent = pipe
end

-- Cortina d'água caindo de um cano: não colide, não bloqueia a mira; o cliente empurra e cansa quem passa
local function makeWaterfall(parent: Instance, zone: Zones.Zone, rng: Random)
	local height = rng:NextNumber(25, 55)
	local topY = rng:NextNumber(zone.startY + height + 5, zone.endY - 4)
	local u = rng:NextNumber(0, PERIMETER)
	local top, inward = perimeterPoint(u, topY, 1.2)
	local center = top - Vector3.new(0, height / 2, 0)
	local sheet = newPart(parent, "Waterfall", Vector3.new(3.5, height, 1.6), CFrame.lookAt(center, center + inward))
	sheet.Material = Enum.Material.Glass
	sheet.Color = Color3.fromRGB(140, 190, 200)
	sheet.Transparency = 0.82
	sheet.CanCollide = false
	sheet.CanQuery = false
	sheet.CanTouch = false
	sheet.CastShadow = false
	CollectionService:AddTag(sheet, "Waterfall")
	-- cano de saída
	local outletCF = CFrame.lookAt(top, top + inward) * CFrame.Angles(0, math.pi / 2, 0)
	local outlet = newPart(parent, "Outlet", Vector3.new(2.4, 1.6, 1.6), outletCF)
	outlet.Shape = Enum.PartType.Cylinder
	outlet.Material = Enum.Material.CorrodedMetal
	outlet.Color = Color3.fromRGB(70, 80, 76)
	outlet.CanCollide = false
	outlet.CanQuery = false
	-- água caindo
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, height / 2, 0)
	att.Parent = sheet
	local water = Instance.new("ParticleEmitter")
	water.Texture = "rbxasset://textures/particles/smoke_main.dds"
	water.Color = ColorSequence.new(Color3.fromRGB(190, 225, 230))
	water.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 1.8) })
	water.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0.95) })
	water.Squash = NumberSequence.new(-1.5)
	water.Lifetime = NumberRange.new(height / 45, height / 35)
	water.Rate = 40
	water.Speed = NumberRange.new(8, 12)
	water.Acceleration = Vector3.new(0, -60, 0)
	water.EmissionDirection = Enum.NormalId.Bottom
	water.LightInfluence = 1
	water.Parent = att
	-- respingo embaixo
	local splashAtt = Instance.new("Attachment")
	splashAtt.Position = Vector3.new(0, -height / 2, 0)
	splashAtt.Parent = sheet
	local splash = Instance.new("ParticleEmitter")
	splash.Texture = "rbxasset://textures/particles/smoke_main.dds"
	splash.Color = ColorSequence.new(Color3.fromRGB(170, 210, 215))
	splash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 3) })
	splash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) })
	splash.Lifetime = NumberRange.new(0.6, 1)
	splash.Rate = 8
	splash.Speed = NumberRange.new(2, 4)
	splash.SpreadAngle = Vector2.new(70, 70)
	splash.EmissionDirection = Enum.NormalId.Top
	splash.LightInfluence = 1
	splash.Parent = splashAtt
end

-- Corrente com gancho que balança ao longo da parede (agarra pendular). Movimento: shared/Motion.
local function makeChain(parent: Instance, rng: Random, u: number, y: number): Vector3
	local length = rng:NextNumber(6, 10)
	local inset = rng:NextNumber(3, 4.5)
	local pivotPos, inward = perimeterPoint(u, y + length, inset)
	local pivot = CFrame.lookAt(pivotPos, pivotPos + inward)
	local m = Instance.new("Model")
	m.Name = "Pendulum"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local hook = newPart(m, "Hook", Vector3.new(1.4, 0.7, 0.7), pivot * CFrame.new(0, -length, 0))
	hook.Material = Enum.Material.Metal
	hook.Color = Color3.fromRGB(190, 150, 50) -- amarelo: "isto se mexe"
	local chain = newPart(m, "Chain", Vector3.new(length, 0.25, 0.25), pivot)
	chain.Shape = Enum.PartType.Cylinder
	chain.Material = Enum.Material.DiamondPlate
	chain.Color = Color3.fromRGB(60, 60, 58)
	chain.CanCollide = false
	chain.CanQuery = false
	-- braço que segura a corrente, saindo da parede
	local mount = newPart(m, "Mount", Vector3.new(0.8, 0.6, inset + 0.5), pivot * CFrame.new(0, 0, inset / 2))
	mount.Material = Enum.Material.Metal
	mount.Color = Color3.fromRGB(50, 50, 48)
	mount.CanCollide = false
	mount.CanQuery = false
	m.PrimaryPart = hook
	m:SetAttribute("Pivot", pivot)
	m:SetAttribute("Length", length)
	m:SetAttribute("Amplitude", rng:NextNumber(0.35, 0.6))
	m:SetAttribute("Period", 2 * math.pi * math.sqrt(length / 30))
	m:SetAttribute("Phase", rng:NextNumber(0, 10))
	CollectionService:AddTag(m, "Pendulum")
	Motion.apply(m, workspace:GetServerTimeNow())
	m.Parent = parent
	return pivotPos - Vector3.new(0, length, 0)
end

-- Cabo de aço vertical: agarrável em qualquer altura (com uma mão só, escorrega)
local function makeCable(parent: Instance, zone: Zones.Zone, rng: Random)
	local length = rng:NextNumber(35, 80)
	local y = rng:NextNumber(zone.startY + 5, zone.endY - length) + length / 2
	local pos = perimeterPoint(rng:NextNumber(0, PERIMETER), y, rng:NextNumber(2.2, 3))
	local cable = newPart(parent, "Cable", Vector3.new(length, 0.45, 0.45), CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2))
	cable.Shape = Enum.PartType.Cylinder
	cable.Material = Enum.Material.DiamondPlate
	cable.Color = Color3.fromRGB(70, 68, 64)
	CollectionService:AddTag(cable, "Cable")
	for _, sign in { -1, 1 } do
		local clamp = newPart(parent, "CableClamp", Vector3.new(0.9, 0.6, 0.9), CFrame.new(pos + Vector3.new(0, sign * length / 2, 0)))
		clamp.Material = Enum.Material.Metal
		clamp.Color = Color3.fromRGB(150, 40, 35)
		clamp.CanCollide = false
		clamp.CanQuery = false
	end
end

-- Cabine de elevador que sobe e desce colada a uma parede. Barras da grade são agarráveis: quem segura é levado.
local function makeCabin(parent: Instance, zone: Zones.Zone, rng: Random)
	local u = rng:NextNumber(0, PERIMETER)
	local wallPos, inward = perimeterPoint(u, 0, 0)
	local center = wallPos + inward * 4.2
	local base = CFrame.lookAt(center, center + inward)
	local yMin, yMax = zone.startY + 6, zone.endY - 14
	local cf0 = base + Vector3.new(0, yMin, 0)
	local m = Instance.new("Model")
	m.Name = "Cabin"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local steel = Color3.fromRGB(95, 90, 82)
	local floor = newPart(m, "Floor", Vector3.new(6, 0.6, 6), cf0)
	floor.Material = Enum.Material.DiamondPlate
	floor.Color = steel
	CollectionService:AddTag(floor, ClimbConfig.NoGripTag)
	local roof = newPart(m, "Roof", Vector3.new(6, 0.4, 6), cf0 * CFrame.new(0, 7.2, 0))
	roof.Material = Enum.Material.Metal
	roof.Color = steel
	CollectionService:AddTag(roof, ClimbConfig.NoGripTag)
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local post = newPart(m, "Post", Vector3.new(0.4, 7, 0.4), cf0 * CFrame.new(c[1] * 2.8, 3.6, c[2] * 2.8))
		post.Material = Enum.Material.Metal
		post.Color = steel
		CollectionService:AddTag(post, ClimbConfig.NoGripTag)
	end
	-- grade nos três lados abertos para o poço (barras horizontais = agarras)
	for _, side in { { 0, -1 }, { -1, 0 }, { 1, 0 } } do
		for k = 1, 4 do
			local barCF = cf0 * CFrame.new(side[1] * 3, k * 1.6, side[2] * 3)
			local size = if side[1] == 0 then Vector3.new(5.6, 0.3, 0.3) else Vector3.new(0.3, 0.3, 5.6)
			local bar = newPart(m, "CabinBar", size, barCF)
			bar.Material = Enum.Material.Metal
			bar.Color = Color3.fromRGB(200, 165, 60)
		end
	end
	local lamp = newPart(m, "CabinLamp", Vector3.new(1, 0.2, 1), cf0 * CFrame.new(0, 6.9, 0))
	lamp.Material = Enum.Material.Neon
	lamp.Color = zone.lightColor
	lamp.CanCollide = false
	lamp.CanQuery = false
	local light = Instance.new("PointLight")
	light.Color = zone.lightColor
	light.Range = 22
	light.Brightness = 1.6
	light.Shadows = true
	light.Parent = lamp
	lamp:SetAttribute("FlickerStyle", "buzz")
	CollectionService:AddTag(lamp, "Flicker")
	local hoist = newPart(m, "Hoist", Vector3.new(1, 0.35, 0.35), cf0)
	hoist.Shape = Enum.PartType.Cylinder
	hoist.Material = Enum.Material.DiamondPlate
	hoist.Color = Color3.fromRGB(55, 55, 52)
	hoist.CanCollide = false
	hoist.CanQuery = false
	m.PrimaryPart = floor
	m.WorldPivot = cf0
	m:SetAttribute("Base", base)
	m:SetAttribute("YMin", yMin)
	m:SetAttribute("YMax", yMax)
	m:SetAttribute("Speed", 4.5)
	m:SetAttribute("Pause", 5)
	m:SetAttribute("Phase", rng:NextNumber(0, 60))
	m:SetAttribute("CableTop", zone.endY)
	m:SetAttribute("RoofOffset", 7.4)
	CollectionService:AddTag(m, "Cabin")
	Motion.apply(m, workspace:GetServerTimeNow())
	m.Parent = parent
end

local function makeFloorAndTop(parent: Instance, topY: number, rng: Random): Vector3
	local floor = newPart(parent, "Floor", Vector3.new(W, 2, W), CFrame.new(0, -1, 0))
	floor.Material = Enum.Material.Mud
	floor.Color = Color3.fromRGB(25, 20, 18)

	-- Superfície: chão em volta da boca do poço, nivelado com o topo das paredes
	local far = 150
	local outer = HALF + WALL_THICKNESS
	for _, spec in
		{
			{ Vector3.new(outer + far / 2, topY - 1, 0), Vector3.new(far, 2, W + far * 2 + WALL_THICKNESS * 2) },
			{ Vector3.new(-(outer + far / 2), topY - 1, 0), Vector3.new(far, 2, W + far * 2 + WALL_THICKNESS * 2) },
			{ Vector3.new(0, topY - 1, outer + far / 2), Vector3.new(W + WALL_THICKNESS * 2, 2, far) },
			{ Vector3.new(0, topY - 1, -(outer + far / 2)), Vector3.new(W + WALL_THICKNESS * 2, 2, far) },
		}
	do
		local ground = newPart(parent, "Surface", spec[2], CFrame.new(spec[1]))
		ground.Material = Enum.Material.Ground
		ground.Color = Color3.fromRGB(60, 58, 50)
	end

	-- Borda da boca do poço: agarrável, para o último puxão
	local rimSize = 1.2
	local rimPos = HALF - rimSize / 2 + 0.4
	local rimY = topY + 0.4
	for _, spec in
		{
			{ Vector3.new(rimPos, rimY, 0), Vector3.new(rimSize, 0.8, W) },
			{ Vector3.new(-rimPos, rimY, 0), Vector3.new(rimSize, 0.8, W) },
			{ Vector3.new(0, rimY, rimPos), Vector3.new(W, 0.8, rimSize) },
			{ Vector3.new(0, rimY, -rimPos), Vector3.new(W, 0.8, rimSize) },
		}
	do
		local rim = newPart(parent, "Rim", spec[2], CFrame.new(spec[1]))
		rim.Material = Enum.Material.Metal
		rim.Color = Color3.fromRGB(150, 40, 30)
	end

	-- Torre de rádio abandonada perto da boca (marco visual do fim)
	local mast = newPart(parent, "RadioMast", Vector3.new(1.5, 60, 1.5), CFrame.new(outer + 18, topY + 30, 12))
	mast.Material = Enum.Material.Metal
	mast.Color = Color3.fromRGB(110, 40, 35)
	local beacon = newPart(parent, "Beacon", Vector3.new(2, 2, 2), CFrame.new(outer + 18, topY + 61, 12))
	beacon.Shape = Enum.PartType.Ball
	beacon.Material = Enum.Material.Neon
	beacon.Color = Color3.fromRGB(255, 40, 30)
	local light = Instance.new("PointLight")
	light.Color = beacon.Color
	light.Range = 40
	light.Brightness = 3
	light.Parent = beacon
	beacon:SetAttribute("FlickerStyle", "beacon")
	CollectionService:AddTag(beacon, "Flicker")

	Decor.surface(parent, topY, rng)
	return Vector3.new(0, 3, 0)
end

function LevelGenerator.build(seed: number): Level
	local old = workspace:FindFirstChild("Poco")
	if old then
		old:Destroy()
	end

	local rng = Random.new(seed)
	local folder = Instance.new("Folder")
	folder.Name = "Poco"

	local zones = Zones.list()
	local topY = Zones.topY()
	local checkpoints: { Vector3 } = {}
	local enemySpawns: { EnemySpawn } = {}
	local fichaSpots: { FichaSpot } = {}
	local lights: { Vector3 } = {}
	local spawnPosition = makeFloorAndTop(folder, topY, Random.new(seed * 17 + 3))

	local u = rng:NextNumber(0, PERIMETER)
	for index, zone in zones do
		local zoneFolder = Instance.new("Folder")
		zoneFolder.Name = string.format("%02d_%s", index, zone.id)
		zoneFolder.Parent = folder

		makeWalls(zoneFolder, zone)
		if index == 1 then
			checkpoints[index] = spawnPosition
		else
			-- o patamar fica ao lado da rota, nunca em cima dela
			checkpoints[index] = makeLedge(zoneFolder, zone, u + 10, zone.startY)
			table.insert(lights, checkpoints[index])
		end

		-- posições das agarras desta zona (a decoração evita esses pontos)
		local holdPositions: { Vector3 } = {}
		local function hold(hu: number, hy: number, special: boolean)
			table.insert(holdPositions, makeHold(zoneFolder, zone, hu, hy, rng, special).Position)
		end

		-- Rota garantida
		local route: { { number } } = {}
		local y = zone.startY + 3
		while y < zone.endY do
			table.insert(route, { u, y })
			hold(u, y, true)
			-- uma agarra-par ao lado da rota, nunca especial, para dar escolha às duas mãos
			if rng:NextNumber() < 0.5 then
				hold(u + rng:NextNumber(-2.5, 2.5), y + rng:NextNumber(0.8, 1.6), false)
			end
			y += rng:NextNumber(zone.stepMin, zone.stepMax)
			u += rng:NextNumber(-zone.lateral, zone.lateral)
		end

		-- Fichas: um desvio da rota em cada terço da zona (agarras-ponte até a ficha; custa stamina)
		for slot = 1, 3 do
			local lo = math.floor(#route * (slot - 1) / 3) + 1
			local hi = math.max(lo, math.floor(#route * slot / 3) - 1)
			local point = route[rng:NextInteger(lo, hi)]
			local dir = if rng:NextNumber() < 0.5 then -1 else 1
			local dist = rng:NextNumber(8, 11)
			local fu, fy = point[1] + dir * dist, point[2] + rng:NextNumber(0.5, 2)
			hold(point[1] + dir * dist * 0.35, point[2] + rng:NextNumber(-0.5, 1), false)
			hold(point[1] + dir * dist * 0.7, point[2] + rng:NextNumber(0, 1.5), false)
			hold(fu, fy - 1.6, false)
			local pos, inward = perimeterPoint(fu, fy, 0.15)
			table.insert(fichaSpots, { cframe = CFrame.lookAt(pos, pos + inward), zoneIndex = index, slot = slot })
			table.insert(holdPositions, pos)
		end

		-- Agarras extras (rotas alternativas e armadilhas)
		local extras = math.floor((zone.endY - zone.startY) / 10 * zone.extraHolds)
		for _ = 1, extras do
			hold(rng:NextNumber(0, PERIMETER), rng:NextNumber(zone.startY + 2, zone.endY), true)
		end

		if zone.beamEvery then
			local by = zone.startY + zone.beamEvery * rng:NextNumber(0.5, 1)
			while by < zone.endY - 10 do
				makeBeam(zoneFolder, zone, by, rng)
				by += zone.beamEvery * rng:NextNumber(0.8, 1.2)
			end
		end
		for _ = 1, zone.pipes or 0 do
			makePipe(zoneFolder, zone, rng)
		end
		for _ = 1, zone.waterfalls or 0 do
			makeWaterfall(zoneFolder, zone, rng)
		end
		for _ = 1, zone.chains or 0 do
			-- perto da rota, para ser uma alternativa real (balançar e se lançar)
			local point = route[rng:NextInteger(1, #route)]
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			table.insert(holdPositions, makeChain(zoneFolder, rng, point[1] + rng:NextNumber(5, 9) * side, point[2]))
		end
		for _ = 1, zone.cables or 0 do
			makeCable(zoneFolder, zone, rng)
		end
		for _ = 1, zone.cabins or 0 do
			makeCabin(zoneFolder, zone, rng)
		end

		-- cenário (usa uma seed própria: mudar a arte não muda a rota)
		local decorFolder = Instance.new("Folder")
		decorFolder.Name = "Decor"
		decorFolder.Parent = zoneFolder
		Decor.zone({
			parent = decorFolder,
			zone = zone,
			rng = Random.new(seed * 31 + index),
			holds = holdPositions,
		})
		-- inimigos: só os pontos de nascimento; a IA (server/AI) cria e controla os modelos
		-- (lista em ordem fixa: a mesma seed sempre gera o mesmo poço)
		for _, entry in { { "Pendurado", zone.pendurados or 0 }, { "Rastejante", zone.rastejantes or 0 } } do
			local kind, count = entry[1] :: string, entry[2] :: number
			for _ = 1, count do
				table.insert(enemySpawns, {
					kind = kind,
					u = rng:NextNumber(0, PERIMETER),
					-- longe do começo da zona para não atacar quem acabou de chegar ao patamar
					y = rng:NextNumber(zone.startY + 25, zone.endY - 10),
					zoneIndex = index,
				})
			end
		end
	end

	local enemyFolder = Instance.new("Folder")
	enemyFolder.Name = "Inimigos"
	enemyFolder.Parent = folder

	folder.Parent = workspace
	return {
		folder = folder,
		enemyFolder = enemyFolder,
		fichaSpots = fichaSpots,
		enemySpawns = enemySpawns,
		lights = lights,
		checkpoints = checkpoints,
		topY = topY,
		spawnPosition = spawnPosition,
	}
end

return LevelGenerator
