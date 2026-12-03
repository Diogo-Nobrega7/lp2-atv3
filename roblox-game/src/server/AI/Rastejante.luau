--!strict
-- RASTEJANTE: coisa de quatro patas que anda grudada nas paredes. É CEGO: caça pelo som.
--
-- Regras que o jogador aprende:
--   1. Agarrar com calma faz pouco barulho; agarrar com pressa (as duas mãos em sequência rápida),
--      dar impulso ou quebrar uma agarra faz MUITO barulho.
--   2. Se ele ouvir, vai até o som (Investigar). Se ouvir você perto, caça (Caçar).
--   3. Ficar parado e quieto por alguns segundos faz ele perder o rastro.
--   4. Ele não entra na luz dos patamares: patamar = lugar seguro.
--   5. A mordida derruba uma mão e empurra você para longe da parede.
--
-- Estados: Dormant | Idle (vagando) | Investigate (indo até um ruído) | Hunt (caçando um jogador) | Retreat

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AIConfig = require(Shared:WaitForChild("AIConfig"))
local WallSpace = require(Shared:WaitForChild("WallSpace"))
local Zones = require(Shared:WaitForChild("Zones"))

local AIUtil = require(script.Parent:WaitForChild("AIUtil"))
local Director = require(script.Parent:WaitForChild("Director"))
local Senses = require(script.Parent:WaitForChild("Senses"))

local cfg = AIConfig.Rastejante
local THINK = 1 / AIConfig.ThinkRate
local INSET = 0.5
local SKIN = Color3.fromRGB(28, 24, 22)

local Rastejante = {}
Rastejante.__index = Rastejante

local rng = Random.new()

-- Pernas: raiz no corpo, ângulo de abertura (yaw) e fase do passo (diagonais juntas, como um inseto)
local LEGS = {
	{ root = Vector3.new(-0.45, 0.4, -0.7), yaw = math.rad(55), phase = 0 },
	{ root = Vector3.new(0.45, 0.4, -0.7), yaw = math.rad(-55), phase = math.pi },
	{ root = Vector3.new(-0.45, 0.4, 0.6), yaw = math.rad(125), phase = math.pi },
	{ root = Vector3.new(0.45, 0.4, 0.6), yaw = math.rad(-125), phase = 0 },
}
local UPPER_LEN, LOWER_LEN = 1.3, 1.55
local STRIDE_SPEED = 14

type Leg = { upper: Part, lower: Part, root: Vector3, yaw: number, phase: number }
type BodyPiece = { part: Part, offset: CFrame }

-- Espaço do modelo: -Z = para onde anda, +Y = para fora da parede (barriga na parede).
local function buildModel(parent: Instance): (Model, { BodyPiece }, { Leg })
	local model = Instance.new("Model")
	model.Name = "Rastejante"
	local bone = Color3.fromRGB(70, 62, 55)
	local pieces: { { any } } = {
		{ "Thorax", Vector3.new(1.0, 0.55, 1.3), CFrame.new(0, 0.45, -0.45), SKIN, nil, nil, Vector3.one },
		{ "Abdomen", Vector3.new(1.15, 0.6, 1.9), CFrame.new(0, 0.42, 0.95), SKIN, nil, nil, Vector3.one },
		{ "Neck", Vector3.new(0.35, 0.35, 0.7), CFrame.new(0, 0.5, -1.35) * CFrame.Angles(0.15, 0, 0), SKIN },
		{ "Head", Vector3.new(0.7, 0.5, 1.15), CFrame.new(0, 0.5, -1.95), SKIN, nil, nil, Vector3.one },
		{
			"Mouth",
			Vector3.new(0.5, 0.07, 0.06),
			CFrame.new(0, 0.38, -2.5),
			Color3.fromRGB(150, 20, 25),
			nil,
			Enum.Material.Neon,
		},
	}
	-- vértebras à mostra nas costas
	for k = 0, 5 do
		table.insert(pieces, {
			"Spine",
			Vector3.new(0.18, 0.22, 0.28),
			CFrame.new(0, 0.82 - math.abs(k - 2) * 0.03, -0.9 + k * 0.42) * CFrame.Angles(0.3, 0, 0),
			bone,
		})
	end
	AIUtil.assemble(model, CFrame.identity, pieces)
	local body: { BodyPiece } = {}
	for _, p in model:GetChildren() do
		if p:IsA("Part") then
			table.insert(body, { part = p, offset = p.CFrame }) -- montado em CFrame.identity: CFrame = offset
		end
	end
	local legs: { Leg } = {}
	for i, spec in LEGS do
		legs[i] = {
			upper = AIUtil.part(model, "LegUpper", Vector3.new(0.2, 0.2, UPPER_LEN), SKIN),
			lower = AIUtil.part(model, "LegLower", Vector3.new(0.14, 0.14, LOWER_LEN), SKIN),
			root = spec.root,
			yaw = spec.yaw,
			phase = spec.phase,
		}
	end
	model:AddTag("Rastejante")
	model.Parent = parent
	return model, body, legs
end

function Rastejante.new(parent: Instance, u: number, y: number, zoneIndex: number, lights: { Vector3 })
	local zone = Zones.list()[zoneIndex]
	local model, body, legs = buildModel(parent)
	local self = setmetatable({
		model = model,
		body = body,
		legs = legs,
		stride = 0,
		u = u,
		y = y,
		minY = zone.startY + 5,
		maxY = zone.endY + 20,
		lights = lights,
		state = "Dormant",
		think = rng:NextNumber(0, THINK),
		goalU = u,
		goalY = y,
		timer = 0,
		cooldown = 0,
		target = nil :: Player?,
		targetRoot = nil :: BasePart?,
		lastHeard = 0,
		moveDir = Vector3.yAxis,
		moving = false,
	}, Rastejante)
	self:place()
	return self
end

function Rastejante:position(): Vector3
	return (WallSpace.point(self.u, self.y, INSET))
end

function Rastejante:place()
	local pos, inward = WallSpace.point(self.u, self.y, INSET)
	local bob = if self.moving then math.sin(self.stride * 2) * 0.06 else 0
	local base = CFrame.lookAt(pos, pos + self.moveDir, inward) * CFrame.new(0, bob, 0)
	for _, piece in self.body do
		piece.part.CFrame = base * piece.offset
	end
	-- passo: a perna balança para frente/trás e levanta quando vai para frente
	for _, leg in self.legs do
		local cycle = self.stride + leg.phase
		local swing = if self.moving then math.sin(cycle) * 0.45 else 0
		local lift = if self.moving then math.max(0, math.cos(cycle)) * 0.35 else 0
		local hip = base * CFrame.new(leg.root) * CFrame.Angles(0, leg.yaw + swing, 0) * CFrame.Angles(0.5 + lift, 0, 0)
		leg.upper.CFrame = hip * CFrame.new(0, 0, -UPPER_LEN / 2)
		local knee = hip * CFrame.new(0, 0, -UPPER_LEN) * CFrame.Angles(-1.5, 0, 0)
		leg.lower.CFrame = knee * CFrame.new(0, 0, -LOWER_LEN / 2)
	end
end

function Rastejante:setState(state: string)
	if self.state ~= state then
		self.state = state
		self.timer = 0
		self.model:SetAttribute("State", state)
	end
end

function Rastejante:inLight(position: Vector3): boolean
	for _, light in self.lights do
		if (light - position).Magnitude < cfg.LightSafeRadius then
			return true
		end
	end
	return false
end

function Rastejante:setGoal(position: Vector3)
	self.goalU, self.goalY = WallSpace.project(position)
end

function Rastejante:hunt(player: Player, root: BasePart)
	self.target, self.targetRoot = player, root
	self.lastHeard = os.clock()
	self:setState("Hunt")
end

function Rastejante:retreat()
	self.target, self.targetRoot = nil, nil
	self.goalU = (self.u + rng:NextNumber(-10, 10)) % WallSpace.PERIMETER
	self.goalY = self.y - rng:NextNumber(10, 20)
	self:setState("Retreat")
end

-- Ouviu algo: decide entre investigar o local ou caçar quem fez o barulho.
function Rastejante:react(noise: Senses.Noise, pos: Vector3): boolean
	local source = noise.source
	if source then
		local character = source.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - pos).Magnitude <= cfg.HuntRange and not self:inLight(root.Position) then
			self:hunt(source, root)
			return true
		end
	end
	self:setGoal(noise.position)
	self:setState("Investigate")
	return true
end

function Rastejante:thinkStep()
	local pos = self:position()
	if not AIUtil.anyWithin(pos, AIConfig.WakeRange) then
		self:setState("Dormant")
		return
	end
	if self.state == "Dormant" then
		self:setState("Idle")
	end

	local noise = Senses.loudestNoise(pos, cfg.HearingMultiplier)
	local state = self.state

	if state == "Idle" then
		if noise and Director.canAttack() then
			self:react(noise, pos)
		elseif self.timer <= 0 then
			-- vaga devagar perto de onde está
			self.goalU = (self.u + rng:NextNumber(-8, 8)) % WallSpace.PERIMETER
			self.goalY = self.y + rng:NextNumber(-6, 6)
			self.timer = rng:NextNumber(3, 6)
		end
	elseif state == "Investigate" then
		if noise then
			self:react(noise, pos)
		end
		if self.state == "Investigate" and self.timer > cfg.InvestigateTimeout then
			self:setState("Idle")
		end
	elseif state == "Hunt" then
		local root = self.targetRoot
		local target = self.target
		if not (root and target and root.Parent and target:GetAttribute("Alive")) or not Director.canAttack() then
			self:retreat()
			return
		end
		if noise and noise.source == target then
			self.lastHeard = os.clock()
		end
		local dist = (root.Position - pos).Magnitude
		if self:inLight(root.Position) then
			self:retreat()
		elseif os.clock() - self.lastHeard > cfg.LoseTrackTime and dist > 6 then
			-- perdeu o rastro: vai até o último lugar onde ouviu
			self:setGoal(root.Position)
			self.target, self.targetRoot = nil, nil
			self:setState("Investigate")
		end
	elseif state == "Retreat" then
		if self.timer > cfg.RetreatTime then
			self:setState("Idle")
		end
	end
end

function Rastejante:update(dt: number)
	if self.state == "Dormant" then
		self.think -= dt
		if self.think <= 0 then
			self.think += THINK * 5 -- dormindo pensa bem menos
			self:thinkStep()
		end
		return
	end

	self.timer += if self.state == "Idle" then -dt else dt
	self.cooldown = math.max(0, self.cooldown - dt)
	self.think -= dt
	if self.think <= 0 then
		self.think += THINK
		self:thinkStep()
	end

	-- velocidade e objetivo por estado
	local speed = cfg.WanderSpeed
	if self.state == "Investigate" then
		speed = cfg.InvestigateSpeed
	elseif self.state == "Hunt" then
		speed = cfg.HuntSpeed
		local root = self.targetRoot
		if root then
			self:setGoal(root.Position)
		end
	elseif self.state == "Retreat" then
		speed = cfg.RetreatSpeed
	end
	speed *= Director.speedMultiplier()

	local nu, ny, dir = AIUtil.stepOnWall(self.u, self.y, self.goalU, self.goalY, speed, dt)
	ny = math.clamp(ny, self.minY, self.maxY)
	local nextPos = WallSpace.point(nu, ny, INSET)
	local blocked = self:inLight(nextPos) and not self:inLight(self:position())
	self.moving = not blocked and (math.abs(nu - self.u) + math.abs(ny - self.y)) > 1e-3
	if self.moving then
		self.u, self.y = nu, ny
		self.moveDir = dir
		-- cadência do passo acompanha a velocidade
		self.stride = (self.stride + dt * STRIDE_SPEED * math.clamp(speed / cfg.HuntSpeed, 0.35, 1.3)) % (math.pi * 2)
	end
	self:place()

	-- mordida
	if self.state == "Hunt" and self.cooldown <= 0 then
		local root = self.targetRoot
		local target = self.target
		if root and target and (root.Position - self:position()).Magnitude <= cfg.AttackRange then
			AIUtil.hit(target, "mordida", cfg.AttackStamina, cfg.AttackReleaseHands, self:position(), cfg.AttackPush)
			self.cooldown = cfg.AttackCooldown
			self:retreat()
		end
	end
end

return Rastejante
