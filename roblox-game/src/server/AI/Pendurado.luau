--!strict
-- PENDURADO: ex-operário preso às paredes.
--
-- Regras que o jogador aprende:
--   1. Ele só se mexe quando NINGUÉM está olhando. Olhar = ele congela.
--   2. Mas não dá para encarar para sempre: ~2,5 s olhando fixo e ele GRITA (todo mundo perto perde fôlego)
--      e some, reaparecendo mais acima, no seu caminho.
--   3. Se chegar perto sem ser visto, AGARRA: você solta uma mão e perde fôlego.
-- Ou seja: olhe de relance. Em grupo, um vigia enquanto o outro sobe.
--
-- Estados: Dormant (longe de todos) | Frozen (sendo observado) | Creeping (ninguém olhando) | Gone (sumiu, vai reaparecer)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AIConfig = require(Shared:WaitForChild("AIConfig"))
local WallSpace = require(Shared:WaitForChild("WallSpace"))
local Zones = require(Shared:WaitForChild("Zones"))

local AIUtil = require(script.Parent:WaitForChild("AIUtil"))
local Director = require(script.Parent:WaitForChild("Director"))
local Senses = require(script.Parent:WaitForChild("Senses"))

local cfg = AIConfig.Pendurado
local THINK = 1 / AIConfig.ThinkRate
local INSET = 0.6
local BODY_COLOR = Color3.fromRGB(8, 8, 10)

local Pendurado = {}
Pendurado.__index = Pendurado

local rng = Random.new()

local function buildModel(parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Pendurado"
	AIUtil.assemble(model, CFrame.identity, {
		{ "Torso", Vector3.new(1.3, 3.2, 0.5), CFrame.new(0, 0, 0), BODY_COLOR },
		{ "Head", Vector3.new(1.1, 1.1, 1.1), CFrame.new(0, 2.3, 0.1), BODY_COLOR, Enum.PartType.Ball },
		{ "ArmL", Vector3.new(0.35, 4, 0.35), CFrame.new(-1, 2.2, 0) * CFrame.Angles(0, 0, math.rad(-12)), BODY_COLOR },
		{ "ArmR", Vector3.new(0.35, 4, 0.35), CFrame.new(1, 2.2, 0) * CFrame.Angles(0, 0, math.rad(12)), BODY_COLOR },
		{ "Legs", Vector3.new(1, 3, 0.4), CFrame.new(0, -3, 0), BODY_COLOR },
		{
			"Eyes",
			Vector3.new(0.6, 0.12, 0.05),
			CFrame.new(0, 2.4, -0.56),
			Color3.fromRGB(230, 230, 210),
			nil,
			Enum.Material.Neon,
		},
	})
	model:AddTag("Pendurado")
	model.Parent = parent
	return model
end

function Pendurado.new(parent: Instance, u: number, y: number, zoneIndex: number)
	local zone = Zones.list()[zoneIndex]
	local self = setmetatable({
		model = buildModel(parent),
		u = u,
		y = y,
		minY = zone.startY + 8,
		maxY = zone.endY + 30, -- pode invadir um pouco a zona de cima (perseguição)
		state = "Dormant",
		stare = {} :: { [Player]: number },
		cooldown = 0,
		think = rng:NextNumber(0, THINK),
		observed = false,
		target = nil :: Player?,
		targetRoot = nil :: BasePart?,
		facing = Vector3.zero,
		goneTimer = 0,
	}, Pendurado)
	self:place()
	return self
end

function Pendurado:position(): Vector3
	return (WallSpace.point(self.u, self.y, INSET))
end

function Pendurado:place()
	local pos, inward = WallSpace.point(self.u, self.y, INSET)
	local face = if self.facing.Magnitude > 0.1 then self.facing else inward
	self.model:PivotTo(CFrame.lookAt(pos, pos + face))
end

function Pendurado:setState(state: string)
	if self.state ~= state then
		self.state = state
		self.model:SetAttribute("State", state) -- o cliente usa para som/efeitos
	end
end

function Pendurado:setVisible(visible: boolean)
	for _, d in self.model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = if visible then 0 else 1
		end
	end
end

-- Some e reaparece acima de alguém (no caminho de quem está subindo)
function Pendurado:vanish(above: BasePart?)
	self:setState("Gone")
	self:setVisible(false)
	table.clear(self.stare)
	self.goneTimer = rng:NextNumber(2, 4)
	local baseU, baseY = self.u, self.y
	if above then
		baseU, baseY = WallSpace.project(above.Position)
	end
	self.u = (baseU + rng:NextNumber(-18, 18)) % WallSpace.PERIMETER
	self.y = math.clamp(baseY + rng:NextNumber(cfg.RelocateAbove[1], cfg.RelocateAbove[2]), self.minY, self.maxY)
	self.facing = Vector3.zero
end

function Pendurado:scream(starer: Player)
	local pos = self:position()
	for _, c in AIUtil.candidates() do
		if (c.root.Position - pos).Magnitude <= cfg.ScreamRadius then
			AIUtil.hit(c.player, "grito", cfg.ScreamStamina, 0, pos, 0)
		end
	end
	Director.onScream(starer)
	Senses.emitNoise(pos, 60, nil) -- acorda Rastejantes por perto
	local character = starer.Character
	self:vanish(character and character:FindFirstChild("HumanoidRootPart") :: BasePart?)
end

function Pendurado:thinkStep()
	local pos = self:position()
	local nearest = AIUtil.nearest(pos, AIConfig.WakeRange)
	if not nearest then
		self:setState("Dormant")
		self.target, self.targetRoot = nil, nil
		return
	end

	-- quem está olhando para mim?
	local ignore = Senses.characterList()
	table.insert(ignore, self.model)
	local observed = false
	local seenBy: { [Player]: boolean } = {}
	for _, c in AIUtil.candidates() do
		if Senses.canSee(c.player, pos, AIConfig.Senses.SightRange, ignore) then
			observed = true
			seenBy[c.player] = true
		end
	end

	-- encarar acumula; desviar o olhar desfaz devagar
	for _, c in AIUtil.candidates() do
		local s = self.stare[c.player] or 0
		if seenBy[c.player] then
			s += THINK
			if s >= cfg.StareTime then
				self:scream(c.player)
				return
			end
		else
			s = math.max(0, s - cfg.StareDecay * THINK)
		end
		self.stare[c.player] = s
	end
	-- a pior "encarada" vira atributo para o cliente aumentar a distorção
	local maxStare = 0
	for _, s in self.stare do
		maxStare = math.max(maxStare, s)
	end
	self.model:SetAttribute("Stare", maxStare / cfg.StareTime)

	self.observed = observed
	local target = AIUtil.nearest(pos, cfg.AggroRange)
	self.target = target and target.player
	self.targetRoot = target and target.root
	self:setState(if observed then "Frozen" elseif target then "Creeping" else "Watching")
end

function Pendurado:update(dt: number)
	if self.state == "Gone" then
		self.goneTimer -= dt
		if self.goneTimer <= 0 then
			self:setVisible(true)
			self:setState("Watching")
			self:place()
		end
		return
	end

	self.cooldown = math.max(0, self.cooldown - dt)
	self.think -= dt
	if self.think <= 0 then
		self.think += THINK
		self:thinkStep()
		if self.state == "Gone" then
			return
		end
	end

	if self.state ~= "Creeping" then
		return
	end
	local root = self.targetRoot
	local target = self.target
	if not (root and target and root.Parent) or not Director.canAttack() then
		return
	end

	-- vira para o alvo só quando ninguém vê: quando você olhar de novo, ele estará te encarando
	local pos = self:position()
	local flat = Vector3.new(root.Position.X - pos.X, 0, root.Position.Z - pos.Z)
	if flat.Magnitude > 0.1 then
		self.facing = flat.Unit
	end

	if self.cooldown <= 0 then
		local tu, ty = WallSpace.project(root.Position)
		local speed = cfg.Speed * Director.speedMultiplier()
		self.u, self.y = AIUtil.stepOnWall(self.u, self.y, tu, ty + 0.5, speed, dt)
		self.y = math.clamp(self.y, self.minY, self.maxY)
	end
	self:place()

	if self.cooldown <= 0 and (root.Position - self:position()).Magnitude <= cfg.AttackRange then
		AIUtil.hit(target, "agarrao", cfg.AttackStamina, cfg.AttackReleaseHands, self:position(), 10)
		self.cooldown = cfg.AttackCooldown
		self:vanish(root)
	end
end

return Pendurado
