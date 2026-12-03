--!strict
-- Protótipo do controle de mãos (estilo "climbing horror").
--   Botão esquerdo  = mão esquerda | Botão direito = mão direita
--   Segure para agarrar onde a mira aponta; com a mão presa, OLHE PARA BAIXO para puxar o corpo para cima.
--   Espaço segurando a parede = impulso na direção da câmera.
-- Roda no cliente: o personagem pertence fisicamente ao jogador, então a física replica sozinha.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ClimbConfig"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

player.CameraMode = Enum.CameraMode.LockFirstPerson

type Hand = {
	name: string,
	inputType: Enum.UserInputType,
	screenOffset: Vector3, -- posição da mão "solta" relativa à câmera
	held: boolean,
	part: BasePart?,
	localPoint: Vector3, -- ponto agarrado, no espaço local da peça (funciona com peças que se movem)
	distance: number,
	visual: Part,
}

local function makeHandVisual(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(0.45, 0.45, 0.45)
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.SmoothPlastic
	p.Color = Color3.fromRGB(230, 200, 180)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = camera
	return p
end

local hands: { Hand } = {
	{
		name = "Left",
		inputType = Enum.UserInputType.MouseButton1,
		screenOffset = Vector3.new(-0.9, -0.8, -2),
		held = false,
		part = nil,
		localPoint = Vector3.zero,
		distance = 0,
		visual = makeHandVisual("LeftHand"),
	},
	{
		name = "Right",
		inputType = Enum.UserInputType.MouseButton2,
		screenOffset = Vector3.new(0.9, -0.8, -2),
		held = false,
		part = nil,
		localPoint = Vector3.zero,
		distance = 0,
		visual = makeHandVisual("RightHand"),
	},
}

-- UI de stamina (provisória)
local gui = Instance.new("ScreenGui")
gui.Name = "ClimbHUD"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local barBack = Instance.new("Frame")
barBack.AnchorPoint = Vector2.new(0.5, 1)
barBack.Position = UDim2.new(0.5, 0, 1, -40)
barBack.Size = UDim2.fromOffset(240, 8)
barBack.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
barBack.BorderSizePixel = 0
barBack.Parent = gui
local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(1, 1)
barFill.BackgroundColor3 = Color3.fromRGB(220, 220, 220)
barFill.BorderSizePixel = 0
barFill.Parent = barBack

local humanoid: Humanoid?
local root: BasePart?
local align: AlignPosition?
local orient: AlignOrientation?
local headOffset = Vector3.new(0, 1.5, 0)

local stamina = Config.StaminaMax
local groundedTime = 0
local lastLaunch = 0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function anyHeld(): boolean
	for _, h in hands do
		if h.held then
			return true
		end
	end
	return false
end

local function setClimbing(on: boolean)
	if not (humanoid and align and orient) then
		return
	end
	align.Enabled = on
	orient.Enabled = on
	humanoid.PlatformStand = on
	if not on then
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
end

local function release(hand: Hand)
	if not hand.held then
		return
	end
	hand.held = false
	hand.part = nil
	if not anyHeld() then
		setClimbing(false)
	end
end

local function releaseAll()
	for _, h in hands do
		release(h)
	end
end

local function canGrip(part: BasePart): boolean
	if not part.CanCollide then
		return false
	end
	if CollectionService:HasTag(part, Config.NoGripTag) then
		return false
	end
	return true
end

local function tryGrab(hand: Hand)
	if not (root and humanoid) or humanoid.Health <= 0 or stamina <= 0 then
		return
	end
	local origin = camera.CFrame.Position
	local result = workspace:Raycast(origin, camera.CFrame.LookVector * Config.Reach, rayParams)
	if not result then
		return
	end
	local part = result.Instance :: BasePart
	if not canGrip(part) then
		return
	end
	hand.held = true
	hand.part = part
	hand.localPoint = part.CFrame:PointToObjectSpace(result.Position)
	hand.distance = math.max((result.Position - origin).Magnitude, 2)
	setClimbing(true)
end

local function launch()
	if not (root and anyHeld()) then
		return
	end
	local now = os.clock()
	if now - lastLaunch < Config.LaunchCooldown then
		return
	end
	lastLaunch = now
	releaseAll()
	local dir = camera.CFrame.LookVector
	root.AssemblyLinearVelocity = (dir + Vector3.new(0, 0.35, 0)).Unit * Config.LaunchSpeed
end

local function onCharacter(char: Model)
	releaseAll()
	humanoid = char:WaitForChild("Humanoid") :: Humanoid
	root = char:WaitForChild("HumanoidRootPart") :: BasePart
	local head = char:WaitForChild("Head") :: BasePart
	headOffset = head.Position - (root :: BasePart).Position
	rayParams.FilterDescendantsInstances = { char, camera }

	local att = Instance.new("Attachment")
	att.Name = "ClimbAttachment"
	att.Parent = root

	local ap = Instance.new("AlignPosition")
	ap.Mode = Enum.PositionAlignmentMode.OneAttachment
	ap.Attachment0 = att
	ap.Responsiveness = Config.PullResponsiveness
	ap.MaxForce = Config.PullMaxForce
	ap.Enabled = false
	ap.Parent = root
	align = ap

	local ao = Instance.new("AlignOrientation")
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.Responsiveness = 40
	ao.Enabled = false
	ao.Parent = root
	orient = ao

	stamina = Config.StaminaMax
	humanoid.Died:Connect(releaseAll)
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	for _, h in hands do
		if input.UserInputType == h.inputType then
			tryGrab(h)
		end
	end
	if input.KeyCode == Enum.KeyCode.Space then
		launch()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	for _, h in hands do
		if input.UserInputType == h.inputType then
			release(h)
		end
	end
end)

RunService.RenderStepped:Connect(function(dt)
	local camCF = camera.CFrame
	local look = camCF.LookVector

	-- Mãos presas: a câmera precisa ficar onde a mão "alcança" o ponto agarrado.
	-- Olhar para baixo => câmera sobe => o corpo é puxado para cima.
	local targetSum = Vector3.zero
	local heldCount = 0
	for _, h in hands do
		local part = h.part
		if h.held and part then
			if not part:IsDescendantOf(workspace) then
				release(h)
			else
				local gripWorld = part.CFrame:PointToWorldSpace(h.localPoint)
				local desiredCam = gripWorld - look * h.distance
				targetSum += desiredCam - headOffset
				heldCount += 1
				h.visual.Position = gripWorld
			end
		end
		if not h.held then
			h.visual.Position = camCF:PointToWorldSpace(h.screenOffset)
		end
	end

	if heldCount > 0 and align and orient then
		align.Position = targetSum / heldCount
		local yaw = math.atan2(-look.X, -look.Z)
		orient.CFrame = CFrame.Angles(0, yaw, 0)
	end

	-- Stamina
	if heldCount > 0 then
		local mult = if heldCount >= 2 then Config.StaminaDrainTwoHandsMultiplier else 1
		stamina -= Config.StaminaDrainPerHand * heldCount * mult * dt
		groundedTime = 0
		if stamina <= 0 then
			stamina = 0
			releaseAll()
		end
	elseif humanoid and humanoid.FloorMaterial ~= Enum.Material.Air then
		groundedTime += dt
		if groundedTime >= Config.StaminaRegenDelay then
			stamina = math.min(Config.StaminaMax, stamina + Config.StaminaRegenGround * dt)
		end
	else
		groundedTime = 0
	end
	barFill.Size = UDim2.fromScale(stamina / Config.StaminaMax, 1)
end)
