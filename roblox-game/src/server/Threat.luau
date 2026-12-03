--!strict
-- "O Breu": massa escura que sobe pelo poço. Quem fica abaixo da superfície dela morre.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClimbConfig = require(Shared:WaitForChild("ClimbConfig"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))

local cfg = GameConfig.Threat
local THICKNESS = 400

local Threat = {}

local body: Part
local surface: Part
local y = cfg.StartY
local speed = cfg.BaseSpeed
local active = false
local surgeUntil = 0
local surgeMultiplier = 1

local function build()
	local W = GameConfig.ShaftWidth + 8
	body = Instance.new("Part")
	body.Name = "OBreu"
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false -- as mãos nunca agarram o Breu
	body.CanTouch = false
	body.CastShadow = false
	body.Size = Vector3.new(W, THICKNESS, W)
	body.Color = Color3.fromRGB(2, 1, 3)
	body.Material = Enum.Material.SmoothPlastic
	CollectionService:AddTag(body, ClimbConfig.NoGripTag)

	surface = Instance.new("Part")
	surface.Name = "OBreuSurface"
	surface.Anchored = true
	surface.CanCollide = false
	surface.CanQuery = false
	surface.CanTouch = false
	surface.CastShadow = false
	surface.Size = Vector3.new(W, 0.4, W)
	surface.Color = Color3.fromRGB(60, 0, 20)
	surface.Material = Enum.Material.Neon
	surface.Transparency = 0.35

	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(140, 0, 30)
	glow.Range = 30
	glow.Brightness = 2
	glow.Parent = surface

	local wisps = Instance.new("ParticleEmitter")
	wisps.Color = ColorSequence.new(Color3.fromRGB(20, 0, 8))
	wisps.LightEmission = 0
	wisps.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6) })
	wisps.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	wisps.Lifetime = NumberRange.new(2, 4)
	wisps.Rate = 25
	wisps.Speed = NumberRange.new(2, 5)
	wisps.SpreadAngle = Vector2.new(30, 30)
	wisps.EmissionDirection = Enum.NormalId.Top
	wisps.Parent = surface
	-- espalha as partículas por toda a superfície
	wisps.Shape = Enum.ParticleEmitterShape.Box
	wisps.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	wisps.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface

	body.Parent = workspace
	surface.Parent = workspace
end

local function place()
	-- "respiração": a superfície visível sobe e desce devagar (a altura que mata continua sendo `y`)
	local breathe = math.sin(os.clock() * 0.9) * 1.2 + math.sin(os.clock() * 2.3) * 0.3
	body.CFrame = CFrame.new(0, y + breathe - THICKNESS / 2, 0)
	surface.CFrame = CFrame.new(0, y + breathe, 0)
	workspace:SetAttribute("ThreatY", y)
end

function Threat.reset()
	if not body then
		build()
	end
	y = cfg.StartY
	speed = cfg.BaseSpeed
	active = false
	surgeUntil = 0
	workspace:SetAttribute("ThreatSurging", false)
	place()
end

function Threat.start()
	active = true
end

function Threat.stop()
	active = false
end

function Threat.getY(): number
	return y
end

-- Maré: arrancada temporária (disparada pelo Diretor, sempre com aviso antes)
function Threat.surge(duration: number, multiplier: number)
	surgeUntil = os.clock() + duration
	surgeMultiplier = multiplier
	workspace:SetAttribute("ThreatSurging", true)
	task.delay(duration, function()
		if os.clock() >= surgeUntil - 0.05 then
			workspace:SetAttribute("ThreatSurging", false)
		end
	end)
end

-- lowestAliveY: altura do jogador vivo mais baixo (nil se ninguém)
function Threat.step(dt: number, lowestAliveY: number?, maxY: number)
	if not active then
		return
	end
	speed = math.min(cfg.MaxSpeed, speed + cfg.Acceleration * dt)
	local current = speed
	if lowestAliveY and lowestAliveY - y > cfg.CatchUpDistance then
		current *= cfg.CatchUpMultiplier
	end
	if os.clock() < surgeUntil then
		current *= surgeMultiplier
	end
	y = math.min(y + current * dt, maxY)
	place()
end

return Threat
