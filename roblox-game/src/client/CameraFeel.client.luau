--!strict
-- Movimento de câmera em primeira pessoa: dá peso ao corpo sem tirar o controle do jogador.
--   - inclina (roll) para o lado da mão que está segurando e para o lado em que o corpo está indo
--   - afunda e cabeceia no tranco (agarrar caindo) e na aterrissagem
--   - balanço de passos no chão, respiração pesada quando cansado
--   - pequeno "pulo" de cabeça ao subir num patamar
-- Só aplica offsets por cima da câmera padrão (que recalcula o CFrame a cada quadro), depois do Effects.
-- Lê os atributos locais publicados pelo ClimbController.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local function damp(current: number, target: number, speed: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-speed * dt))
end

local roll = 0
local bobTime = 0
local bobAmount = 0
local breathTime = 0

-- tranco: mola amortecida (dip = deslocamento para baixo, dipVel = velocidade)
local dip = 0
local dipVel = 0
local lastImpactAt = 0
local lastMantleAt = 0

RunService:BindToRenderStep("ClimbCameraFeel", Enum.RenderPriority.Camera.Value + 2, function(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (humanoid and root) or humanoid.Health <= 0 then
		roll, dip, dipVel = 0, 0, 0
		return
	end
	dt = math.min(dt, 1 / 20)
	local camCF = camera.CFrame
	local velocity = root.AssemblyLinearVelocity
	local held = (player:GetAttribute("HandsHeld") :: number?) or 0
	local gripSide = (player:GetAttribute("GripSide") :: number?) or 0
	local stamina = (player:GetAttribute("Stamina") :: number?) or 1
	local charge = (player:GetAttribute("LaunchCharge") :: number?) or 0
	local onGround = humanoid.FloorMaterial ~= Enum.Material.Air

	-- impulsos de tranco / aterrissagem / patamar
	local impactAt = (player:GetAttribute("ImpactAt") :: number?) or 0
	if impactAt ~= lastImpactAt then
		lastImpactAt = impactAt
		local strength = (player:GetAttribute("ImpactStrength") :: number?) or 0.3
		dipVel -= 7 * strength
	end
	local mantledAt = (player:GetAttribute("MantledAt") :: number?) or 0
	if mantledAt ~= lastMantleAt then
		lastMantleAt = mantledAt
		dipVel += 2.5
	end
	-- mola crítica-ish de volta a 0
	dipVel += (-dip * 90 - dipVel * 12) * dt
	dip += dipVel * dt

	-- roll: mão que segura puxa a cabeça para o lado; movimento lateral no ar inclina
	local lateral = velocity:Dot(camCF.RightVector)
	local rollTarget = -gripSide * 3.5 * (if held == 1 then 1 else 0.3)
	if not onGround and held == 0 then
		rollTarget += math.clamp(-lateral * 0.12, -5, 5)
	end
	roll = damp(roll, rollTarget, if held > 0 then 6 else 3, dt)

	-- passos
	local moving = onGround and humanoid.MoveDirection.Magnitude > 0.1 and held == 0
	bobAmount = damp(bobAmount, if moving then 1 else 0, 8, dt)
	bobTime += dt * humanoid.WalkSpeed * 0.55
	local bobY = math.abs(math.sin(bobTime)) * 0.12 * bobAmount
	local bobRoll = math.sin(bobTime) * 0.6 * bobAmount

	-- respiração: mais funda e rápida quanto mais cansado; carregar o impulso prende o ar
	local tired = math.clamp(1 - stamina / 0.35, 0, 1)
	breathTime += dt * (1.2 + tired * 2.2)
	local breathPitch = math.sin(breathTime) * (0.15 + tired * 0.9) * (1 - charge)
	local chargeCrouch = -charge * 0.25

	camera.CFrame = camCF
		* CFrame.new(0, dip * 0.6 + bobY + chargeCrouch, 0)
		* CFrame.Angles(math.rad(dip * 4 + breathPitch), 0, math.rad(roll + bobRoll))
end)
