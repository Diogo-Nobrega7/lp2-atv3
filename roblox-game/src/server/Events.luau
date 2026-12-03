--!strict
-- Eventos roteirizados (ver ROTEIRO.md). Disparam uma vez por rodada quando o jogador MAIS ALTO passa de uma
-- altura (eventos físicos, vistos por todos) ou quando cada jogador passa (eventos de rádio, por jogador).
--
--   Galerias    carrinho de mina despenca e passa raspando (barulho acorda Rastejantes)
--   Usina       blackout de 3 s; quando a luz volta, um Pendurado está na parede oposta, e some
--   Cisterna    três batidas no cano (alguém ainda está lá dentro)
--   Alojamentos rádio fica mudo por 20 s no fim da zona (por jogador)
--   Elevador    o segundo carro, com o cabo cortado, despenca pelo poço
--   Ventilação  a hélice volta a girar sozinha (rajada: cansa mais por alguns segundos)
--
-- Atributos no workspace lidos pelos clientes: Blackout (id da zona ou nil), FanBoost (multiplicador do giro).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local WallSpace = require(Shared:WaitForChild("WallSpace"))
local Zones = require(Shared:WaitForChild("Zones"))

local AI = script.Parent:WaitForChild("AI")
local Pendurado = require(AI:WaitForChild("Pendurado"))
local Senses = require(AI:WaitForChild("Senses"))

local Events = {}

local storyRemote: RemoteEvent
local fired: { [string]: boolean } = {}
local firedFor: { [Player]: { [string]: boolean } } = {}
local folder: Folder? = nil
local token = 0

local function zoneById(id: string): Zones.Zone?
	for _, z in Zones.list() do
		if z.id == id then
			return z
		end
	end
	return nil
end

-- altura de gatilho: fração da zona
local function at(id: string, fraction: number): number?
	local z = zoneById(id)
	return z and z.startY + (z.endY - z.startY) * fraction
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = parent
	return p
end

-- Monta um objeto que cai: uma peça raiz ancorada (tween) com as outras soldadas nela
local function faller(name: string, build: (root: Part, add: (string, Vector3, CFrame, Color3, Enum.Material) -> Part) -> ()): Model
	local m = Instance.new("Model")
	m.Name = name
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local root = part(m, "Root", Vector3.new(1, 1, 1), CFrame.identity, Color3.new(), Enum.Material.SmoothPlastic)
	root.Anchored = true
	root.Transparency = 1
	local function add(n: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material): Part
		local p = part(m, n, size, root.CFrame * offset, color, material)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
		return p
	end
	build(root, add)
	m.PrimaryPart = root
	return m
end

local function sparks(parentPart: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 190, 90))
	e.LightEmission = 1
	e.Size = NumberSequence.new(0.15)
	e.Lifetime = NumberRange.new(0.3, 0.6)
	e.Rate = 120
	e.Speed = NumberRange.new(8, 16)
	e.SpreadAngle = Vector2.new(60, 60)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, -40, 0)
	e.Parent = parentPart
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 80)
	light.Range = 14
	light.Brightness = 2
	light.Parent = parentPart
end

-- Algo despenca pelo poço passando a `offset` studs (ao longo da parede) do jogador
local function dropPast(model: Model, root: BasePart, along: number, inset: number, fall: number, duration: number, noise: number)
	local u = WallSpace.project(root.Position)
	local pos, inward = WallSpace.point(u + along, root.Position.Y, inset)
	local start = CFrame.lookAt(pos, pos + inward) + Vector3.new(0, fall * 0.4, 0)
	local finish = CFrame.lookAt(pos, pos + inward) * CFrame.Angles(1.2, 0.3, 0.8) - Vector3.new(0, fall * 0.6, 0)
	local primary = model.PrimaryPart :: BasePart
	primary.CFrame = start
	model.Parent = folder
	local tween = TweenService:Create(primary, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = finish,
	})
	tween:Play()
	task.delay(duration * 0.45, function()
		if primary.Parent then
			Senses.emitNoise(primary.Position, noise, nil)
		end
	end)
	task.delay(duration + 0.2, function()
		model:Destroy()
	end)
end

local function mineCart(): Model
	return faller("MineCart", function(root, add)
		local rust = Color3.fromRGB(90, 60, 40)
		add("Bin", Vector3.new(3, 1.6, 4.2), CFrame.identity, rust, Enum.Material.CorrodedMetal)
		add("Ore", Vector3.new(2.6, 0.6, 3.8), CFrame.new(0, 0.9, 0), Color3.fromRGB(40, 36, 34), Enum.Material.Slate)
		for _, x in { -1.6, 1.6 } do
			for _, z in { -1.4, 1.4 } do
				local w = add("Wheel", Vector3.new(0.3, 1, 1), CFrame.new(x, -0.9, z), Color3.fromRGB(30, 30, 30), Enum.Material.Metal)
				w.Shape = Enum.PartType.Cylinder
			end
		end
		sparks(root)
	end)
end

local function fallingCabin(): Model
	return faller("FallingCabin", function(root, add)
		local steel = Color3.fromRGB(95, 90, 82)
		add("Floor", Vector3.new(6, 0.6, 6), CFrame.new(0, -3.6, 0), steel, Enum.Material.DiamondPlate)
		add("Roof", Vector3.new(6, 0.4, 6), CFrame.new(0, 3.6, 0), steel, Enum.Material.Metal)
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			add("Post", Vector3.new(0.4, 7, 0.4), CFrame.new(c[1] * 2.8, 0, c[2] * 2.8), steel, Enum.Material.Metal)
		end
		for k = -1, 1 do
			add("Bar", Vector3.new(5.6, 0.3, 0.3), CFrame.new(0, k * 1.6, -3), Color3.fromRGB(200, 165, 60), Enum.Material.Metal)
		end
		local cable = add("CutCable", Vector3.new(14, 0.35, 0.35), CFrame.new(0, 10.6, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(55, 55, 52), Enum.Material.DiamondPlate)
		cable.Shape = Enum.PartType.Cylinder
		sparks(root)
	end)
end

-- Eventos ---------------------------------------------------------------------------------------------

local function carrinho(leader: Player)
	local root = rootOf(leader)
	if root then
		dropPast(mineCart(), root, if math.random() < 0.5 then -7 else 7, 4, 120, 2.4, 70)
		storyRemote:FireAllClients("carrinho")
	end
end

local function blackout(leader: Player)
	local myToken = token
	local root = rootOf(leader)
	workspace:SetAttribute("Blackout", "usina")
	storyRemote:FireAllClients("blackout")
	-- a aparição: na parede oposta, um pouco acima, olhando para o jogador
	local apparition: Model? = nil
	if root then
		local u = WallSpace.project(root.Position)
		local pos, inward = WallSpace.point(u + WallSpace.PERIMETER / 2, root.Position.Y + 14, 0.6)
		local m = Pendurado.buildModel(folder :: Folder)
		m.Name = "Aparicao"
		local face = Vector3.new(root.Position.X - pos.X, 0, root.Position.Z - pos.Z)
		m:PivotTo(CFrame.lookAt(pos, pos + (if face.Magnitude > 0.1 then face.Unit else inward)))
		apparition = m
	end
	task.delay(3, function()
		if token ~= myToken then
			return
		end
		workspace:SetAttribute("Blackout", nil)
		task.delay(1.6, function()
			if apparition then
				apparition:Destroy()
			end
		end)
	end)
end

local function batidas()
	storyRemote:FireAllClients("batidas")
end

local function cabineCai(leader: Player)
	local root = rootOf(leader)
	if root then
		dropPast(fallingCabin(), root, if math.random() < 0.5 then -9 else 9, 5, 200, 2.8, 90)
		storyRemote:FireAllClients("cabine_cai")
	end
end

local function helice()
	local myToken = token
	workspace:SetAttribute("FanBoost", 8)
	storyRemote:FireAllClients("helice")
	task.delay(9, function()
		if token == myToken then
			workspace:SetAttribute("FanBoost", nil)
		end
	end)
end

-- id, zona, fração, função (eventos do líder)
local LEADER_EVENTS: { { any } } = {
	{ "carrinho", "galerias", 0.45, carrinho },
	{ "blackout", "usina", 0.5, blackout },
	{ "batidas", "cisterna", 0.55, batidas },
	{ "cabine_cai", "elevador", 0.45, cabineCai },
	{ "helice", "ventilacao", 0.4, helice },
}

function Events.init()
	storyRemote = Remotes.get(Remotes.Names.StoryEvent)
	Players.PlayerRemoving:Connect(function(player)
		firedFor[player] = nil
	end)
end

function Events.reset(levelFolder: Instance)
	token += 1
	table.clear(fired)
	table.clear(firedFor)
	workspace:SetAttribute("Blackout", nil)
	workspace:SetAttribute("FanBoost", nil)
	local f = Instance.new("Folder")
	f.Name = "Eventos"
	f.Parent = levelFolder
	folder = f
end

-- Chamado pelo loop principal com a altura de cada jogador escalando
function Events.step(heights: { [Player]: number })
	local leader: Player? = nil
	local best = -math.huge
	for player, y in heights do
		if y > best then
			best, leader = y, player
		end
		-- eventos por jogador
		local mine = firedFor[player]
		if not mine then
			mine = {}
			firedFor[player] = mine
		end
		local silenceY = at("alojamentos", 0.85)
		if silenceY and y > silenceY and not mine.silencio then
			mine.silencio = true
			storyRemote:FireClient(player, "silencio", 20)
		end
	end
	if not leader then
		return
	end
	for _, ev in LEADER_EVENTS do
		local id = ev[1] :: string
		if not fired[id] then
			local y = at(ev[2] :: string, ev[3] :: number)
			if y and best > y then
				fired[id] = true
				local fn = ev[4] :: (Player) -> ()
				task.spawn(fn, leader)
			end
		end
	end
end

return Events
