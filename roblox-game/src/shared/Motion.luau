--!strict
-- Movimento determinístico de peças que se mexem (correntes que balançam, cabines de elevador).
-- Servidor e clientes calculam a MESMA posição a partir do relógio do servidor (workspace:GetServerTimeNow()):
-- o servidor atualiza devagar (verdade para colisão/IA) e cada cliente anima suave a cada quadro, sem tremer.
--
-- Pêndulo: Model com tag "Pendulum", PrimaryPart = gancho; atributos Pivot (CFrame), Length, Amplitude (rad),
--   Period (s), Phase (s). O pivô tem -Z para dentro do poço; o balanço é em volta de -Z (ao longo da parede).
-- Cabine: Model com tag "Cabin"; atributos Base (CFrame no y=0), YMin, YMax, Speed, Pause, Phase.

local Motion = {}

function Motion.pendulumAngle(model: Instance, t: number): number
	local amplitude = (model:GetAttribute("Amplitude") :: number?) or 0.4
	local period = (model:GetAttribute("Period") :: number?) or 4
	local phase = (model:GetAttribute("Phase") :: number?) or 0
	return amplitude * math.sin((t + phase) / period * math.pi * 2)
end

-- Retorna o CFrame do gancho e o da corrente (cilindro com eixo em X, do pivô ao gancho)
function Motion.pendulum(model: Instance, t: number): (CFrame, CFrame)
	local pivot = (model:GetAttribute("Pivot") :: CFrame?) or CFrame.identity
	local length = (model:GetAttribute("Length") :: number?) or 8
	local swing = pivot * CFrame.Angles(0, 0, Motion.pendulumAngle(model, t))
	local hook = swing * CFrame.new(0, -length, 0)
	local chain = swing * CFrame.new(0, -length / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	return hook, chain
end

-- Altura da cabine e velocidade vertical (studs/s) no instante t.
-- Ciclo: espera embaixo, sobe, espera em cima, desce.
function Motion.cabin(model: Instance, t: number): (number, number)
	local yMin = (model:GetAttribute("YMin") :: number?) or 0
	local yMax = (model:GetAttribute("YMax") :: number?) or 10
	local speed = (model:GetAttribute("Speed") :: number?) or 5
	local pause = (model:GetAttribute("Pause") :: number?) or 4
	local phase = (model:GetAttribute("Phase") :: number?) or 0
	local travel = (yMax - yMin) / speed
	local cycle = 2 * (travel + pause)
	local c = (t + phase) % cycle
	if c < pause then
		return yMin, 0
	end
	c -= pause
	if c < travel then
		-- suaviza a partida e a chegada (o cabo "estica")
		local k = c / travel
		local eased = k * k * (3 - 2 * k)
		local vel = (6 * k - 6 * k * k) * (yMax - yMin) / travel
		return yMin + (yMax - yMin) * eased, vel
	end
	c -= travel
	if c < pause then
		return yMax, 0
	end
	c -= pause
	local k = math.clamp(c / travel, 0, 1)
	local eased = k * k * (3 - 2 * k)
	local vel = -(6 * k - 6 * k * k) * (yMax - yMin) / travel
	return yMax - (yMax - yMin) * eased, vel
end

-- Aplica o movimento a um modelo (usado no servidor e no cliente)
function Motion.apply(model: Model, t: number)
	if model:HasTag("Pendulum") then
		local hookCF, chainCF = Motion.pendulum(model, t)
		local hook = model:FindFirstChild("Hook") :: BasePart?
		local chain = model:FindFirstChild("Chain") :: BasePart?
		if hook then
			hook.CFrame = hookCF
		end
		if chain then
			chain.CFrame = chainCF
		end
	elseif model:HasTag("Cabin") then
		local base = (model:GetAttribute("Base") :: CFrame?) or CFrame.identity
		local y, vel = Motion.cabin(model, t)
		model:PivotTo(base + Vector3.new(0, y, 0))
		-- cabo de tração: estica do teto da cabine até o alto do poço
		local hoist = model:FindFirstChild("Hoist") :: BasePart?
		local cableTop = model:GetAttribute("CableTop") :: number?
		local roofOffset = (model:GetAttribute("RoofOffset") :: number?) or 4
		if hoist and cableTop then
			local bottom = base.Position.Y + y + roofOffset
			local length = math.max(cableTop - bottom, 0.5)
			hoist.Size = Vector3.new(length, hoist.Size.Y, hoist.Size.Z)
			hoist.CFrame = CFrame.new(base.Position.X, bottom + length / 2, base.Position.Z) * CFrame.Angles(0, 0, math.pi / 2)
		end
		local floor = model:FindFirstChild("Floor") :: BasePart?
		if floor then
			-- plataforma "carrega" quem está em cima (o Humanoid usa a velocidade do chão)
			floor.AssemblyLinearVelocity = Vector3.new(0, vel, 0)
		end
	end
end

return Motion
