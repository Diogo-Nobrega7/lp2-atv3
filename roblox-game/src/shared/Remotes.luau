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

-- Nomes usados no jogo (evita erro de digitação)
Remotes.Names = {
	Announce = "Announce", -- servidor -> cliente: (texto, duração, estilo)
	GripPart = "GripPart", -- cliente -> servidor: (peça) avisa que agarrou (para agarras que quebram)
}

return Remotes
