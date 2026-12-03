--!strict
-- Gera um poço vertical de teste com agarras, para testar o controle de mãos sem precisar de mapa.
-- Substituir pelo gerador procedural de verdade (ver PLANO.md, Fase 2).

local CollectionService = game:GetService("CollectionService")

local SHAFT_HEIGHT = 300
local SHAFT_WIDTH = 40
local HOLDS = 140
local rng = Random.new(1337)

local folder = Instance.new("Folder")
folder.Name = "TestShaft"
folder.Parent = workspace

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = folder
	return p
end

-- Chão
part({
	Name = "Floor",
	Size = Vector3.new(SHAFT_WIDTH, 2, SHAFT_WIDTH),
	Position = Vector3.new(0, -1, 0),
	Material = Enum.Material.Concrete,
	Color = Color3.fromRGB(40, 40, 40),
})

-- Paredes lisas (não dá para agarrar: só as agarras)
local half = SHAFT_WIDTH / 2
for i, offset in { Vector3.new(half, 0, 0), Vector3.new(-half, 0, 0), Vector3.new(0, 0, half), Vector3.new(0, 0, -half) } do
	local wall = part({
		Name = "Wall" .. i,
		Size = if offset.X ~= 0
			then Vector3.new(2, SHAFT_HEIGHT, SHAFT_WIDTH)
			else Vector3.new(SHAFT_WIDTH, SHAFT_HEIGHT, 2),
		Position = offset + Vector3.new(0, SHAFT_HEIGHT / 2, 0),
		Material = Enum.Material.Slate,
		Color = Color3.fromRGB(30, 30, 34),
	})
	CollectionService:AddTag(wall, "NoGrip")
end

-- Agarras espalhadas pelas paredes
for n = 1, HOLDS do
	local y = 4 + (n / HOLDS) * (SHAFT_HEIGHT - 10) + rng:NextNumber(-2, 2)
	local side = rng:NextInteger(1, 4)
	local along = rng:NextNumber(-half + 4, half - 4)
	local inset = half - 1.4
	local pos = if side == 1
		then Vector3.new(inset, y, along)
		elseif side == 2 then Vector3.new(-inset, y, along)
		elseif side == 3 then Vector3.new(along, y, inset)
		else Vector3.new(along, y, -inset)
	part({
		Name = "Hold",
		Size = Vector3.new(1.6, 0.8, 1.6),
		Position = pos,
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(150, 120, 80),
	})
end

-- Luz fraca + neblina para o clima de terror
local Lighting = game:GetService("Lighting")
Lighting.Ambient = Color3.fromRGB(15, 15, 18)
Lighting.OutdoorAmbient = Color3.fromRGB(10, 10, 12)
Lighting.Brightness = 0.5
Lighting.ClockTime = 0
Lighting.FogColor = Color3.fromRGB(5, 5, 8)
Lighting.FogStart = 10
Lighting.FogEnd = 90

-- Spawn no fundo do poço
local spawn = Instance.new("SpawnLocation")
spawn.Anchored = true
spawn.Size = Vector3.new(6, 1, 6)
spawn.Position = Vector3.new(0, 0.5, 0)
spawn.Transparency = 1
spawn.CanCollide = false
spawn.Parent = folder
