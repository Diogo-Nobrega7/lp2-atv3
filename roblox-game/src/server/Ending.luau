--!strict
-- Epílogo na superfície (ver ROTEIRO.md):
--   * Cabine de rádio ao pé da torre: "Ouvir a fita" revela que a Celina era uma gravação. Quem leu TODAS as
--     fichas encontra uma segunda fita (final verdadeiro).
--   * Alavanca da tampa: o PRIMEIRO jogador que sair decide.
--       - "Fechar a tampa"  -> final O LACRE: a tampa desliza sobre a boca; quem ainda escala fica preso.
--       - "Deixar aberta"   -> final A ESPERA: a rodada segue até os outros saírem ou caírem.
--   * Sem escolha, a rodada termina normalmente.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClimbConfig = require(Shared:WaitForChild("ClimbConfig"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Story = require(Shared:WaitForChild("Story"))

local Fichas = require(script.Parent:WaitForChild("Fichas"))
local Perfil = require(script.Parent:WaitForChild("Perfil"))

local W = GameConfig.ShaftWidth
local HALF = W / 2

local Ending = {}

local choice: string? = nil
local chooser: Player? = nil
local chooserTrue = false
local lidClosedCF = CFrame.identity
local endingRemote: RemoteEvent
local storyRemote: RemoteEvent
local announce: RemoteEvent

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, solid: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = solid == true
	p.CanQuery = solid == true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if solid then
		p:AddTag(ClimbConfig.NoGripTag)
	end
	p.Parent = parent
	return p
end

local function prompt(parent: BasePart, action: string, object: string, hold: number): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.HoldDuration = hold
	pp.MaxActivationDistance = 9
	pp.RequiresLineOfSight = false
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.Parent = parent
	return pp
end

local function finished(player: Player): boolean
	return player:GetAttribute("Finished") == true
end

-- Cabine de rádio com a fita
local function buildRadioCabin(parent: Instance, topY: number)
	local base = CFrame.new(HALF + 22, topY, 18) * CFrame.Angles(0, math.rad(-100), 0)
	local wall = Color3.fromRGB(140, 130, 112)
	block(parent, "CabinFloor", Vector3.new(8, 0.4, 7), base * CFrame.new(0, 0.2, 0), Color3.fromRGB(80, 70, 60), Enum.Material.WoodPlanks, true)
	block(parent, "CabinBack", Vector3.new(8, 6, 0.3), base * CFrame.new(0, 3, 3.4), wall, Enum.Material.CorrodedMetal, true)
	block(parent, "CabinLeft", Vector3.new(0.3, 6, 7), base * CFrame.new(-3.9, 3, 0), wall, Enum.Material.CorrodedMetal, true)
	block(parent, "CabinRight", Vector3.new(0.3, 6, 7), base * CFrame.new(3.9, 3, 0), wall, Enum.Material.CorrodedMetal, true)
	block(parent, "CabinRoof", Vector3.new(9, 0.3, 8), base * CFrame.new(0, 6.2, 0) * CFrame.Angles(0.1, 0, 0), Color3.fromRGB(90, 80, 70), Enum.Material.CorrodedMetal, true)
	block(parent, "Desk", Vector3.new(5, 0.3, 2), base * CFrame.new(0, 2.6, 2.2), Color3.fromRGB(90, 66, 44), Enum.Material.Wood, true)
	local radio = block(parent, "RadioSet", Vector3.new(2.4, 1.2, 1), base * CFrame.new(-0.8, 3.35, 2.6), Color3.fromRGB(60, 62, 56), Enum.Material.Metal)
	local dial = block(parent, "Dial", Vector3.new(0.5, 0.3, 0.05), radio.CFrame * CFrame.new(0.5, 0.2, -0.52), Color3.fromRGB(255, 180, 80), Enum.Material.Neon)
	dial:SetAttribute("FlickerStyle", "pulse")
	dial:AddTag("Flicker")
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 180, 90)
	glow.Range = 10
	glow.Brightness = 1
	glow.Parent = dial
	block(parent, "Mic", Vector3.new(0.25, 0.9, 0.25), base * CFrame.new(0.6, 3.2, 2.2), Color3.fromRGB(40, 40, 40), Enum.Material.Metal)
	local tape = block(parent, "Tape", Vector3.new(0.9, 0.15, 0.6), base * CFrame.new(1.4, 2.85, 2), Color3.fromRGB(30, 28, 26), Enum.Material.SmoothPlastic)
	for _, x in { -0.22, 0.22 } do
		block(parent, "Reel", Vector3.new(0.05, 0.3, 0.3), tape.CFrame * CFrame.new(x, 0.1, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(200, 195, 180), Enum.Material.SmoothPlastic).Shape =
			Enum.PartType.Cylinder
	end
	prompt(tape, Story.Tower.prompt, "Fita: CELINA – REPETIR", 0.6).Triggered:Connect(function(player)
		if not finished(player) then
			return
		end
		storyRemote:FireClient(player, "torre", Fichas.hasAll(player))
	end)
end

-- Tampa de lacre (aberta, ao lado da boca) + alavanca + lugar para esperar
local function buildLid(parent: Instance, topY: number)
	local size = W + 3
	lidClosedCF = CFrame.new(0, topY + 0.5, 0)
	local openCF = CFrame.new(-(HALF + 4 + size / 2), topY + 0.5, 0)
	local plate = block(parent, "Lid", Vector3.new(size, 1, size), openCF, Color3.fromRGB(80, 78, 72), Enum.Material.DiamondPlate, true)
	-- listras de perigo pintadas por cima
	for k = -3, 3 do
		local stripe = block(parent, "LidStripe", Vector3.new(1.2, 0.05, size - 2), openCF * CFrame.new(k * 5, 0.52, 0), Color3.fromRGB(200, 160, 40), Enum.Material.SmoothPlastic)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = plate
		weld.Part1 = stripe
		weld.Parent = stripe
		stripe.Anchored = false
		stripe.Massless = true
	end

	-- alavanca
	local leverBase = block(parent, "LeverBase", Vector3.new(1.6, 1.2, 1.6), CFrame.new(-(HALF + 3), topY + 0.6, HALF + 3), Color3.fromRGB(60, 58, 54), Enum.Material.Metal, true)
	local handle = block(parent, "Lever", Vector3.new(0.3, 3, 0.3), leverBase.CFrame * CFrame.new(0, 1.8, 0) * CFrame.Angles(0, 0, 0.5), Color3.fromRGB(170, 40, 35), Enum.Material.Metal)
	local warnLamp = block(parent, "LeverLamp", Vector3.new(0.5, 0.5, 0.5), leverBase.CFrame * CFrame.new(0, 0.9, 0.6), Color3.fromRGB(255, 60, 40), Enum.Material.Neon)
	warnLamp:SetAttribute("FlickerStyle", "beacon")
	warnLamp:AddTag("Flicker")
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(255, 60, 40)
	l.Range = 12
	l.Parent = warnLamp

	-- lugar de espera na borda (caixote)
	local seat = block(parent, "WaitSeat", Vector3.new(2, 1.6, 2), CFrame.new(HALF + 3, topY + 0.8, -(HALF + 3)), Color3.fromRGB(96, 70, 46), Enum.Material.WoodPlanks, true)

	local function decide(player: Player, which: string)
		if choice or not finished(player) or workspace:GetAttribute("RoundState") ~= "Climbing" then
			return
		end
		choice = which
		chooser = player
		chooserTrue = Fichas.hasAll(player)
		workspace:SetAttribute("EndingChoice", which)
		Perfil.award(player, which) -- conquistas "lacre" / "espera"
		if which == "lacre" then
			TweenService:Create(handle, TweenInfo.new(0.6), { CFrame = leverBase.CFrame * CFrame.new(0, 1.8, 0) * CFrame.Angles(0, 0, -0.5) }):Play()
			TweenService:Create(plate, TweenInfo.new(5, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { CFrame = lidClosedCF }):Play()
			announce:FireAllClients(player.DisplayName .. " está fechando a tampa!", 5, "danger")
			-- quem ainda está escalando fica preso: vira espectador quando a tampa termina de fechar
			task.delay(5, function()
				workspace:SetAttribute("LidClosed", true)
				for _, other in Players:GetPlayers() do
					if other:GetAttribute("Alive") and not finished(other) then
						other:SetAttribute("Alive", false)
						announce:FireClient(other, "A TAMPA SE FECHOU SOBRE VOCÊ", 5, "danger")
					end
				end
			end)
		else
			announce:FireAllClients(player.DisplayName .. " decidiu esperar pelos outros.", 4, "info")
		end
	end
	prompt(handle, Story.LidPrompt.close, "Tampa de lacre", 1.2).Triggered:Connect(function(player)
		decide(player, "lacre")
	end)
	prompt(seat, Story.LidPrompt.wait, "Esperar na borda", 1.2).Triggered:Connect(function(player)
		decide(player, "espera")
	end)
end

function Ending.init()
	endingRemote = Remotes.get(Remotes.Names.Ending)
	storyRemote = Remotes.get(Remotes.Names.StoryEvent)
	announce = Remotes.get(Remotes.Names.Announce)
end

function Ending.reset(levelFolder: Instance, topY: number)
	choice, chooser, chooserTrue = nil, nil, false
	workspace:SetAttribute("EndingChoice", nil)
	workspace:SetAttribute("LidClosed", nil)
	local folder = Instance.new("Folder")
	folder.Name = "Epilogo"
	folder.Parent = levelFolder
	buildRadioCabin(folder, topY)
	buildLid(folder, topY)
end

-- Primeiro a sair: avisa o que fazer lá em cima
function Ending.onFinished(player: Player)
	if not choice then
		announce:FireClient(player, "A torre de rádio... e a tampa do poço. A escolha é sua.", 6, "info")
	end
end

-- Fim da rodada: toca o final escolhido para todos. Retorna quanto tempo esperar pela cena.
function Ending.play(): number
	if not choice then
		return 0
	end
	local name = if chooser and chooser.Parent then chooser.DisplayName else "?"
	endingRemote:FireAllClients(choice, name, chooserTrue)
	if chooserTrue then
		for _, player in Players:GetPlayers() do
			if player == chooser or (finished(player) and Fichas.hasAll(player)) then
				Perfil.award(player, "verdadeiro")
			end
		end
	end
	local lines = #(Story.Endings :: any)[choice :: string].lines + (if chooserTrue then #Story.Endings.verdadeiro.lines else 0)
	return 4 + lines * 3.2
end

return Ending
