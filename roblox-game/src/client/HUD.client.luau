--!strict
-- HUD minimalista: mira, stamina, altímetro, vidas, distância do Breu, títulos de zona e avisos.
-- Também cuida do modo espectador quando o jogador está fora da rodada.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Zones = require(Shared:WaitForChild("Zones"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- tira a UI padrão que quebra a imersão (mantém chat e lista de jogadores)
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)

local FONT = Enum.Font.SpecialElite
local PALE = Color3.fromRGB(225, 218, 200)
local DANGER = Color3.fromRGB(200, 30, 40)
local WIN = Color3.fromRGB(240, 200, 110)

local gui = Instance.new("ScreenGui")
gui.Name = "HUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function label(props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextColor3 = PALE
	l.TextStrokeTransparency = 0.6
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = gui
	return l
end

-- Mira ----------------------------------------------------------------------------------------
local crosshair = Instance.new("Frame")
crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
crosshair.Position = UDim2.fromScale(0.5, 0.5)
crosshair.Size = UDim2.fromOffset(4, 4)
crosshair.BackgroundColor3 = PALE
crosshair.BorderSizePixel = 0
crosshair.Parent = gui
local crossCorner = Instance.new("UICorner")
crossCorner.CornerRadius = UDim.new(1, 0)
crossCorner.Parent = crosshair
local crossRing = Instance.new("UIStroke")
crossRing.Color = PALE
crossRing.Thickness = 1.5
crossRing.Transparency = 1
crossRing.Parent = crosshair

-- Stamina -------------------------------------------------------------------------------------
local barBack = Instance.new("Frame")
barBack.AnchorPoint = Vector2.new(0.5, 1)
barBack.Position = UDim2.new(0.5, 0, 1, -36)
barBack.Size = UDim2.fromOffset(260, 6)
barBack.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
barBack.BackgroundTransparency = 0.3
barBack.BorderSizePixel = 0
barBack.Parent = gui
local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(1, 1)
barFill.BackgroundColor3 = PALE
barFill.BorderSizePixel = 0
barFill.Parent = barBack

-- Altímetro, vidas, Breu ------------------------------------------------------------------------
local altimeter = label({
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 24, 1, -24),
	Size = UDim2.fromOffset(240, 28),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextSize = 24,
	Text = "",
})
local livesLabel = label({
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 24, 1, -54),
	Size = UDim2.fromOffset(240, 20),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextSize = 16,
	TextTransparency = 0.3,
	Text = "",
})
local threatLabel = label({
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -24, 1, -24),
	Size = UDim2.fromOffset(280, 28),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextSize = 22,
	TextColor3 = DANGER,
	Text = "",
})

-- Título de zona --------------------------------------------------------------------------------
local zoneTitle = label({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.3),
	Size = UDim2.fromOffset(900, 60),
	TextSize = 46,
	TextTransparency = 1,
	TextStrokeTransparency = 1,
	Text = "",
})
local zoneSubtitle = label({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.3, 44),
	Size = UDim2.fromOffset(900, 30),
	TextSize = 20,
	TextTransparency = 1,
	TextStrokeTransparency = 1,
	Text = "",
})

local function fade(objects: { TextLabel }, visible: boolean, time: number)
	for _, o in objects do
		TweenService:Create(o, TweenInfo.new(time), {
			TextTransparency = if visible then 0 else 1,
			TextStrokeTransparency = if visible then 0.6 else 1,
		}):Play()
	end
end

local titleToken = 0
local function showZone(zone: Zones.Zone)
	titleToken += 1
	local my = titleToken
	zoneTitle.Text = zone.title
	zoneSubtitle.Text = zone.subtitle
	fade({ zoneTitle, zoneSubtitle }, true, 1.2)
	task.delay(4, function()
		if titleToken == my then
			fade({ zoneTitle, zoneSubtitle }, false, 1.5)
		end
	end)
end

-- Avisos do servidor ----------------------------------------------------------------------------
local announceLabel = label({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.62),
	Size = UDim2.fromOffset(900, 40),
	TextSize = 28,
	TextTransparency = 1,
	TextStrokeTransparency = 1,
	Text = "",
})
local announceToken = 0
local function showAnnounce(text: string, duration: number, style: string)
	announceToken += 1
	local my = announceToken
	announceLabel.Text = text
	announceLabel.TextColor3 = if style == "danger" then DANGER elseif style == "win" then WIN else PALE
	announceLabel.TextSize = if style == "title" then 64 else 28
	fade({ announceLabel }, true, 0.4)
	task.delay(duration, function()
		if announceToken == my then
			fade({ announceLabel }, false, 0.8)
		end
	end)
end
Remotes.get(Remotes.Names.Announce).OnClientEvent:Connect(showAnnounce)

Remotes.get(Remotes.Names.Surge).OnClientEvent:Connect(function(phase: string)
	if phase == "warn" and player:GetAttribute("Alive") then
		showAnnounce("O poço treme... o Breu vai avançar!", 3, "danger")
	end
end)

-- Espectador ------------------------------------------------------------------------------------
local spectateLabel = label({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 40),
	Size = UDim2.fromOffset(600, 24),
	TextSize = 18,
	Text = "",
})

local function findSpectateTarget(): Humanoid?
	local best: Humanoid? = nil
	local bestY = -math.huge
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute("Alive") then
			local char = other.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hum and root and hum.Health > 0 and root.Position.Y > bestY then
				best, bestY = hum, root.Position.Y
			end
		end
	end
	return best
end

-- Loop ------------------------------------------------------------------------------------------
local lastZoneIndex = 0
local spectateTarget: Humanoid? = nil
local spectateCheck = 0

RunService.RenderStepped:Connect(function(dt)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local playing = humanoid ~= nil and root ~= nil and (humanoid :: Humanoid).Health > 0

	-- mira
	local onTarget = player:GetAttribute("GripTarget") == true
	crosshair.Visible = playing
	crossRing.Transparency = if onTarget then 0 else 1
	crosshair.Size = if onTarget then UDim2.fromOffset(8, 8) else UDim2.fromOffset(4, 4)

	-- stamina
	local stamina = (player:GetAttribute("Stamina") :: number?) or 1
	barBack.Visible = playing
	barFill.Size = UDim2.fromScale(stamina, 1)
	barFill.BackgroundColor3 = if stamina < 0.3 then DANGER else PALE
	barBack.BackgroundTransparency = if stamina >= 1 then 0.8 else 0.3

	-- altura e zona
	local y = if root then root.Position.Y else camera.CFrame.Position.Y
	altimeter.Text = if playing then string.format("%d m", math.floor(math.max(y, 0) * GameConfig.MetersPerStud)) else ""
	local lives = player:GetAttribute("Lives") :: number?
	livesLabel.Text = if playing and lives then string.rep("● ", lives) else ""

	if playing then
		local zi = Zones.indexAt(y)
		if zi ~= lastZoneIndex then
			lastZoneIndex = zi
			showZone(Zones.list()[zi])
		end
	end

	-- Breu
	local threatY = workspace:GetAttribute("ThreatY") :: number?
	local active = workspace:GetAttribute("ThreatActive") == true
	if playing and active and threatY then
		local dist = (y - threatY) * GameConfig.MetersPerStud
		threatLabel.Text = string.format("O Breu: %d m abaixo", math.max(0, math.floor(dist)))
		threatLabel.TextTransparency = if dist < GameConfig.Threat.DangerDistance * GameConfig.MetersPerStud
			then 0.1 + 0.3 * math.abs(math.sin(os.clock() * 6))
			else 0.5
	else
		threatLabel.Text = ""
	end

	-- espectador: segue o jogador vivo mais alto
	if not playing and player:GetAttribute("Alive") == false then
		spectateCheck -= dt
		if spectateCheck <= 0 or not spectateTarget or spectateTarget.Health <= 0 then
			spectateCheck = 1
			spectateTarget = findSpectateTarget()
		end
		if spectateTarget then
			player.CameraMode = Enum.CameraMode.Classic
			camera.CameraSubject = spectateTarget
			local owner = Players:GetPlayerFromCharacter(spectateTarget.Parent)
			spectateLabel.Text = "Assistindo: " .. (if owner then owner.DisplayName else "?")
		else
			spectateLabel.Text = "Aguardando a próxima descida..."
		end
		lastZoneIndex = 0
	else
		spectateLabel.Text = ""
		spectateTarget = nil
	end
end)
