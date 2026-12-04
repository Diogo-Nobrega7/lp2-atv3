--!strict
-- Parede de treino: para quem está esperando (entrou tarde demais ou já morreu de vez) não ficar parado.
-- Fica longe do poço, sem Breu e sem inimigos. Ensina as agarras especiais no seu ritmo.
-- Primeiro minuto sem nada para fazer = jogador que sai do jogo (ver VIRAL.md).

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClimbConfig = require(Shared:WaitForChild("ClimbConfig"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))

local Treino = {}

local ORIGIN = Vector3.new(1200, 0, 0) -- bem longe do poço
local WIDTH = 36
local HEIGHT = 90
local built: Folder? = nil

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function lamp(parent: Instance, pos: Vector3, color: Color3, range: number)
	local bulb = part(parent, "Lamp", Vector3.new(0.6, 0.6, 0.6), CFrame.new(pos), color, Enum.Material.Neon)
	bulb.CanCollide = false
	bulb.CanQuery = false
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = 1.6
	l.Shadows = false
	l.Parent = bulb
end

local function sign(parent: Instance, pos: Vector3, text: string, size: number)
	local board = part(parent, "Sign", Vector3.new(12, 2.4, 0.3), CFrame.new(pos), Color3.fromRGB(200, 160, 40), Enum.Material.SmoothPlastic)
	board:AddTag(ClimbConfig.NoGripTag)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.SpecialElite
	label.TextColor3 = Color3.fromRGB(20, 16, 10)
	label.TextSize = size
	label.Text = text
	label.Parent = gui
end

-- A parede olha para -Z; o jogador fica em z < 0.
function Treino.build()
	if built then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Treino"
	built = folder
	local rng = Random.new(7)
	local wallZ = ORIGIN.Z + 1

	local floor = part(folder, "Floor", Vector3.new(WIDTH + 20, 2, 30), CFrame.new(ORIGIN + Vector3.new(0, -1, -12)), Color3.fromRGB(50, 46, 42), Enum.Material.Concrete)
	floor:AddTag(ClimbConfig.NoGripTag)
	local wall = part(folder, "Wall", Vector3.new(WIDTH, HEIGHT, 2), CFrame.new(ORIGIN + Vector3.new(0, HEIGHT / 2, 2)), Color3.fromRGB(70, 66, 60), Enum.Material.Slate)
	wall:AddTag(ClimbConfig.NoGripTag)
	for _, side in { -1, 1 } do
		local w = part(folder, "Side", Vector3.new(2, HEIGHT, 30), CFrame.new(ORIGIN + Vector3.new(side * (WIDTH / 2 + 1), HEIGHT / 2, -12)), Color3.fromRGB(56, 52, 48), Enum.Material.Concrete)
		w:AddTag(ClimbConfig.NoGripTag)
	end

	sign(folder, ORIGIN + Vector3.new(0, 7, wallZ - 1.2), "TREINO · ESPERE A PRÓXIMA DESCIDA", 44)

	-- faixas: normal (fácil), madeira podre, metal que se mexe, pedra molhada, espaçadas (impulso)
	local lanes = {
		{ x = -13, kind = "normal", gap = 3.6 },
		{ x = -6.5, kind = "crumble", gap = 3.8 },
		{ x = 0, kind = "moving", gap = 4 },
		{ x = 6.5, kind = "wet", gap = 3.8 },
		{ x = 13, kind = "far", gap = 8 },
	}
	for _, lane in lanes do
		local y = 4
		while y < HEIGHT - 4 do
			local pos = Vector3.new(ORIGIN.X + lane.x + rng:NextNumber(-1.2, 1.2), y, wallZ - 1.6)
			local hold = part(folder, "Hold", Vector3.new(rng:NextNumber(1.5, 2.1), 0.7, 1.3), CFrame.new(pos), Color3.fromRGB(190, 180, 160), Enum.Material.Slate)
			if lane.kind == "crumble" then
				hold.Color = Color3.fromRGB(62, 46, 32)
				hold.Material = Enum.Material.Wood
				hold:SetAttribute("Crumble", true)
				hold:SetAttribute("HomeCFrame", hold.CFrame)
				CollectionService:AddTag(hold, "CrumbleHold")
			elseif lane.kind == "moving" then
				hold.Color = Color3.fromRGB(205, 170, 55)
				hold.Material = Enum.Material.Metal
				local travel = GameConfig.MovingHoldTravel / 2
				hold.CFrame = CFrame.new(pos - Vector3.xAxis * travel)
				TweenService:Create(
					hold,
					TweenInfo.new(GameConfig.MovingHoldPeriod, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, rng:NextNumber(0, 1.5)),
					{ CFrame = CFrame.new(pos + Vector3.xAxis * travel) }
				):Play()
				CollectionService:AddTag(hold, "MovingHold")
			elseif lane.kind == "wet" then
				hold:SetAttribute("Wet", true)
				hold.Color = Color3.fromRGB(90, 110, 110)
				hold.Material = Enum.Material.Glass
				hold.Reflectance = 0.18
			end
			y += lane.gap + rng:NextNumber(-0.4, 0.4)
		end
	end

	-- vigas de descanso no meio, a cada 25 studs
	for y = 25, HEIGHT - 10, 25 do
		part(folder, "Beam", Vector3.new(WIDTH - 2, 1, 2.4), CFrame.new(ORIGIN + Vector3.new(0, y, wallZ - 2.6)), Color3.fromRGB(110, 70, 40), Enum.Material.Wood)
		lamp(folder, ORIGIN + Vector3.new(0, y + 4, wallZ - 3), Color3.fromRGB(255, 190, 120), 30)
	end
	-- quadro do placar do dia, na parede lateral esquerda
	local board = part(folder, "Placar", Vector3.new(0.4, 12, 16), CFrame.new(ORIGIN + Vector3.new(-(WIDTH / 2) + 0.2, 8, -12)), Color3.fromRGB(30, 34, 30), Enum.Material.SmoothPlastic)
	board:AddTag(ClimbConfig.NoGripTag)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Right
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 30
	sg.LightInfluence = 0
	sg.Parent = board
	local boardText = Instance.new("TextLabel")
	boardText.Size = UDim2.fromScale(1, 1)
	boardText.BackgroundTransparency = 1
	boardText.Font = Enum.Font.SpecialElite
	boardText.TextColor3 = Color3.fromRGB(225, 225, 210)
	boardText.TextSize = 26
	boardText.TextYAlignment = Enum.TextYAlignment.Top
	boardText.TextXAlignment = Enum.TextXAlignment.Left
	boardText.Text = ""
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 24)
	pad.PaddingTop = UDim.new(0, 20)
	pad.Parent = boardText
	boardText.Parent = sg
	local function refreshBoard()
		local lines = { string.format("POÇO DO DIA #%s · MAIS RÁPIDOS", tostring(workspace:GetAttribute("DayNumber") or "?")), "" }
		local raw = workspace:GetAttribute("DailyTop")
		local ok, top = pcall(function()
			return HttpService:JSONDecode(if typeof(raw) == "string" then raw else "[]")
		end)
		if ok and typeof(top) == "table" and #top > 0 then
			for i, entry in top do
				local t = math.floor(tonumber(entry.t) or 0)
				table.insert(lines, string.format("%2d.  %-18s %d:%02d", i, tostring(entry.n), t // 60, t % 60))
			end
		else
			table.insert(lines, "Ninguém saiu hoje. Ainda.")
		end
		boardText.Text = table.concat(lines, "\n")
	end
	workspace:GetAttributeChangedSignal("DailyTop"):Connect(refreshBoard)
	workspace:GetAttributeChangedSignal("DayNumber"):Connect(refreshBoard)
	refreshBoard()

	lamp(folder, ORIGIN + Vector3.new(0, 10, -10), Color3.fromRGB(255, 200, 140), 40)
	lamp(folder, ORIGIN + Vector3.new(0, HEIGHT - 4, -8), Color3.fromRGB(200, 220, 255), 40)

	folder.Parent = workspace
end

-- Onde nascer: no chão, de frente para a parede, espalhado para não empilhar jogadores
function Treino.spawnPosition(): Vector3
	return ORIGIN + Vector3.new(math.random(-10, 10), 4, -8)
end

function Treino.isInside(pos: Vector3): boolean
	return math.abs(pos.X - ORIGIN.X) < 60 and math.abs(pos.Z - ORIGIN.Z) < 60
end

return Treino
