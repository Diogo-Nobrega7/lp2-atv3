--!strict
-- Cenas do epílogo: a fita na torre de rádio (só para quem ouviu) e o final escolhido (para todos).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Story = require(Shared:WaitForChild("Story"))

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "Ending"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 30
gui.Parent = player:WaitForChild("PlayerGui")

local shade = Instance.new("Frame")
shade.Size = UDim2.fromScale(1, 1)
shade.BackgroundColor3 = Color3.new(0, 0, 0)
shade.BackgroundTransparency = 1
shade.BorderSizePixel = 0
shade.Parent = gui

local title = Instance.new("TextLabel")
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Position = UDim2.fromScale(0.5, 0.3)
title.Size = UDim2.new(0.8, 0, 0, 50)
title.BackgroundTransparency = 1
title.Font = Enum.Font.SpecialElite
title.TextSize = 40
title.TextColor3 = Color3.fromRGB(200, 40, 35)
title.TextTransparency = 1
title.Parent = gui

local line = Instance.new("TextLabel")
line.AnchorPoint = Vector2.new(0.5, 0.5)
line.Position = UDim2.fromScale(0.5, 0.52)
line.Size = UDim2.new(0.7, 0, 0, 90)
line.BackgroundTransparency = 1
line.Font = Enum.Font.SpecialElite
line.TextSize = 26
line.TextWrapped = true
line.TextColor3 = Color3.fromRGB(230, 222, 200)
line.TextTransparency = 1
line.Parent = gui

local footer = Instance.new("TextLabel")
footer.AnchorPoint = Vector2.new(0.5, 1)
footer.Position = UDim2.new(0.5, 0, 1, -40)
footer.Size = UDim2.new(0.8, 0, 0, 24)
footer.BackgroundTransparency = 1
footer.Font = Enum.Font.Code
footer.TextSize = 16
footer.TextColor3 = Color3.fromRGB(150, 140, 120)
footer.TextTransparency = 1
footer.Parent = gui

local token = 0

local function fade(obj: GuiObject, props: { [string]: any }, time: number)
	TweenService:Create(obj, TweenInfo.new(time, Enum.EasingStyle.Quad), props):Play()
end

local function typeLine(text: string, my: number)
	line.TextTransparency = 0
	line.Text = ""
	local len = utf8.len(text) or #text
	for c = 1, len do
		if token ~= my then
			return
		end
		local offset = utf8.offset(text, c + 1)
		line.Text = string.sub(text, 1, (offset or (#text + 1)) - 1)
		task.wait(0.03)
	end
end

local function playLines(lines: { string }, my: number, hold: number)
	for _, text in lines do
		if token ~= my then
			return
		end
		typeLine(text, my)
		task.wait(hold)
		fade(line, { TextTransparency = 1 }, 0.4)
		task.wait(0.45)
	end
end

local function clear()
	fade(shade, { BackgroundTransparency = 1 }, 1.5)
	fade(title, { TextTransparency = 1 }, 1)
	fade(line, { TextTransparency = 1 }, 1)
	fade(footer, { TextTransparency = 1 }, 1)
end

-- A fita na cabine: tela meio escura, sem tirar o controle
Remotes.get(Remotes.Names.StoryEvent).OnClientEvent:Connect(function(name: string, data: any)
	if name ~= "torre" then
		return
	end
	token += 1
	local my = token
	fade(shade, { BackgroundTransparency = 0.45 }, 1)
	title.Text = ""
	footer.Text = ""
	task.spawn(function()
		local lines = table.clone(Story.Tower.lines)
		if data == true then
			table.insert(lines, "Atrás do rádio há uma segunda fita, sem etiqueta. Você a guarda no bolso.")
		end
		playLines(lines, my, 2.2)
		if token == my then
			clear()
		end
	end)
end)

-- O final escolhido: tela preta, título e falas; o final verdadeiro vem depois, se quem escolheu leu tudo
Remotes.get(Remotes.Names.Ending).OnClientEvent:Connect(function(choice: string, chooserName: string, isTrue: boolean)
	local ending = (Story.Endings :: any)[choice]
	if not ending then
		return
	end
	token += 1
	local my = token
	task.spawn(function()
		fade(shade, { BackgroundTransparency = 0 }, 2)
		task.wait(2)
		title.Text = ending.title
		footer.Text = "Escolha de " .. chooserName
		fade(title, { TextTransparency = 0 }, 1.2)
		fade(footer, { TextTransparency = 0.3 }, 1.2)
		task.wait(1)
		playLines(ending.lines, my, 2.4)
		if isTrue and token == my then
			fade(title, { TextTransparency = 1 }, 0.8)
			task.wait(1)
			title.Text = Story.Endings.verdadeiro.title
			fade(title, { TextTransparency = 0 }, 1.2)
			playLines(Story.Endings.verdadeiro.lines, my, 2.6)
		end
		if token == my then
			fade(title, { TextTransparency = 1 }, 0.8)
			task.wait(0.9)
			title.Text = "POÇO-7"
			fade(title, { TextTransparency = 0 }, 1)
			task.wait(2.5)
			clear()
		end
	end)
end)

-- nova rodada: limpa qualquer cena pela metade
Remotes.get(Remotes.Names.Announce).OnClientEvent:Connect(function(_t: string, _d: number, style: string)
	if style == "intro" then
		token += 1
		shade.BackgroundTransparency = 1
		title.TextTransparency = 1
		line.TextTransparency = 1
		footer.TextTransparency = 1
	end
end)
