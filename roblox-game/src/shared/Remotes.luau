--!strict
-- Acesso centralizado aos RemoteEvents. O servidor cria; o cliente espera.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local Remotes = {}

local function folder(): Folder
	if RunService:IsServer() then
		local f = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if not f then
			f = Instance.new("Folder")
			f.Name = FOLDER_NAME
			f.Parent = ReplicatedStorage
		end
		return f :: Folder
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

function Remotes.get(name: string): RemoteEvent
	local f = folder()
	if RunService:IsServer() then
		local existing = f:FindFirstChild(name)
		if existing then
			return existing :: RemoteEvent
		end
		local ev = Instance.new("RemoteEvent")
		ev.Name = name
		ev.Parent = f
		return ev
	end
	return f:WaitForChild(name) :: RemoteEvent
end

-- Versão "não confiável" (UnreliableRemoteEvent): pode perder pacotes, ideal para dados contínuos.
function Remotes.getUnreliable(name: string): UnreliableRemoteEvent
	local f = folder()
	if RunService:IsServer() then
		local existing = f:FindFirstChild(name)
		if existing then
			return existing :: UnreliableRemoteEvent
		end
		local ev = Instance.new("UnreliableRemoteEvent")
		ev.Name = name
		ev.Parent = f
		return ev
	end
	return f:WaitForChild(name) :: UnreliableRemoteEvent
end

-- Nomes usados no jogo (evita erro de digitação)
Remotes.Names = {
	Announce = "Announce", -- servidor -> cliente: (texto, duração, estilo)
	GripPart = "GripPart", -- cliente -> servidor: (peça) avisa que agarrou (para agarras que quebram)
	AIReport = "AIReport", -- cliente -> servidor (unreliable): (direção do olhar, ruído 0..1) ~10x/s
	EnemyHit = "EnemyHit", -- servidor -> cliente: (tipo, stamina perdida, mãos soltas, posição de origem, empurrão)
	Surge = "Surge", -- servidor -> todos: (fase "warn" | "start" | "end") da Maré do Breu
	StoryEvent = "StoryEvent", -- servidor -> cliente(s): (nome, dado?) eventos de roteiro (blackout, eco, silencio...)
	FichaRead = "FichaRead", -- servidor -> cliente: (id, nova?, total lido) ao pegar uma ficha
	Ending = "Ending", -- servidor -> todos: (final, nome de quem escolheu, verdadeiro?)
	Practice = "Practice", -- cliente -> servidor: () quero ir para a parede de treino enquanto espero
	Shout = "Shout", -- cliente -> servidor: () gritar (chama os amigos... e os Rastejantes); servidor -> todos: (jogador)
	OfferHand = "OfferHand", -- cliente -> servidor: (ligado: boolean) estender a mão para um amigo agarrar
	RoundResult = "RoundResult", -- servidor -> cliente: (resumo da rodada) cartão de resultado
	SetLuva = "SetLuva", -- cliente -> servidor: (id da luva) escolher luva liberada
	Ping = "Ping", -- cliente -> servidor: (posição) marcar um ponto; servidor -> todos: (jogador, posição)
}

return Remotes
