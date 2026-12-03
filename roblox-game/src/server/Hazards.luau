--!strict
-- Agarras que quebram e canos quentes. O cliente avisa que agarrou; o servidor valida e derruba.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClimbConfig = require(Shared:WaitForChild("ClimbConfig"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local AIConfig = require(Shared:WaitForChild("AIConfig"))
local Motion = require(Shared:WaitForChild("Motion"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local Senses = require(script.Parent:WaitForChild("AI"):WaitForChild("Senses"))

local Hazards = {}

local MAX_GRIP_DISTANCE = ClimbConfig.Reach + 8 -- folga para latência
local lastPipeHit: { [Player]: number } = {}

local function crumble(hold: BasePart)
	if hold:GetAttribute("Crumbling") then
		return
	end
	hold:SetAttribute("Crumbling", true)
	-- madeira rachando é o barulho mais alto do poço: chama os Rastejantes
	Senses.emitNoise(hold.Position, AIConfig.Senses.NoiseRadius.Crumble, nil)
	local home = hold:GetAttribute("HomeCFrame") :: CFrame?
	local color = hold.Color

	-- treme antes de cair (aviso para o jogador)
	local shake = TweenService:Create(
		hold,
		TweenInfo.new(0.06, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1, true),
		{ CFrame = hold.CFrame * CFrame.new(0.08, 0.05, 0) }
	)
	shake:Play()
	hold.Color = color:Lerp(Color3.new(0, 0, 0), 0.4)

	task.delay(GameConfig.CrumbleDelay, function()
		shake:Cancel()
		if not hold.Parent then
			return
		end
		hold:SetAttribute("Crumbled", true)
		hold.CanCollide = false
		hold.CanQuery = false
		-- cai e some com tween (continua ancorada, então não é destruída pelo limite do mundo)
		local base = home or hold.CFrame
		TweenService:Create(
			hold,
			TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ CFrame = base * CFrame.new(0, -14, 0) * CFrame.Angles(0.6, 0, 0.4), Transparency = 1 }
		):Play()

		task.delay(GameConfig.CrumbleRespawn, function()
			if not hold.Parent then
				return
			end
			hold.CFrame = base
			hold.Color = color
			hold.CanCollide = true
			hold.CanQuery = true
			hold.Transparency = 0
			hold:SetAttribute("Crumbled", nil)
			hold:SetAttribute("Crumbling", nil)
		end)
	end)
end

local function onGrip(player: Player, part: unknown)
	if typeof(part) ~= "Instance" or not (part :: Instance):IsA("BasePart") then
		return
	end
	local hold = part :: BasePart
	if not CollectionService:HasTag(hold, "CrumbleHold") then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	if (root.Position - hold.Position).Magnitude > MAX_GRIP_DISTANCE then
		return
	end
	crumble(hold)
end

local function onPipeTouched(pipe: BasePart, other: BasePart)
	local character = other:FindFirstAncestorOfClass("Model")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local player = character and Players:GetPlayerFromCharacter(character)
	if not (humanoid and player) or humanoid.Health <= 0 then
		return
	end
	local now = os.clock()
	if now - (lastPipeHit[player] or 0) < 0.5 then
		return
	end
	lastPipeHit[player] = now
	humanoid:TakeDamage(GameConfig.PipeDamage)
	-- empurra para longe do cano
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local away = root.Position - pipe.Position
		away = Vector3.new(away.X, 0, away.Z)
		if away.Magnitude > 0.01 then
			root.AssemblyLinearVelocity += away.Unit * 25
		end
	end
end

function Hazards.init()
	Remotes.get(Remotes.Names.GripPart).OnServerEvent:Connect(onGrip)

	local function hookPipe(inst: Instance)
		if inst:IsA("BasePart") then
			local pipe = inst
			pipe.Touched:Connect(function(other)
				onPipeTouched(pipe, other)
			end)
		end
	end
	CollectionService:GetInstanceAddedSignal("HotPipe"):Connect(hookPipe)
	for _, pipe in CollectionService:GetTagged("HotPipe") do
		hookPipe(pipe)
	end

	Players.PlayerRemoving:Connect(function(player)
		lastPipeHit[player] = nil
	end)

	-- Correntes e cabines: o servidor atualiza a 10 Hz (verdade para colisão e IA);
	-- os clientes animam suave a cada quadro com a mesma fórmula (client/Movers).
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local t = workspace:GetServerTimeNow()
		for _, tag in { "Pendulum", "Cabin" } do
			for _, inst in CollectionService:GetTagged(tag) do
				if inst:IsA("Model") and inst:IsDescendantOf(workspace) then
					Motion.apply(inst, t)
				end
			end
		end
	end)
end

return Hazards
