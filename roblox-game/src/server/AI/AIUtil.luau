--!strict
-- Funções comuns às IAs: escolher alvo, aplicar ataque, mover pela parede, montar modelos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local WallSpace = require(Shared:WaitForChild("WallSpace"))

local Director = require(script.Parent:WaitForChild("Director"))

local AIUtil = {}

export type Target = {
	player: Player,
	root: BasePart,
	distance: number,
}

local hitRemote: RemoteEvent? = nil

-- Jogadores que podem ser alvo: vivos, na rodada, ainda escalando.
function AIUtil.candidates(): { { player: Player, root: BasePart } }
	local list = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Alive") and not player:GetAttribute("Finished") then
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if humanoid and root and humanoid.Health > 0 then
				table.insert(list, { player = player, root = root })
			end
		end
	end
	return list
end

function AIUtil.nearest(position: Vector3, range: number): Target?
	local best: Target? = nil
	for _, c in AIUtil.candidates() do
		local d = (c.root.Position - position).Magnitude
		if d <= range and (not best or d < best.distance) then
			best = { player = c.player, root = c.root, distance = d }
		end
	end
	return best
end

function AIUtil.anyWithin(position: Vector3, range: number): boolean
	for _, c in AIUtil.candidates() do
		if (c.root.Position - position).Magnitude <= range then
			return true
		end
	end
	return false
end

-- Ataque: o CLIENTE do jogador aplica (solta mãos, perde stamina, é empurrado), porque é ele quem
-- controla a física do próprio personagem. O servidor decide se e quando o ataque acontece.
function AIUtil.hit(player: Player, kind: string, stamina: number, releaseHands: number, from: Vector3, push: number)
	(hitRemote :: RemoteEvent):FireClient(player, kind, stamina, releaseHands, from, push)
	Director.onHit(player)
end

-- Move (u, y) em direção a (tu, ty) com velocidade `speed`. Retorna novo u, y e a direção no mundo.
function AIUtil.stepOnWall(u: number, y: number, tu: number, ty: number, speed: number, dt: number): (number, number, Vector3)
	local du = WallSpace.deltaU(u, tu)
	local dy = ty - y
	local dist = math.sqrt(du * du + dy * dy)
	if dist < 1e-3 then
		return u, y, Vector3.yAxis
	end
	local step = math.min(dist, speed * dt)
	local nu = (u + du / dist * step) % WallSpace.PERIMETER
	local ny = y + dy / dist * step
	local worldDir = WallSpace.tangent(u) * (du / dist) + Vector3.yAxis * (dy / dist)
	return nu, ny, if worldDir.Magnitude > 1e-3 then worldDir.Unit else Vector3.yAxis
end

-- Peça visual de inimigo: não colide, não é agarrável, não bloqueia raycasts.
function AIUtil.part(parent: Instance, name: string, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- Monta um modelo a partir de peças posicionadas relativas a um CFrame base; o PrimaryPart é o primeiro.
-- spec = { nome, tamanho, offset, cor, forma?, material?, escalaDeMalha? }
-- escalaDeMalha (Vector3) troca a peça por uma esfera esticada (SpecialMesh, sem asset externo).
-- Retorna as peças por nome (a última com cada nome).
function AIUtil.assemble(model: Model, base: CFrame, pieces: { { any } }): { [string]: Part }
	local byName: { [string]: Part } = {}
	for i, spec in pieces do
		local name, size, offset, color, shape = spec[1], spec[2], spec[3], spec[4], spec[5]
		local p = AIUtil.part(model, name, size, color, shape)
		p.CFrame = base * offset
		if spec[6] then
			p.Material = spec[6]
		end
		if spec[7] then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Scale = spec[7]
			mesh.Parent = p
		end
		if i == 1 then
			model.PrimaryPart = p
		end
		byName[name] = p
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return byName
end

function AIUtil.init()
	hitRemote = Remotes.get(Remotes.Names.EnemyHit)
end

return AIUtil
