--!strict
-- Momentos de clipe (o que as pessoas gravam e postam; ver VIRAL.md):
--   * Câmera da queda: ao morrer, a câmera sai da cabeça e sobe devagar olhando o corpo cair no Breu,
--     com "CAIU DE 312 m" e a causa. Dura ~3 s; depois o espectador/renascimento assume.
--   * "POR UM FIO": agarrar no meio de uma queda rápida com o Breu logo abaixo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local FONT = Enum.Font.SpecialElite
local RED = Color3.fromRGB(200, 40, 35)
local PALE = Color3.fromRGB(235, 228, 205)

local CAUSES: { [string]: string } = {
	grito = "o grito de um Pendurado",
	agarrao = "a mão de um Pendurado",
	mordida = "um Rastejante",
	holofote = "a luz do Capataz",
	breu = "o Breu",
	queda = "a queda",
}

local gui = Instance.new("ScreenGui")
gui.Name = "QuedaCam"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 15
gui.Parent = player:WaitForChild("PlayerGui")

local big = Instance.new("TextLabel")
big.AnchorPoint = Vector2.new(0.5, 0.5)
big.Position = UDim2.fromScale(0.5, 0.72)
big.Size = UDim2.new(0.9, 0, 0, 70)
big.BackgroundTransparency = 1
big.Font = FONT
big.TextSize = 58
big.TextColor3 = RED
big.TextStrokeTransparency = 0.4
big.TextTransparency = 1
big.Text = ""
big.Parent = gui

local small = Instance.new("TextLabel")
small.AnchorPoint = Vector2.new(0.5, 0.5)
small.Position = UDim2.fromScale(0.5, 0.8)
small.Size = UDim2.new(0.9, 0, 0, 30)
small.BackgroundTransparency = 1
small.Font = FONT
small.TextSize = 24
small.TextColor3 = PALE
small.TextStrokeTransparency = 0.5
small.TextTransparency = 1
small.Text = ""
small.Parent = gui

local function flash(a: string, b: string, color: Color3, hold: number)
	big.Text = a
	small.Text = b
	big.TextColor3 = color
	big.TextTransparency = 0
	small.TextTransparency = 0
	big.Size = UDim2.new(0.9, 0, 0, 90)
	TweenService:Create(big, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.new(0.9, 0, 0, 70) }):Play()
	task.delay(hold, function()
		if big.Text == a then
			TweenService:Create(big, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
			TweenService:Create(small, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
		end
	end)
end

-- última coisa que te acertou (para dizer a causa)
local lastHitKind: string? = nil
local lastHitAt = 0
Remotes.get(Remotes.Names.EnemyHit).OnClientEvent:Connect(function(kind: string)
	lastHitKind = kind
	lastHitAt = os.clock()
end)

local camToken = 0

local function onDied(root: BasePart)
	if workspace:GetAttribute("RoundState") ~= "Climbing" or player:GetAttribute("Practicing") then
		return
	end
	camToken += 1
	local my = camToken
	local y = root.Position.Y
	local meters = math.floor(math.max(y, 0) * GameConfig.MetersPerStud)
	local threatY = workspace:GetAttribute("ThreatY") :: number?
	local cause = "queda"
	if threatY and y < threatY + 4 then
		cause = "breu"
	elseif lastHitKind and os.clock() - lastHitAt < 4 then
		cause = lastHitKind
	end
	flash(string.format("CAIU DE %d m", meters), "Levado por " .. (CAUSES[cause] or "a queda"), RED, 2.8)

	-- câmera: sai da cabeça, sobe e olha o corpo afundar
	local start = camera.CFrame
	camera.CameraType = Enum.CameraType.Scriptable
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if camToken ~= my then
			conn:Disconnect()
			return
		end
		local t = math.min((os.clock() - t0) / 3, 1)
		local target = if root.Parent then root.Position else start.Position
		local ease = 1 - (1 - t) ^ 3
		local eye = start.Position + Vector3.new(0, 6 + ease * 10, 0) + start.LookVector * -4 * ease
		local cf = CFrame.lookAt(eye, target)
		camera.CFrame = start:Lerp(cf, math.min(1, ease * 1.4))
		if t >= 1 then
			conn:Disconnect()
			if camToken == my then
				camera.CameraType = Enum.CameraType.Custom
			end
		end
	end)
end

player.CharacterAdded:Connect(function(character)
	camToken += 1 -- renasceu: devolve a câmera
	camera.CameraType = Enum.CameraType.Custom
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	humanoid.Died:Connect(function()
		onDied(root)
	end)
end)

-- POR UM FIO: agarrou caindo rápido com o Breu logo abaixo
player:GetAttributeChangedSignal("ImpactAt"):Connect(function()
	local strength = (player:GetAttribute("ImpactStrength") :: number?) or 0
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local threatY = workspace:GetAttribute("ThreatY") :: number?
	if not (root and threatY) or not workspace:GetAttribute("ThreatActive") or player:GetAttribute("Practicing") then
		return
	end
	if strength >= 0.45 and root.Position.Y - threatY < 18 then
		flash("POR UM FIO", "", Color3.fromRGB(255, 200, 120), 1.4)
	end
end)
