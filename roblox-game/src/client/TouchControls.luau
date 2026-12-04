--!strict
-- Controles de toque (celular/tablet). A maior parte do público do Roblox joga no celular: sem isto, quem
-- entra pelo celular sai no primeiro minuto.
--
-- Esquema (pensado para dois polegares):
--   * Polegar direito arrasta a câmera (padrão do Roblox) e mira com o centro da tela.
--   * Botões de MÃO à esquerda, no meio da tela (longe do analógico do canto): TOQUE para fechar a mão,
--     toque de novo para soltar. Segurar o dedo não é preciso (dá para mirar enquanto a mão segura).
--   * IMPULSO à direita: segure para carregar, solte para pular.
--   * Botões pequenos: lanterna, gritar, estender a mão (os dois últimos são lidos por CoOp.client).

local Players = game:GetService("Players")

local player = Players.LocalPlayer

local TouchControls = {}

export type Callbacks = {
	hand: (index: number, down: boolean) -> (),
	charge: (down: boolean) -> (),
}

local PALE = Color3.fromRGB(230, 222, 200)
local FONT = Enum.Font.SpecialElite

local function button(parent: Instance, text: string, size: UDim2, pos: UDim2, anchor: Vector2): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.AnchorPoint = anchor
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = Color3.fromRGB(20, 18, 16)
	b.BackgroundTransparency = 0.45
	b.Text = text
	b.Font = FONT
	b.TextScaled = true
	b.TextColor3 = PALE
	b.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.Color = PALE
	stroke.Transparency = 0.5
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.18, 0)
	pad.PaddingRight = UDim.new(0.18, 0)
	pad.PaddingTop = UDim.new(0.3, 0)
	pad.PaddingBottom = UDim.new(0.3, 0)
	pad.Parent = b
	return b
end

local function setLit(b: TextButton, on: boolean)
	b.BackgroundColor3 = if on then Color3.fromRGB(200, 150, 70) else Color3.fromRGB(20, 18, 16)
	b.BackgroundTransparency = if on then 0.2 else 0.45
end

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

function TouchControls.create(callbacks: Callbacks)
	local gui = Instance.new("ScreenGui")
	gui.Name = "TouchControls"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	-- mãos: alternar (toque fecha, toque abre)
	local closed = { false, false }
	local labels = { "MÃO\nESQ", "MÃO\nDIR" }
	local handButtons: { TextButton } = {}
	for index = 1, 2 do
		local b = button(
			gui,
			labels[index],
			UDim2.fromOffset(96, 96),
			UDim2.new(0, 30 + (index - 1) * 112, 0.42, 0),
			Vector2.new(0, 0.5)
		)
		handButtons[index] = b
		b.InputBegan:Connect(function(input)
			if not isPress(input) then
				return
			end
			closed[index] = not closed[index]
			setLit(b, closed[index])
			callbacks.hand(index, closed[index])
		end)
	end

	-- se a mão soltou sozinha (escorregou, cansou, agarra quebrou), o botão apaga junto
	player:GetAttributeChangedSignal("HandsHeld"):Connect(function()
		if ((player:GetAttribute("HandsHeld") :: number?) or 0) == 0 then
			for index = 1, 2 do
				if closed[index] then
					closed[index] = false
					setLit(handButtons[index], false)
					callbacks.hand(index, false)
				end
			end
		end
	end)

	-- impulso: segurar e soltar
	local jump = button(gui, "IMPULSO", UDim2.fromOffset(110, 110), UDim2.new(1, -40, 1, -150), Vector2.new(1, 1))
	jump.InputBegan:Connect(function(input)
		if isPress(input) then
			setLit(jump, true)
			callbacks.charge(true)
		end
	end)
	jump.InputEnded:Connect(function(input)
		if isPress(input) then
			setLit(jump, false)
			callbacks.charge(false)
		end
	end)

	-- ações pequenas
	local small = UDim2.fromOffset(62, 62)
	local lamp = button(gui, "LUZ", small, UDim2.new(1, -170, 1, -230), Vector2.new(1, 1))
	lamp.Activated:Connect(function()
		player:SetAttribute("LampOn", player:GetAttribute("LampOn") == false)
	end)
	local shout = button(gui, "GRITO", small, UDim2.new(1, -240, 1, -160), Vector2.new(1, 1))
	shout.Activated:Connect(function()
		player:SetAttribute("ActionShoutAt", os.clock())
	end)
	local offer = button(gui, "DAR A\nMÃO", small, UDim2.new(1, -170, 1, -300), Vector2.new(1, 1))
	offer.Activated:Connect(function()
		player:SetAttribute("ActionOfferAt", os.clock())
	end)
	local ping = button(gui, "MARCAR", small, UDim2.new(1, -240, 1, -230), Vector2.new(1, 1))
	ping.Activated:Connect(function()
		player:SetAttribute("ActionPingAt", os.clock())
	end)
	player:GetAttributeChangedSignal("OfferingHand"):Connect(function()
		setLit(offer, player:GetAttribute("OfferingHand") == true)
	end)

	-- some quando o personagem não está jogando (espectador, cenas)
	local function refresh()
		gui.Enabled = player:GetAttribute("Alive") == true or player:GetAttribute("Practicing") == true
	end
	player:GetAttributeChangedSignal("Alive"):Connect(refresh)
	player:GetAttributeChangedSignal("Practicing"):Connect(refresh)
	refresh()
end

return TouchControls
