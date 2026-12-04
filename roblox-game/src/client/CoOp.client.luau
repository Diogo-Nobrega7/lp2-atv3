--!strict
-- Co-op no cliente:
--   G (ou D-pad baixo / botão GRITO): gritar. Todos veem onde você está por 4 s; os Rastejantes ouvem.
--   Q (ou D-pad esquerda / botão DAR A MÃO): estender a mão para um amigo agarrar (10 s).
--   R (ou D-pad cima / botão MARCAR): marcar um ponto para o time. Assistindo, clique/toque marca.
--   Nomes dos amigos aparecem no escuro (com distância), para o grupo não se perder no poço.
--   Botões de esperar: CONVIDAR AMIGOS e TREINAR (T) enquanto não está jogando.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local shoutRemote = Remotes.get(Remotes.Names.Shout)
local offerRemote = Remotes.get(Remotes.Names.OfferHand)
local practiceRemote = Remotes.get(Remotes.Names.Practice)
local pingRemote = Remotes.get(Remotes.Names.Ping)

local PALE = Color3.fromRGB(230, 222, 200)
local WARM = Color3.fromRGB(255, 190, 110)
local FONT = Enum.Font.SpecialElite

-- Som do grito (vazio = sem som; ver ARTE.md, "Sons pendentes")
local SHOUT_SOUND_ID = ""

-- Ações ------------------------------------------------------------------------------------------
local function shout()
	shoutRemote:FireServer()
end

local function toggleOffer()
	offerRemote:FireServer(player:GetAttribute("OfferingHand") ~= true)
end

local function practice()
	practiceRemote:FireServer()
end

-- Marcar: jogando, marca o centro da mira; assistindo, marca onde o mouse/dedo aponta.
local pingParams = RaycastParams.new()
pingParams.FilterType = Enum.RaycastFilterType.Exclude
local function ping(screenPos: Vector2?)
	local ray = if screenPos
		then camera:ViewportPointToRay(screenPos.X, screenPos.Y)
		else camera:ViewportPointToRay(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
	pingParams.FilterDescendantsInstances = { camera, player.Character :: Instance }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 300, pingParams)
	if hit then
		pingRemote:FireServer(hit.Position + hit.Normal * 0.4)
	end
end

local function spectating(): boolean
	return player:GetAttribute("Alive") == false and not player:GetAttribute("Practicing")
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.G or key == Enum.KeyCode.DPadDown then
		shout()
	elseif key == Enum.KeyCode.Q or key == Enum.KeyCode.DPadLeft then
		toggleOffer()
	elseif key == Enum.KeyCode.R or key == Enum.KeyCode.DPadUp then
		ping(nil)
	elseif spectating() and input.UserInputType == Enum.UserInputType.MouseButton1 then
		ping(Vector2.new(input.Position.X, input.Position.Y))
	elseif key == Enum.KeyCode.T or key == Enum.KeyCode.DPadRight then
		if player:GetAttribute("Alive") == false and not player:GetAttribute("Practicing") then
			practice()
		end
	end
end)
-- botões de toque (TouchControls) avisam por atributo
player:GetAttributeChangedSignal("ActionShoutAt"):Connect(shout)
player:GetAttributeChangedSignal("ActionOfferAt"):Connect(toggleOffer)
-- toque assistindo: só um TOQUE curto marca (arrastar continua girando a câmera)
local touchStart: { [InputObject]: { t: number, p: Vector3 } } = {}
UserInputService.TouchStarted:Connect(function(input, processed)
	if not processed and spectating() then
		touchStart[input] = { t = os.clock(), p = input.Position }
	end
end)
UserInputService.TouchEnded:Connect(function(input)
	local start = touchStart[input]
	touchStart[input] = nil
	if start and spectating() and os.clock() - start.t < 0.25 and (input.Position - start.p).Magnitude < 12 then
		ping(Vector2.new(input.Position.X, input.Position.Y))
	end
end)

player:GetAttributeChangedSignal("ActionPingAt"):Connect(function()
	ping(nil)
end)

-- marcadores recebidos: bolinha que brilha + nome, por 5 s (só local)
pingRemote.OnClientEvent:Connect(function(who: Player, pos: Vector3)
	if typeof(who) ~= "Instance" or typeof(pos) ~= "Vector3" then
		return
	end
	local mine = who == player
	local marker = Instance.new("Part")
	marker.Name = "Marca"
	marker.Shape = Enum.PartType.Ball
	marker.Size = Vector3.new(0.7, 0.7, 0.7)
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.Material = Enum.Material.Neon
	marker.Color = if mine then PALE else WARM
	marker.Position = pos
	local light = Instance.new("PointLight")
	light.Color = marker.Color
	light.Range = 8
	light.Brightness = 1.2
	light.Parent = marker
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(140, 26)
	bb.StudsOffset = Vector3.new(0, 1.4, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.TextColor3 = marker.Color
	l.TextStrokeTransparency = 0.5
	l.Text = "◆ " .. who.DisplayName
	l.Parent = bb
	bb.Parent = marker
	marker.Parent = camera
	task.delay(5, function()
		marker:Destroy()
	end)
end)

-- Marcadores de amigos ---------------------------------------------------------------------------
type Tag = { gui: BillboardGui, name: TextLabel, info: TextLabel, shoutUntil: number }
local tags: { [Player]: Tag } = {}

local function makeTag(other: Player): Tag
	local gui = Instance.new("BillboardGui")
	gui.Name = "FriendTag"
	gui.Size = UDim2.fromOffset(160, 44)
	gui.StudsOffset = Vector3.new(0, 3.2, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 400
	local name = Instance.new("TextLabel")
	name.Size = UDim2.new(1, 0, 0.55, 0)
	name.BackgroundTransparency = 1
	name.Font = FONT
	name.TextScaled = true
	name.TextColor3 = PALE
	name.TextStrokeTransparency = 0.6
	name.Text = other.DisplayName
	name.Parent = gui
	local info = Instance.new("TextLabel")
	info.Size = UDim2.new(1, 0, 0.45, 0)
	info.Position = UDim2.fromScale(0, 0.55)
	info.BackgroundTransparency = 1
	info.Font = Enum.Font.Code
	info.TextScaled = true
	info.TextColor3 = PALE
	info.TextStrokeTransparency = 0.7
	info.Text = ""
	info.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	return { gui = gui, name = name, info = info, shoutUntil = 0 }
end

local function tagFor(other: Player): Tag
	local t = tags[other]
	if not t then
		t = makeTag(other)
		tags[other] = t
	end
	return t
end

Players.PlayerRemoving:Connect(function(other)
	local t = tags[other]
	if t then
		t.gui:Destroy()
		tags[other] = nil
	end
end)

shoutRemote.OnClientEvent:Connect(function(who: Player)
	if typeof(who) ~= "Instance" then
		return
	end
	local character = who.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if SHOUT_SOUND_ID ~= "" and head then
		local s = Instance.new("Sound")
		s.SoundId = SHOUT_SOUND_ID
		s.Volume = 1
		s.RollOffMaxDistance = 300
		s.Parent = head
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
	end
	if who ~= player then
		tagFor(who).shoutUntil = os.clock() + 4
	end
end)

RunService.RenderStepped:Connect(function()
	local camPos = camera.CFrame.Position
	local now = os.clock()
	for _, other in Players:GetPlayers() do
		if other == player then
			continue
		end
		local character = other.Character
		local head = character and character:FindFirstChild("Head") :: BasePart?
		local inPlay = other:GetAttribute("Alive") == true
		if not head or not inPlay then
			if tags[other] then
				tags[other].gui.Enabled = false
			end
			continue
		end
		local t = tagFor(other)
		t.gui.Adornee = head
		t.gui.Enabled = true
		local delta = head.Position - camPos
		local meters = math.floor(delta.Magnitude * GameConfig.MetersPerStud)
		local shouting = now < t.shoutUntil
		local arrow = if delta.Y > 6 then "↑ " elseif delta.Y < -6 then "↓ " else ""
		t.info.Text = if shouting then "SOCORRO! " .. arrow .. meters .. " m" else arrow .. meters .. " m"
		local color = if shouting then WARM else PALE
		t.name.TextColor3 = color
		t.info.TextColor3 = color
		-- perto: discreto; longe: some, a não ser que tenha gritado
		local fade = if shouting then 0 else math.clamp((delta.Magnitude - 30) / 60, 0, 1) * 0.5 + 0.45
		t.name.TextTransparency = fade
		t.info.TextTransparency = fade
		t.gui.MaxDistance = if shouting then 1000 else 120
	end
end)

-- Esperando: convidar e treinar --------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "CoOp"
gui.ResetOnSpawn = false
gui.DisplayOrder = 8
gui.Parent = player:WaitForChild("PlayerGui")

local function pill(text: string, pos: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(0.5, 1)
	b.Position = pos
	b.Size = UDim2.fromOffset(250, 46)
	b.BackgroundColor3 = Color3.fromRGB(20, 18, 16)
	b.BackgroundTransparency = 0.25
	b.Font = FONT
	b.TextSize = 22
	b.TextColor3 = PALE
	b.Text = text
	b.AutoButtonColor = true
	b.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.Color = WARM
	stroke.Transparency = 0.4
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = b
	return b
end

local inviteButton = pill("CONVIDAR AMIGOS", UDim2.new(0.5, -135, 1, -90))
local practiceButton = pill("TREINAR  [T]", UDim2.new(0.5, 135, 1, -90))

local function invite()
	local ok, can = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	if ok and can then
		local options = Instance.new("ExperienceInviteOptions")
		options.PromptMessage = "Desce comigo no Poço-7. Sozinho ninguém sai."
		pcall(function()
			SocialService:PromptGameInvite(player, options)
		end)
	end
end
inviteButton.Activated:Connect(invite)
practiceButton.Activated:Connect(practice)

-- Botão pequeno de convite, sempre no canto (jogar com amigos é o que segura gente no jogo)
local corner = pill("+ AMIGOS", UDim2.new(1, -80, 0, 56))
corner.AnchorPoint = Vector2.new(0.5, 0)
corner.Size = UDim2.fromOffset(130, 34)
corner.TextSize = 16
corner.Activated:Connect(invite)

local function refresh()
	local waiting = player:GetAttribute("Alive") == false
	local practicing = player:GetAttribute("Practicing") == true
	inviteButton.Visible = waiting
	practiceButton.Visible = waiting and not practicing
	practiceButton.Text = if UserInputService.TouchEnabled then "TREINAR" else "TREINAR  [T]"
	inviteButton.Position = if practiceButton.Visible then UDim2.new(0.5, -135, 1, -90) else UDim2.new(0.5, 0, 1, -90)
end
player:GetAttributeChangedSignal("Alive"):Connect(refresh)
player:GetAttributeChangedSignal("Practicing"):Connect(refresh)
refresh()
