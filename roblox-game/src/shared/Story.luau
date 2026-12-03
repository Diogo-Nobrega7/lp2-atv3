--!strict
-- Todo o texto narrativo do jogo: falas do rádio, fichas de turno, falas do Eco e finais.
-- Ver ROTEIRO.md para o contexto. Mudar texto aqui não mexe em nenhuma lógica.
--
-- Regra do rádio: toda fala VERDADEIRA da Celina termina com "Câmbio." O Eco (a coisa que imita o rádio)
-- nunca diz câmbio. A ficha 6 ensina isso ao jogador.

local Story = {}

Story.RadioName = "CELINA · SUPERFÍCIE"

-- Falas da Celina por gatilho. Cada gatilho toca uma vez por rodada (exceto os marcados em Repeatable).
Story.Radio = {
	inicio = "...alguém na Câmara? Aqui é a Celina, da superfície. Se está me ouvindo, não fica parado. Câmbio.",
	primeira_agarra = "Isso. Uma mão de cada vez. Olha pra baixo pra puxar o corpo. Câmbio.",
	primeira_viga = "Descansa os braços quando der. Lá em cima quase não tem onde. Câmbio.",
	breu_desperta = "Ele está acordando de novo. Sobe. Sobe agora! Câmbio.",
	stamina_baixa = "Respira. Segura com as duas mãos e fica parado um instante. Câmbio.",
	patamar = "Viu a luz amarela? Ali é seguro. Se cair, você volta pra lá. Câmbio.",

	zona_galerias = "Os andaimes eram pra durar três meses. Faz dois anos. Testa antes de pôr o peso. Câmbio.",
	impulso = "Segura o Espaço pra juntar força antes de pular. Câmbio.",
	agarra_quebra = "Cuidado com a madeira escura! Câmbio.",
	rastejante = "Fica quieto. Eles não enxergam... eles escutam. Câmbio.",

	zona_usina = "A usina nunca foi desligada. O Brandão não deixou. Câmbio.",
	agarra_movel = "O amarelo se mexe. Espera ele vir até você. Câmbio.",
	capataz = "Aquela luz lá em cima... não deixa ela te achar. Espera passar. Câmbio.",
	blackout = "...a luz... a usina tá... aguenta firme... câmbio.",

	zona_cisterna = "A água da usina vinha daí. Tentaram afogar ele uma vez. Não deu certo. Câmbio.",
	agarra_molhada = "Pedra molhada cansa a mão. Não fica muito tempo nela. Câmbio.",
	cachoeira = "Sai de baixo da água! Ela te puxa pra baixo! Câmbio.",
	corrente = "As correntes balançam. Solta lá no alto do balanço e pula. Câmbio.",

	zona_alojamentos = "Eles eram o turno da noite. O seu turno. Sobe sem olhar. Câmbio.",
	pendurado_move = "Eles só andam quando ninguém olha. Olha de relance. Câmbio.",
	grito = "Não encara! Eles gostam quando a gente encara. Câmbio.",
	cracha = "...esse crachá... não. Não pensa nisso agora. Sobe. Câmbio.",
	silencio_fim = "...está aí? Perdi você por um tempo. Continua subindo. Câmbio.",

	zona_elevador = "O elevador ficou no automático desde aquela noite. Sobe e desce sozinho, esperando alguém. Câmbio.",
	cabo = "Cabo de aço com uma mão só escorrega. Usa as duas. Câmbio.",
	cabine = "Segura firme na grade! Deixa ela te levar. Câmbio.",
	cabine_cai = "O segundo carro! Sai da frente! Câmbio.",
	eco_depois = "Se não termina com câmbio... não fui eu. Não escuta. Câmbio.",

	zona_ventilacao = "Estou vendo sua lanterna daqui! Falta pouco! Câmbio.",
	enxame = "As mariposas vão atrás da luz. Apaga a lanterna com F! Câmbio.",
	helice = "A hélice voltou a girar! Segura firme! Câmbio.",
	reta_final = "Daqui pra cima não tem onde parar. Vai de uma vez. Câmbio.",

	mare = "Segura firme! Ele está subindo mais rápido! Câmbio.",
	gavinha = "Não segura no que está preto! Aquilo é dele! Câmbio.",
	sirene = "A sirene! Ele te viu! Sobe, sobe! Câmbio.",
	breu_perto = "Mais rápido! Ele está logo abaixo de você! Câmbio.",
	morte = "Eu te vi cair... tenta de novo do patamar. Câmbio.",
}

-- Gatilhos que podem tocar mais de uma vez (com intervalo mínimo em segundos)
Story.Repeatable = {
	breu_perto = 45,
	morte = 0,
	mare = 120,
}

-- O Eco: imita a Celina para levar o jogador ao perigo. Nunca diz "câmbio".
Story.EcoLines = {
	"Vai pela esquerda, as agarras de lá estão firmes.",
	"Pode descansar um pouco. Ele parou de subir.",
	"Olha pra eles. Olha bem. Eles só querem ajuda.",
	"Desce um pouquinho, tem um patamar logo abaixo de você.",
	"Fica embaixo da água, ela é fria, vai te fazer bem.",
	"Solta a mão. Pode soltar. Eu te pego.",
	"Espera os outros. Não sobe sozinho.",
	"Não precisa ter pressa. Ninguém está esperando lá em cima.",
}

-- Fichas de turno: 3 por zona (zona 1 = fichas 1..3, zona 2 = 4..6, ...). Id = (zona - 1) * 3 + slot.
export type Ficha = { title: string, body: string }

Story.Fichas = {
	-- 1. Câmara de Perfuração
	{
		title = "Ordem de serviço 7-114",
		body = "Prosseguir a perfuração além da cota 2.100, conforme determinação da chefia.\n\nRuídos na rocha são normais. Não interromper o turno.\n\n— A. Brandão, Eng.-Chefe",
	},
	{
		title = "Escala do turno da noite",
		body = "PAIVA, J. ............ broca\nSOUZA, T. (Tião) ..... broca\nALMEIDA, R. .......... (riscado)\nNUNES, C. ............ (riscado)\nMANUTENÇÃO ........... \n\nO último nome foi apagado com tanta força que o papel rasgou.",
	},
	{
		title = "Leitura do sismógrafo, 13/08",
		body = "02:10 — tremor leve.\n02:40 — tremor leve.\n03:00 — tremor sem origem definida.\n03:05 — a agulha sobe e desce devagar, como se respirasse.\n03:11 — ",
	},
	-- 2. Galerias
	{
		title = "Diário de turno, J. Paiva",
		body = "Hoje o Tião disse que ouviu alguém chamar o nome dele lá de baixo.\n\nLá de baixo não tem ninguém.\n\nAmanhã eu peço transferência.",
	},
	{
		title = "Inventário dos andaimes",
		body = "Madeira comprometida nos níveis 3, 4 e 5. Cupim e umidade.\n\nParecer da chefia: NÃO SUBSTITUIR. Economizar até alcançar o veio.",
	},
	{
		title = "Protocolo de rádio da superfície",
		body = "Toda transmissão da superfície termina com a palavra CÂMBIO.\n\nSe ouvir uma transmissão sem câmbio, ela não é nossa. Não responda. Não obedeça.\n\n— C. Duarte, operadora de rádio",
	},
	-- 3. Usina
	{
		title = "Relatório técnico RT-31",
		body = "A substância responde a calor e a luz. Recua diante de ambos.\n\nRecomenda-se manter a usina ativa indefinidamente.\n\nObs.: ela aprende. Não repetir o mesmo procedimento duas vezes.",
	},
	{
		title = "Escala de manutenção da usina",
		body = "Seg: Técnico de Manutenção – Noturno\nTer: Técnico de Manutenção – Noturno\nQua: Técnico de Manutenção – Noturno\n...\n\nA escala continua, a mesma linha, por semanas depois do dia 14.",
	},
	{
		title = "Recibo: 400 lâmpadas extras",
		body = "Compra urgente autorizada por A. Brandão.\n\nMotivo declarado: \"manter tudo aceso, sempre\".\n\nAlguém escreveu embaixo, a lápis: não vai bastar.",
	},
	-- 4. Cisterna
	{
		title = "Ordem de alagamento",
		body = "Abrir as comportas da cisterna sobre a Câmara às 04:00.\n\nSe a água não segurar, nada segura.\n\n— A. B.",
	},
	{
		title = "Bilhete molhado",
		body = "a água ficou preta.\n\nquem entrou pra fechar a comporta não saiu. a gente ainda ouve ele batendo no cano.\n\ntrês batidas. sempre três.",
	},
	{
		title = "Carta para a filha (nunca enviada)",
		body = "Lúcia,\n\no pai volta no Natal. Aqui embaixo é quente e a água canta nos canos a noite inteira.\n\nNão conta pra sua mãe que eu tenho medo.",
	},
	-- 5. Alojamentos
	{
		title = "Crachá sem nome",
		body = "COMPANHIA MINERADORA SERRA FUNDA\nTécnico de Manutenção – Noturno\n\nFoto: arrancada.\nValidade: 14/08/1986.\n\nO cargo é o seu.",
	},
	{
		title = "Bilhete: não olhe",
		body = "não olha pra eles.\n\neles reconhecem a gente pelo olhar. o Tião olhou.\n\no Tião agora fica lá na parede, olhando pra cima.",
	},
	{
		title = "Fita de Brandão, lado B (transcrita)",
		body = "\"Quem é tocado pelo Breu não morre. Fica.\n\nFica preso nas paredes, olhando pra cima. Eles querem sair também.\n\nDeus me perdoe. Eu vou lacrar a tampa.\"",
	},
	-- 6. Poço do Elevador
	{
		title = "Diário de bordo do elevador",
		body = "14/08 — 03:40 — última subida tripulada.\nPassageiros: 1 (A. Brandão).\nCarga: 6 caixas de amostras.\n\n03:52 — cabo do 2º carro cortado na subida, por ordem do passageiro.\n\nO carro 1 segue no automático.",
	},
	{
		title = "Aviso: proibido descer",
		body = "PROIBIDO DESCER SEM AUTORIZAÇÃO DA CHEFIA.\n\nQuem descer, desce sozinho.\nQuem subir, sobe sozinho.",
	},
	{
		title = "Ordem de lacre da tampa",
		body = "Lacrar a boca do Poço-7 às 05:00, independentemente do número de pessoas abaixo.\n\nAssinado: A. Brandão.\nTestemunha: C. Duarte.\n\nA assinatura da testemunha está borrada, como se tivesse molhado.",
	},
	-- 7. Duto de Ventilação
	{
		title = "Manual do duto, seção final",
		body = "O último trecho não tem patamar. Foi projetado para ser subido de uma vez só.\n\nNinguém nunca testou.",
	},
	{
		title = "Gravação transcrita, rádio da superfície",
		body = "C. DUARTE: Eu vou deixar a fita rodando. Enquanto ela rodar, alguém lá embaixo vai ouvir a minha voz.\n\nPelo menos isso eu posso fazer.\n\nCâmbio.",
	},
	{
		title = "Bilhete na escotilha",
		body = "Se você chegou até aqui, não olha pra trás.\n\nEles vão pedir.\n\n— C.",
	},
}

Story.FichaCount = #Story.Fichas

-- Cena da torre (epílogo) e finais ---------------------------------------------------------------------
Story.Tower = {
	prompt = "Ouvir a fita",
	lines = {
		"A cabine do rádio está vazia. Poeira de anos sobre tudo.",
		"O microfone está ligado. Ao lado, uma fita gira sozinha.",
		"Na etiqueta: \"CELINA – MENSAGEM AUTOMÁTICA – REPETIR\".",
		"...alguém na Câmara? Aqui é a Celina, da superfície...",
		"Ela nunca esteve aqui. Era a gravação. Desde 1986.",
	},
}

Story.LidPrompt = {
	close = "Fechar a tampa",
	wait = "Deixar aberta",
}

export type Ending = { title: string, lines: { string } }

Story.Endings = {
	lacre = {
		title = "FINAL: O LACRE",
		lines = {
			"Você empurra a alavanca. A tampa desce com um gemido de metal.",
			"Lá embaixo, alguém bate na chapa.",
			"Três batidas. Depois, nada.",
			"Serra Funda, 1986 – ?",
		},
	},
	espera = {
		title = "FINAL: A ESPERA",
		lines = {
			"Você se senta na borda e espera pelos outros.",
			"Ao meio-dia, o céu escurece.",
			"Algo sobe pelo poço, devagar. Chama você pelo nome.",
			"Com a sua voz.",
		},
	},
	verdadeiro = {
		title = "FINAL VERDADEIRO: A SEGUNDA FITA",
		lines = {
			"Atrás do rádio, uma segunda fita. Sem etiqueta.",
			"\"Se você leu tudo, então sabe. O Brandão não morreu.\"",
			"\"Ele levou as amostras. Abriram o Poço-8, em outro estado.\"",
			"\"Alguém precisa descer lá também. Câmbio.\"",
		},
	},
}

return Story
