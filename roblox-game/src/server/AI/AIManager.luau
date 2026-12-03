--!strict
-- Ponto de entrada das IAs: cria os inimigos de cada rodada a partir dos spawns do gerador
-- e atualiza Sentidos -> Diretor -> inimigos todo frame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WallSpace = require(Shared:WaitForChild("WallSpace"))
local Zones = require(Shared:WaitForChild("Zones"))

local AIUtil = require(script.Parent:WaitForChild("AIUtil"))
local Capataz = require(script.Parent:WaitForChild("Capataz"))
local Eco = require(script.Parent:WaitForChild("Eco"))
local Gavinhas = require(script.Parent:WaitForChild("Gavinhas"))
local Director = require(script.Parent:WaitForChild("Director"))
local Pendurado = require(script.Parent:WaitForChild("Pendurado"))
local Rastejante = require(script.Parent:WaitForChild("Rastejante"))
local Senses = require(script.Parent:WaitForChild("Senses"))

type Enemy = { update: (any, number) -> () }

local AIManager = {}

local enemies: { Enemy } = {}

function AIManager.init()
	Senses.init()
	Director.init()
	AIUtil.init()
	Gavinhas.init()
end

-- level: LevelGenerator.Level (tipo não importado para evitar dependência circular)
function AIManager.reset(level: any)
	table.clear(enemies)
	Senses.reset()
	Director.reset()
	Eco.reset()
	Gavinhas.reset()
	for _, spawn in level.enemySpawns do
		local ok, enemy = pcall(function(): any
			if spawn.kind == "Pendurado" then
				return Pendurado.new(level.enemyFolder, spawn.u, spawn.y, spawn.zoneIndex)
			elseif spawn.kind == "Rastejante" then
				return Rastejante.new(level.enemyFolder, spawn.u, spawn.y, spawn.zoneIndex, level.lights)
			end
			return nil
		end)
		if ok and enemy then
			table.insert(enemies, enemy)
		elseif not ok then
			warn("[AI] falha ao criar", spawn.kind, enemy)
		end
	end
	-- chefes de zona
	for index, zone in Zones.list() do
		if zone.capataz then
			local ok, enemy = pcall(Capataz.new, level.enemyFolder, math.random() * WallSpace.PERIMETER, index)
			if ok then
				table.insert(enemies, enemy :: any)
			else
				warn("[AI] falha ao criar o Capataz", enemy)
			end
		end
	end
end

function AIManager.clear()
	table.clear(enemies)
end

-- Depuração: no Studio, rode na barra de comandos `workspace:SetAttribute("DebugAI", true)`
-- para ver o estado de cada inimigo e a fase do Diretor flutuando sobre eles.
local debugTimer = 0
local function updateDebug(dt: number)
	debugTimer -= dt
	if debugTimer > 0 then
		return
	end
	debugTimer = 0.25
	local on = workspace:GetAttribute("DebugAI") == true
	for _, enemy in enemies do
		local model = (enemy :: any).model :: Model
		local primary = model.PrimaryPart
		if not primary then
			continue
		end
		local board = primary:FindFirstChild("AIDebug") :: BillboardGui?
		if not on then
			if board then
				board:Destroy()
			end
			continue
		end
		if not board then
			local b = Instance.new("BillboardGui")
			b.Name = "AIDebug"
			b.Size = UDim2.fromOffset(220, 40)
			b.StudsOffset = Vector3.new(0, 4, 0)
			b.AlwaysOnTop = true
			local label = Instance.new("TextLabel")
			label.Name = "Text"
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 0.4
			label.BackgroundColor3 = Color3.new(0, 0, 0)
			label.TextColor3 = Color3.new(1, 1, 0.6)
			label.TextScaled = true
			label.Parent = b
			b.Parent = primary
			board = b
		end
		local label = (board :: BillboardGui):FindFirstChild("Text") :: TextLabel
		local stare = model:GetAttribute("Stare") :: number?
		label.Text = string.format(
			"%s: %s%s\nDiretor: %s  vel x%.2f",
			model.Name,
			tostring(model:GetAttribute("State") or "?"),
			if stare then string.format(" (olhar %d%%)", math.floor(stare * 100)) else "",
			Director.getPhase(),
			Director.speedMultiplier()
		)
	end
end

-- lowestY: jogador vivo mais baixo; heights: altura de cada jogador ativo
function AIManager.step(dt: number, lowestY: number?, heights: { [Player]: number })
	Senses.step()
	Director.step(dt, lowestY, heights)
	for _, enemy in enemies do
		enemy:update(dt)
	end
	Eco.step(dt)
	updateDebug(dt)
end

function AIManager.emitNoise(position: Vector3, radius: number, source: Player?)
	Senses.emitNoise(position, radius, source)
end

return AIManager
