--!strict
-- Números das IAs de inimigos e do Diretor. Ver IA_INIMIGOS.md para o design de cada um.

local AIConfig = {
	ThinkRate = 10, -- decisões por segundo (o movimento é suavizado todo frame)
	WakeRange = 110, -- inimigos além disto de todos os jogadores dormem (custo zero)

	-- Sentidos ---------------------------------------------------------------------------------
	Senses = {
		ReportRate = 10, -- relatórios por segundo enviados pelo cliente (olhar + ruído)
		ReportStale = 0.6, -- relatório mais velho que isto = jogador "não está olhando"
		ViewConeDegrees = 38, -- meio-ângulo do cone de visão do jogador
		SightRange = 70, -- máximo; a neblina da zona também limita
		NoiseMemory = 1.2, -- segundos que um ruído fica "no ar"
		NoiseRadius = {
			GrabCalm = 10, -- agarrar com calma
			GrabRushed = 26, -- agarrar logo depois da outra mão (pressa)
			Launch = 38, -- impulso
			Crumble = 45, -- agarra quebrando
			Land = 22, -- queda forte num apoio
		},
	},

	-- Pendurado: anda pelas paredes só quando NINGUÉM está olhando; encarar demais faz ele gritar
	Pendurado = {
		Speed = 7, -- studs/s ao rastejar (antes do Diretor)
		AttackRange = 4.5,
		AttackStamina = 30,
		AttackReleaseHands = 1,
		AttackCooldown = 7,
		StareTime = 2.5, -- encarar continuamente por isto => grito
		StareDecay = 1.5, -- quanto o "encarar" some por segundo quando desvia o olhar
		ScreamStamina = 18,
		ScreamRadius = 30, -- o grito afeta todo mundo perto (e é um ruído enorme)
		RelocateAbove = { 14, 34 }, -- depois de atacar/gritar reaparece acima do alvo (você vai reencontrá-lo)
		AggroRange = 60,
	},

	-- Rastejante: cego, caça pelo som; não entra na luz dos patamares
	Rastejante = {
		WanderSpeed = 3,
		InvestigateSpeed = 9,
		HuntSpeed = 14,
		RetreatSpeed = 11,
		HearingMultiplier = 1, -- escala os raios de ruído
		HuntRange = 12, -- se ouvir um jogador a esta distância, caça direto
		LoseTrackTime = 3.5, -- segundos sem ouvir o alvo para desistir da caçada
		AttackRange = 3.8,
		AttackStamina = 25,
		AttackReleaseHands = 1,
		AttackPush = 30,
		AttackCooldown = 5,
		RetreatTime = 3,
		LightSafeRadius = 16, -- não chega a menos disto de um patamar iluminado
		InvestigateTimeout = 7,
	},

	-- Eco: imita o rádio da Celina para levar o jogador ao erro (sem modelo; ver Story.EcoLines)
	Eco = {
		MinZone = 3, -- só a partir da Usina (o jogador já ouviu bastante a Celina verdadeira)
		IntervalMin = 70,
		IntervalMax = 130,
	},

	-- Capataz: figura enorme num trilho da Usina; o holofote varre o poço
	Capataz = {
		FollowSpeed = 4.5, -- studs/s subindo/descendo o trilho atrás dos jogadores
		SweepSpeed = 0.55, -- rad/s do vai-e-vem do holofote
		SweepAmplitude = math.rad(55),
		BeamHalfAngle = math.rad(11),
		BeamRange = 75,
		ExposeTime = 1, -- segundos no feixe para disparar o alarme
		ExposeDecay = 0.8, -- quanto a exposição cai por segundo fora do feixe
		AlarmCooldown = 25,
		AlarmSurgeDuration = 4,
		AlarmSurgeMultiplier = 2.2,
		AlarmStamina = 10,
	},

	-- Gavinhas: durante a Maré, tentáculos do Breu sobem pelas paredes e "contaminam" agarras
	Gavinhas = {
		Count = 4,
		HeightMin = 12,
		HeightMax = 24,
		GrowTime = 2,
		TaintRadius = 2.2, -- agarras a esta distância da gavinha ficam contaminadas (a mão escorrega)
	},

	-- Enxame: mariposas atraídas pela lanterna (só no cliente, zonas com `swarm`)
	Enxame = {
		GrowTime = 9, -- segundos de lanterna acesa até o enxame cobrir a tela
		DisperseTime = 2.5,
	},

	-- Diretor: controla o ritmo (tensão sobe -> pico -> alívio)
	Director = {
		IntensityDecay = 0.04, -- por segundo
		HitIntensity = 0.35,
		ScreamIntensity = 0.2,
		ThreatNearIntensity = 0.12, -- por segundo com o Breu perto
		PeakThreshold = 0.85,
		PeakDuration = 6,
		RelaxDuration = 22,
		BuildUpRamp = 75, -- segundos de "build-up" até a agressividade máxima
		SpeedMin = 0.7,
		SpeedMax = 1.35,
		RelaxSpeed = 0.35,
		PlayerCountBonus = 0.08, -- +8% de velocidade por jogador extra

		-- Maré do Breu: arrancadas avisadas com antecedência
		SurgeIntervalMin = 50,
		SurgeIntervalMax = 95,
		SurgeWarning = 3,
		SurgeDuration = 5,
		SurgeMultiplier = 2.4,
		SurgeMinClearance = 45, -- só se o jogador mais baixo estiver pelo menos isto acima do Breu
	},
}

return AIConfig
