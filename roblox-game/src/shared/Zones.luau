--!strict
-- As zonas do Poço-7, de baixo para cima. Usado pelo gerador (servidor), HUD e ambiente (cliente).
-- Alturas em studs. Ver ROTEIRO.md para a história de cada zona.

export type Zone = {
	id: string,
	title: string,
	subtitle: string,
	startY: number,
	endY: number,

	-- Rota garantida de agarras (passeio aleatório pelas paredes)
	stepMin: number, -- distância vertical mínima entre agarras da rota
	stepMax: number,
	lateral: number, -- deslocamento lateral máximo entre agarras da rota
	extraHolds: number, -- agarras extras por 10 studs de altura (rotas alternativas)
	crumbleChance: number, -- chance de uma agarra quebrar ao ser segurada
	movingChance: number, -- chance de uma agarra deslizar
	beamEvery: number?, -- vigas atravessando o poço (pontos de descanso); nil = nenhuma
	pipes: number?, -- canos quentes (não agarráveis, machucam)
	pendurados: number?, -- inimigo: anda quando ninguém olha (ver IA_INIMIGOS.md)
	rastejantes: number?, -- inimigo: cego, caça pelo som
	wetChance: number?, -- agarras molhadas (cansam mais rápido; brilham e pingam)
	waterfalls: number?, -- cortinas d'água: empurram para baixo e cansam quem passa por elas
	chains: number?, -- correntes com gancho que balançam (agarra pendular)
	cables: number?, -- cabos verticais de aço: agarráveis em qualquer ponto, mas escorregam com uma mão só
	cabins: number?, -- cabines de elevador que sobem e descem (agarre e seja levado)
	capataz: boolean?, -- o Capataz patrulha esta zona com o holofote (ver IA_INIMIGOS.md)
	swarm: boolean?, -- o Enxame aparece nesta zona (atraído pela lanterna)

	holdMaterial: Enum.Material,
	holdColor: Color3,
	wallMaterial: Enum.Material,
	wallColor: Color3,

	-- Clima (aplicado no cliente)
	ambient: Color3,
	fogColor: Color3,
	fogEnd: number,

	-- Arte (ver ARTE.md)
	holdStyle: string, -- "rock" | "plank" | "plate" | "concrete" | "valve" | "bracket" | "rung": forma das agarras
	tint: Color3, -- gradação de cor da tela nesta zona
	lightColor: Color3, -- cor das luzes de cenário
	accent: Color3, -- cor de destaque (faixas, placas)
}

local Zones: { Zone } = {
	{
		id = "camara",
		title = "A CÂMARA DE PERFURAÇÃO",
		subtitle = "Profundidade máxima. Algo veio daqui.",
		startY = 0,
		endY = 200,
		stepMin = 2.5,
		stepMax = 3.5,
		lateral = 3,
		extraHolds = 4,
		crumbleChance = 0,
		movingChance = 0,
		beamEvery = 70,
		holdMaterial = Enum.Material.Metal,
		holdColor = Color3.fromRGB(120, 84, 60),
		wallMaterial = Enum.Material.Basalt,
		wallColor = Color3.fromRGB(32, 30, 30),
		ambient = Color3.fromRGB(30, 18, 16),
		fogColor = Color3.fromRGB(12, 6, 5),
		fogEnd = 110,
		holdStyle = "rock",
		tint = Color3.fromRGB(255, 228, 220),
		lightColor = Color3.fromRGB(255, 60, 40),
		accent = Color3.fromRGB(150, 40, 30),
	},
	{
		id = "galerias",
		title = "AS GALERIAS",
		subtitle = "Andaimes de madeira. Não confie em tudo que range.",
		startY = 200,
		endY = 500,
		stepMin = 3,
		stepMax = 4.2,
		lateral = 4,
		extraHolds = 3,
		crumbleChance = 0.25,
		movingChance = 0,
		beamEvery = 55,
		rastejantes = 2,
		holdMaterial = Enum.Material.WoodPlanks,
		holdColor = Color3.fromRGB(110, 80, 50),
		wallMaterial = Enum.Material.Slate,
		wallColor = Color3.fromRGB(38, 34, 30),
		ambient = Color3.fromRGB(26, 22, 14),
		fogColor = Color3.fromRGB(10, 8, 5),
		fogEnd = 95,
		holdStyle = "plank",
		tint = Color3.fromRGB(255, 236, 210),
		lightColor = Color3.fromRGB(255, 170, 90),
		accent = Color3.fromRGB(190, 150, 60),
	},
	{
		id = "usina",
		title = "A USINA",
		subtitle = "As máquinas nunca foram desligadas.",
		startY = 500,
		endY = 850,
		stepMin = 3,
		stepMax = 4.5,
		lateral = 4.5,
		extraHolds = 2.5,
		crumbleChance = 0.05,
		movingChance = 0.3,
		beamEvery = 80,
		pipes = 10,
		rastejantes = 3,
		pendurados = 1, -- a "primeira aparição" (ver ROTEIRO, Usina)
		capataz = true,
		holdMaterial = Enum.Material.DiamondPlate,
		holdColor = Color3.fromRGB(140, 140, 130),
		wallMaterial = Enum.Material.CorrodedMetal,
		wallColor = Color3.fromRGB(45, 40, 36),
		ambient = Color3.fromRGB(30, 20, 12),
		fogColor = Color3.fromRGB(16, 9, 4),
		fogEnd = 85,
		holdStyle = "plate",
		tint = Color3.fromRGB(255, 230, 205),
		lightColor = Color3.fromRGB(255, 150, 60),
		accent = Color3.fromRGB(220, 180, 40),
	},
	{
		id = "cisterna",
		title = "A CISTERNA",
		subtitle = "A água que resfriava a usina. Tudo aqui escorrega.",
		startY = 850,
		endY = 1150,
		stepMin = 3,
		stepMax = 4.3,
		lateral = 4,
		extraHolds = 2.5,
		crumbleChance = 0.06,
		movingChance = 0.04,
		wetChance = 0.45,
		waterfalls = 6,
		chains = 6,
		beamEvery = 75,
		rastejantes = 2,
		pendurados = 2,
		holdMaterial = Enum.Material.Concrete,
		holdColor = Color3.fromRGB(88, 104, 100),
		wallMaterial = Enum.Material.Slate,
		wallColor = Color3.fromRGB(26, 36, 34),
		ambient = Color3.fromRGB(10, 22, 22),
		fogColor = Color3.fromRGB(3, 10, 10),
		fogEnd = 75,
		holdStyle = "valve",
		tint = Color3.fromRGB(205, 240, 232),
		lightColor = Color3.fromRGB(120, 230, 210),
		accent = Color3.fromRGB(60, 150, 140),
	},
	{
		id = "alojamentos",
		title = "OS ALOJAMENTOS",
		subtitle = "Eles ainda estão aqui. Não olhe por muito tempo.",
		startY = 1150,
		endY = 1500,
		stepMin = 3.2,
		stepMax = 4.6,
		lateral = 4,
		extraHolds = 1.5,
		crumbleChance = 0.15,
		movingChance = 0.1,
		beamEvery = 90,
		pendurados = 9,
		rastejantes = 1,
		holdMaterial = Enum.Material.Concrete,
		holdColor = Color3.fromRGB(95, 95, 100),
		wallMaterial = Enum.Material.Concrete,
		wallColor = Color3.fromRGB(24, 24, 28),
		ambient = Color3.fromRGB(10, 10, 16),
		fogColor = Color3.fromRGB(2, 2, 5),
		fogEnd = 55,
		holdStyle = "concrete",
		tint = Color3.fromRGB(215, 225, 240),
		lightColor = Color3.fromRGB(200, 225, 255),
		accent = Color3.fromRGB(120, 130, 140),
	},
	{
		id = "elevador",
		title = "O POÇO DO ELEVADOR",
		subtitle = "Os cabos ainda aguentam. Alguns.",
		startY = 1500,
		endY = 1800,
		stepMin = 3.4,
		stepMax = 4.8,
		lateral = 4.5,
		extraHolds = 1.5,
		crumbleChance = 0.12,
		movingChance = 0.08,
		cables = 6,
		cabins = 1,
		beamEvery = 85,
		pendurados = 4,
		rastejantes = 2,
		holdMaterial = Enum.Material.Metal,
		holdColor = Color3.fromRGB(120, 108, 92),
		wallMaterial = Enum.Material.Brick,
		wallColor = Color3.fromRGB(52, 36, 30),
		ambient = Color3.fromRGB(24, 18, 14),
		fogColor = Color3.fromRGB(8, 6, 5),
		fogEnd = 90,
		holdStyle = "bracket",
		tint = Color3.fromRGB(255, 236, 215),
		lightColor = Color3.fromRGB(255, 215, 160),
		accent = Color3.fromRGB(170, 40, 35),
	},
	{
		id = "ventilacao",
		title = "O DUTO DE VENTILAÇÃO",
		subtitle = "Ar frio vem de cima. A saída é logo ali.",
		startY = 1800,
		endY = 2200,
		stepMin = 3.8,
		stepMax = 5.2,
		lateral = 5,
		extraHolds = 1.5,
		crumbleChance = 0.12,
		movingChance = 0.2,
		beamEvery = 100,
		pendurados = 3,
		rastejantes = 2,
		swarm = true,
		holdMaterial = Enum.Material.Metal,
		holdColor = Color3.fromRGB(170, 175, 180),
		wallMaterial = Enum.Material.Metal,
		wallColor = Color3.fromRGB(50, 54, 60),
		ambient = Color3.fromRGB(40, 46, 60),
		fogColor = Color3.fromRGB(30, 36, 48),
		fogEnd = 140,
		holdStyle = "rung",
		tint = Color3.fromRGB(220, 235, 255),
		lightColor = Color3.fromRGB(160, 200, 255),
		accent = Color3.fromRGB(90, 140, 180),
	},
}

local ZoneLookup = {}

function ZoneLookup.list(): { Zone }
	return Zones
end

function ZoneLookup.indexAt(y: number): number
	for i = #Zones, 1, -1 do
		if y >= Zones[i].startY then
			return i
		end
	end
	return 1
end

function ZoneLookup.at(y: number): Zone
	return Zones[ZoneLookup.indexAt(y)]
end

function ZoneLookup.topY(): number
	return Zones[#Zones].endY
end

return ZoneLookup
