--!strict
-- Tela de leitura das fichas de turno (papel datilografado) e marcação local das fichas já lidas.
-- Ler NÃO pausa: o Breu sobe e a mão cansa. Fecha sozinho, com E, Enter ou Esc.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Story = require(Shared:WaitForChild("Story"))

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "Fichas"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 8
gui.Parent = player:WaitForChild("PlayerGui")

local paper = Instance.new("Frame")
paper.AnchorPoint = Vector2.new(0.5, 0.5)
paper.Position = UDim2.fromScale(0.5, 0.55)
paper.Size = UDim2.fromOffset(460, 520)
paper.BackgroundColor3 = Color3.fromRGB(226, 216, 186)
paper.BorderSizePixel = 0
paper.Rotation = -1.5
paper.Visible = false
paper.Parent = gui
local paperStroke = Instance.new("UIStroke")
paperStroke.Color = Color3.fromRGB(120, 100, 70)
paperStroke.Thickness = 2
paperStroke.Parent = paper
local grad = Instance.new("UIGradient")
grad.Color = ColorSequence.new(Color3.fromRGB(255, 250, 235), Color3.fromRGB(205, 190, 150))
grad.Rotation = 70
grad.Parent = paper
local pad = Instance.new("UIPadding")
pad.PaddingTop = UDim.new(0, 22)
pad.PaddingBottom = UDim.new(0, 18)
pad.PaddingLeft = UDim.new(0, 26)
pad.PaddingRight = UDim.new(0, 26)
pad.Parent = paper

local stamp = Instance.new("TextLabel")
stamp.Size = UDim2.new(1, 0, 0, 18)
stamp.BackgroundTransparency = 1
stamp.Font = Enum.Font.Code
stamp.TextSize = 13
stamp.TextXAlignment = Enum.TextXAlignment.Left
stamp.TextColor3 = Color3.fromRGB(140, 40, 30)
stamp.Text = "CIA. MINERADORA SERRA FUNDA · POÇO-7 · CONFIDENCIAL"
stamp.Parent = paper

local title = Instance.new("TextLabel")
title.Position = UDim2.fromOffset(0, 26)
title.Size = UDim2.new(1, 0, 0, 34)
title.BackgroundTransparency = 1
title.Font = Enum.Font.SpecialElite
title.TextSize = 24
title.TextWrapped = true
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextColor3 = Color3.fromRGB(30, 26, 22)
title.Parent = paper

local rule = Instance.new("Frame")
rule.Position = UDim2.fromOffset(0, 64)
rule.Size = UDim2.new(1, 0, 0, 1)
rule.BackgroundColor3 = Color3.fromRGB(90, 80, 60)
rule.BorderSizePixel = 0
rule.Parent = paper

local text = Instance.new("TextLabel")
text.Position = UDim2.fromOffset(0, 76)
text.Size = UDim2.new(1, 0, 1, -110)
text.BackgroundTransparency = 1
text.Font = Enum.Font.SpecialElite
text.TextSize = 19
text.TextWrapped = true
text.TextXAlignment = Enum.TextXAlignment.Left
text.TextYAlignment = Enum.TextYAlignment.Top
text.TextColor3 = Color3.fromRGB(40, 34, 28)
text.LineHeight = 1.15
text.Parent = paper

local footer = Instance.new("TextLabel")
footer.AnchorPoint = Vector2.new(0, 1)
footer.Position = UDim2.fromScale(0, 1)
footer.Size = UDim2.new(1, 0, 0, 20)
footer.BackgroundTransparency = 1
footer.Font = Enum.Font.Code
footer.TextSize = 14
footer.TextXAlignment = Enum.TextXAlignment.Left
footer.TextColor3 = Color3.fromRGB(90, 80, 60)
footer.Parent = paper

local openToken = 0
local isOpen = false

local function close()
	if not isOpen then
		return
	end
	isOpen = false
	openToken += 1
	local tween = TweenService:Create(paper, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Position = UDim2.fromScale(0.5, 1.4),
		Rotation = 6,
	})
	tween:Play()
	tween.Completed:Once(function()
		if not isOpen then
			paper.Visible = false
		end
	end)
end

local function open(id: number, isNew: boolean, count: number)
	local info = Story.Fichas[id]
	if not info then
		return
	end
	openToken += 1
	local my = openToken
	isOpen = true
	title.Text = string.format("Nº %02d · %s", id, info.title)
	footer.Text = string.format(
		"%s  ·  fichas lidas: %d/%d  ·  [E] fechar",
		if isNew then "NOVA" else "relida",
		count,
		Story.FichaCount
	)
	paper.Visible = true
	paper.Position = UDim2.fromScale(0.5, 1.4)
	paper.Rotation = 8
	TweenService:Create(paper, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(0.5, 0.55),
		Rotation = -1.5,
	}):Play()
	-- datilografa o corpo
	text.Text = ""
	task.spawn(function()
		local body = info.body
		local len = utf8.len(body) or #body
		for c = 1, len do
			if openToken ~= my then
				return
			end
			local offset = utf8.offset(body, c + 1)
			text.Text = string.sub(body, 1, (offset or (#body + 1)) - 1)
			task.wait(0.012)
		end
	end)
	-- fecha sozinha depois de um tempo proporcional ao texto
	task.delay(math.clamp(#info.body * 0.06, 8, 18), function()
		if openToken == my then
			close()
		end
	end)
	if isNew and count >= Story.FichaCount then
		footer.Text = "TODAS AS FICHAS LIDAS. Há algo a mais na torre de rádio."
	end
end

Remotes.get(Remotes.Names.FichaRead).OnClientEvent:Connect(function(id: number, isNew: boolean, count: number)
	open(id, isNew, count)
end)

UserInputService.InputBegan:Connect(function(input)
	if not isOpen then
		return
	end
	local key = input.KeyCode
	-- E rápido fecha (o prompt da ficha exige segurar, então não reabre)
	if key == Enum.KeyCode.Escape or key == Enum.KeyCode.Return or key == Enum.KeyCode.E then
		close()
	end
end)

-- Fichas já lidas: papel amarelado e escuro, prompt vira "Reler"
local function refresh(model: Instance)
	local id = model:GetAttribute("FichaId") :: number?
	local mask = (player:GetAttribute("FichasMask") :: string?) or ""
	if not id then
		return
	end
	local read = string.sub(mask, id, id) == "1"
	local paperPart = model:FindFirstChild("Paper") :: BasePart?
	if paperPart then
		paperPart.Color = if read then Color3.fromRGB(150, 140, 110) else Color3.fromRGB(225, 215, 180)
		local light = paperPart:FindFirstChildOfClass("PointLight")
		if light then
			light.Enabled = not read
		end
		local prompt = paperPart:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			prompt.ActionText = if read then "Reler ficha" else "Ler ficha"
		end
	end
end

CollectionService:GetInstanceAddedSignal("Ficha"):Connect(refresh)
for _, m in CollectionService:GetTagged("Ficha") do
	refresh(m)
end
player:GetAttributeChangedSignal("FichasMask"):Connect(function()
	for _, m in CollectionService:GetTagged("Ficha") do
		refresh(m)
	end
end)
