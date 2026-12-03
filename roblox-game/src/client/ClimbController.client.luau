--!strict
-- Controle de mãos.
--   Botão esquerdo  = mão esquerda | Botão direito = mão direita
--   Segure para agarrar onde a mira aponta; com a mão presa, OLHE PARA BAIXO para puxar o corpo para cima.
--   Espaço segurando a parede = impulso na direção da câmera.
-- Roda no cliente: o personagem pertence fisicamente ao jogador, então a física replica sozinha.
--
-- Publica no LocalPlayer (atributos locais, lidos por HUD e Effects):
--   Stamina (0..1), HandsHeld (0..2), LaunchedAt (os.clock do último impulso), GripTarget (bool: mira em algo agarrável)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("ClimbConfig"))
local AIConfig = require(Shared:WaitForChild("AIConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local gripRemote = Remotes.get(Remotes.Names.GripPart)
local aiReport = Remotes.getUnreliable(Remotes.Names.AIReport)
local enemyHit = Remotes.get(Remotes.Names.EnemyHit)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

type Hand = {
	name: string,
	inputType: Enum.UserInputType,
	side: number, -- -1 esquerda, 1 direita
	held: boolean,
	part: BasePart?,
	localPoint: Vector3, -- ponto agarrado no espaço local da peça (funciona com peças que se movem)
	localNormal: Vector3,
	distance: number,
	palm: Part,
	fingers: Part,
	visualCF: CFrame,
}

-- Sons --------------------------------------------------------------------------------------------
local function makeSound(id: string, volume: number, looped: boolean?): Sound?
	if id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.Looped = looped == true
	s.Parent = SoundService
	return s
end

local sounds = {
	grab = makeSound(Config.Sounds.Grab, 0.6),
	release = makeSound(Config.Sounds.Release, 0.4),
	launch = makeSound(Config.Sounds.Launch, 0.7),
	crumble = makeSound(Config.Sounds.Crumble, 0.8),
	breath = makeSound(Config.Sounds.Breath, 0, true),
}

local function play(s: Sound?, pitchJitter: number?)
	if s then
		s.PlaybackSpeed = 1 + (math.random() - 0.5) * (pitchJitter or 0.15)
		s:Play()
	end
end

if sounds.breath then
	sounds.breath:Play()
end

-- Mãos visuais ------------------------------------------------------------------------------------
local SKIN = Color3.fromRGB(214, 176, 150)
local GLOVE = Color3.fromRGB(58, 52, 46)

local function visualPart(name: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Fabric
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = camera
	return p
end

local function makeHand(name: string, inputType: Enum.UserInputType, side: number): Hand
	return {
		name = name,
		inputType = inputType,
		side = side,
		held = false,
		part = nil,
		localPoint = Vector3.zero,
		localNormal = Vector3.zAxis,
		distance = 0,
		palm = visualPart(name .. "Palm", Vector3.new(0.42, 0.14, 0.46), GLOVE),
		fingers = visualPart(name .. "Fingers", Vector3.new(0.4, 0.12, 0.3), SKIN),
		visualCF = camera.CFrame,
	}
end

local hands: { Hand } = {
	makeHand("Left", Enum.UserInputType.MouseButton1, -1),
	makeHand("Right", Enum.UserInputType.MouseButton2, 1),
}

-- Estado do personagem ----------------------------------------------------------------------------
local humanoid: Humanoid?
local root: BasePart?
local align: AlignPosition?
local orient: AlignOrientation?
local headOffset = Vector3.new(0, 1.5, 0)

local stamina = Config.StaminaMax
local groundedTime = 0
local lastLaunch = 0
local idleTime = 0

-- Ruído (para os Rastejantes): guarda o maior ruído desde o último relatório, 0..1 do raio máximo
local NOISE = AIConfig.Senses.NoiseRadius
local RUSH_WINDOW = 0.6 -- agarrar menos que isto depois da outra mão = pressa (barulho)
local pendingNoise = 0
local lastGrabAt = 0
local reportTimer = 0
local wasAirborne = false
local fallSpeed = 0

local function makeNoise(radius: number)
	pendingNoise = math.max(pendingNoise, math.clamp(radius / NOISE.Launch, 0, 1))
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.FilterDescendantsInstances = { camera }

local function heldCount(): number
	local n = 0
	for _, h in hands do
		if h.held then
			n += 1
		end
	end
	return n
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

local function release(hand: Hand, silent: boolean?)
	if not hand.held then
		return
	end
	hand.held = false
	hand.part = nil
	if not silent then
		play(sounds.release)
	end
	if heldCount() == 0 then
		setClimbing(false)
	end
end

local function releaseAll(silent: boolean?)
	for _, h in hands do
		release(h, silent)
	end
end

local function canGrip(part: BasePart): boolean
	if not part.CanCollide or part:GetAttribute("Crumbled") then
		return false
	end
	return not CollectionService:HasTag(part, Config.NoGripTag)
end

local function aimRaycast(): RaycastResult?
	return workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * Config.Reach, rayParams)
end

local function tryGrab(hand: Hand)
	if not (root and humanoid) or humanoid.Health <= 0 or stamina <= 0 then
		return
	end
	local result = aimRaycast()
	if not result then
		return
	end
	local part = result.Instance :: BasePart
	if not canGrip(part) then
		return
	end
	local origin = camera.CFrame.Position
	hand.held = true
	hand.part = part
	hand.localPoint = part.CFrame:PointToObjectSpace(result.Position)
	hand.localNormal = part.CFrame:VectorToObjectSpace(result.Normal)
	hand.distance = math.max((result.Position - origin).Magnitude, Config.MinGripDistance)
	setClimbing(true)
	play(sounds.grab)
	local now = os.clock()
	makeNoise(if now - lastGrabAt < RUSH_WINDOW then NOISE.GrabRushed else NOISE.GrabCalm)
	lastGrabAt = now
	if part:GetAttribute("Crumble") then
		gripRemote:FireServer(part)
		play(sounds.crumble)
	end
end

local function launch()
	if not root or heldCount() == 0 or stamina < Config.LaunchStaminaCost then
		return
	end
	local now = os.clock()
	if now - lastLaunch < Config.LaunchCooldown then
		return
	end
	lastLaunch = now
	stamina -= Config.LaunchStaminaCost
	releaseAll(true)
	local dir = camera.CFrame.LookVector
	root.AssemblyLinearVelocity = (dir + Vector3.new(0, Config.LaunchUpBias, 0)).Unit * Config.LaunchSpeed
	player:SetAttribute("LaunchedAt", now)
	play(sounds.launch)
	makeNoise(NOISE.Launch)
end

local function onCharacter(char: Model)
	releaseAll(true)
	player.CameraMode = Enum.CameraMode.LockFirstPerson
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
	local hum = humanoid :: Humanoid
	hum.Died:Connect(function()
		releaseAll(true)
	end)
end

-- Ataque de inimigo (decidido pelo servidor; aplicado aqui porque o cliente controla o próprio corpo)
enemyHit.OnClientEvent:Connect(function(_kind: string, staminaLoss: number, releaseHands: number, from: Vector3, push: number)
	stamina = math.max(0, stamina - staminaLoss)
	-- solta mãos aleatórias entre as que estão presas
	local held = {}
	for _, h in hands do
		if h.held then
			table.insert(held, h)
		end
	end
	for _ = 1, math.min(releaseHands, #held) do
		local h = table.remove(held, math.random(1, #held)) :: Hand
		release(h, true)
	end
	if push > 0 and root then
		local away = root.Position - from
		away = Vector3.new(away.X, 0, away.Z)
		if away.Magnitude > 0.01 then
			root.AssemblyLinearVelocity += away.Unit * push + Vector3.new(0, push * 0.2, 0)
		end
	end
end)

player.CharacterAdded:Connect(onCharacter)
player.CharacterRemoving:Connect(function()
	releaseAll(true)
	humanoid, root, align, orient = nil, nil, nil, nil
end)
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

-- Loop --------------------------------------------------------------------------------------------
local function updateHandVisual(h: Hand, target: CFrame, curled: boolean, dt: number)
	local alpha = 1 - math.exp(-Config.HandLerpSpeed * dt)
	h.visualCF = h.visualCF:Lerp(target, alpha)
	h.palm.CFrame = h.visualCF
	-- dedos dobram sobre a borda quando a mão está presa
	local fingerOffset = if curled
		then CFrame.new(0, -0.1, -0.26) * CFrame.Angles(math.rad(-70), 0, 0)
		else CFrame.new(0, 0, -0.36) * CFrame.Angles(math.rad(-10), 0, 0)
	h.fingers.CFrame = h.visualCF * fingerOffset
end

RunService.RenderStepped:Connect(function(dt)
	local camCF = camera.CFrame
	local look = camCF.LookVector
	local alive = humanoid ~= nil and (humanoid :: Humanoid).Health > 0
	local staminaFrac = stamina / Config.StaminaMax

	-- Mãos presas: a câmera precisa ficar onde a mão "alcança" o ponto agarrado.
	-- Olhar para baixo => câmera sobe => o corpo é puxado para cima.
	local targetSum = Vector3.zero
	local count = 0
	for _, h in hands do
		local part = h.part
		if h.held and part then
			if not part:IsDescendantOf(workspace) or part:GetAttribute("Crumbled") then
				release(h)
			else
				local gripWorld = part.CFrame:PointToWorldSpace(h.localPoint)
				local normal = part.CFrame:VectorToWorldSpace(h.localNormal)
				targetSum += (gripWorld - look * h.distance) - headOffset
				count += 1
				-- palma encostada na superfície, dedos para "dentro" dela
				local up = if math.abs(normal.Y) > 0.9 then look else Vector3.yAxis
				local palmCF = CFrame.lookAt(gripWorld + normal * 0.12, gripWorld + normal * 0.12 + up, normal)
				updateHandVisual(h, palmCF, true, dt)
			end
		end
		if not h.held then
			-- mão solta: à frente da câmera, balançando de leve; treme quando cansado
			idleTime += dt / #hands
			local sway = math.sin(idleTime * 2 + h.side) * 0.03
			local tremor = if staminaFrac < Config.StaminaLowThreshold
				then (math.random() - 0.5) * 0.04 * (1 - staminaFrac / Config.StaminaLowThreshold)
				else 0
			local rest = camCF
				* CFrame.new(h.side * 0.75, -0.75 + sway + tremor, -1.6)
				* CFrame.Angles(math.rad(55), 0, h.side * math.rad(-15))
			updateHandVisual(h, rest, false, dt)
		end
		local visible = alive
		h.palm.Transparency = if visible then 0 else 1
		h.fingers.Transparency = if visible then 0 else 1
	end

	if count > 0 and align and orient then
		align.Position = targetSum / count
		local yaw = math.atan2(-look.X, -look.Z)
		orient.CFrame = CFrame.Angles(0, yaw, 0)
	end

	-- Stamina
	if count > 0 then
		local mult = if count >= 2 then Config.StaminaDrainTwoHandsMultiplier else 1
		stamina -= Config.StaminaDrainPerHand * count * mult * dt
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

	staminaFrac = stamina / Config.StaminaMax
	if sounds.breath then
		local target = if staminaFrac < Config.StaminaLowThreshold
			then 0.7 * (1 - staminaFrac / Config.StaminaLowThreshold)
			else 0
		sounds.breath.Volume += (target - sounds.breath.Volume) * math.min(1, dt * 3)
	end

	-- mira: mostra se dá para agarrar o que está à frente
	local gripTarget = false
	if alive then
		local result = aimRaycast()
		gripTarget = result ~= nil and canGrip(result.Instance :: BasePart)
	end

	player:SetAttribute("Stamina", staminaFrac)
	player:SetAttribute("HandsHeld", count)
	player:SetAttribute("GripTarget", gripTarget)

	-- queda forte num apoio faz barulho
	if root and humanoid then
		local airborne = humanoid.FloorMaterial == Enum.Material.Air
		if airborne then
			fallSpeed = math.min(fallSpeed, root.AssemblyLinearVelocity.Y)
		elseif wasAirborne and fallSpeed < -35 then
			makeNoise(NOISE.Land)
		end
		if not airborne then
			fallSpeed = 0
		end
		wasAirborne = airborne
	end

	-- relatório para a IA: para onde olho (Pendurados) e quanto barulho fiz (Rastejantes)
	reportTimer -= dt
	if reportTimer <= 0 then
		reportTimer = 1 / AIConfig.Senses.ReportRate
		if alive then
			aiReport:FireServer(camCF.LookVector, pendingNoise)
		end
		pendingNoise = 0
	end
end)
