--!strict
-- Conquistas (salvas no perfil) e luvas que elas desbloqueiam.
-- Cada conquista pode virar uma insígnia (Badge) do Roblox: crie a insígnia no Creator Hub e cole o número em
-- `badge`. Com 0, a conquista funciona igual (luvas, cartão de resultado), só não dá insígnia.
-- Insígnias aparecem no perfil do jogador e na página do jogo: é propaganda de graça (ver VIRAL.md).

local Conquistas = {}

export type Conquista = { id: string, nome: string, desc: string, badge: number }

Conquistas.list = {
	{ id = "primeira_descida", nome = "Primeiro turno", desc = "Termine uma descida, de qualquer jeito.", badge = 0 },
	{ id = "usina", nome = "Casa de máquinas", desc = "Chegue à Usina.", badge = 0 },
	{ id = "alojamentos", nome = "Turno da noite", desc = "Chegue aos Alojamentos.", badge = 0 },
	{ id = "superficie", nome = "Ar fresco", desc = "Saia do Poço-7.", badge = 0 },
	{ id = "sem_cair", nome = "Mão firme", desc = "Saia sem perder nenhuma vida.", badge = 0 },
	{ id = "sozinho", nome = "Ninguém te esperava", desc = "Saia jogando sozinho no servidor.", badge = 0 },
	{ id = "rapido", nome = "Subida de emergência", desc = "Saia em menos de 8 minutos.", badge = 0 },
	{ id = "mao_amiga", nome = "Mão amiga", desc = "Um amigo agarrou a sua mão estendida.", badge = 0 },
	{ id = "resgate", nome = "Ninguém fica para trás", desc = "Resgate um amigo num patamar.", badge = 0 },
	{ id = "lacre", nome = "O Lacre", desc = "Feche a tampa.", badge = 0 },
	{ id = "espera", nome = "A Espera", desc = "Deixe a tampa aberta.", badge = 0 },
	{ id = "verdadeiro", nome = "A segunda fita", desc = "Veja o final verdadeiro.", badge = 0 },
	{ id = "arquivista", nome = "Arquivista", desc = "Leia as 21 fichas de turno.", badge = 0 },
	{ id = "sequencia_3", nome = "Três noites", desc = "Desça em 3 dias seguidos.", badge = 0 },
	{ id = "sequencia_7", nome = "Uma semana no poço", desc = "Desça em 7 dias seguidos.", badge = 0 },
} :: { Conquista }

local byId: { [string]: Conquista } = {}
for _, c in Conquistas.list do
	byId[c.id] = c
end

function Conquistas.get(id: string): Conquista?
	return byId[id]
end

-- Luvas (só cosmético: cor da manga, faixa e luva nas mãos em primeira pessoa e na "mão amiga")
export type Luva = {
	id: string,
	nome: string,
	requer: string?, -- id da conquista; nil = sempre liberada
	sleeve: Color3,
	stripe: Color3,
	glove: Color3,
}

Conquistas.luvas = {
	{
		id = "padrao",
		nome = "Uniforme",
		requer = nil,
		sleeve = Color3.fromRGB(214, 104, 28),
		stripe = Color3.fromRGB(215, 215, 205),
		glove = Color3.fromRGB(58, 52, 46),
	},
	{
		id = "noturno",
		nome = "Turno da noite",
		requer = "primeira_descida",
		sleeve = Color3.fromRGB(38, 52, 88),
		stripe = Color3.fromRGB(215, 215, 205),
		glove = Color3.fromRGB(30, 30, 34),
	},
	{
		id = "maquinas",
		nome = "Casa de máquinas",
		requer = "usina",
		sleeve = Color3.fromRGB(210, 170, 40),
		stripe = Color3.fromRGB(25, 22, 20),
		glove = Color3.fromRGB(70, 60, 50),
	},
	{
		id = "alojamento",
		nome = "Alojamento",
		requer = "alojamentos",
		sleeve = Color3.fromRGB(96, 110, 80),
		stripe = Color3.fromRGB(180, 175, 150),
		glove = Color3.fromRGB(60, 56, 46),
	},
	{
		id = "sobrevivente",
		nome = "Sobrevivente",
		requer = "superficie",
		sleeve = Color3.fromRGB(225, 222, 210),
		stripe = Color3.fromRGB(214, 104, 28),
		glove = Color3.fromRGB(90, 80, 70),
	},
	{
		id = "firme",
		nome = "Mão firme",
		requer = "sem_cair",
		sleeve = Color3.fromRGB(150, 118, 46),
		stripe = Color3.fromRGB(255, 220, 140),
		glove = Color3.fromRGB(46, 38, 30),
	},
	{
		id = "amigo",
		nome = "Mão amiga",
		requer = "mao_amiga",
		sleeve = Color3.fromRGB(235, 130, 60),
		stripe = Color3.fromRGB(255, 240, 220),
		glove = Color3.fromRGB(150, 70, 50),
	},
	{
		id = "lacre",
		nome = "Ferrugem do lacre",
		requer = "lacre",
		sleeve = Color3.fromRGB(120, 50, 36),
		stripe = Color3.fromRGB(200, 160, 40),
		glove = Color3.fromRGB(50, 36, 30),
	},
	{
		id = "espera",
		nome = "Céu escurecendo",
		requer = "espera",
		sleeve = Color3.fromRGB(70, 80, 100),
		stripe = Color3.fromRGB(160, 170, 190),
		glove = Color3.fromRGB(36, 38, 46),
	},
	{
		id = "arquivo",
		nome = "Arquivista",
		requer = "arquivista",
		sleeve = Color3.fromRGB(110, 78, 50),
		stripe = Color3.fromRGB(230, 220, 190),
		glove = Color3.fromRGB(80, 56, 36),
	},
	{
		id = "segunda_fita",
		nome = "Segunda fita",
		requer = "verdadeiro",
		sleeve = Color3.fromRGB(18, 16, 18),
		stripe = Color3.fromRGB(200, 240, 230),
		glove = Color3.fromRGB(14, 12, 14),
	},
	{
		id = "veterano",
		nome = "Veterano",
		requer = "sequencia_7",
		sleeve = Color3.fromRGB(80, 46, 96),
		stripe = Color3.fromRGB(220, 200, 240),
		glove = Color3.fromRGB(40, 30, 46),
	},
} :: { Luva }

function Conquistas.luva(id: string?): Luva
	for _, l in Conquistas.luvas do
		if l.id == id then
			return l
		end
	end
	return Conquistas.luvas[1]
end

-- "a,b,c" (atributo replicado) -> conjunto
function Conquistas.parse(text: any): { [string]: boolean }
	local set = {}
	if typeof(text) == "string" then
		for id in string.gmatch(text, "[^,]+") do
			set[id] = true
		end
	end
	return set
end

-- Descida do dia: o mesmo poço para todo mundo, o dia inteiro (dias contados em UTC)
Conquistas.LAUNCH_DAY = 20788 -- 01/12/2026
function Conquistas.today(): number
	return math.floor(os.time() / 86400)
end

return Conquistas
