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

local Decor = require(script.Parent:WaitForChild("Decor"))

export type EnemySpawn = {
	kind: string, -- "Pendurado" | "Rastejante"
	u: number,
	y: number,
	zoneIndex: number,
}

export type Level = {
	folder: Folder,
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
		local y = zone.startY + 3
		while y < zone.endY do
			hold(u, y, true)
			-- uma agarra-par ao lado da rota, nunca especial, para dar escolha às duas mãos
			if rng:NextNumber() < 0.5 then
				hold(u + rng:NextNumber(-2.5, 2.5), y + rng:NextNumber(0.8, 1.6), false)
			end
			y += rng:NextNumber(zone.stepMin, zone.stepMax)
			u += rng:NextNumber(-zone.lateral, zone.lateral)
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
		enemySpawns = enemySpawns,
		lights = lights,
		checkpoints = checkpoints,
		topY = topY,
		spawnPosition = spawnPosition,
	}
end

return LevelGenerator
