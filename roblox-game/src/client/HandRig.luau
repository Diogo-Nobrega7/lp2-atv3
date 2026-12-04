--!strict
-- Mão em primeira pessoa montada com peças: manga do uniforme (laranja, faixa refletiva), luva sem dedos,
-- polegar e 4 dedos com 2 falanges cada. `curl` (0..1) fecha os dedos.
--
-- Espaço da palma: -Z = direção dos dedos, +Y = costas da mão, X = da esquerda para a direita de quem olha.
-- Para trocar por um modelo feito à mão, mantenha a mesma convenção (ver ARTE.md).

local HandRig = {}
HandRig.__index = HandRig

local GLOVE = Color3.fromRGB(58, 52, 46)
local SKIN = Color3.fromRGB(205, 165, 135)
local SLEEVE = Color3.fromRGB(214, 104, 28)
local STRIPE = Color3.fromRGB(215, 215, 205)

local PALM = Vector3.new(0.42, 0.13, 0.45)
local FINGER_X = { -0.15, -0.05, 0.05, 0.15 }
local FINGER_L1 = { 0.19, 0.22, 0.21, 0.17 }
local FINGER_L2 = { 0.15, 0.17, 0.16, 0.13 }
local FINGER_W = 0.085

local function part(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

export type Rig = typeof(setmetatable(
	{} :: {
		side: number,
		parts: { Part },
		sleeve: Part,
		stripe: Part,
		palm: Part,
		knuckles: Part,
		thumb1: Part,
		thumb2: Part,
		f1: { Part },
		f2: { Part },
	},
	HandRig
))

function HandRig.new(side: number, parent: Instance): Rig
	local folder = Instance.new("Folder")
	folder.Name = if side < 0 then "LeftHandRig" else "RightHandRig"
	folder.Parent = parent

	local self = {
		side = side,
		parts = {},
		sleeve = part(folder, "Sleeve", Vector3.new(0.5, 0.42, 1.1), SLEEVE, Enum.Material.Fabric),
		stripe = part(folder, "Stripe", Vector3.new(0.52, 0.44, 0.12), STRIPE, Enum.Material.SmoothPlastic),
		palm = part(folder, "Palm", PALM, GLOVE, Enum.Material.Fabric),
		knuckles = part(folder, "Knuckles", Vector3.new(0.4, 0.1, 0.1), GLOVE, Enum.Material.Fabric),
		thumb1 = part(folder, "Thumb1", Vector3.new(0.1, 0.1, 0.2), GLOVE, Enum.Material.Fabric),
		thumb2 = part(folder, "Thumb2", Vector3.new(0.09, 0.09, 0.15), SKIN, Enum.Material.SmoothPlastic),
		f1 = {},
		f2 = {},
	}
	self.stripe.Reflectance = 0.3
	for i = 1, 4 do
		self.f1[i] = part(folder, "Finger" .. i .. "a", Vector3.new(FINGER_W, FINGER_W, FINGER_L1[i]), GLOVE, Enum.Material.Fabric)
		self.f2[i] = part(folder, "Finger" .. i .. "b", Vector3.new(FINGER_W * 0.92, FINGER_W * 0.92, FINGER_L2[i]), SKIN, Enum.Material.SmoothPlastic)
	end
	for _, p in folder:GetChildren() do
		table.insert(self.parts, p :: Part)
	end
	return setmetatable(self, HandRig)
end

-- Luva escolhida (ver shared/Conquistas.luau): muda manga, faixa e luva. A pele das pontas dos dedos fica.
function HandRig.setStyle(self: Rig, sleeve: Color3, stripe: Color3, glove: Color3)
	self.sleeve.Color = sleeve
	self.stripe.Color = stripe
	self.palm.Color = glove
	self.knuckles.Color = glove
	self.thumb1.Color = glove
	for i = 1, 4 do
		self.f1[i].Color = glove
	end
end

function HandRig.setVisible(self: Rig, visible: boolean)
	local t = if visible then 0 else 1
	for _, p in self.parts do
		p.Transparency = t
	end
end

-- base: CFrame do centro da palma. curl: 0 = mão aberta, 1 = punho fechado.
function HandRig.update(self: Rig, base: CFrame, curl: number)
	local side = self.side
	local half = PALM.Z / 2

	self.palm.CFrame = base
	self.knuckles.CFrame = base * CFrame.new(0, 0.03, -half + 0.03)
	-- antebraço sai de trás da palma (em direção a quem olha)
	self.sleeve.CFrame = base * CFrame.new(0, -0.02, half + 0.55)
	self.stripe.CFrame = base * CFrame.new(0, -0.02, half + 0.4)

	for i = 1, 4 do
		-- dedos das pontas dobram um pouco mais (mindinho e indicador)
		local spread = (i - 2.5) * 0.06 * (1 - curl)
		local root = base * CFrame.new(FINGER_X[i], 0, -half) * CFrame.Angles(0, -spread, 0)
		local j1 = root * CFrame.Angles(-curl * 1.35, 0, 0)
		self.f1[i].CFrame = j1 * CFrame.new(0, 0, -FINGER_L1[i] / 2)
		local j2 = j1 * CFrame.new(0, 0, -FINGER_L1[i]) * CFrame.Angles(-curl * 1.6, 0, 0)
		self.f2[i].CFrame = j2 * CFrame.new(0, 0, -FINGER_L2[i] / 2)
	end

	-- polegar no lado de dentro, apontando para frente/fora; fecha cruzando a palma
	local tRoot = base
		* CFrame.new(-side * 0.2, -0.03, -0.02)
		* CFrame.Angles(0, side * (0.85 - curl * 0.6), 0)
		* CFrame.Angles(-curl * 0.5, 0, 0)
	self.thumb1.CFrame = tRoot * CFrame.new(0, 0, -0.1)
	local tJoint = tRoot * CFrame.new(0, 0, -0.2) * CFrame.Angles(-curl * 0.9, 0, 0)
	self.thumb2.CFrame = tJoint * CFrame.new(0, 0, -0.075)
end

return HandRig
