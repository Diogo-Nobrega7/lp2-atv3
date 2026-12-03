--!strict
-- Animações locais dos inimigos (custo zero para o servidor, nada é replicado).
-- O servidor posiciona o modelo inteiro; aqui, a cada quadro, cada peça é recolocada a partir da peça
-- principal (PrimaryPart) com um pequeno deslocamento animado. Só anima o que está perto da câmera.
--
--   Pendurado: respira; a cabeça dá trancos; os dedos se mexem; quando você encara, a cabeça treme e a boca
--              abre (aviso do grito). Congelado = parado (a regra "só anda quando ninguém olha" continua clara).
--              Quando outro jogador NÃO está olhando e ele rasteja, os braços alternam como quem escala.
--   Rastejante: cabeça e mandíbula tremem; a espinha ondula; caçando, tudo fica mais agitado.
--   Capataz:   respiração pesada e cabeça acompanhando o holofote.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local camera = workspace.CurrentCamera
local RANGE = 120

type Piece = { part: BasePart, rest: CFrame }
type Rig = {
	model: Model,
	kind: string,
	pieces: { Piece },
	seed: number,
	twitch: number, -- tempo até o próximo tranco de cabeça
	twitchAngle: Vector3,
	twitchTarget: Vector3,
	neck: Vector3, -- pivô da cabeça no espaço da peça principal
}

local rigs: { [Model]: Rig } = {}

local function capture(model: Model, kind: string): Rig?
	local primary = model.PrimaryPart
	if not primary then
		return nil
	end
	local pieces = {}
	local inv = primary.CFrame:Inverse()
	local neck = Vector3.new(0, 1.5, 0)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= primary then
			local rest = inv * d.CFrame
			table.insert(pieces, { part = d, rest = rest })
			if d.Name == "Neck" then
				neck = rest.Position
			end
		end
	end
	return {
		model = model,
		kind = kind,
		pieces = pieces,
		seed = math.random() * 100,
		twitch = math.random() * 2,
		twitchAngle = Vector3.zero,
		twitchTarget = Vector3.zero,
		neck = neck,
	}
end

local function track(kind: string)
	local function add(inst: Instance)
		if not inst:IsA("Model") or rigs[inst] then
			return
		end
		-- espera o modelo chegar inteiro (streaming Atomic) antes de memorizar a pose
		task.defer(function()
			if inst.Parent and inst.PrimaryPart then
				local rig = capture(inst, kind)
				if rig then
					rigs[inst] = rig
				end
			end
		end)
	end
	CollectionService:GetInstanceAddedSignal(kind):Connect(add)
	CollectionService:GetInstanceRemovedSignal(kind):Connect(function(inst)
		rigs[inst :: Model] = nil
	end)
	for _, inst in CollectionService:GetTagged(kind) do
		add(inst)
	end
end
track("Pendurado")
track("Rastejante")
track("Capataz")

-- gira `rest` (espaço do modelo) em torno de `pivot` (espaço do modelo)
local function around(pivot: Vector3, rotation: CFrame, rest: CFrame): CFrame
	return CFrame.new(pivot) * rotation * CFrame.new(-pivot) * rest
end

local HEAD_PARTS = { Head = true, Mouth = true, Eye = true, Helmet = true, Brim = true }

local function animatePendurado(rig: Rig, t: number, dt: number, primary: BasePart)
	local state = rig.model:GetAttribute("State")
	local stare = (rig.model:GetAttribute("Stare") :: number?) or 0
	local frozen = state == "Frozen"
	local creeping = state == "Creeping"

	-- trancos de cabeça (param quando congelado, exceto o tremor do encarar)
	rig.twitch -= dt
	if rig.twitch <= 0 and not frozen then
		rig.twitch = 0.6 + math.random() * 2.4
		rig.twitchTarget = Vector3.new((math.random() - 0.5) * 0.5, (math.random() - 0.5) * 0.7, (math.random() - 0.5) * 0.9)
	end
	rig.twitchAngle = rig.twitchAngle:Lerp(rig.twitchTarget, math.min(1, dt * 25)) -- rápido = tranco
	local shake = stare * stare * 0.12
	local headRot = CFrame.Angles(
		rig.twitchAngle.X + (math.random() - 0.5) * shake,
		rig.twitchAngle.Y + (math.random() - 0.5) * shake,
		rig.twitchAngle.Z + (math.random() - 0.5) * shake
	)
	local breathe = if frozen then 0 else math.sin(t * 1.3 + rig.seed) * 0.06
	local neck = rig.neck
	local base = primary.CFrame

	for _, p in rig.pieces do
		local name = p.part.Name
		local rest = p.rest
		local cf = rest
		if HEAD_PARTS[name] then
			cf = around(neck, headRot, rest) + Vector3.new(0, breathe, 0)
			if name == "Mouth" then
				-- boca abre conforme você encara (aviso do grito)
				cf *= CFrame.new(0, -stare * 0.25, 0)
			end
		elseif name == "Neck" or name == "Shirt" or name == "ShirtTatter" then
			cf = rest + Vector3.new(0, breathe * 0.6, 0)
		elseif name == "UpperArm" or name == "Forearm" or name == "Finger" then
			local side = if rest.Position.X < 0 then -1 else 1
			local shoulder = Vector3.new(side * 0.62, 1.15, 0.05)
			local reach = 0
			if creeping then
				-- escalando: braços alternam
				reach = math.sin(t * 6 + (if side > 0 then 0 else math.pi)) * 0.35
			elseif not frozen then
				reach = math.sin(t * 0.8 + rig.seed + side) * 0.05
			end
			cf = around(shoulder, CFrame.Angles(reach, 0, 0), rest)
			if name == "Finger" and not frozen then
				cf *= CFrame.Angles(math.sin(t * 3 + rig.seed + rest.Position.X * 7) * 0.25, 0, 0)
			end
		elseif name == "Thigh" or name == "Shin" then
			local side = if rest.Position.X < 0 then -1 else 1
			local hip = Vector3.new(side * 0.28, -1.8, 0)
			local swing = if frozen then 0 else math.sin(t * 0.9 + rig.seed + side * 1.3) * (if creeping then 0.3 else 0.08)
			cf = around(hip, CFrame.Angles(swing, 0, 0), rest)
		end
		p.part.CFrame = base * cf
	end
end

local function animateRastejante(rig: Rig, t: number, primary: BasePart)
	local state = rig.model:GetAttribute("State")
	local agitated = if state == "Hunt" then 1 elseif state == "Investigate" then 0.5 else 0.15
	local base = primary.CFrame
	for _, p in rig.pieces do
		local name = p.part.Name
		if name == "Head" or name == "Mouth" then
			local jit = CFrame.Angles(
				math.noise(t * 9, rig.seed) * 0.25 * agitated,
				math.noise(rig.seed, t * 9) * 0.35 * agitated,
				math.noise(t * 7, rig.seed * 2) * 0.2 * agitated
			)
			local cf = p.rest * jit
			if name == "Mouth" then
				cf *= CFrame.new(0, -math.abs(math.sin(t * 12 * agitated + rig.seed)) * 0.15 * agitated, 0)
			end
			p.part.CFrame = base * cf
		elseif name == "Spine" then
			local wave = math.sin(t * 5 + p.rest.Position.Z * 2 + rig.seed) * 0.08 * (0.3 + agitated)
			p.part.CFrame = base * (p.rest + Vector3.new(0, wave, 0))
		end
		-- pernas e corpo: o servidor já anima (passada); não mexemos aqui
	end
end

local function animateCapataz(rig: Rig, t: number, primary: BasePart)
	local base = primary.CFrame
	local breathe = math.sin(t * 0.9 + rig.seed) * 0.12
	local alert = (rig.model:GetAttribute("Alert") :: number?) or 0
	for _, p in rig.pieces do
		local name = p.part.Name
		if HEAD_PARTS[name] or name == "Neck" then
			local look = CFrame.Angles(math.sin(t * 0.5) * 0.1, math.sin(t * 0.55 + rig.seed) * 0.25, alert * 0.15 * math.sin(t * 20))
			p.part.CFrame = base * (around(rig.neck, look, p.rest) + Vector3.new(0, breathe, 0))
		elseif name == "UpperArm" or name == "Torso" then
			p.part.CFrame = base * (p.rest + Vector3.new(0, breathe * 0.7, 0))
		end
		-- lâmpada, lente e feixe: controlados pelo servidor
	end
end

RunService.RenderStepped:Connect(function(dt)
	local camPos = camera.CFrame.Position
	local t = os.clock()
	for model, rig in rigs do
		if not model.Parent then
			rigs[model] = nil
			continue
		end
		local primary = model.PrimaryPart
		if not primary or (primary.Position - camPos).Magnitude > RANGE then
			continue
		end
		if rig.kind == "Pendurado" then
			animatePendurado(rig, t, dt, primary)
		elseif rig.kind == "Rastejante" then
			animateRastejante(rig, t, primary)
		else
			animateCapataz(rig, t, primary)
		end
	end
end)
