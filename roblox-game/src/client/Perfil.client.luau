--!strict
-- Perfil no cliente:
--   * Avisos de conquista, luva nova e sequência de dias (StoryEvent "conquista" / "luva" / "sequencia").
--   * Seletor de LUVAS (botão no canto ou tecla L): só cosmético, liberado por conquistas.
--   * Cartão "RELATÓRIO DE TURNO" no fim da rodada: feito para print/clipe (ver VIRAL.md).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Conquistas = require(Shared:WaitForChild("Conquistas"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local player = Players.LocalPlayer

local PAPER = Color3.fromRGB(226, 216, 190)
local INK = Color3.fromRGB(38, 32, 26)
local RED = Color3.fromRGB(160, 40, 32)
local PALE = Color3.fromRGB(230, 222, 200)
local FONT = Enum.Font.SpecialElite

local gui = Instance.new("ScreenGui")
gui.Name = "Perfil"
gui.ResetOnSpawn = false
gui.DisplayOrder = 12
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextColor3 = INK
	l.TextXAlignment = Enum.TextXAlignment.Left
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function round(obj: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = obj
end

-- Avisos (canto superior) ---------------------------------------------------------------------------
local toastQueue: { { title: string, body: string } } = {}
local toastBusy = false

local toast = Instance.new("Frame")
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, -90)
toast.Size = UDim2.fromOffset(420, 70)
toast.BackgroundColor3 = PAPER
toast.Parent = gui
round(toast, 6)
local toastTitle = text(toast, {
	Position = UDim2.fromOffset(16, 8),
	Size = UDim2.new(1, -32, 0, 26),
	TextSize = 22,
	TextColor3 = RED,
	Text = "",
})
local toastBody = text(toast, {
	Position = UDim2.fromOffset(16, 36),
	Size = UDim2.new(1, -32, 0, 24),
	TextSize = 17,
	Text = "",
	TextTruncate = Enum.TextTruncate.AtEnd,
})

local function nextToast()
	if toastBusy or #toastQueue == 0 then
		return
	end
	toastBusy = true
	local item = table.remove(toastQueue, 1) :: { title: string, body: string }
	toastTitle.Text = item.title
	toastBody.Text = item.body
	TweenService:Create(toast, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 70) }):Play()
	task.delay(3.6, function()
		TweenService:Create(toast, TweenInfo.new(0.4), { Position = UDim2.new(0.5, 0, 0, -90) }):Play()
		task.wait(0.5)
		toastBusy = false
		nextToast()
	end)
end

local function pushToast(title: string, body: string)
	table.insert(toastQueue, { title = title, body = body })
	nextToast()
end

Remotes.get(Remotes.Names.StoryEvent).OnClientEvent:Connect(function(name: string, data: any)
	if name == "conquista" then
		local c = Conquistas.get(data)
		if c then
			pushToast("CONQUISTA: " .. string.upper(c.nome), c.desc)
		end
	elseif name == "luva" then
		local l = Conquistas.luva(data)
		pushToast("LUVA NOVA: " .. string.upper(l.nome), "Troque em LUVAS (tecla L).")
	elseif name == "sequencia" then
		pushToast(string.format("%d NOITES SEGUIDAS", data), "Volte amanhã para manter a sequência.")
	end
end)

-- Seletor de luvas -----------------------------------------------------------------------------------
local picker = Instance.new("Frame")
picker.AnchorPoint = Vector2.new(0.5, 0.5)
picker.Position = UDim2.fromScale(0.5, 0.5)
picker.Size = UDim2.fromOffset(560, 420)
picker.BackgroundColor3 = PAPER
picker.Visible = false
picker.Parent = gui
round(picker, 8)
text(picker, {
	Position = UDim2.fromOffset(20, 12),
	Size = UDim2.new(1, -40, 0, 32),
	TextSize = 28,
	Text = "LUVAS · ALMOXARIFADO",
})
local pickerHint = text(picker, {
	Position = UDim2.fromOffset(20, 44),
	Size = UDim2.new(1, -40, 0, 20),
	TextSize = 15,
	TextColor3 = Color3.fromRGB(110, 96, 80),
	Text = "Conquistas liberam luvas novas. Só muda o visual.",
})
local grid = Instance.new("ScrollingFrame")
grid.Position = UDim2.fromOffset(16, 72)
grid.Size = UDim2.new(1, -32, 1, -88)
grid.BackgroundTransparency = 1
grid.BorderSizePixel = 0
grid.ScrollBarThickness = 6
grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
grid.CanvasSize = UDim2.new()
grid.Parent = picker
local layout = Instance.new("UIGridLayout")
layout.CellSize = UDim2.fromOffset(122, 104)
layout.CellPadding = UDim2.fromOffset(8, 8)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = grid

local setLuvaRemote = Remotes.get(Remotes.Names.SetLuva)

local function rebuildPicker()
	for _, child in grid:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local have = Conquistas.parse(player:GetAttribute("Conquistas"))
	local current = player:GetAttribute("Luva")
	for i, luva in Conquistas.luvas do
		local unlocked = luva.requer == nil or have[luva.requer] == true
		local cell = Instance.new("TextButton")
		cell.LayoutOrder = i
		cell.Text = ""
		cell.AutoButtonColor = unlocked
		cell.BackgroundColor3 = if current == luva.id then Color3.fromRGB(200, 170, 110) else Color3.fromRGB(205, 194, 166)
		cell.Parent = grid
		round(cell, 6)
		-- amostra: manga + faixa + luva
		local sleeve = Instance.new("Frame")
		sleeve.Position = UDim2.fromOffset(14, 12)
		sleeve.Size = UDim2.fromOffset(56, 40)
		sleeve.BackgroundColor3 = luva.sleeve
		sleeve.Parent = cell
		round(sleeve, 6)
		local stripe = Instance.new("Frame")
		stripe.Position = UDim2.fromOffset(62, 12)
		stripe.Size = UDim2.fromOffset(10, 40)
		stripe.BackgroundColor3 = luva.stripe
		stripe.BorderSizePixel = 0
		stripe.Parent = cell
		local glove = Instance.new("Frame")
		glove.Position = UDim2.fromOffset(72, 16)
		glove.Size = UDim2.fromOffset(36, 32)
		glove.BackgroundColor3 = luva.glove
		glove.Parent = cell
		round(glove, 10)
		text(cell, {
			Position = UDim2.fromOffset(8, 58),
			Size = UDim2.new(1, -16, 0, 20),
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = luva.nome,
			TextScaled = true,
		})
		if not unlocked then
			local req = luva.requer and Conquistas.get(luva.requer)
			text(cell, {
				Position = UDim2.fromOffset(8, 78),
				Size = UDim2.new(1, -16, 0, 18),
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = RED,
				TextScaled = true,
				Text = "🔒 " .. (if req then req.nome else "?"),
			})
			cell.BackgroundTransparency = 0.4
		end
		cell.Activated:Connect(function()
			if unlocked then
				setLuvaRemote:FireServer(luva.id)
			end
		end)
	end
	local count = 0
	for _ in have do
		count += 1
	end
	pickerHint.Text = string.format("Conquistas: %d de %d. Só muda o visual.", count, #Conquistas.list)
end

local function togglePicker(force: boolean?)
	picker.Visible = if force ~= nil then force else not picker.Visible
	if picker.Visible then
		rebuildPicker()
	end
end
player:GetAttributeChangedSignal("Luva"):Connect(function()
	if picker.Visible then
		rebuildPicker()
	end
end)
player:GetAttributeChangedSignal("Conquistas"):Connect(function()
	if picker.Visible then
		rebuildPicker()
	end
end)

local luvasButton = Instance.new("TextButton")
luvasButton.AnchorPoint = Vector2.new(0.5, 0)
luvasButton.Position = UDim2.new(1, -80, 0, 96)
luvasButton.Size = UDim2.fromOffset(130, 34)
luvasButton.BackgroundColor3 = Color3.fromRGB(20, 18, 16)
luvasButton.BackgroundTransparency = 0.25
luvasButton.Font = FONT
luvasButton.TextSize = 16
luvasButton.TextColor3 = PALE
luvasButton.Text = if UserInputService.TouchEnabled then "LUVAS" else "LUVAS [L]"
luvasButton.Parent = gui
round(luvasButton, 8)
luvasButton.Activated:Connect(function()
	togglePicker()
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.L then
		togglePicker()
	elseif input.KeyCode == Enum.KeyCode.Escape and picker.Visible then
		togglePicker(false)
	end
end)

-- Sequência e descida do dia (canto superior esquerdo, discreto) -----------------------------------
local dayLabel = text(gui, {
	Position = UDim2.fromOffset(16, 60),
	Size = UDim2.fromOffset(320, 20),
	TextSize = 15,
	TextColor3 = PALE,
	TextTransparency = 0.35,
	Text = "",
})
local function refreshDay()
	local day = workspace:GetAttribute("DayNumber")
	local streak = (player:GetAttribute("Streak") :: number?) or 0
	local parts = {}
	if day then
		table.insert(parts, "Poço do dia #" .. tostring(day))
	end
	if streak >= 2 then
		table.insert(parts, string.format("%d noites seguidas", streak))
	end
	dayLabel.Text = table.concat(parts, "  ·  ")
end
workspace:GetAttributeChangedSignal("DayNumber"):Connect(refreshDay)
player:GetAttributeChangedSignal("Streak"):Connect(refreshDay)
refreshDay()

-- Relatório de turno (fim da rodada) ------------------------------------------------------------------
local card = Instance.new("Frame")
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.5)
card.Size = UDim2.fromOffset(460, 520)
card.BackgroundColor3 = PAPER
card.Rotation = -1.5
card.Visible = false
card.Parent = gui
round(card, 4)

local cardTitle = text(card, {
	Position = UDim2.fromOffset(24, 18),
	Size = UDim2.new(1, -48, 0, 34),
	TextSize = 30,
	Text = "RELATÓRIO DE TURNO",
})
local cardSub = text(card, {
	Position = UDim2.fromOffset(24, 52),
	Size = UDim2.new(1, -48, 0, 20),
	TextSize = 16,
	TextColor3 = Color3.fromRGB(110, 96, 80),
	Text = "",
})
local stamp = text(card, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -18, 0, 70),
	Size = UDim2.fromOffset(200, 50),
	TextSize = 34,
	TextColor3 = RED,
	TextXAlignment = Enum.TextXAlignment.Center,
	Rotation = 8,
	Text = "",
})
local stampStroke = Instance.new("UIStroke")
stampStroke.Color = RED
stampStroke.Thickness = 3
stampStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
stampStroke.Parent = stamp
local cardBody = text(card, {
	Position = UDim2.fromOffset(24, 130),
	Size = UDim2.new(1, -48, 0, 220),
	TextSize = 20,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextWrapped = true,
	LineHeight = 1.15,
	Text = "",
})
local cardTop = text(card, {
	Position = UDim2.fromOffset(24, 360),
	Size = UDim2.new(1, -48, 0, 140),
	TextSize = 15,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextColor3 = Color3.fromRGB(80, 68, 56),
	TextWrapped = true,
	Text = "",
})

local function clock(seconds: number): string
	local s = math.floor(seconds)
	return string.format("%d:%02d", s // 60, s % 60)
end

local function topText(): string
	local raw = workspace:GetAttribute("DailyTop")
	if typeof(raw) ~= "string" then
		return ""
	end
	local ok, top = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not ok or typeof(top) ~= "table" or #top == 0 then
		return ""
	end
	local lines = { "MAIS RÁPIDOS DE HOJE" }
	for i, entry in top do
		if i > 5 then
			break
		end
		table.insert(lines, string.format("%d. %s  %s", i, tostring(entry.n), clock(tonumber(entry.t) or 0)))
	end
	return table.concat(lines, "\n")
end

local cardToken = 0
Remotes.get(Remotes.Names.RoundResult).OnClientEvent:Connect(function(r: any)
	if typeof(r) ~= "table" then
		return
	end
	cardToken += 1
	local my = cardToken
	cardTitle.Text = "RELATÓRIO DE TURNO"
	local sub = { player.DisplayName }
	if r.daily and r.day then
		table.insert(sub, "Poço do dia #" .. tostring(r.day))
	end
	cardSub.Text = table.concat(sub, "  ·  ")
	stamp.Text = if r.escaped then "ESCAPOU" else "NO POÇO"
	stamp.TextColor3 = if r.escaped then Color3.fromRGB(40, 110, 50) else RED
	stampStroke.Color = stamp.TextColor3

	local lines = {}
	table.insert(lines, string.format("Altura: %d m de 616   (recorde %d m)", r.meters or 0, r.record or 0))
	if r.escaped and r.time then
		local t = "Tempo: " .. clock(r.time)
		if r.rank then
			t ..= string.format("   ·   #%d hoje", r.rank)
		end
		table.insert(lines, t)
	end
	table.insert(lines, string.format("Quedas: %d", r.deaths or 0))
	if (r.fichas or 0) > 0 then
		table.insert(lines, string.format("Fichas novas: %d", r.fichas))
	end
	if (r.helps or 0) > 0 or (r.rescues or 0) > 0 then
		table.insert(lines, string.format("Mãos dadas: %d   ·   Resgates: %d", r.helps or 0, r.rescues or 0))
	end
	local streak = (player:GetAttribute("Streak") :: number?) or 0
	if streak >= 2 then
		table.insert(lines, string.format("Sequência: %d noites", streak))
	end
	table.insert(lines, "")
	table.insert(lines, if r.escapedCount and r.escapedCount > 0 then "Amanhã o poço muda. Volte." else "Ninguém saiu. O poço muda amanhã.")
	cardBody.Text = table.concat(lines, "\n")
	cardTop.Text = topText()

	card.Visible = true
	card.Position = UDim2.fromScale(0.5, 1.4)
	TweenService:Create(card, TweenInfo.new(0.6, Enum.EasingStyle.Quint), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
	task.delay(9, function()
		if cardToken ~= my then
			return
		end
		TweenService:Create(card, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Position = UDim2.fromScale(0.5, 1.4) })
			:Play()
		task.wait(0.6)
		if cardToken == my then
			card.Visible = false
		end
	end)
end)

-- nova rodada: some com o cartão
Remotes.get(Remotes.Names.Announce).OnClientEvent:Connect(function(_t: string, _d: number, style: string)
	if style == "intro" then
		cardToken += 1
		card.Visible = false
		togglePicker(false)
	end
end)
