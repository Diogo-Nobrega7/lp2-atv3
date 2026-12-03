--!strict
-- Cenário procedural do Poço-7: dá identidade visual a cada zona sem mexer na jogabilidade.
--
-- Regras:
--   * Decoração NÃO colide e NÃO é atingida pela mira (CanQuery = false): nunca vira agarra falsa
--     nem bloqueia uma agarra de verdade. Exceções sólidas (broca, construções da superfície) são marcadas NoGrip.
--   * Props que avançam da parede só são colocados longe das agarras (`isClear`).
--   * Arte feita à mão substitui a procedural: coloque um Model em ServerStorage/Props com o mesmo nome
--     do prop (ex.: "Bunk", "Gear", "Lantern") e ele será clonado no lugar. Ver ARTE.md.
--
-- Tags lidas pelo cliente (Ambience.client): "Flicker" (luz que pisca), "Spin" (modelo que gira).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClimbConfig = require(Shared:WaitForChild("ClimbConfig"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local WallSpace = require(Shared:WaitForChild("WallSpace"))
local Zones = require(Shared:WaitForChild("Zones"))

local W = GameConfig.ShaftWidth
local HALF = W / 2
local PERIMETER = WallSpace.PERIMETER
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local DRILL_OFFSET = Vector3.new(-8, 0, 8)

export type Ctx = {
	parent: Instance,
	zone: Zones.Zone,
	rng: Random,
	holds: { Vector3 },
}

local Decor = {}

-- Utilidades ------------------------------------------------------------------------------------------

local function prop(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = size.X * size.Y * size.Z > 2
	p.Parent = parent
	return p
end

local function solid(p: Part): Part
	p.CanCollide = true
	p.CanQuery = true -- bloqueia a mira (não dá para agarrar "através" dele)
	CollectionService:AddTag(p, ClimbConfig.NoGripTag)
	return p
end

local function cylinder(parent: Instance, name: string, length: number, diameter: number, cf: CFrame, color: Color3, material: Enum.Material): Part
	-- cilindro do Roblox tem o eixo em X; `cf` descreve o eixo em -Z (como lookAt), então giramos
	local p = prop(parent, name, Vector3.new(length, diameter, diameter), cf * CFrame.Angles(0, math.pi / 2, 0), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function shade(c: Color3, rng: Random, amount: number): Color3
	local t = rng:NextNumber(-amount, amount)
	return if t < 0 then c:Lerp(Color3.new(0, 0, 0), -t) else c:Lerp(Color3.new(1, 1, 1), t)
end

-- CFrame na parede: -Z aponta para dentro do poço, +Z para dentro da parede, +Y para cima.
local function wallFrame(u: number, y: number, inset: number): CFrame
	local pos, inward = WallSpace.point(u, y, inset)
	return CFrame.lookAt(pos, pos + inward)
end

local function isClear(ctx: Ctx, pos: Vector3, radius: number): boolean
	for _, h in ctx.holds do
		if (h - pos).Magnitude < radius then
			return false
		end
	end
	return true
end

-- Procura um lugar na parede longe das agarras. Retorna nil se não achar em `tries` tentativas.
local function clearSpot(ctx: Ctx, radius: number, yMin: number, yMax: number, tries: number?): (number?, number?)
	for _ = 1, tries or 12 do
		local u = ctx.rng:NextNumber(0, PERIMETER)
		local y = ctx.rng:NextNumber(yMin, yMax)
		if isClear(ctx, (WallSpace.point(u, y, 1)), radius) then
			return u, y
		end
	end
	return nil, nil
end

local function addLight(
	part: BasePart,
	color: Color3,
	range: number,
	brightness: number,
	flicker: string?,
	shadows: boolean?
): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = shadows == true
	l.Parent = part
	if flicker then
		part:SetAttribute("FlickerStyle", flicker)
		CollectionService:AddTag(part, "Flicker")
	end
	return l
end

-- Arte feita à mão tem prioridade: ServerStorage/Props/<nome>
local function override(name: string, cf: CFrame, parent: Instance): boolean
	local folder = ServerStorage:FindFirstChild("Props")
	local template = folder and folder:FindFirstChild(name)
	if template and template:IsA("Model") then
		local clone = template:Clone()
		clone:PivotTo(cf)
		clone.Parent = parent
		return true
	end
	return false
end

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- chega inteiro no cliente (necessário para girar)
	m.Parent = parent
	return m
end

-- Paredes: faixas, manchas, escorridos -----------------------------------------------------------------

local function wallBand(ctx: Ctx, y: number, height: number, protrude: number, color: Color3, material: Enum.Material)
	local d = HALF - protrude / 2
	for _, spec in
		{
			{ Vector3.new(d, y, 0), Vector3.new(protrude, height, W) },
			{ Vector3.new(-d, y, 0), Vector3.new(protrude, height, W) },
			{ Vector3.new(0, y, d), Vector3.new(W, height, protrude) },
			{ Vector3.new(0, y, -d), Vector3.new(W, height, protrude) },
		}
	do
		prop(ctx.parent, "Band", spec[2], CFrame.new(spec[1]), color, material).CastShadow = false
	end
end

local function detailWalls(ctx: Ctx)
	local zone, rng = ctx.zone, ctx.rng
	local height = zone.endY - zone.startY

	-- remendos de cor/material: quebram a parede lisa
	for _ = 1, math.floor(height / 5) do
		local u, y = rng:NextNumber(0, PERIMETER), rng:NextNumber(zone.startY, zone.endY)
		local size = Vector3.new(rng:NextNumber(3, 10), rng:NextNumber(2, 8), 0.1)
		local p = prop(ctx.parent, "Patch", size, wallFrame(u, y, 0.05), shade(zone.wallColor, rng, 0.25), zone.wallMaterial)
		p.CastShadow = false
	end
	-- escorridos de umidade/ferrugem
	for _ = 1, math.floor(height / 10) do
		local u, y = rng:NextNumber(0, PERIMETER), rng:NextNumber(zone.startY, zone.endY)
		local len = rng:NextNumber(6, 20)
		local p = prop(
			ctx.parent,
			"Streak",
			Vector3.new(rng:NextNumber(0.4, 1.2), len, 0.06),
			wallFrame(u, y, 0.08),
			zone.wallColor:Lerp(Color3.fromRGB(20, 12, 8), 0.6),
			Enum.Material.SmoothPlastic
		)
		p.Transparency = 0.25
		p.CastShadow = false
	end
end

-- Zona 1: Câmara de Perfuração ----------------------------------------------------------------------------

local function dressCamara(ctx: Ctx)
	local zone, rng, parent = ctx.zone, ctx.rng, ctx.parent
	local rock = Color3.fromRGB(28, 26, 26)

	-- afloramentos de rocha
	for _ = 1, math.floor((zone.endY - zone.startY) / 6) do
		local u, y = clearSpot(ctx, 3, zone.startY + 2, zone.endY)
		if u and y then
			local size = Vector3.new(rng:NextNumber(2, 5), rng:NextNumber(1.5, 4), rng:NextNumber(1, 2.4))
			local cf = wallFrame(u, y, -size.Z / 2 + 0.7)
				* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(-0.4, 0.4), rng:NextNumber(-0.8, 0.8))
			prop(parent, "Outcrop", size, cf, shade(rock, rng, 0.2), Enum.Material.Basalt)
		end
	end

	-- vergalhões retorcidos saindo da rocha
	for _ = 1, 22 do
		local u, y = clearSpot(ctx, 2.5, zone.startY + 1, zone.endY)
		if u and y then
			local base = wallFrame(u, y, 0)
			for _ = 1, rng:NextInteger(2, 4) do
				local len = rng:NextNumber(1.2, 3)
				local dir = base * CFrame.Angles(rng:NextNumber(-0.6, 0.6), rng:NextNumber(-0.6, 0.6), 0)
				cylinder(
					parent,
					"Rebar",
					len,
					0.18,
					dir * CFrame.new(rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.5, 0.5), -len / 2),
					Color3.fromRGB(95, 55, 35),
					Enum.Material.CorrodedMetal
				)
			end
		end
	end

	-- luzes de emergência vermelhas
	for i = 1, 7 do
		local u, y = clearSpot(ctx, 2.5, zone.startY + 4, zone.endY - 4)
		if u and y then
			local cf = wallFrame(u, y, 0.25)
			if not override("EmergencyLamp", cf, parent) then
				prop(parent, "LampHousing", Vector3.new(0.9, 0.6, 0.5), cf, Color3.fromRGB(40, 40, 40), Enum.Material.Metal)
				local bulb = prop(
					parent,
					"LampBulb",
					Vector3.new(0.6, 0.35, 0.1),
					cf * CFrame.new(0, 0, -0.28),
					zone.lightColor,
					Enum.Material.Neon
				)
				addLight(bulb, zone.lightColor, 18, 1.6, if i % 3 == 0 then "broken" else "pulse", i == 1)
			end
		end
	end

	-- a broca e as poças, só no fundo
	if zone.startY <= 0 then
		-- fora do centro: o jogador nasce em (0, 3, 0)
		local base = CFrame.new(DRILL_OFFSET)
		if not override("Drill", base, parent) then
			local drill = model(parent, "Drill")
			solid(prop(drill, "DrillBase", Vector3.new(10, 1.5, 10), base * CFrame.new(0, 0.75, 0), Color3.fromRGB(60, 55, 50), Enum.Material.DiamondPlate))
			local column = cylinder(drill, "DrillColumn", 26, 2.2, base * CFrame.new(0, 14, 0) * CFrame.Angles(math.pi / 2, 0, 0), Color3.fromRGB(90, 85, 80), Enum.Material.Metal)
			solid(column)
			for k = 0, 5 do
				-- anéis da broca
				cylinder(drill, "DrillRing", 0.5, 3, base * CFrame.new(0, 3 + k * 4, 0) * CFrame.Angles(math.pi / 2, 0, 0), Color3.fromRGB(150, 110, 40), Enum.Material.Metal)
			end
			-- estrutura de sustentação
			for _, corner in { Vector3.new(4, 0, 4), Vector3.new(-4, 0, 4), Vector3.new(4, 0, -4), Vector3.new(-4, 0, -4) } do
				local top = DRILL_OFFSET + Vector3.new(0, 20, 0)
				local bottom = DRILL_OFFSET + corner + Vector3.new(0, 1.5, 0)
				local len = (top - bottom).Magnitude
				prop(drill, "DrillStrut", Vector3.new(0.5, 0.5, len), CFrame.lookAt((top + bottom) / 2, top), Color3.fromRGB(150, 110, 40), Enum.Material.Metal)
			end
			local beacon = prop(drill, "DrillLight", Vector3.new(0.8, 0.8, 0.8), base * CFrame.new(0, 27.5, 0), Color3.fromRGB(255, 60, 30), Enum.Material.Neon)
			beacon.Shape = Enum.PartType.Ball
			addLight(beacon, Color3.fromRGB(255, 60, 30), 30, 2, "pulse", true)
		end
		for _ = 1, 6 do
			local pos = Vector3.new(rng:NextNumber(-HALF + 3, HALF - 3), 0.04, rng:NextNumber(-HALF + 3, HALF - 3))
			if (pos - DRILL_OFFSET).Magnitude > 7 and pos.Magnitude > 4 then
				local puddle = prop(
					parent,
					"Puddle",
					Vector3.new(0.08, rng:NextNumber(3, 7), rng:NextNumber(3, 7)),
					CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2),
					Color3.fromRGB(30, 34, 40),
					Enum.Material.Glass
				)
				puddle.Shape = Enum.PartType.Cylinder
				puddle.Reflectance = 0.25
				puddle.Transparency = 0.2
			end
		end
	end
end

-- Zona 2: Galerias ------------------------------------------------------------------------------------------

local WOOD = Color3.fromRGB(96, 70, 46)

local function scaffold(ctx: Ctx, u: number, y: number)
	local cf = wallFrame(u, y, 0.6)
	if override("Scaffold", cf, ctx.parent) then
		return
	end
	local m = model(ctx.parent, "Scaffold")
	local h, w = 9, 6
	for _, x in { -w / 2, w / 2 } do
		prop(m, "Post", Vector3.new(0.45, h, 0.45), cf * CFrame.new(x, 0, -1.2), shade(WOOD, ctx.rng, 0.15), Enum.Material.Wood)
		prop(m, "Post", Vector3.new(0.45, h, 0.45), cf * CFrame.new(x, 0, 0), shade(WOOD, ctx.rng, 0.15), Enum.Material.Wood)
	end
	for _, yy in { -h / 2 + 0.5, 0, h / 2 - 0.5 } do
		prop(m, "Bar", Vector3.new(w + 0.4, 0.3, 0.3), cf * CFrame.new(0, yy, -1.2), WOOD, Enum.Material.Wood)
	end
	prop(m, "Plank", Vector3.new(w + 0.6, 0.18, 1.6), cf * CFrame.new(0, 0.2, -0.6), shade(WOOD, ctx.rng, 0.1), Enum.Material.WoodPlanks)
	prop(m, "Brace", Vector3.new(0.22, math.sqrt(w * w + h * h) - 0.6, 0.22), cf * CFrame.new(0, 0, -1.25) * CFrame.Angles(0, 0, math.atan2(w, h)), WOOD, Enum.Material.Wood)
end

local function lantern(ctx: Ctx, u: number, y: number, color: Color3)
	local cf = wallFrame(u, y, 0)
	if override("Lantern", cf, ctx.parent) then
		return
	end
	local m = model(ctx.parent, "Lantern")
	prop(m, "Bracket", Vector3.new(0.15, 0.15, 1.3), cf * CFrame.new(0, 0, -0.65), Color3.fromRGB(30, 30, 30), Enum.Material.Metal)
	prop(m, "Chain", Vector3.new(0.06, 0.8, 0.06), cf * CFrame.new(0, -0.4, -1.25), Color3.fromRGB(30, 30, 30), Enum.Material.Metal)
	prop(m, "Cage", Vector3.new(0.55, 0.7, 0.55), cf * CFrame.new(0, -1.1, -1.25), Color3.fromRGB(25, 25, 25), Enum.Material.Metal).Transparency = 0.5
	local glass = prop(m, "Flame", Vector3.new(0.3, 0.4, 0.3), cf * CFrame.new(0, -1.1, -1.25), color, Enum.Material.Neon)
	addLight(glass, color, 16, 1.3, "candle", false)
end

local function dressGalerias(ctx: Ctx)
	local zone, rng = ctx.zone, ctx.rng
	-- vigas de madeira encostadas na parede (escoramento da mina)
	local y = zone.startY + rng:NextNumber(10, 20)
	while y < zone.endY - 5 do
		wallBand(ctx, y, 0.9, 0.4, shade(WOOD, rng, 0.1), Enum.Material.WoodPlanks)
		y += rng:NextNumber(22, 32)
	end
	for _ = 1, 8 do
		local u, yy = clearSpot(ctx, 6, zone.startY + 8, zone.endY - 8, 20)
		if u and yy then
			scaffold(ctx, u, yy)
		end
	end
	for _ = 1, 11 do
		local u, yy = clearSpot(ctx, 3, zone.startY + 4, zone.endY - 4)
		if u and yy then
			lantern(ctx, u, yy, zone.lightColor)
		end
	end
	-- trilhos de carrinho de mina pendurados no vazio
	for _ = 1, 3 do
		local u, yy = clearSpot(ctx, 7, zone.startY + 10, zone.endY - 10, 20)
		if u and yy then
			local cf = wallFrame(u, yy, 0.3) * CFrame.Angles(rng:NextNumber(-0.5, -0.2), 0, rng:NextNumber(-0.5, 0.5))
			local len = rng:NextNumber(6, 10)
			for _, x in { -0.7, 0.7 } do
				prop(ctx.parent, "Rail", Vector3.new(0.15, 0.2, len), cf * CFrame.new(x, 0, -len / 2), Color3.fromRGB(70, 60, 55), Enum.Material.CorrodedMetal)
			end
			for k = 0, math.floor(len / 1.2) do
				prop(ctx.parent, "Sleeper", Vector3.new(2, 0.15, 0.35), cf * CFrame.new(0, -0.15, -0.5 - k * 1.2), WOOD, Enum.Material.Wood)
			end
		end
	end
end

-- Zona 3: Usina -----------------------------------------------------------------------------------------------

local function gear(ctx: Ctx, u: number, y: number, radius: number)
	local cf = wallFrame(u, y, 0.5)
	local m = model(ctx.parent, "Gear")
	if not override("Gear", cf, m) then
		local steel = Color3.fromRGB(85, 80, 75)
		cylinder(m, "Disc", 0.6, radius * 2, cf, steel, Enum.Material.Metal)
		cylinder(m, "Hub", 0.9, radius * 0.5, cf * CFrame.new(0, 0, -0.2), Color3.fromRGB(150, 120, 40), Enum.Material.Metal)
		local teeth = math.floor(radius * 3)
		for k = 1, teeth do
			local a = k / teeth * math.pi * 2
			prop(m, "Tooth", Vector3.new(0.7, 0.9, 0.6), cf * CFrame.Angles(0, 0, a) * CFrame.new(0, radius + 0.3, 0), steel, Enum.Material.Metal)
		end
		for k = 1, 4 do
			prop(m, "Spoke", Vector3.new(0.4, radius * 1.7, 0.3), cf * CFrame.new(0, 0, -0.35) * CFrame.Angles(0, 0, k * math.pi / 4), Color3.fromRGB(60, 56, 52), Enum.Material.Metal)
		end
	end
	-- o cliente gira o modelo em torno do eixo X do pivô
	m.WorldPivot = cf * CFrame.Angles(0, math.pi / 2, 0)
	m:SetAttribute("SpinSpeed", (if ctx.rng:NextNumber() < 0.5 then -1 else 1) * ctx.rng:NextNumber(0.2, 0.8))
	CollectionService:AddTag(m, "Spin")
end

local function dressUsina(ctx: Ctx)
	local zone, rng = ctx.zone, ctx.rng
	-- faixas de perigo amarelo/preto
	local y = zone.startY + rng:NextNumber(20, 40)
	while y < zone.endY - 10 do
		wallBand(ctx, y, 1.2, 0.25, zone.accent, Enum.Material.SmoothPlastic)
		wallBand(ctx, y + 0.95, 0.35, 0.28, Color3.fromRGB(20, 20, 20), Enum.Material.SmoothPlastic)
		wallBand(ctx, y - 0.95, 0.35, 0.28, Color3.fromRGB(20, 20, 20), Enum.Material.SmoothPlastic)
		y += rng:NextNumber(60, 90)
	end
	for _ = 1, 6 do
		local radius = rng:NextNumber(3, 6)
		local u, yy = clearSpot(ctx, radius + 2.5, zone.startY + 10, zone.endY - 10, 25)
		if u and yy then
			gear(ctx, u, yy, radius)
		end
	end
	-- canos frios (cinza, não queimam) com flanges
	for _ = 1, 14 do
		local u = rng:NextNumber(0, PERIMETER)
		local len = rng:NextNumber(15, 40)
		local yy = rng:NextNumber(zone.startY + 5, zone.endY - len)
		local clear = true
		for k = 0, math.floor(len / 3) do
			if not isClear(ctx, (WallSpace.point(u, yy + k * 3, 1)), 1.8) then
				clear = false
				break
			end
		end
		if not clear then
			continue
		end
		local base = wallFrame(u, yy + len / 2, 0.55)
		local axis = base * CFrame.Angles(math.pi / 2, 0, 0) -- eixo -Z aponta para cima
		cylinder(ctx.parent, "Pipe", len, 0.8, axis, Color3.fromRGB(110, 110, 105), Enum.Material.Metal)
		for k = 0, math.floor(len / 8) do
			cylinder(ctx.parent, "Flange", 0.3, 1.1, axis * CFrame.new(0, 0, len / 2 - k * 8), Color3.fromRGB(80, 80, 76), Enum.Material.Metal)
		end
	end
	-- respiros de vapor
	for _ = 1, 6 do
		local u, yy = clearSpot(ctx, 3, zone.startY + 5, zone.endY - 5)
		if u and yy then
			local cf = wallFrame(u, yy, 0.15)
			local grate = prop(ctx.parent, "Vent", Vector3.new(1.6, 1, 0.3), cf, Color3.fromRGB(40, 40, 40), Enum.Material.DiamondPlate)
			local att = Instance.new("Attachment")
			att.CFrame = CFrame.new(0, 0, -0.2)
			att.Parent = grate
			local steam = Instance.new("ParticleEmitter")
			steam.Texture = SMOKE_TEXTURE
			steam.Color = ColorSequence.new(Color3.fromRGB(200, 190, 180))
			steam.LightInfluence = 1
			steam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 4) })
			steam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
			steam.Lifetime = NumberRange.new(1.5, 2.5)
			steam.Rate = 10
			steam.Speed = NumberRange.new(4, 7)
			steam.SpreadAngle = Vector2.new(12, 12)
			steam.EmissionDirection = Enum.NormalId.Front
			steam.Acceleration = Vector3.new(0, 3, 0)
			steam.Parent = att
		end
	end
	-- lâmpadas de sódio
	for i = 1, 9 do
		local u, yy = clearSpot(ctx, 3, zone.startY + 4, zone.endY - 4)
		if u and yy then
			local cf = wallFrame(u, yy, 0.3)
			if not override("SodiumLamp", cf, ctx.parent) then
				prop(ctx.parent, "LampArm", Vector3.new(0.2, 0.2, 1), cf * CFrame.new(0, 0.4, -0.3), Color3.fromRGB(35, 35, 35), Enum.Material.Metal)
				prop(ctx.parent, "LampShade", Vector3.new(1.1, 0.3, 0.8), cf * CFrame.new(0, 0.6, -0.9), Color3.fromRGB(45, 45, 45), Enum.Material.Metal)
				local bulb = prop(ctx.parent, "LampBulb", Vector3.new(0.6, 0.2, 0.4), cf * CFrame.new(0, 0.4, -0.9), zone.lightColor, Enum.Material.Neon)
				addLight(bulb, zone.lightColor, 20, 1.4, if i % 4 == 0 then "broken" else nil, i % 3 == 0)
			end
		end
	end
end

-- Zona 4: Alojamentos -----------------------------------------------------------------------------------------

local function bunk(ctx: Ctx, u: number, y: number)
	local cf = wallFrame(u, y, 0)
	if override("Bunk", cf, ctx.parent) then
		return
	end
	local m = model(ctx.parent, "Bunk")
	local frame = Color3.fromRGB(60, 62, 66)
	local w, d = 6.5, 2.6
	for _, x in { -w / 2, w / 2 } do
		prop(m, "Leg", Vector3.new(0.2, 5, 0.2), cf * CFrame.new(x, 0, -d), frame, Enum.Material.Metal)
	end
	for _, yy in { -2, 0.8 } do
		prop(m, "Frame", Vector3.new(w + 0.2, 0.2, d), cf * CFrame.new(0, yy, -d / 2), frame, Enum.Material.Metal)
		prop(m, "Mattress", Vector3.new(w - 0.3, 0.4, d - 0.3), cf * CFrame.new(0, yy + 0.3, -d / 2), shade(Color3.fromRGB(95, 90, 75), ctx.rng, 0.2), Enum.Material.Fabric)
	end
	-- lençol caído
	prop(m, "Sheet", Vector3.new(2, 2.4, 0.08), cf * CFrame.new(ctx.rng:NextNumber(-2, 2), -0.4, -d - 0.05), Color3.fromRGB(150, 145, 130), Enum.Material.Fabric)
end

local function dressAlojamentos(ctx: Ctx)
	local zone, rng = ctx.zone, ctx.rng
	for _ = 1, 10 do
		local u, y = clearSpot(ctx, 5.5, zone.startY + 6, zone.endY - 6, 25)
		if u and y then
			bunk(ctx, u, y)
		end
	end
	-- portas que não levam a lugar nenhum
	for _ = 1, 7 do
		local u, y = clearSpot(ctx, 3.5, zone.startY + 5, zone.endY - 5)
		if u and y then
			local cf = wallFrame(u, y, 0.1)
			prop(ctx.parent, "DoorFrame", Vector3.new(3.4, 6.4, 0.25), cf, Color3.fromRGB(70, 72, 76), Enum.Material.Metal)
			prop(ctx.parent, "Door", Vector3.new(2.8, 6, 0.2), cf * CFrame.new(0, -0.1, -0.1), shade(Color3.fromRGB(70, 80, 90), rng, 0.15), Enum.Material.Metal)
			prop(ctx.parent, "DoorNumber", Vector3.new(0.6, 0.4, 0.05), cf * CFrame.new(0, 2.3, -0.23), Color3.fromRGB(200, 195, 180), Enum.Material.SmoothPlastic)
		end
	end
	-- varais com roupas
	for _ = 1, 7 do
		local u, y = clearSpot(ctx, 4, zone.startY + 5, zone.endY - 5)
		if u and y then
			local cf = wallFrame(u, y, 0.8)
			prop(ctx.parent, "Line", Vector3.new(5, 0.05, 0.05), cf, Color3.fromRGB(40, 40, 40), Enum.Material.SmoothPlastic)
			for k = 1, rng:NextInteger(2, 4) do
				prop(
					ctx.parent,
					"Cloth",
					Vector3.new(rng:NextNumber(0.8, 1.4), rng:NextNumber(1.2, 2.2), 0.06),
					cf * CFrame.new(-2.5 + k * 1.2, -0.9, 0) * CFrame.Angles(0, 0, rng:NextNumber(-0.1, 0.1)),
					shade(Color3.fromRGB(110, 100, 85), rng, 0.3),
					Enum.Material.Fabric
				)
			end
		end
	end
	-- papéis e avisos colados
	for _ = 1, 30 do
		local u, y = rng:NextNumber(0, PERIMETER), rng:NextNumber(zone.startY, zone.endY)
		local p = prop(ctx.parent, "Paper", Vector3.new(0.8, 1.1, 0.03), wallFrame(u, y, 0.03) * CFrame.Angles(0, 0, rng:NextNumber(-0.3, 0.3)), shade(Color3.fromRGB(200, 195, 170), rng, 0.15), Enum.Material.SmoothPlastic)
		p.CastShadow = false
	end
	-- tubos fluorescentes (frios, falhando)
	for i = 1, 11 do
		local u, y = clearSpot(ctx, 2.5, zone.startY + 4, zone.endY - 4)
		if u and y then
			local cf = wallFrame(u, y, 0.2)
			prop(ctx.parent, "TubeHousing", Vector3.new(4, 0.35, 0.35), cf, Color3.fromRGB(180, 180, 175), Enum.Material.SmoothPlastic)
			local tube = prop(ctx.parent, "Tube", Vector3.new(3.6, 0.18, 0.18), cf * CFrame.new(0, -0.15, -0.15), zone.lightColor, Enum.Material.Neon)
			addLight(tube, zone.lightColor, 16, 1.1, if i % 2 == 0 then "broken" else "buzz", i % 4 == 0)
		end
	end
end

-- Zona 5: Duto de Ventilação ----------------------------------------------------------------------------------

local function fan(ctx: Ctx, y: number)
	local cf = CFrame.new(0, y, 0) * CFrame.Angles(-math.pi / 2, 0, 0) -- eixo -Z para cima
	local m = model(ctx.parent, "Fan")
	if not override("Fan", cf, m) then
		local steel = Color3.fromRGB(120, 125, 130)
		cylinder(m, "Hub", 1.5, 4, cf, Color3.fromRGB(70, 72, 76), Enum.Material.Metal)
		local bladeLen = HALF - 6 -- não chega em quem está nas paredes
		for k = 1, 4 do
			local a = k * math.pi / 2
			prop(m, "Blade", Vector3.new(bladeLen, 0.25, 3), cf * CFrame.Angles(0, 0, a) * CFrame.new(bladeLen / 2 + 1.5, 0, 0) * CFrame.Angles(0.35, 0, 0), steel, Enum.Material.Metal)
		end
		-- suportes até as paredes
		for _, dir in { Vector3.xAxis, -Vector3.xAxis } do
			local strut = prop(m, "Strut", Vector3.new(HALF - 2, 0.6, 0.6), CFrame.new(dir * (HALF / 2 + 1) + Vector3.new(0, y - 1.2, 0)), Color3.fromRGB(60, 62, 66), Enum.Material.Metal)
			strut.CastShadow = true
		end
	end
	m.WorldPivot = cf * CFrame.Angles(0, math.pi / 2, 0)
	m:SetAttribute("SpinSpeed", ctx.rng:NextNumber(0.15, 0.4))
	CollectionService:AddTag(m, "Spin")
end

local function dressVentilacao(ctx: Ctx)
	local zone = ctx.zone
	-- anéis estruturais do duto
	local y = zone.startY + 6
	while y < zone.endY do
		wallBand(ctx, y, 0.5, 0.35, Color3.fromRGB(70, 76, 84), Enum.Material.Metal)
		y += 10
	end
	fan(ctx, zone.startY + (zone.endY - zone.startY) * 0.45)
	fan(ctx, zone.endY - 28)
	-- grelhas
	for _ = 1, 9 do
		local u, yy = clearSpot(ctx, 3, zone.startY + 4, zone.endY - 4)
		if u and yy then
			local cf = wallFrame(u, yy, 0.12)
			prop(ctx.parent, "GrillFrame", Vector3.new(2.4, 1.6, 0.2), cf, Color3.fromRGB(50, 54, 60), Enum.Material.Metal)
			for k = -2, 2 do
				prop(ctx.parent, "Slat", Vector3.new(2.2, 0.12, 0.12), cf * CFrame.new(0, k * 0.28, -0.12), Color3.fromRGB(90, 96, 104), Enum.Material.Metal)
			end
		end
	end
	-- luzes frias
	for i = 1, 8 do
		local u, yy = clearSpot(ctx, 2.5, zone.startY + 4, zone.endY - 4)
		if u and yy then
			local bulb = prop(ctx.parent, "ColdLight", Vector3.new(0.8, 0.8, 0.2), wallFrame(u, yy, 0.15), zone.lightColor, Enum.Material.Neon)
			addLight(bulb, zone.lightColor, 18, 1, if i == 3 then "broken" else nil, i % 3 == 0)
		end
	end
	-- luz do céu vindo de cima
	local sky = prop(ctx.parent, "SkyGlow", Vector3.new(1, 1, 1), CFrame.new(0, zone.endY - 2, 0), zone.lightColor, Enum.Material.SmoothPlastic)
	sky.Transparency = 1
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 70
	spot.Range = 60
	spot.Brightness = 2
	spot.Color = Color3.fromRGB(190, 210, 255)
	spot.Shadows = true
	spot.Parent = sky
end

-- Zona: Cisterna --------------------------------------------------------------------------------------------

local function dressCisterna(ctx: Ctx)
	local zone, rng = ctx.zone, ctx.rng
	-- marcas de nível d'água: faixas de limo verde em alturas diferentes
	local y = zone.startY + rng:NextNumber(10, 25)
	while y < zone.endY - 8 do
		wallBand(ctx, y, rng:NextNumber(1.5, 4), 0.06, Color3.fromRGB(34, 58, 44), Enum.Material.Slate)
		y += rng:NextNumber(30, 60)
	end
	-- limo escorrendo
	for _ = 1, 40 do
		local u, yy = rng:NextNumber(0, PERIMETER), rng:NextNumber(zone.startY, zone.endY)
		local p = prop(
			ctx.parent,
			"Algae",
			Vector3.new(rng:NextNumber(0.6, 2), rng:NextNumber(3, 12), 0.06),
			wallFrame(u, yy, 0.07),
			shade(Color3.fromRGB(40, 70, 50), rng, 0.2),
			Enum.Material.Slate
		)
		p.CastShadow = false
	end
	-- anéis de tanque rebitados
	for _ = 1, 3 do
		local yy = rng:NextNumber(zone.startY + 20, zone.endY - 20)
		wallBand(ctx, yy, 0.8, 0.4, Color3.fromRGB(70, 74, 70), Enum.Material.CorrodedMetal)
	end
	-- medidores de nível (tubos de vidro com "água" e escala)
	for _ = 1, 5 do
		local u, yy = clearSpot(ctx, 3, zone.startY + 8, zone.endY - 8)
		if u and yy then
			local cf = wallFrame(u, yy, 0.4)
			prop(ctx.parent, "GaugeTube", Vector3.new(0.5, 6, 0.5), cf, Color3.fromRGB(170, 200, 200), Enum.Material.Glass).Transparency = 0.5
			local level = rng:NextNumber(0.5, 4)
			local water = prop(ctx.parent, "GaugeWater", Vector3.new(0.35, level, 0.35), cf * CFrame.new(0, -3 + level / 2, 0), zone.lightColor, Enum.Material.Neon)
			water.Transparency = 0.4
			for k = -2, 2 do
				prop(ctx.parent, "GaugeMark", Vector3.new(0.5, 0.06, 0.04), cf * CFrame.new(0.55, k * 1.2, 0.1), Color3.fromRGB(200, 190, 160), Enum.Material.SmoothPlastic)
			end
		end
	end
	-- registros de volante grandes (decorativos) e canos verdes
	for _ = 1, 8 do
		local u, yy = clearSpot(ctx, 3.5, zone.startY + 5, zone.endY - 5)
		if u and yy then
			local cf = wallFrame(u, yy, 0.6)
			cylinder(ctx.parent, "ValvePipe", 1.2, 0.9, cf, Color3.fromRGB(50, 80, 70), Enum.Material.CorrodedMetal)
			local wheelCF = cf * CFrame.new(0, 0, -0.8)
			cylinder(ctx.parent, "ValveWheel", 0.15, 2.2, wheelCF, Color3.fromRGB(150, 40, 35), Enum.Material.Metal)
		end
	end
	-- luzes ciano protegidas (de navio)
	for i = 1, 9 do
		local u, yy = clearSpot(ctx, 2.5, zone.startY + 4, zone.endY - 4)
		if u and yy then
			local cf = wallFrame(u, yy, 0.3)
			prop(ctx.parent, "LampCage", Vector3.new(0.9, 1.1, 0.6), cf, Color3.fromRGB(40, 50, 48), Enum.Material.DiamondPlate)
			local bulb = prop(ctx.parent, "LampBulb", Vector3.new(0.6, 0.7, 0.3), cf * CFrame.new(0, 0, -0.3), zone.lightColor, Enum.Material.Neon)
			addLight(bulb, zone.lightColor, 18, 1.2, if i % 3 == 0 then "pulse" else nil, i % 3 == 1)
		end
	end
	-- goteira geral no ar (pingos caindo pelo poço)
	local anchor = prop(ctx.parent, "DripAnchor", Vector3.new(W - 4, 1, W - 4), CFrame.new(0, zone.endY - 2, 0), Color3.new(), Enum.Material.SmoothPlastic)
	anchor.Transparency = 1
	local drip = Instance.new("ParticleEmitter")
	drip.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	drip.Color = ColorSequence.new(Color3.fromRGB(170, 220, 215))
	drip.Size = NumberSequence.new(0.07)
	drip.Squash = NumberSequence.new(-1)
	drip.Lifetime = NumberRange.new(5, 7)
	drip.Rate = 25
	drip.Speed = NumberRange.new(0, 0)
	drip.Acceleration = Vector3.new(0, -12, 0)
	drip.LightInfluence = 1
	drip.Shape = Enum.ParticleEmitterShape.Box
	drip.Parent = anchor
end

-- Zona: Poço do Elevador --------------------------------------------------------------------------------------

local function dressElevador(ctx: Ctx)
	local zone, rng = ctx.zone, ctx.rng
	-- trilhos-guia verticais em duas paredes opostas
	for _, u in { PERIMETER * 0.125 + rng:NextNumber(-6, 6), PERIMETER * 0.625 + rng:NextNumber(-6, 6) } do
		for _, du in { -2.5, 2.5 } do
			local cf = wallFrame(u + du, zone.startY + (zone.endY - zone.startY) / 2, 0.35)
			prop(ctx.parent, "GuideRail", Vector3.new(0.4, zone.endY - zone.startY, 0.6), cf, Color3.fromRGB(80, 78, 74), Enum.Material.Metal).CastShadow = false
		end
	end
	-- portas de pavimento (cada uma com número de andar), a cada ~25 studs
	local floorNumber = -24
	local y = zone.startY + 12
	while y < zone.endY - 8 do
		local u = rng:NextNumber(0, PERIMETER)
		if isClear(ctx, (WallSpace.point(u, y, 1)), 4) then
			local cf = wallFrame(u, y, 0.1)
			prop(ctx.parent, "LandingFrame", Vector3.new(5, 7.5, 0.3), cf, Color3.fromRGB(110, 100, 85), Enum.Material.Metal)
			for _, side in { -1, 1 } do
				prop(ctx.parent, "LandingDoor", Vector3.new(2.1, 7, 0.2), cf * CFrame.new(side * 1.15, -0.1, -0.12), Color3.fromRGB(150, 135, 105), Enum.Material.Metal)
			end
			local plate = prop(ctx.parent, "FloorPlate", Vector3.new(1.4, 0.8, 0.06), cf * CFrame.new(0, 4.4, -0.2), Color3.fromRGB(30, 30, 30), Enum.Material.SmoothPlastic)
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Front
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 60
			gui.Parent = plate
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Font = Enum.Font.SpecialElite
			label.TextScaled = true
			label.TextColor3 = Color3.fromRGB(230, 200, 120)
			label.Text = tostring(floorNumber)
			label.Parent = gui
			-- lâmpada de chamada acima da porta
			local call = prop(ctx.parent, "CallLamp", Vector3.new(0.4, 0.4, 0.1), cf * CFrame.new(0, 5.1, -0.2), zone.accent, Enum.Material.Neon)
			addLight(call, zone.accent, 8, 0.8, "pulse")
		end
		floorNumber += 1
		y += rng:NextNumber(22, 28)
	end
	-- contrapeso parado (bloco pesado num trilho)
	for _ = 1, 2 do
		local u, yy = clearSpot(ctx, 4, zone.startY + 20, zone.endY - 20)
		if u and yy then
			local cf = wallFrame(u, yy, 1)
			prop(ctx.parent, "Counterweight", Vector3.new(3, 5, 1.4), cf, Color3.fromRGB(60, 58, 54), Enum.Material.CorrodedMetal)
			prop(ctx.parent, "CounterStripe", Vector3.new(3.05, 0.5, 1.45), cf * CFrame.new(0, 1.5, 0), zone.accent, Enum.Material.SmoothPlastic)
		end
	end
	-- lâmpadas incandescentes em gaiola
	for i = 1, 10 do
		local u, yy = clearSpot(ctx, 2.5, zone.startY + 4, zone.endY - 4)
		if u and yy then
			local cf = wallFrame(u, yy, 0.3)
			prop(ctx.parent, "Socket", Vector3.new(0.4, 0.4, 0.5), cf, Color3.fromRGB(35, 30, 26), Enum.Material.Metal)
			local bulb = prop(ctx.parent, "Bulb", Vector3.new(0.45, 0.6, 0.45), cf * CFrame.new(0, -0.35, -0.3), zone.lightColor, Enum.Material.Neon)
			addLight(bulb, zone.lightColor, 17, 1.1, if i % 3 == 0 then "candle" elseif i % 5 == 0 then "broken" else nil, i % 4 == 0)
		end
	end
	-- casa de máquinas no topo: polia grande
	local pulleyCF = CFrame.new(0, zone.endY - 6, 0) * CFrame.Angles(0, 0, math.pi / 2)
	local m = model(ctx.parent, "Pulley")
	cylinder(m, "PulleyWheel", 0.8, 9, pulleyCF * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(90, 84, 76), Enum.Material.Metal)
	prop(m, "PulleyBeam", Vector3.new(W, 1, 1.2), CFrame.new(0, zone.endY - 6, 0), Color3.fromRGB(60, 56, 50), Enum.Material.Metal)
end

-- API ---------------------------------------------------------------------------------------------------------

local DRESSERS: { [string]: (Ctx) -> () } = {
	camara = dressCamara,
	galerias = dressGalerias,
	usina = dressUsina,
	cisterna = dressCisterna,
	alojamentos = dressAlojamentos,
	elevador = dressElevador,
	ventilacao = dressVentilacao,
}

function Decor.zone(ctx: Ctx)
	detailWalls(ctx)
	local dresser = DRESSERS[ctx.zone.id]
	if dresser then
		dresser(ctx)
	end
end

-- Patamar: corrimão, luminária e placa na parede
function Decor.ledge(parent: Instance, ledge: BasePart, zone: Zones.Zone)
	local depth = ledge.Size.Z
	local width = ledge.Size.X
	local rail = Color3.fromRGB(190, 150, 40)
	-- corrimão na borda (lado -Z = centro do poço), com uma abertura no meio para subir
	for _, x in { -width / 2 + 0.2, -1.6, 1.6, width / 2 - 0.2 } do
		prop(parent, "RailPost", Vector3.new(0.2, 3, 0.2), ledge.CFrame * CFrame.new(x, 2, -depth / 2 + 0.2), rail, Enum.Material.Metal)
	end
	for _, side in { -1, 1 } do
		local len = width / 2 - 1.6
		prop(
			parent,
			"Rail",
			Vector3.new(len, 0.15, 0.15),
			ledge.CFrame * CFrame.new(side * (1.6 + len / 2), 3.4, -depth / 2 + 0.2),
			rail,
			Enum.Material.Metal
		)
	end
	-- luminária gaiola na parede
	local lampCF = ledge.CFrame * CFrame.new(0, 6, depth / 2 - 0.3)
	prop(parent, "LedgeLampCage", Vector3.new(1, 1, 0.6), lampCF, Color3.fromRGB(30, 30, 30), Enum.Material.Metal).Transparency = 0.4
	local bulb = prop(parent, "LedgeLamp", Vector3.new(0.5, 0.5, 0.5), lampCF, Color3.fromRGB(255, 210, 150), Enum.Material.Neon)
	bulb.Shape = Enum.PartType.Ball
	addLight(bulb, Color3.fromRGB(255, 200, 140), 22, 1.6, "candle", true)
	-- placa da zona na parede
	local plaque = prop(parent, "Plaque", Vector3.new(8, 1.6, 0.15), ledge.CFrame * CFrame.new(0, 3.6, depth / 2 - 0.08), Color3.fromRGB(30, 34, 30), Enum.Material.Metal)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 1
	gui.Parent = plaque
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.SpecialElite
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(225, 215, 190)
	label.Text = zone.title
	label.Parent = gui
end

-- Superfície: canteiro de obras abandonado ao amanhecer
function Decor.surface(parent: Instance, topY: number, rng: Random)
	local outer = HALF + 2
	-- cerca de obra em volta da boca
	local r = outer + 5
	local postCount = 28
	for k = 0, postCount - 1 do
		local t = k / postCount
		-- perímetro do quadrado de lado 2r
		local p = t * 8 * r
		local pos
		if p < 2 * r then
			pos = Vector3.new(-r + p, 0, -r)
		elseif p < 4 * r then
			pos = Vector3.new(r, 0, -r + (p - 2 * r))
		elseif p < 6 * r then
			pos = Vector3.new(r - (p - 4 * r), 0, r)
		else
			pos = Vector3.new(-r, 0, r - (p - 6 * r))
		end
		if rng:NextNumber() < 0.85 then -- alguns postes caíram
			prop(parent, "FencePost", Vector3.new(0.25, 3.2, 0.25), CFrame.new(pos + Vector3.new(0, topY + 1.6, 0)), Color3.fromRGB(120, 120, 115), Enum.Material.Metal)
		end
	end
	for _, spec in
		{
			{ Vector3.new(0, 0, -r), 2 * r, 0 },
			{ Vector3.new(r, 0, 0), 2 * r, math.pi / 2 },
			{ Vector3.new(0, 0, r), 2 * r, 0 },
			{ Vector3.new(-r, 0, 0), 2 * r, math.pi / 2 },
		}
	do
		for _, h in { 1.2, 2.6 } do
			local band = prop(parent, "FenceTape", Vector3.new(spec[2], 0.3, 0.05), CFrame.new(spec[1] + Vector3.new(0, topY + h, 0)) * CFrame.Angles(0, spec[3], 0), Color3.fromRGB(200, 40, 30), Enum.Material.SmoothPlastic)
			band.CastShadow = false
		end
	end
	-- barracões
	for k = 1, 3 do
		local pos = Vector3.new(rng:NextNumber(-60, 60), 0, rng:NextNumber(r + 12, r + 40) * (if k % 2 == 0 then 1 else -1))
		local cf = CFrame.new(pos + Vector3.new(0, topY, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		if not override("Shack", cf, parent) then
			local m = model(parent, "Shack")
			solid(prop(m, "Body", Vector3.new(12, 6, 8), cf * CFrame.new(0, 3, 0), shade(Color3.fromRGB(150, 140, 120), rng, 0.2), Enum.Material.CorrodedMetal))
			local roof = prop(m, "Roof", Vector3.new(13, 0.4, 9.5), cf * CFrame.new(0, 6.5, 0) * CFrame.Angles(0, 0, 0.08), Color3.fromRGB(90, 80, 70), Enum.Material.CorrodedMetal)
			solid(roof)
			prop(m, "Door", Vector3.new(2.2, 4.5, 0.1), cf * CFrame.new(-3, 2.25, -4.05), Color3.fromRGB(60, 55, 50), Enum.Material.Wood)
			prop(m, "Window", Vector3.new(2, 1.4, 0.1), cf * CFrame.new(2.5, 3.6, -4.05), Color3.fromRGB(30, 35, 40), Enum.Material.Glass)
		end
	end
	-- torre de holofote apontada para o poço
	local towerPos = Vector3.new(-outer - 14, topY, -outer - 10)
	prop(parent, "FloodPole", Vector3.new(0.6, 18, 0.6), CFrame.new(towerPos + Vector3.new(0, 9, 0)), Color3.fromRGB(90, 90, 90), Enum.Material.Metal)
	local head = prop(parent, "FloodHead", Vector3.new(2.5, 1.6, 1), CFrame.lookAt(towerPos + Vector3.new(0, 18, 0), Vector3.new(0, topY, 0)), Color3.fromRGB(240, 235, 210), Enum.Material.Neon)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Range = 60
	spot.Angle = 45
	spot.Brightness = 4
	spot.Shadows = true
	spot.Color = Color3.fromRGB(255, 240, 210)
	spot.Parent = head
	head:SetAttribute("FlickerStyle", "buzz")
	CollectionService:AddTag(head, "Flicker")
	-- árvores secas e caixotes
	for _ = 1, 10 do
		local pos = Vector3.new(rng:NextNumber(-120, 120), topY, rng:NextNumber(-120, 120))
		if math.max(math.abs(pos.X), math.abs(pos.Z)) > r + 8 then
			local h = rng:NextNumber(8, 16)
			local trunk = Color3.fromRGB(55, 48, 42)
			prop(parent, "Trunk", Vector3.new(0.8, h, 0.8), CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(rng:NextNumber(-0.1, 0.1), 0, rng:NextNumber(-0.1, 0.1)), trunk, Enum.Material.Wood)
			for _ = 1, rng:NextInteger(2, 4) do
				local bl = rng:NextNumber(2.5, 5)
				prop(parent, "Branch", Vector3.new(0.3, bl, 0.3), CFrame.new(pos + Vector3.new(0, h * rng:NextNumber(0.5, 0.9), 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), rng:NextNumber(0.5, 1.1)) * CFrame.new(0, bl / 2, 0), trunk, Enum.Material.Wood)
			end
		end
	end
	for _ = 1, 8 do
		local pos = Vector3.new(rng:NextNumber(-50, 50), topY, rng:NextNumber(-50, 50))
		if math.max(math.abs(pos.X), math.abs(pos.Z)) > r + 2 then
			local s = rng:NextNumber(1.5, 3)
			solid(prop(parent, "Crate", Vector3.new(s, s, s), CFrame.new(pos + Vector3.new(0, s / 2, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), shade(WOOD, rng, 0.2), Enum.Material.WoodPlanks))
		end
	end
	-- placa de entrada
	local sign = prop(parent, "Sign", Vector3.new(8, 3, 0.2), CFrame.new(0, topY + 4.2, -r - 0.3), Color3.fromRGB(230, 225, 210), Enum.Material.SmoothPlastic)
	solid(sign)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.SpecialElite
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(150, 30, 25)
	label.Text = "CIA. MINERADORA SERRA FUNDA\nPOÇO-7 · ACESSO RESTRITO"
	label.Parent = gui
end

return Decor
