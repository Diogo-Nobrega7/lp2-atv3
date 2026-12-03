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

local function buildModel(parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Rastejante"
	-- base: -Z = para onde anda, +Y = para fora da parede (barriga na parede)
	local legs = {}
	for i, spec in { { -1, -0.7, 35 }, { 1, -0.7, -35 }, { -1, 0.8, 145 }, { 1, 0.8, -145 } } do
		local sx, sz, yaw = spec[1], spec[2], spec[3]
		legs[i] = {
			"Leg" .. i,
			Vector3.new(0.22, 0.22, 1.7),
			CFrame.new(sx * 0.85, 0.15, sz) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.new(0, 0, -0.7),
			SKIN,
		}
	end
	local pieces = {
		{ "Body", Vector3.new(1.1, 0.5, 2.4), CFrame.new(0, 0.35, 0), SKIN },
		{ "Head", Vector3.new(0.9, 0.9, 0.9), CFrame.new(0, 0.45, -1.5), SKIN, Enum.PartType.Ball },
		{
			"Mouth",
			Vector3.new(0.55, 0.08, 0.05),
			CFrame.new(0, 0.35, -1.95),
			Color3.fromRGB(150, 20, 25),
			nil,
			Enum.Material.Neon,
		},
	}
	for _, leg in legs do
		table.insert(pieces, leg)
	end
	AIUtil.assemble(model, CFrame.identity, pieces)
	model:AddTag("Rastejante")
	model.Parent = parent
	return model
end

function Rastejante.new(parent: Instance, u: number, y: number, zoneIndex: number, lights: { Vector3 })
	local zone = Zones.list()[zoneIndex]
	local self = setmetatable({
		model = buildModel(parent),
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
	local bob = if self.moving then math.sin(os.clock() * 22) * 0.06 else 0
	self.model:PivotTo(CFrame.lookAt(pos, pos + self.moveDir, inward) * CFrame.new(0, bob, 0))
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
