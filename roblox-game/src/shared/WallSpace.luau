--!strict
-- "Espaço de parede": coordenadas 2D (u, y) sobre as 4 paredes internas do poço.
--   u = posição ao longo do perímetro (0..PERIMETER, dá a volta), y = altura.
-- O gerador usa para posicionar agarras; a IA usa para os inimigos andarem grudados nas paredes.

local GameConfig = require(script.Parent:WaitForChild("GameConfig"))

local W = GameConfig.ShaftWidth
local HALF = W / 2
local SIDE = W
local PERIMETER = SIDE * 4
local CORNER_MARGIN = 1.5

local WallSpace = {}

WallSpace.HALF = HALF
WallSpace.SIDE = SIDE
WallSpace.PERIMETER = PERIMETER

-- Ponto na parede (afastado `inset` studs para dentro) e a direção que aponta para o centro do poço.
function WallSpace.point(u: number, y: number, inset: number): (Vector3, Vector3)
	u = u % PERIMETER
	local side = math.floor(u / SIDE)
	-- mantém longe das quinas exatas para nada entrar na parede vizinha
	local t = math.clamp((u % SIDE) - SIDE / 2, -SIDE / 2 + CORNER_MARGIN, SIDE / 2 - CORNER_MARGIN)
	local d = HALF - inset
	if side == 0 then
		return Vector3.new(d, y, t), Vector3.new(-1, 0, 0)
	elseif side == 1 then
		return Vector3.new(-t, y, d), Vector3.new(0, 0, -1)
	elseif side == 2 then
		return Vector3.new(-d, y, -t), Vector3.new(1, 0, 0)
	else
		return Vector3.new(t, y, -d), Vector3.new(0, 0, 1)
	end
end

-- Inverso de point: projeta uma posição do mundo na parede mais próxima.
function WallSpace.project(pos: Vector3): (number, number)
	local x, z = pos.X, pos.Z
	local d0 = HALF - x -- parede +X
	local d1 = HALF - z -- parede +Z
	local d2 = HALF + x -- parede -X
	local d3 = HALF + z -- parede -Z
	local m = math.min(d0, d1, d2, d3)
	local half = SIDE / 2
	local u
	if m == d0 then
		u = math.clamp(z, -half, half) + half
	elseif m == d1 then
		u = SIDE + math.clamp(-x, -half, half) + half
	elseif m == d2 then
		u = SIDE * 2 + math.clamp(-z, -half, half) + half
	else
		u = SIDE * 3 + math.clamp(x, -half, half) + half
	end
	return u % PERIMETER, pos.Y
end

-- Diferença com sinal pelo caminho mais curto ao redor do perímetro (de a até b).
function WallSpace.deltaU(a: number, b: number): number
	local d = (b - a) % PERIMETER
	if d > PERIMETER / 2 then
		d -= PERIMETER
	end
	return d
end

-- Direção horizontal da parede no sentido de u crescente.
function WallSpace.tangent(u: number): Vector3
	local a = WallSpace.point(u, 0, 0)
	local b = WallSpace.point(u + 0.25, 0, 0)
	local dir = b - a
	if dir.Magnitude < 1e-3 then
		-- caiu numa quina "presa" pelo clamp: usa a direção do lado seguinte
		b = WallSpace.point(u + CORNER_MARGIN * 2 + 0.25, 0, 0)
		dir = b - a
	end
	return dir.Unit
end

return WallSpace
