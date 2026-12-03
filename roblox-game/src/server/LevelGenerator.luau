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
local Zones = require(Shared:WaitForChild("Zones"))

export type Level = {
	folder: Folder,
	checkpoints: { Vector3 }, -- posição de renascimento por zona (índice = zona)
	topY: number,
	spawnPosition: Vector3,
}

local LevelGenerator = {}

local W = GameConfig.ShaftWidth
local HALF = W / 2
local WALL_THICKNESS = 2
local INNER = HALF -- face interna da parede
local SIDE = W -- comprimento de um lado no perímetro
local PERIMETER = SIDE * 4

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

-- u = posição ao longo do perímetro interno (0..PERIMETER). Retorna ponto na parede e direção para dentro.
local function perimeterPoint(u: number, y: number, inset: number): (Vector3, Vector3)
	u = u % PERIMETER
	local side = math.floor(u / SIDE)
	-- mantém longe das quinas exatas para a agarra não entrar na parede vizinha
	local t = math.clamp((u % SIDE) - SIDE / 2, -SIDE / 2 + 1.5, SIDE / 2 - 1.5)
	local d = INNER - inset
	if side == 0 then
		return Vector3.new(d, y, t), Vector3.new(-1, 0, 0)
	elseif side == 1 then
		return Vector3.new(-t, y, d), Vector3.new(0, 0, -1)
	elseif side == 2 then
		return Vector3.new(-d, y, -t), Vector3.new(1, 0, 0)
	else
		return Vector3.new(t, y, -d), Vector3.new(0, 0, 1)
	end
end

local function holdCFrame(pos: Vector3, inward: Vector3): CFrame
	return CFrame.lookAt(pos, pos + inward)
end

local function makeHold(parent: Instance, zone: Zones.Zone, u: number, y: number, rng: Random, allowSpecial: boolean)
	local pos, inward = perimeterPoint(u, y, 0.55)
	local width = rng:NextNumber(1.3, 2.1)
	local hold = newPart(parent, "Hold", Vector3.new(width, 0.7, 1.3), holdCFrame(pos, inward))
	hold.Material = zone.holdMaterial
	hold.Color = zone.holdColor

	if not allowSpecial then
		return hold
	end
	local roll = rng:NextNumber()
	if roll < zone.crumbleChance then
		hold:SetAttribute("Crumble", true)
		hold:SetAttribute("HomeCFrame", hold.CFrame)
		hold.Color = zone.holdColor:Lerp(Color3.fromRGB(70, 50, 35), 0.55)
		hold.Material = Enum.Material.Wood
		CollectionService:AddTag(hold, "CrumbleHold")
	elseif roll < zone.crumbleChance + zone.movingChance then
		hold.Color = zone.holdColor:Lerp(Color3.fromRGB(200, 170, 60), 0.5)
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
	return center + Vector3.new(0, 3.5, 0)
end

local function makeBeam(parent: Instance, zone: Zones.Zone, y: number, rng: Random)
	local alongX = rng:NextNumber() < 0.5
	local offset = rng:NextNumber(-HALF + 6, HALF - 6)
	local size = if alongX then Vector3.new(W, 1.2, 1.6) else Vector3.new(1.6, 1.2, W)
	local pos = if alongX then Vector3.new(0, y, offset) else Vector3.new(offset, y, 0)
	local beam = newPart(parent, "Beam", size, CFrame.new(pos))
	beam.Material = if zone.id == "galerias" then Enum.Material.WoodPlanks else Enum.Material.Metal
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

-- Silhueta humana magra presa à parede. Puramente visual; o cliente cuida do susto.
local function makeWatcher(parent: Instance, zone: Zones.Zone, rng: Random)
	local y = rng:NextNumber(zone.startY + 15, zone.endY - 10)
	local pos, inward = perimeterPoint(rng:NextNumber(0, PERIMETER), y, 0.6)
	local model = Instance.new("Model")
	model.Name = "Pendurado"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- chega inteiro no cliente (StreamingEnabled)
	local base = CFrame.lookAt(pos, pos + inward)
	local function piece(name: string, size: Vector3, offset: CFrame, shape: Enum.PartType?)
		local p = newPart(model, name, size, base * offset)
		p.Color = Color3.fromRGB(8, 8, 10)
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		if shape then
			p.Shape = shape
		end
		return p
	end
	local torso = piece("Torso", Vector3.new(1.3, 3.2, 0.5), CFrame.new(0, 0, 0))
	piece("Head", Vector3.new(1.1, 1.1, 1.1), CFrame.new(0, 2.3, 0.1), Enum.PartType.Ball)
	piece("ArmL", Vector3.new(0.35, 4, 0.35), CFrame.new(-1, 2.2, 0) * CFrame.Angles(0, 0, math.rad(-12)))
	piece("ArmR", Vector3.new(0.35, 4, 0.35), CFrame.new(1, 2.2, 0) * CFrame.Angles(0, 0, math.rad(12)))
	piece("Legs", Vector3.new(1, 3, 0.4), CFrame.new(0, -3, 0))
	local eyes = piece("Eyes", Vector3.new(0.6, 0.12, 0.05), CFrame.new(0, 2.4, -0.56))
	eyes.Material = Enum.Material.Neon
	eyes.Color = Color3.fromRGB(230, 230, 210)
	model.PrimaryPart = torso
	model.Parent = parent
	CollectionService:AddTag(model, "Pendurado")
end

local function makeFloorAndTop(parent: Instance, topY: number): Vector3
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
	local spawnPosition = makeFloorAndTop(folder, topY)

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
		end

		-- Rota garantida
		local y = zone.startY + 3
		while y < zone.endY do
			makeHold(zoneFolder, zone, u, y, rng, true)
			-- uma agarra-par ao lado da rota, nunca especial, para dar escolha às duas mãos
			if rng:NextNumber() < 0.5 then
				makeHold(zoneFolder, zone, u + rng:NextNumber(-2.5, 2.5), y + rng:NextNumber(0.8, 1.6), rng, false)
			end
			y += rng:NextNumber(zone.stepMin, zone.stepMax)
			u += rng:NextNumber(-zone.lateral, zone.lateral)
		end

		-- Agarras extras (rotas alternativas e armadilhas)
		local extras = math.floor((zone.endY - zone.startY) / 10 * zone.extraHolds)
		for _ = 1, extras do
			makeHold(zoneFolder, zone, rng:NextNumber(0, PERIMETER), rng:NextNumber(zone.startY + 2, zone.endY), rng, true)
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
		for _ = 1, zone.watchers or 0 do
			makeWatcher(zoneFolder, zone, rng)
		end
	end

	folder.Parent = workspace
	return {
		folder = folder,
		checkpoints = checkpoints,
		topY = topY,
		spawnPosition = spawnPosition,
	}
end

return LevelGenerator
