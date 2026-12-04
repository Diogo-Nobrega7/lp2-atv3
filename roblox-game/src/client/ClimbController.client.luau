--!strict
-- Controle de mãos.
--   Botão esquerdo  = mão esquerda | Botão direito = mão direita
--   Segure para agarrar onde a mira aponta (segurar o botão no ar = pega a primeira agarra que passar).
--   Com a mão presa, OLHE PARA BAIXO para puxar o corpo para cima. Puxe acima de um patamar para subir nele.
--   Espaço segurando a parede = impulso na direção da câmera (segure para carregar, solte para pular).
-- Sensação: a mão leva um instante para chegar; uma mão = o corpo balança; duas mãos paradas = descanso;
-- stamina no fim = a mão escorrega; soltar subindo preserva o embalo.
-- Roda no cliente: o personagem pertence fisicamente ao jogador, então a física replica sozinha.
--
-- Publica no LocalPlayer (atributos locais, lidos por HUD e Effects):
--   Stamina (0..1), HandsHeld (0..2), LaunchedAt (os.clock do último impulso), GripTarget (bool: mira em algo agarrável)
--   LaunchCharge (0..1), GripSide (-1 esq, 0, 1 dir), Resting, Slipping, ImpactAt/ImpactStrength (tranco/queda), MantledAt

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

local TouchControls = require(script.Parent:WaitForChild("TouchControls"))
local HandRig = require(script.Parent:WaitForChild("HandRig"))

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
	rig: HandRig.Rig,
	visualCF: CFrame,
	curl: number,
	want: boolean, -- botão apertado
	attach: number, -- 0..1: a mão chegando ao ponto (o puxão entra junto)
	grabCamY: number, -- altura da câmera ao agarrar (subir no patamar exige ter começado abaixo da borda)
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
	land = makeSound(Config.Sounds.Land, 0.8),
	slip = makeSound(Config.Sounds.Slip, 0.5),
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

-- Mãos visuais (rig em HandRig.luau) ------------------------------------------------------------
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
		rig = HandRig.new(side, camera),
		visualCF = camera.CFrame,
		curl = 0.4,
		want = false,
		attach = 0,
		grabCamY = 0,
	}
end

local hands: { Hand } = {
	makeHand("Left", Enum.UserInputType.MouseButton1, -1),
	makeHand("Right", Enum.UserInputType.MouseButton2, 1),
}

-- Luva escolhida (atributo "Luva", vindo do perfil salvo)
local Conquistas = require(Shared:WaitForChild("Conquistas"))
local function applyLuva()
	local luva = Conquistas.luva(player:GetAttribute("Luva") :: string?)
	for _, h in hands do
		h.rig:setStyle(luva.sleeve, luva.stripe, luva.glove)
	end
end
player:GetAttributeChangedSignal("Luva"):Connect(applyLuva)
applyLuva()

-- Poeira no ponto agarrado (só local) ------------------------------------------------------------
local dustAttachment = Instance.new("Attachment")
dustAttachment.Name = "GripDust"
dustAttachment.Parent = workspace.Terrain
local dust = Instance.new("ParticleEmitter")
dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
dust.Rate = 0
dust.Lifetime = NumberRange.new(0.4, 0.9)
dust.Speed = NumberRange.new(1, 3)
dust.SpreadAngle = Vector2.new(70, 70)
dust.EmissionDirection = Enum.NormalId.Front
dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1.1) })
dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
dust.Color = ColorSequence.new(Color3.fromRGB(150, 140, 125))
dust.Acceleration = Vector3.new(0, -5, 0)
dust.Drag = 4
dust.LightInfluence = 1
dust.Parent = dustAttachment

local function puff(pos: Vector3, normal: Vector3, amount: number)
	dustAttachment.WorldCFrame = CFrame.lookAt(pos, pos + normal)
	dust:Emit(amount)
end

-- Cortinas d'água (Cisterna) ---------------------------------------------------------------------------
local waterfalls: { [BasePart]: boolean } = {}
CollectionService:GetInstanceAddedSignal("Waterfall"):Connect(function(inst)
	if inst:IsA("BasePart") then
		waterfalls[inst] = true
	end
end)
CollectionService:GetInstanceRemovedSignal("Waterfall"):Connect(function(inst)
	waterfalls[inst :: BasePart] = nil
end)
for _, inst in CollectionService:GetTagged("Waterfall") do
	if inst:IsA("BasePart") then
		waterfalls[inst] = true
	end
end

local function underWaterfall(pos: Vector3): boolean
	for part in waterfalls do
		if not part.Parent then
			waterfalls[part] = nil
			continue
		end
		local lp = part.CFrame:PointToObjectSpace(pos)
		local half = part.Size / 2 + Vector3.new(0.8, 0, 1.5) -- folga: o corpo é mais largo que um ponto
		if math.abs(lp.X) <= half.X and math.abs(lp.Y) <= half.Y and math.abs(lp.Z) <= half.Z then
			return true
		end
	end
	return false
end

-- Estado do personagem ----------------------------------------------------------------------------
local humanoid: Humanoid?
local root: BasePart?
local align: AlignPosition?
local orient: AlignOrientation?
local headOffset = Vector3.new(0, 1.5, 0)

local stamina = Config.StaminaMax
local groundedTime = 0
local lastLaunch = 0
local lastReleaseAt = -math.huge
local exhaustedUntil = 0
local idleTime = 0
local charging = false
local chargeStart = 0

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

local function impact(strength: number)
	player:SetAttribute("ImpactStrength", math.clamp(strength, 0, 1))
	player:SetAttribute("ImpactAt", os.clock())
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

local launch: (charge: number) -> ()

local function release(hand: Hand, silent: boolean?)
	if not hand.held then
		return
	end
	hand.held = false
	hand.part = nil
	hand.attach = 0
	lastReleaseAt = os.clock()
	if not silent then
		play(sounds.release)
	end
	if heldCount() == 0 then
		setClimbing(false)
		-- embalo: soltar no meio de um puxão para cima arremessa o corpo (encadear agarras)
		if root then
			local v = root.AssemblyLinearVelocity
			if v.Y > 2 then
				root.AssemblyLinearVelocity = Vector3.new(
					v.X * Config.ReleaseFling,
					math.min(v.Y * Config.ReleaseFling, Config.ReleaseFlingMax),
					v.Z * Config.ReleaseFling
				)
			end
		end
		-- soltou tudo carregando o impulso: pula com o que carregou
		if charging then
			charging = false
			launch(math.clamp((os.clock() - chargeStart) / Config.LaunchChargeTime, 0, 1))
		end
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

-- Raio central; se errar, uma esfera fina tenta de novo (perdoa mira imprecisa no meio do pulo)
local function aimCast(): RaycastResult?
	local origin = camera.CFrame.Position
	local dir = camera.CFrame.LookVector * Config.Reach
	local result = workspace:Raycast(origin, dir, rayParams)
	if result and canGrip(result.Instance :: BasePart) then
		return result
	end
	local sphere = workspace:Spherecast(origin, Config.GrabAssistRadius, dir, rayParams)
	if sphere and canGrip(sphere.Instance :: BasePart) then
		return sphere
	end
	return nil
end

local function tryGrab(hand: Hand): boolean
	if not (root and humanoid) or humanoid.Health <= 0 or stamina <= 0 or os.clock() < exhaustedUntil then
		return false
	end
	local result = aimCast()
	if not result then
		return false
	end
	local part = result.Instance :: BasePart
	local origin = camera.CFrame.Position
	local rootPart = root :: BasePart
	hand.held = true
	hand.part = part
	hand.attach = 0
	hand.grabCamY = origin.Y
	hand.localPoint = part.CFrame:PointToObjectSpace(result.Position)
	hand.localNormal = part.CFrame:VectorToObjectSpace(result.Normal)
	hand.distance = math.max((result.Position - origin).Magnitude, Config.MinGripDistance)
	setClimbing(true)
	play(sounds.grab)
	puff(result.Position, result.Normal, 5)

	local now = os.clock()
	local fall = -rootPart.AssemblyLinearVelocity.Y
	if fall > Config.CatchFallSpeed then
		-- agarrar no meio da queda: tranco no braço
		stamina = math.max(0, stamina - (fall - Config.CatchFallSpeed) * Config.CatchStaminaPerSpeed)
		impact((fall - Config.CatchFallSpeed) / 60 + 0.2)
		makeNoise(NOISE.GrabRushed)
		puff(result.Position, result.Normal, 10)
	else
		makeNoise(if now - lastGrabAt < RUSH_WINDOW then NOISE.GrabRushed else NOISE.GrabCalm)
	end
	lastGrabAt = now
	-- tipo de agarra (o rádio usa para dar dicas na primeira vez)
	local parentModel = part.Parent
	local kind = if part:GetAttribute("Tainted")
		then "tainted"
		elseif part:GetAttribute("Crumble") then "crumble"
		elseif part:GetAttribute("Wet") then "wet"
		elseif CollectionService:HasTag(part, "Cable") then "cable"
		elseif CollectionService:HasTag(part, "MovingHold") then "moving"
		elseif CollectionService:HasTag(part, "FriendHand") then "friend"
		elseif parentModel and CollectionService:HasTag(parentModel, "Pendulum") then "pendulum"
		elseif parentModel and CollectionService:HasTag(parentModel, "Cabin") then "cabin"
		else "normal"
	player:SetAttribute("GripEvent", kind)
	player:SetAttribute("GripEventAt", now)
	if part:GetAttribute("Crumble") then
		gripRemote:FireServer(part)
		play(sounds.crumble)
	elseif kind == "friend" then
		gripRemote:FireServer(part) -- o servidor conta a ajuda (insígnia) e avisa o amigo
	end
	return true
end

function launch(charge: number)
	if not root then
		return
	end
	local now = os.clock()
	local fromWall = heldCount() > 0 or now - lastReleaseAt <= Config.LaunchGrace
	local cost = Config.LaunchMinStamina + (Config.LaunchMaxStamina - Config.LaunchMinStamina) * charge
	if not fromWall or now - lastLaunch < Config.LaunchCooldown or stamina < cost then
		return
	end
	lastLaunch = now
	stamina -= cost
	charging = false
	for _, h in hands do
		local part = h.part
		if part then
			puff(part.CFrame:PointToWorldSpace(h.localPoint), camera.CFrame.LookVector * -1, 6)
		end
	end
	releaseAll(true)
	for _, h in hands do
		h.want = false -- precisa clicar de novo para agarrar (senão a mão pegaria a mesma parede)
	end
	local speed = Config.LaunchMinSpeed + (Config.LaunchMaxSpeed - Config.LaunchMinSpeed) * charge
	local dir = camera.CFrame.LookVector
	;(root :: BasePart).AssemblyLinearVelocity = (dir + Vector3.new(0, Config.LaunchUpBias, 0)).Unit * speed
	player:SetAttribute("LaunchPower", charge)
	player:SetAttribute("LaunchedAt", now)
	play(sounds.launch)
	makeNoise(NOISE.Launch)
end

-- Subir no patamar: mão no topo de uma superfície larga e a cabeça já acima da borda
local function mantleDirection(h: Hand, part: BasePart, gripWorld: Vector3, look: Vector3): Vector3?
	if not root or part.CFrame.UpVector.Y < 0.9 then
		return nil
	end
	if part.Size.X < Config.MantleMinSize or part.Size.Z < Config.MantleMinSize then
		return nil -- agarras pequenas não contam
	end
	if h.localPoint.Y < part.Size.Y / 2 - Config.MantleEdge then
		return nil
	end
	local edgeY = part.Position.Y + part.Size.Y / 2
	if h.grabCamY > edgeY + Config.MantleClearance or camera.CFrame.Position.Y < edgeY + Config.MantleClearance then
		return nil
	end
	local rootPos = (root :: BasePart).Position
	local flat = Vector3.new(gripWorld.X - rootPos.X, 0, gripWorld.Z - rootPos.Z)
	if flat.Magnitude < 0.2 then
		flat = Vector3.new(look.X, 0, look.Z)
	end
	return if flat.Magnitude > 0.01 then flat.Unit else nil
end

local function mantle(dir: Vector3)
	releaseAll(true)
	for _, h in hands do
		h.want = false
	end
	if root then
		root.AssemblyLinearVelocity = dir * Config.MantleForwardSpeed + Vector3.yAxis * Config.MantleUpSpeed
	end
	player:SetAttribute("MantledAt", os.clock())
	makeNoise(NOISE.GrabCalm)
end

local function onCharacter(char: Model)
	releaseAll(true)
	charging = false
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
	ap.Responsiveness = Config.TwoHandResponsiveness
	ap.MaxForce = Config.PullMaxForce
	ap.MaxVelocity = Config.PullMaxSpeed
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
	exhaustedUntil = 0
	local hum = humanoid :: Humanoid
	hum.Died:Connect(function()
		releaseAll(true)
		charging = false
	end)
end

-- Ataque de inimigo (decidido pelo servidor; aplicado aqui porque o cliente controla o próprio corpo)
enemyHit.OnClientEvent:Connect(function(_kind: string, staminaLoss: number, releaseHands: number, from: Vector3, push: number)
	stamina = math.max(0, stamina - staminaLoss)
	charging = false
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
		h.want = false -- precisa apertar de novo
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

-- Entradas: mouse (esquerdo/direito), controle (gatilhos L2/R2 ou L1/R1, A = impulso) e toque (TouchControls).
local function handDown(h: Hand)
	h.want = true
	tryGrab(h)
end

local function handUp(h: Hand)
	h.want = false
	release(h)
end

local function chargeDown()
	if heldCount() > 0 then
		charging = true
		chargeStart = os.clock()
	else
		launch(0) -- logo depois de soltar: impulso rápido (perdão de tempo)
	end
end

local function chargeUp()
	if charging then
		charging = false
		launch(math.clamp((os.clock() - chargeStart) / Config.LaunchChargeTime, 0, 1))
	end
end

local PAD_HAND: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.ButtonL2] = 1,
	[Enum.KeyCode.ButtonL1] = 1,
	[Enum.KeyCode.ButtonR2] = 2,
	[Enum.KeyCode.ButtonR1] = 2,
}

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	for _, h in hands do
		if input.UserInputType == h.inputType then
			handDown(h)
		end
	end
	local pad = PAD_HAND[input.KeyCode]
	if pad then
		handDown(hands[pad])
	end
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
		chargeDown()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	for _, h in hands do
		if input.UserInputType == h.inputType then
			handUp(h)
		end
	end
	local pad = PAD_HAND[input.KeyCode]
	if pad then
		handUp(hands[pad])
	end
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
		chargeUp()
	end
end)

-- Celular/tablet: botões grandes na tela (a câmera continua no arrastar do dedo)
if UserInputService.TouchEnabled then
	TouchControls.create({
		hand = function(index: number, down: boolean)
			if down then
				handDown(hands[index])
			else
				handUp(hands[index])
			end
		end,
		charge = function(down: boolean)
			if down then
				chargeDown()
			else
				chargeUp()
			end
		end,
	})
end

-- Loop --------------------------------------------------------------------------------------------
local lastGripTarget = false

local function updateHandVisual(h: Hand, target: CFrame, curlTarget: number, dt: number)
	local alpha = 1 - math.exp(-Config.HandLerpSpeed * dt)
	h.visualCF = h.visualCF:Lerp(target, alpha)
	h.curl += (curlTarget - h.curl) * (1 - math.exp(-14 * dt))
	h.rig:update(h.visualCF, h.curl)
end

RunService.RenderStepped:Connect(function(dt)
	local camCF = camera.CFrame
	local look = camCF.LookVector
	local alive = humanoid ~= nil and (humanoid :: Humanoid).Health > 0
	local staminaFrac = stamina / Config.StaminaMax
	local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
	local tiredK = if staminaFrac < Config.StaminaLowThreshold then 1 - staminaFrac / Config.StaminaLowThreshold else 0
	local slipK = if staminaFrac < Config.SlipThreshold then 1 - staminaFrac / Config.SlipThreshold else 0

	-- botão segurado com a mão solta: continua tentando (pega a agarra que passar pela mira)
	if alive then
		for _, h in hands do
			if h.want and not h.held then
				tryGrab(h)
			end
		end
	end

	-- Mãos presas: a câmera precisa ficar onde a mão "alcança" o ponto agarrado.
	-- Olhar para baixo => câmera sobe => o corpo é puxado para cima.
	local targetSum = Vector3.zero
	local weight = 0
	local count = 0
	local gripSide = 0
	local slipping = false
	local mantleDir: Vector3? = nil
	-- superfícies especiais: multiplicador de cansaço por mão e cabos
	local drainHands = 0
	local cableHands = 0
	local heldNow = 0
	for _, h in hands do
		local part = h.part
		if h.held and part then
			heldNow += 1
			local m = 1
			if part:GetAttribute("Wet") then
				m = Config.WetDrainMultiplier
			elseif CollectionService:HasTag(part, "Cable") then
				m = Config.CableDrainMultiplier
				cableHands += 1
			end
			drainHands += m
		end
	end
	local onlyOneHand = heldNow == 1
	for _, h in hands do
		local part = h.part
		if h.held and part then
			if not part:IsDescendantOf(workspace) or part:GetAttribute("Crumbled") then
				release(h)
				continue
			end
			-- stamina no fim: a mão escorrega pela superfície até soltar
			if slipK > 0 then
				h.localPoint += part.CFrame:VectorToObjectSpace(Vector3.new(0, -Config.SlipSpeed * slipK * dt, 0))
				local half = part.Size / 2 + Vector3.one * 0.25
				local lp = h.localPoint
				if math.abs(lp.X) > half.X or math.abs(lp.Y) > half.Y or math.abs(lp.Z) > half.Z then
					release(h)
					play(sounds.slip)
					continue
				end
				slipping = true
			end
			-- agarra contaminada pela gavinha do Breu: escorrega rápido
			if part:GetAttribute("Tainted") then
				h.localPoint += part.CFrame:VectorToObjectSpace(Vector3.new(0, -5 * dt, 0))
				local half = part.Size / 2 + Vector3.one * 0.2
				local lp = h.localPoint
				if math.abs(lp.X) > half.X or math.abs(lp.Y) > half.Y or math.abs(lp.Z) > half.Z then
					release(h)
					play(sounds.slip)
					continue
				end
				slipping = true
			end
			-- cabo com uma mão só: escorrega
			if cableHands > 0 and onlyOneHand and CollectionService:HasTag(part, "Cable") then
				h.localPoint += part.CFrame:VectorToObjectSpace(Vector3.new(0, -Config.CableSlideSpeed * dt, 0))
				if math.abs(h.localPoint.X) > part.Size.X / 2 then
					release(h)
					continue
				end
				slipping = true
			end
			local gripWorld = part.CFrame:PointToWorldSpace(h.localPoint)
			local normal = part.CFrame:VectorToWorldSpace(h.localNormal)
			h.attach = math.min(1, h.attach + dt / Config.ReachTime)
			targetSum += ((gripWorld - look * h.distance) - headOffset) * h.attach
			weight += h.attach
			count += 1
			gripSide += h.side
			mantleDir = mantleDir or mantleDirection(h, part, gripWorld, look)

			-- palma encostada na superfície, dedos para "dentro" dela; treme e afrouxa quando cansado
			local up = if math.abs(normal.Y) > 0.9 then look else Vector3.yAxis
			local shakeV = (Vector3.new(math.random(), math.random(), math.random()) - Vector3.one * 0.5) * 0.05 * tiredK
			local palmPos = gripWorld + normal * 0.12 + shakeV
			updateHandVisual(h, CFrame.lookAt(palmPos, palmPos + up, normal), 0.85 - slipK * 0.35, dt)
		end
		if not h.held then
			-- mão solta: à frente da câmera; sobe e abre caindo; estica quando o botão está apertado
			idleTime += dt / #hands
			local fallK = math.clamp(-velocity.Y / 60, 0, 1)
			local sway = math.sin(idleTime * 2 + h.side) * 0.03
			local tremor = (math.random() - 0.5) * 0.04 * tiredK
			local reach = if h.want then 0.5 else 0
			local rest = camCF
				* CFrame.new(h.side * (0.75 + 0.2 * fallK), -0.75 + 0.55 * fallK + sway + tremor, -1.6 - reach)
				* CFrame.Angles(math.rad(55 - 35 * fallK - reach * 40), 0, h.side * math.rad(-15 - 10 * fallK))
			local curl = if h.want or lastGripTarget then 0.05 else 0.4
			updateHandVisual(h, rest, curl, dt)
		end
		h.rig:setVisible(alive)
	end

	if mantleDir then
		mantle(mantleDir)
		count, weight, gripSide = 0, 0, 0
	end

	if count > 0 and align and orient and root then
		local avg = if weight > 0 then targetSum / weight else root.Position
		local target = root.Position:Lerp(avg, weight / count)
		if count == 1 then
			target -= Vector3.new(0, Config.OneHandSag, 0)
		end
		align.Position = target
		align.Responsiveness = if count >= 2 then Config.TwoHandResponsiveness else Config.OneHandResponsiveness
		local yaw = math.atan2(-look.X, -look.Z)
		orient.CFrame = CFrame.Angles(0, yaw, 0)
	end

	-- Stamina
	local resting = false
	if count > 0 then
		local mult = if count >= 2 then Config.StaminaDrainTwoHandsMultiplier else 1
		if count >= 2 and velocity.Magnitude < Config.RestSpeed and not charging then
			mult *= Config.RestDrainMultiplier
			resting = true
		end
		if workspace:GetAttribute("FanBoost") then
			mult *= Config.GustDrainMultiplier
		end
		stamina -= Config.StaminaDrainPerHand * math.max(drainHands, count) * mult * dt
		groundedTime = 0
		if stamina <= 0 then
			stamina = 0
			exhaustedUntil = os.clock() + Config.ExhaustedLockout
			charging = false
			releaseAll()
			play(sounds.slip)
		end
	elseif humanoid and humanoid.FloorMaterial ~= Enum.Material.Air then
		groundedTime += dt
		if groundedTime >= Config.StaminaRegenDelay then
			stamina = math.min(Config.StaminaMax, stamina + Config.StaminaRegenGround * dt)
		end
	else
		groundedTime = 0
	end

	-- cortina d'água: cansa quem está embaixo e empurra quem está solto
	local wet = alive and underWaterfall(camCF.Position)
	if wet then
		if count > 0 then
			stamina = math.max(0, stamina - Config.WaterfallDrain * dt)
		elseif root and velocity.Y > -60 then
			root.AssemblyLinearVelocity -= Vector3.new(0, Config.WaterfallPush * dt, 0)
		end
	end
	player:SetAttribute("UnderWater", wet)

	staminaFrac = stamina / Config.StaminaMax
	if sounds.breath then
		local target = if staminaFrac < Config.StaminaLowThreshold
			then 0.7 * (1 - staminaFrac / Config.StaminaLowThreshold)
			else 0
		sounds.breath.Volume += (target - sounds.breath.Volume) * math.min(1, dt * 3)
	end

	-- mira: mostra se dá para agarrar o que está à frente
	local gripTarget = false
	if alive and os.clock() >= exhaustedUntil then
		gripTarget = aimCast() ~= nil
	end

	local charge = if charging then math.clamp((os.clock() - chargeStart) / Config.LaunchChargeTime, 0, 1) else 0
	player:SetAttribute("Stamina", staminaFrac)
	player:SetAttribute("HandsHeld", count)
	player:SetAttribute("GripTarget", gripTarget)
	player:SetAttribute("LaunchCharge", charge)
	player:SetAttribute("GripSide", gripSide)
	player:SetAttribute("Resting", resting)
	player:SetAttribute("Slipping", slipping)
	lastGripTarget = gripTarget

	-- queda: velocidade terminal, tranco e barulho ao aterrissar
	if root and humanoid then
		local airborne = humanoid.FloorMaterial == Enum.Material.Air
		if airborne and count == 0 and velocity.Y < -Config.TerminalFallSpeed then
			root.AssemblyLinearVelocity = Vector3.new(velocity.X, -Config.TerminalFallSpeed, velocity.Z)
		end
		if airborne then
			fallSpeed = math.min(fallSpeed, velocity.Y)
		elseif wasAirborne and fallSpeed < -Config.ImpactMinSpeed then
			makeNoise(NOISE.Land)
			impact((-fallSpeed - Config.ImpactMinSpeed) / 70 + 0.25)
			play(sounds.land)
			puff(root.Position - Vector3.new(0, 2.8, 0), Vector3.yAxis, 12)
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
