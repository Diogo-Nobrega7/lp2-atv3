--!strict
-- Dicas de controle para quem é novo (recorde baixo). Aparecem no momento certo e somem assim que o
-- jogador faz a ação. O primeiro minuto decide se a pessoa fica no jogo (ver VIRAL.md).
-- O texto muda com o aparelho: teclado/mouse, controle ou toque.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

local NEWBIE_RECORD = 150 -- metros: acima disto a pessoa já sabe jogar

type Device = "kb" | "pad" | "touch"
local function device(): Device
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return "touch"
	elseif string.find(last.Name, "Gamepad") then
		return "pad"
	end
	return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "touch" else "kb"
end

local TEXT: { [string]: { [Device]: string } } = {
	maos = {
		kb = "Segure CLIQUE ESQUERDO e CLIQUE DIREITO: cada botão é uma mão",
		pad = "Segure L2 e R2: cada gatilho é uma mão",
		touch = "Toque MÃO ESQ e MÃO DIR: cada botão é uma mão",
	},
	puxar = {
		kb = "Mire mais acima e troque de mão. Solte a de baixo, agarre a de cima",
		pad = "Mire mais acima e troque de mão. Solte a de baixo, agarre a de cima",
		touch = "Arraste a tela para mirar mais acima e troque de mão",
	},
	impulso = {
		kb = "Agarrado, SEGURE ESPAÇO e solte: impulso para longe",
		pad = "Agarrado, SEGURE A e solte: impulso para longe",
		touch = "Agarrado, segure IMPULSO e solte: pulo para longe",
	},
	social = {
		kb = "G: gritar para os amigos   ·   Q: estender a mão   ·   F: lanterna",
		pad = "D-pad ↓: gritar   ·   D-pad ←: estender a mão   ·   Y: lanterna",
		touch = "GRITO chama os amigos   ·   DAR A MÃO ajuda quem está abaixo",
	},
}

local gui = Instance.new("ScreenGui")
gui.Name = "Dicas"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.AnchorPoint = Vector2.new(0.5, 1)
label.Position = UDim2.new(0.5, 0, 1, -170)
label.Size = UDim2.new(0.7, 0, 0, 34)
label.BackgroundColor3 = Color3.fromRGB(10, 9, 8)
label.BackgroundTransparency = 1
label.Font = Enum.Font.SpecialElite
label.TextSize = 22
label.TextColor3 = Color3.fromRGB(240, 225, 190)
label.TextStrokeTransparency = 0.5
label.TextTransparency = 1
label.Text = ""
label.Parent = gui

local current: string? = nil
local shown: { [string]: boolean } = {}

local function show(id: string)
	if shown[id] or current == id then
		return
	end
	current = id
	label.Text = TEXT[id][device()]
	TweenService:Create(label, TweenInfo.new(0.4), { TextTransparency = 0, BackgroundTransparency = 0.55 }):Play()
end

local function done(id: string)
	shown[id] = true
	if current == id then
		current = nil
		TweenService:Create(label, TweenInfo.new(0.6), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
	end
end

local function isNewbie(): boolean
	local ls = player:FindFirstChild("leaderstats")
	local record = ls and ls:FindFirstChild("Recorde") :: IntValue?
	return not record or record.Value < NEWBIE_RECORD
end

-- sequência: mãos -> subir trocando de mão -> impulso -> co-op
local grabs = 0

player:GetAttributeChangedSignal("GripEventAt"):Connect(function()
	grabs += 1
	if grabs >= 2 then
		done("maos")
	end
	if grabs >= 6 then
		done("puxar")
	end
end)
player:GetAttributeChangedSignal("LaunchedAt"):Connect(function()
	done("impulso")
end)

local function play()
	if not isNewbie() then
		return
	end
	task.wait(9) -- depois da abertura
	if player:GetAttribute("Alive") ~= true and not player:GetAttribute("Practicing") then
		return
	end
	show("maos")
	while not shown.maos do
		task.wait(0.5)
	end
	task.wait(1)
	show("puxar")
	local t = 0
	while not shown.puxar and t < 14 do
		task.wait(0.5)
		t += 0.5
	end
	done("puxar")
	task.wait(4)
	show("impulso")
	t = 0
	while not shown.impulso and t < 18 do
		task.wait(0.5)
		t += 0.5
	end
	done("impulso")
	if #Players:GetPlayers() > 1 then
		task.wait(6)
		show("social")
		task.wait(8)
		done("social")
	end
end

-- uma vez por sessão, na primeira vez que o personagem aparece jogando
local started = false
player.CharacterAdded:Connect(function()
	if not started then
		started = true
		task.spawn(play)
	end
end)
