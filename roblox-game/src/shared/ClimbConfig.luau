--!strict
-- Ajustes do sistema de escalada. Mexa aqui para mudar o "feel" sem tocar na lógica.
-- Valores em studs e segundos. Gravidade do mundo: default.project.json (196.2 = padrão do Roblox).

local ClimbConfig = {
	-- Alcance e agarre ---------------------------------------------------------------------------
	Reach = 7, -- distância máxima (studs) da câmera até a superfície que dá para agarrar
	GrabAssistRadius = 0.7, -- se o raio central errar, uma esfera deste raio tenta de novo (perdoa a mira)
	MinGripDistance = 2, -- distância mínima mantida entre câmera e ponto agarrado
	ReachTime = 0.09, -- tempo da mão "voar" até o ponto; o puxão entra gradualmente nesse intervalo
	-- Segurar o botão com a mão solta = tentar agarrar a cada quadro (pega a agarra no meio da queda)
	CatchFallSpeed = 35, -- acima desta velocidade de queda, agarrar custa stamina extra (o tranco)
	CatchStaminaPerSpeed = 0.35, -- stamina por stud/s acima de CatchFallSpeed

	-- Puxão (o corpo segue as mãos como uma mola) ---------------------------------------------------
	TwoHandResponsiveness = 30, -- firme com as duas mãos
	OneHandResponsiveness = 14, -- com uma mão o corpo balança e pende
	OneHandSag = 0.8, -- quanto o corpo "cai" abaixo do alvo pendurado por uma mão
	PullMaxSpeed = 30, -- velocidade máxima do puxão (evita teleporte ao virar a câmera rápido)
	PullMaxForce = 60000,
	ReleaseFling = 1.15, -- ao soltar subindo, o embalo é multiplicado por isto (encadear agarras)
	ReleaseFlingMax = 34, -- teto do embalo vertical ao soltar

	-- Subir em patamares ---------------------------------------------------------------------------
	MantleMinSize = 2.5, -- a superfície de cima precisa ter pelo menos isto de largura (agarras não contam)
	MantleEdge = 0.8, -- quão perto do topo a mão precisa estar
	MantleClearance = 0.4, -- a cabeça precisa passar disto acima da borda
	MantleUpSpeed = 22,
	MantleForwardSpeed = 13,

	-- Stamina -----------------------------------------------------------------------------------
	StaminaMax = 100,
	StaminaDrainPerHand = 9, -- por segundo, por mão agarrada
	StaminaDrainTwoHandsMultiplier = 0.6, -- segurar com as duas mãos cansa menos por mão
	RestDrainMultiplier = 0.35, -- duas mãos e corpo parado = descanso (cansa bem menos)
	RestSpeed = 2.5, -- abaixo desta velocidade o corpo conta como parado
	StaminaRegenGround = 40, -- por segundo, com os pés no chão
	StaminaRegenDelay = 0.6, -- segundos no chão antes de recuperar
	StaminaLowThreshold = 0.3, -- fração em que começam respiração/tremor
	SlipThreshold = 0.15, -- abaixo desta fração a mão começa a escorregar
	SlipSpeed = 1.6, -- studs/s de escorregão com stamina perto de zero
	ExhaustedLockout = 0.8, -- segundos sem conseguir agarrar depois de esgotar

	-- Superfícies especiais ----------------------------------------------------------------------
	WetDrainMultiplier = 1.7, -- agarra molhada (Cisterna) cansa mais
	CableDrainMultiplier = 1.25, -- cabo de aço (Poço do Elevador)
	CableSlideSpeed = 2.6, -- com uma mão só no cabo, escorrega para baixo (studs/s)
	WaterfallDrain = 12, -- stamina/s extra embaixo de uma cortina d'água
	GustDrainMultiplier = 1.6, -- rajada da hélice (evento do Duto)
	WaterfallPush = 30, -- velocidade para baixo empurrada pela água (studs/s²) quando solto

	-- Impulso (Espaço segurando a parede; segure para carregar) -----------------------------------
	LaunchMinSpeed = 24, -- toque rápido
	LaunchMaxSpeed = 46, -- carregado ao máximo
	LaunchChargeTime = 0.5,
	LaunchUpBias = 0.35,
	LaunchCooldown = 0.35,
	LaunchMinStamina = 7,
	LaunchMaxStamina = 16,
	LaunchGrace = 0.15, -- ainda dá para impulsionar logo depois de soltar (perdão de tempo)

	-- Queda ----------------------------------------------------------------------------------------
	TerminalFallSpeed = 115,
	ImpactMinSpeed = 40, -- quedas mais rápidas que isto sacodem a câmera e fazem barulho

	HandLerpSpeed = 22, -- suavização das mãos na tela (maior = mais rápido)

	-- Partes com esta tag NÃO podem ser agarradas (ex.: superfícies escorregadias)
	NoGripTag = "NoGrip",

	-- IDs de som ("rbxassetid://..."). Vazio = sem som. Escolha na Toolbox/Creator Store e cole aqui.
	Sounds = {
		Grab = "",
		Release = "",
		Launch = "",
		Crumble = "",
		Breath = "", -- loop; volume sobe quando a stamina está baixa
		Land = "",
		Slip = "",
	},
}

return ClimbConfig
