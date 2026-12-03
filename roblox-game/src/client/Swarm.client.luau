--!strict
-- O ENXAME: mariposas pálidas atraídas pela lanterna, nas zonas marcadas com `swarm` (Duto de Ventilação).
-- Lanterna acesa (F) => o enxame cresce até cobrir a tela. Apagar dispersa, mas aí você sobe no escuro.
-- Tudo local (cada jogador tem o próprio enxame). Publica o atributo local "Swarm" (0..1) para o rádio.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AIConfig = require(Shared:WaitForChild("AIConfig"))
local Zones = require(Shared:WaitForChild("Zones"))

local cfg = AIConfig.Enxame
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local MOTHS = 46

-- Mariposas na tela (formas simples: corpo + duas asas que batem)
local gui = Instance.new("ScreenGui")
gui.Name = "Swarm"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 2
gui.Parent = player:WaitForChild("PlayerGui")

type Moth = {
	frame: Frame,
	left: Frame,
	right: Frame,
	seed: number,
	size: number,
	threshold: number, -- aparece quando a densidade passa disto
}

local moths: { Moth } = {}

local function wing(parent: Frame, side: number): Frame
	local w = Instance.new("Frame")
	w.AnchorPoint = Vector2.new(if side < 0 then 1 else 0, 0.5)
	w.Position = UDim2.fromScale(0.5, 0.45)
	w.Size = UDim2.fromScale(0.9, 0.8)
	w.BackgroundColor3 = Color3.fromRGB(196, 186, 160)
	w.BorderSizePixel = 0
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = w
	w.Parent = parent
	return w
end

for i = 1, MOTHS do
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundTransparency = 1
	f.Visible = false
	f.Parent = gui
	local body = Instance.new("Frame")
	body.AnchorPoint = Vector2.new(0.5, 0.5)
	body.Position = UDim2.fromScale(0.5, 0.5)
	body.Size = UDim2.fromScale(0.22, 0.9)
	body.BackgroundColor3 = Color3.fromRGB(90, 80, 66)
	body.BorderSizePixel = 0
	body.ZIndex = 2
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(1, 0)
	bc.Parent = body
	body.Parent = f
	local size = math.random(14, 40)
	f.Size = UDim2.fromOffset(size * 1.6, size)
	table.insert(moths, {
		frame = f,
		left = wing(f, -1),
		right = wing(f, 1),
		seed = math.random() * 100,
		size = size,
		threshold = (i - 1) / MOTHS,
	})
end

-- Partículas no mundo (iluminadas pela lanterna)
local anchor = Instance.new("Part")
anchor.Name = "SwarmAnchor"
anchor.Size = Vector3.new(8, 6, 4)
anchor.Transparency = 1
anchor.Anchored = true
anchor.CanCollide = false
anchor.CanQuery = false
anchor.CanTouch = false
anchor.Parent = camera
local emitter = Instance.new("ParticleEmitter")
emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
emitter.Color = ColorSequence.new(Color3.fromRGB(210, 200, 170))
emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0.1) })
emitter.Lifetime = NumberRange.new(0.8, 1.6)
emitter.Speed = NumberRange.new(2, 6)
emitter.SpreadAngle = Vector2.new(180, 180)
emitter.RotSpeed = NumberRange.new(-200, 200)
emitter.LightInfluence = 1
emitter.Rate = 0
emitter.Shape = Enum.ParticleEmitterShape.Box
emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
emitter.Parent = anchor

local density = 0

RunService.RenderStepped:Connect(function(dt)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local y = if root then root.Position.Y else camera.CFrame.Position.Y
	local zone = Zones.at(y)
	local topY = (workspace:GetAttribute("TopY") :: number?) or Zones.topY()
	local active = root ~= nil
		and zone.swarm == true
		and y < topY
		and player:GetAttribute("LampOn") ~= false
		and workspace:GetAttribute("RoundState") == "Climbing"
	-- o Diretor alivia no Relax
	local cap = if workspace:GetAttribute("DirectorPhase") == "Relax" then 0.5 else 1
	if active then
		density = math.min(cap, density + dt / cfg.GrowTime)
	else
		density = math.max(0, density - dt / cfg.DisperseTime)
	end
	player:SetAttribute("Swarm", density)

	emitter.Rate = density * 90
	anchor.CFrame = camera.CFrame * CFrame.new(0, 0, -5)

	if density <= 0 then
		for _, m in moths do
			m.frame.Visible = false
		end
		return
	end
	local t = os.clock()
	local viewport = camera.ViewportSize
	for _, m in moths do
		local show = density > m.threshold
		m.frame.Visible = show
		if show then
			-- quanto mais denso, mais perto do centro (cobrem a mira)
			local spread = 0.5 - density * 0.32
			local nx = math.noise(t * 0.6, m.seed) * 2 * spread
			local ny = math.noise(m.seed, t * 0.6) * 2 * spread
			m.frame.Position = UDim2.fromOffset(viewport.X * (0.5 + nx), viewport.Y * (0.5 + ny))
			m.frame.Rotation = math.noise(t, m.seed * 2) * 60
			local flap = math.abs(math.sin(t * 28 + m.seed))
			m.left.Size = UDim2.fromScale(0.9 * (0.3 + 0.7 * flap), 0.8)
			m.right.Size = UDim2.fromScale(0.9 * (0.3 + 0.7 * flap), 0.8)
			local alpha = math.clamp((density - m.threshold) * 6, 0, 1)
			m.left.BackgroundTransparency = 1 - alpha * 0.9
			m.right.BackgroundTransparency = 1 - alpha * 0.9
		end
	end
end)
