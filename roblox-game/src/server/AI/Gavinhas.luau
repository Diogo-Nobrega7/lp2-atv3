--!strict
-- GAVINHAS: durante toda Maré do Breu, tentáculos escuros sobem pelas paredes a partir da superfície,
-- perto dos jogadores. Agarras tocadas por uma gavinha ficam pretas ("contaminadas"): a mão escorrega nelas.
-- Aviso: a gavinha cresce devagar (GrowTime) e a agarra escurece antes de você pôr a mão.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AIConfig = require(Shared:WaitForChild("AIConfig"))
local WallSpace = require(Shared:WaitForChild("WallSpace"))

local AIUtil = require(script.Parent:WaitForChild("AIUtil"))
local Threat = require(script.Parent.Parent:WaitForChild("Threat"))

local cfg = AIConfig.Gavinhas
local SEGMENTS = 5
local TAINT_COLOR = Color3.fromRGB(14, 4, 10)

local Gavinhas = {}

type Tendril = {
	u: number,
	height: number,
	grown: number, -- 0..1
	parts: { Part },
	seed: number,
}

local tendrils: { Tendril } = {}
local tainted: { [BasePart]: Color3 } = {}
local folder: Folder? = nil
local connection: RBXScriptConnection? = nil
local retracting = false
local rng = Random.new()

local function untaintAll()
	for hold, color in tainted do
		if hold.Parent then
			hold.Color = color
			hold:SetAttribute("Tainted", nil)
		end
	end
	table.clear(tainted)
end

local function clear()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	for _, t in tendrils do
		for _, p in t.parts do
			p:Destroy()
		end
	end
	table.clear(tendrils)
	untaintAll()
end

local function taintNear(t: Tendril, baseY: number)
	local poco = workspace:FindFirstChild("Poco")
	if not poco then
		return
	end
	local top = baseY + t.height * t.grown
	local center = WallSpace.point(t.u, (baseY + top) / 2, 0.6)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { poco }
	local size = Vector3.new(cfg.TaintRadius * 2, math.max(top - baseY, 1), cfg.TaintRadius * 2)
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(center), size, params) do
		if part.Name == "Hold" and not tainted[part] and not part:GetAttribute("Crumble") then
			tainted[part] = part.Color
			part.Color = TAINT_COLOR
			part:SetAttribute("Tainted", true)
		end
	end
end

local function update(dt: number)
	local baseY = Threat.getY()
	local alive = 0
	for _, t in tendrils do
		if retracting then
			t.grown = math.max(0, t.grown - dt / 0.8)
		else
			t.grown = math.min(1, t.grown + dt / cfg.GrowTime)
		end
		if t.grown > 0 then
			alive += 1
		end
		-- segmentos ondulando
		local now = os.clock()
		local segLen = t.height * t.grown / SEGMENTS
		local prev, inward = WallSpace.point(t.u, baseY, 0.4)
		for i, p in t.parts do
			local wob = math.sin(now * 2.2 + i * 0.9 + t.seed) * 0.8 * (i / SEGMENTS)
			local nextPos = WallSpace.point(t.u + wob, baseY + segLen * i, 0.4 + 0.25 * math.sin(now * 1.7 + i))
			local thick = 1.3 * (1 - (i - 1) / (SEGMENTS + 1))
			p.Size = Vector3.new(thick, thick, math.max(segLen, 0.05))
			p.CFrame = CFrame.lookAt((prev + nextPos) / 2, nextPos, inward)
			p.Transparency = if t.grown <= 0 then 1 else 0
			prev = nextPos
		end
		if not retracting and t.grown > 0.2 then
			taintNear(t, baseY)
		end
	end
	if retracting and alive == 0 then
		clear()
	end
end

local function spawnTendrils()
	clear()
	retracting = false
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "Gavinhas"
		f.Parent = workspace
		folder = f
	end
	local candidates = AIUtil.candidates()
	for i = 1, cfg.Count do
		local u = rng:NextNumber(0, WallSpace.PERIMETER)
		if #candidates > 0 then
			local c = candidates[(i - 1) % #candidates + 1]
			u = WallSpace.project(c.root.Position) + rng:NextNumber(-14, 14)
		end
		local t: Tendril = {
			u = u,
			height = rng:NextNumber(cfg.HeightMin, cfg.HeightMax),
			grown = 0,
			parts = {},
			seed = rng:NextNumber(0, 10),
		}
		for k = 1, SEGMENTS do
			local p = AIUtil.part(folder :: Folder, "Gavinha", Vector3.new(1, 1, 1), Color3.fromRGB(8, 2, 6), nil)
			p.Material = Enum.Material.SmoothPlastic
			p.Reflectance = 0.1
			if k == SEGMENTS then
				-- ponta com brilho vermelho fraco
				p.Color = Color3.fromRGB(70, 0, 20)
				p.Material = Enum.Material.Neon
			end
			table.insert(t.parts, p)
		end
		table.insert(tendrils, t)
	end
	connection = RunService.Heartbeat:Connect(update)
end

function Gavinhas.init()
	workspace:GetAttributeChangedSignal("ThreatSurging"):Connect(function()
		if workspace:GetAttribute("ThreatSurging") then
			spawnTendrils()
		elseif #tendrils > 0 then
			retracting = true
			untaintAll()
		end
	end)
end

function Gavinhas.reset()
	clear()
end

return Gavinhas
