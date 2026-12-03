--!strict
-- Anima localmente, a cada quadro, as peças que se movem por fórmula (correntes que balançam, cabines de elevador).
-- O servidor também move (a 10 Hz); aqui sobrescrevemos com a posição exata do relógio do servidor para ficar
-- suave e para quem está agarrado não "tremer". Ver shared/Motion.luau.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Motion = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Motion"))

local camera = workspace.CurrentCamera
local ACTIVE_RANGE = 220

local movers: { [Model]: boolean } = {}
local near: { Model } = {}

local function track(inst: Instance)
	if inst:IsA("Model") then
		movers[inst] = true
	end
end
for _, tag in { "Pendulum", "Cabin" } do
	CollectionService:GetInstanceAddedSignal(tag):Connect(track)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
		movers[inst :: Model] = nil
	end)
	for _, inst in CollectionService:GetTagged(tag) do
		track(inst)
	end
end

local scan = 0
-- antes da física/câmera: quem está agarrado lê a posição já atualizada
RunService:BindToRenderStep("Movers", Enum.RenderPriority.First.Value, function(dt: number)
	scan -= dt
	if scan <= 0 then
		scan = 0.5
		table.clear(near)
		local camPos = camera.CFrame.Position
		for model in movers do
			if not model.Parent then
				movers[model] = nil
			else
				local pivot = model:GetPivot().Position
				if math.abs(pivot.Y - camPos.Y) < ACTIVE_RANGE then
					table.insert(near, model)
				end
			end
		end
	end
	local t = workspace:GetServerTimeNow()
	for _, model in near do
		if model.Parent then
			Motion.apply(model, t)
		end
	end
end)
