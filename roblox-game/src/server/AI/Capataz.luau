--!strict
-- O CAPATAZ: figura enorme presa a um trilho vertical na parede da Usina, com um holofote nas mãos.
-- Sobe e desce o trilho acompanhando os jogadores; o feixe varre o poço num vai-e-vem previsível.
--
-- Regras que o jogador aprende:
--   1. O feixe é visível (cone de luz). Ficar nele por ~1 s dispara a SIRENE: o Breu arranca (Maré curta)
--      e você perde fôlego.
--   2. Vigas, canos e o corpo do próprio Capataz bloqueiam o feixe: esconda-se atrás deles.
--   3. O vai-e-vem tem ritmo: espere o feixe passar e suba no intervalo.
-- O feixe avermelha conforme você fica exposto (aviso antes da sirene).
--
-- Estados: Dormant (ninguém na zona) | Sweeping | Alarm

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AIConfig = require(Shared:WaitForChild("AIConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local WallSpace = require(Shared:WaitForChild("WallSpace"))
local Zones = require(Shared:WaitForChild("Zones"))

local AIUtil = require(script.Parent:WaitForChild("AIUtil"))
local Director = require(script.Parent:WaitForChild("Director"))
local Senses = require(script.Parent:WaitForChild("Senses"))
local Threat = require(script.Parent.Parent:WaitForChild("Threat"))

local cfg = AIConfig.Capataz
local THINK = 1 / AIConfig.ThinkRate
local WHITE = Color3.fromRGB(255, 240, 210)
local RED = Color3.fromRGB(255, 50, 30)

local Capataz = {}
Capataz.__index = Capataz

local rng = Random.new()

local function seg(a: Vector3, b: Vector3, thickness: number): (Vector3, CFrame)
	return Vector3.new(thickness, thickness, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b)
end

-- Espaço do modelo: -Z = para o poço, +Z = costas no trilho. Altura ~10 studs, curvado para a frente.
local function buildModel(parent: Instance): (Model, Part, Part, Attachment)
	local model = Instance.new("Model")
	model.Name = "Capataz"
	local skin = Color3.fromRGB(10, 9, 9)
	local cloth = Color3.fromRGB(48, 44, 36)
	local helmet = Color3.fromRGB(190, 150, 40)
	local pieces: { { any } } = {
		{ "Torso", Vector3.new(2.6, 4.2, 1.4), CFrame.new(0, 1, -0.4) * CFrame.Angles(-0.25, 0, 0), cloth, nil, Enum.Material.Fabric },
		{ "Belly", Vector3.new(2.4, 1.6, 1.3), CFrame.new(0, -1.6, -0.3), cloth, nil, Enum.Material.Fabric },
		{ "Neck", Vector3.new(0.7, 0.9, 0.7), CFrame.new(0, 3.3, -1), skin },
		{ "Head", Vector3.new(1.6, 1.9, 1.6), CFrame.new(0, 4.2, -1.3) * CFrame.Angles(-0.2, 0, 0.1), skin, nil, nil, Vector3.one },
		{ "Helmet", Vector3.new(1.9, 0.7, 1.9), CFrame.new(0, 5, -1.3) * CFrame.Angles(-0.2, 0, 0.1), helmet, nil, Enum.Material.SmoothPlastic, Vector3.new(1, 0.6, 1) },
		{ "Brim", Vector3.new(2.3, 0.12, 2.3), CFrame.new(0, 4.75, -1.35) * CFrame.Angles(-0.2, 0, 0.1), helmet },
		-- trilho e carrinho onde ele está preso
		{ "Trolley", Vector3.new(2, 2.4, 0.6), CFrame.new(0, 1.5, 0.9), Color3.fromRGB(70, 66, 60), nil, Enum.Material.Metal },
	}
	for _, side in { -1, 1 } do
		table.insert(pieces, {
			"Eye",
			Vector3.new(0.22, 0.14, 0.05),
			CFrame.new(side * 0.35, 4.35, -2.1),
			Color3.fromRGB(230, 225, 200),
			nil,
			Enum.Material.Neon,
		})
		-- braços longos segurando o holofote à frente
		local shoulder = Vector3.new(side * 1.5, 2.6, -0.6)
		local elbow = Vector3.new(side * 2, 0.6, -2)
		local hand = Vector3.new(side * 0.8, 1.4, -3.4)
		local s1, c1 = seg(shoulder, elbow, 0.6)
		local s2, c2 = seg(elbow, hand, 0.5)
		table.insert(pieces, { "UpperArm", s1, c1, skin })
		table.insert(pieces, { "Forearm", s2, c2, skin })
		-- pernas dobradas apoiadas no trilho
		local hip = Vector3.new(side * 0.7, -2.2, -0.2)
		local knee = Vector3.new(side * 1.2, -3.6, -1.4)
		local foot = Vector3.new(side * 1, -5.2, 0.4)
		local s3, c3 = seg(hip, knee, 0.75)
		local s4, c4 = seg(knee, foot, 0.6)
		table.insert(pieces, { "Thigh", s3, c3, cloth, nil, Enum.Material.Fabric })
		table.insert(pieces, { "Shin", s4, c4, skin })
	end
	table.insert(pieces, { "Lamp", Vector3.new(1.6, 1.6, 1.4), CFrame.new(0, 1.4, -3.9), Color3.fromRGB(60, 60, 58), Enum.PartType.Cylinder, Enum.Material.Metal })
	table.insert(pieces, { "Lens", Vector3.new(0.1, 1.3, 1.3), CFrame.new(0, 1.4, -4.6), WHITE, Enum.PartType.Cylinder, Enum.Material.Neon })
	local parts = AIUtil.assemble(model, CFrame.identity, pieces)

	local lamp = parts.Lamp
	local spot = Instance.new("SpotLight")
	spot.Name = "Beam"
	spot.Face = Enum.NormalId.Left -- cilindro: eixo em X; girado abaixo para apontar o -X para frente
	spot.Angle = math.deg(cfg.BeamHalfAngle) * 2.2
	spot.Range = cfg.BeamRange
	spot.Brightness = 6
	spot.Color = WHITE
	spot.Shadows = true
	spot.Parent = lamp

	-- cone visível: Beam entre a lente e um ponto no fim do feixe
	local a0 = Instance.new("Attachment")
	a0.Parent = parts.Lens
	local endPart = AIUtil.part(model, "BeamEnd", Vector3.new(0.2, 0.2, 0.2), Color3.new(), nil)
	endPart.Transparency = 1
	local a1 = Instance.new("Attachment")
	a1.Parent = endPart
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 1.2
	beam.Width1 = 14
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0.97) })
	beam.Color = ColorSequence.new(WHITE)
	beam.Segments = 1
	beam.Parent = lamp

	model:AddTag("Capataz")
	model.Parent = parent
	return model, lamp, endPart, a0
end

function Capataz.new(parent: Instance, u: number, zoneIndex: number)
	local zone = Zones.list()[zoneIndex]
	local model, lamp, endPart = buildModel(parent)
	local self = setmetatable({
		model = model,
		lamp = lamp,
		lens = model:FindFirstChild("Lens") :: Part,
		endPart = endPart,
		u = u,
		y = zone.startY + 30,
		zone = zone,
		minY = zone.startY + 10,
		maxY = zone.endY - 10,
		targetY = zone.startY + 30,
		state = "Dormant",
		think = rng:NextNumber(0, THINK),
		sweep = rng:NextNumber(0, 10),
		exposure = {} :: { [Player]: number },
		alarmCooldown = 0,
		dir = Vector3.zAxis,
	}, Capataz)
	self:place()
	-- trilho: barra vertical na parede, a zona toda
	local railPos, inward = WallSpace.point(u, (zone.startY + zone.endY) / 2, 0.3)
	local rail = AIUtil.part(parent, "CapatazRail", Vector3.new(1.2, zone.endY - zone.startY, 0.5), Color3.fromRGB(80, 74, 66), nil)
	rail.Material = Enum.Material.DiamondPlate
	rail.CFrame = CFrame.lookAt(railPos, railPos + inward)
	return self
end

function Capataz:setState(state: string)
	if self.state ~= state then
		self.state = state
		self.model:SetAttribute("State", state)
	end
end

function Capataz:place()
	local pos, inward = WallSpace.point(self.u, self.y, 1.6)
	self.model:PivotTo(CFrame.lookAt(pos, pos + inward))
	-- holofote: vai-e-vem horizontal + leve sobe-e-desce, a partir de "para dentro do poço"
	local yaw = cfg.SweepAmplitude * math.sin(self.sweep)
	local pitch = math.rad(-12) + math.rad(14) * math.sin(self.sweep * 0.37)
	local base = CFrame.lookAt(Vector3.zero, inward)
	local dir = (base * CFrame.Angles(pitch, yaw, 0)).LookVector
	self.dir = dir
	local lampPos = self.lamp.Position
	-- o cilindro tem eixo em X: alinhamos o -X com a direção do feixe
	self.lamp.CFrame = CFrame.lookAt(lampPos, lampPos + dir) * CFrame.Angles(0, -math.pi / 2, 0)
	self.lens.CFrame = self.lamp.CFrame * CFrame.new(-0.7, 0, 0)
	-- ponto final do feixe: onde ele bate
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { self.model }
	local hit = workspace:Raycast(lampPos, dir * cfg.BeamRange, params)
	self.endPart.CFrame = CFrame.new(if hit then hit.Position else lampPos + dir * cfg.BeamRange)
end

-- quem está no feixe?
function Capataz:inBeam(root: BasePart): boolean
	local origin = self.lamp.Position
	local to = root.Position - origin
	local dist = to.Magnitude
	if dist > cfg.BeamRange or dist < 1 then
		return false
	end
	local angle = math.acos(math.clamp(to.Unit:Dot(self.dir), -1, 1))
	if angle > cfg.BeamHalfAngle then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { self.model }
	local hit = workspace:Raycast(origin, to, params)
	return hit == nil or hit.Instance:IsDescendantOf(root.Parent :: Instance)
end

function Capataz:alarm(victim: Player)
	self.alarmCooldown = cfg.AlarmCooldown
	self:setState("Alarm")
	local pos = self.lamp.Position
	AIUtil.hit(victim, "holofote", cfg.AlarmStamina, 0, pos, 0)
	Senses.emitNoise(pos, 80, nil) -- a sirene acorda tudo
	Threat.surge(cfg.AlarmSurgeDuration, cfg.AlarmSurgeMultiplier)
	local surge = Remotes.get(Remotes.Names.Surge)
	surge:FireAllClients("start")
	Remotes.get(Remotes.Names.StoryEvent):FireAllClients("sirene")
	task.delay(cfg.AlarmSurgeDuration, function()
		surge:FireAllClients("end")
		if self.state == "Alarm" then
			self:setState("Sweeping")
		end
	end)
end

function Capataz:thinkStep()
	-- jogadores nesta zona
	local inZone = {}
	local sumY, n = 0, 0
	for _, c in AIUtil.candidates() do
		local y = c.root.Position.Y
		if y >= self.zone.startY - 10 and y <= self.zone.endY + 10 then
			table.insert(inZone, c)
			sumY += y
			n += 1
		end
	end
	if n == 0 then
		self:setState("Dormant")
		return
	end
	if self.state == "Dormant" then
		self:setState("Sweeping")
	end
	-- fica um pouco acima do grupo: o feixe desce sobre eles
	self.targetY = math.clamp(sumY / n + 12, self.minY, self.maxY)

	local worst = 0
	for _, c in inZone do
		local e = self.exposure[c.player] or 0
		if self:inBeam(c.root) then
			e += THINK
			if e >= cfg.ExposeTime and self.alarmCooldown <= 0 and Director.canAttack() then
				self:alarm(c.player)
				e = 0
			elseif e > 0.3 then
				Remotes.get(Remotes.Names.StoryEvent):FireClient(c.player, "radio", "capataz")
			end
		else
			e = math.max(0, e - cfg.ExposeDecay * THINK)
		end
		self.exposure[c.player] = e
		worst = math.max(worst, e / cfg.ExposeTime)
	end
	-- aviso: o feixe avermelha com a exposição
	local color = WHITE:Lerp(RED, if self.state == "Alarm" then 1 else math.clamp(worst, 0, 1))
	local spot = self.lamp:FindFirstChild("Beam") :: SpotLight?
	if spot then
		spot.Color = color
	end
	local beam = self.lamp:FindFirstChildOfClass("Beam")
	if beam then
		beam.Color = ColorSequence.new(color)
	end
	self.lens.Color = color
	self.model:SetAttribute("Alert", worst)
end

function Capataz:update(dt: number)
	self.alarmCooldown = math.max(0, self.alarmCooldown - dt)
	self.think -= dt
	if self.think <= 0 then
		self.think += THINK
		self:thinkStep()
	end
	if self.state == "Dormant" then
		return
	end
	-- o feixe varre mais rápido no BuildUp avançado e mais devagar no Relax
	self.sweep += cfg.SweepSpeed * Director.speedMultiplier() * dt
	local dy = self.targetY - self.y
	local step = cfg.FollowSpeed * Director.speedMultiplier() * dt
	self.y += math.clamp(dy, -step, step)
	self:place()
end

return Capataz
