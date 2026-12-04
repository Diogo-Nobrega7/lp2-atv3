--!strict
-- Co-op: o que faz valer a pena jogar com amigos (e chamar mais amigos). Ver VIRAL.md.
--   * Gritar (G): todo mundo vê onde você está por alguns segundos... e os Rastejantes ouvem também.
--   * Estender a mão (Q): uma mão de luva aparece abaixo de você; um amigo pode agarrá-la como agarra.
--     Dura pouco e cansa (ver HandDuration). Ajudar alguém conta para as insígnias.
--   * Resgate e entrada no meio da rodada ficam em Main.server (patamares).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Conquistas = require(Shared:WaitForChild("Conquistas"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local Perfil = require(script.Parent:WaitForChild("Perfil"))
local Senses = require(script.Parent:WaitForChild("AI"):WaitForChild("Senses"))

local CoOp = {}

local SHOUT_COOLDOWN = 4
local SHOUT_NOISE = 60 -- mais alto que tudo: grito chama Rastejante de longe
local HAND_DURATION = 10
local HAND_COOLDOWN = 3

local PING_COOLDOWN = 1.2

local lastShout: { [Player]: number } = {}
local lastPing: { [Player]: number } = {}
local handEnds: { [Player]: number } = {}
local lastHandEnd: { [Player]: number } = {}
local lastHelpCredit: { [Player]: number } = {}

local announce: RemoteEvent
local shoutRemote: RemoteEvent

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function inPlay(player: Player): boolean
	return player:GetAttribute("Alive") == true or player:GetAttribute("Practicing") == true
end

local function removeHand(player: Player)
	local character = player.Character
	local hand = character and character:FindFirstChild("MaoAmiga")
	if hand then
		hand:Destroy()
		lastHandEnd[player] = os.clock()
	end
	handEnds[player] = nil
	player:SetAttribute("OfferingHand", nil)
end

local function offerHand(player: Player)
	local root = rootOf(player)
	if not root or not inPlay(player) then
		return
	end
	if os.clock() - (lastHandEnd[player] or 0) < HAND_COOLDOWN then
		return
	end
	local character = player.Character :: Model
	-- mão de luva: abaixo e um pouco atrás de você (de costas para a parede)
	local hand = Instance.new("Part")
	hand.Name = "MaoAmiga"
	hand.Size = Vector3.new(1.4, 0.6, 1.2)
	hand.Color = Conquistas.luva(player:GetAttribute("Luva") :: string?).sleeve -- a cor da sua luva/manga
	hand.Material = Enum.Material.Fabric
	hand.Massless = true
	hand.CanCollide = true -- precisa colidir para ser agarrável (ClimbController.canGrip)
	hand.CanTouch = false
	hand.CFrame = root.CFrame * CFrame.new(0, -3, 0.6)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = hand
	weld.Parent = hand
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 170, 90)
	glow.Range = 6
	glow.Brightness = 0.8
	glow.Parent = hand
	CollectionService:AddTag(hand, "FriendHand")
	hand:SetAttribute("Owner", player.UserId)
	hand.Parent = character
	handEnds[player] = os.clock() + HAND_DURATION
	player:SetAttribute("OfferingHand", true)
end

local function onOffer(player: Player, on: any)
	if on == true then
		if not player:GetAttribute("OfferingHand") then
			offerHand(player)
		end
	else
		removeHand(player)
	end
end

local function onShout(player: Player)
	local now = os.clock()
	if now - (lastShout[player] or 0) < SHOUT_COOLDOWN or not inPlay(player) then
		return
	end
	local root = rootOf(player)
	if not root then
		return
	end
	lastShout[player] = now
	if player:GetAttribute("Alive") then
		Senses.emitNoise(root.Position, SHOUT_NOISE, player)
	end
	player:SetAttribute("Shouts", ((player:GetAttribute("Shouts") :: number?) or 0) + 1)
	shoutRemote:FireAllClients(player)
end

-- Marcar um ponto (vivos e espectadores): "vai por aqui", "cuidado ali"
local pingRemote: RemoteEvent
local function onPing(player: Player, pos: any)
	if typeof(pos) ~= "Vector3" or pos.Magnitude > 5000 or pos ~= pos then
		return
	end
	local now = os.clock()
	if now - (lastPing[player] or 0) < PING_COOLDOWN then
		return
	end
	lastPing[player] = now
	pingRemote:FireAllClients(player, pos)
end

-- alguém agarrou a mão de um amigo
local function onGrip(player: Player, part: any)
	if typeof(part) ~= "Instance" or not (part :: Instance):IsA("BasePart") then
		return
	end
	local hand = part :: BasePart
	if not CollectionService:HasTag(hand, "FriendHand") then
		return
	end
	local owner = Players:GetPlayerByUserId((hand:GetAttribute("Owner") :: number?) or 0)
	local root = rootOf(player)
	if not owner or owner == player or not root or (root.Position - hand.Position).Magnitude > 14 then
		return
	end
	-- crédito no máximo 1 vez a cada 8 s por ajudante (sem farm)
	local now = os.clock()
	if now - (lastHelpCredit[owner] or 0) < 8 then
		return
	end
	lastHelpCredit[owner] = now
	owner:SetAttribute("Helps", ((owner:GetAttribute("Helps") :: number?) or 0) + 1)
	Perfil.award(owner, "mao_amiga")
	announce:FireClient(owner, player.DisplayName .. " segurou sua mão!", 2.5, "win")
	announce:FireClient(player, "Segurando a mão de " .. owner.DisplayName, 2.5, "info")
end

function CoOp.init()
	announce = Remotes.get(Remotes.Names.Announce)
	shoutRemote = Remotes.get(Remotes.Names.Shout)
	shoutRemote.OnServerEvent:Connect(onShout)
	Remotes.get(Remotes.Names.OfferHand).OnServerEvent:Connect(onOffer)
	Remotes.get(Remotes.Names.GripPart).OnServerEvent:Connect(onGrip)
	pingRemote = Remotes.get(Remotes.Names.Ping)
	pingRemote.OnServerEvent:Connect(onPing)
	Players.PlayerRemoving:Connect(function(player)
		lastShout[player] = nil
		lastPing[player] = nil
		handEnds[player] = nil
		lastHandEnd[player] = nil
		lastHelpCredit[player] = nil
	end)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			handEnds[player] = nil
			player:SetAttribute("OfferingHand", nil)
		end)
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local now = os.clock()
			for player, ends in handEnds do
				if now > ends or not rootOf(player) or not inPlay(player) then
					removeHand(player)
				end
			end
		end
	end)
end

return CoOp
