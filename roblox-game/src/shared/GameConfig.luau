--!strict
-- Ajustes de rodada, ameaça e progressão.

local GameConfig = {
	ShaftWidth = 40, -- largura interna do poço (studs)
	MetersPerStud = 0.28, -- só para exibição

	IntermissionTime = 8, -- segundos entre rodadas
	GracePeriod = 15, -- segundos antes do Breu começar a subir
	RoundEndDelay = 6,
	LivesPerRound = 2, -- quantas vezes dá para voltar ao último patamar
	RespawnDelay = 3,
	CheckpointSafetyMargin = 25, -- só renasce no patamar se ele estiver isto acima do Breu

	Threat = {
		StartY = -15,
		BaseSpeed = 1.6, -- studs/s no começo
		MaxSpeed = 6.5,
		Acceleration = 0.012, -- studs/s ganhos por segundo
		CatchUpDistance = 70, -- se ficar mais longe que isto do jogador mais baixo...
		CatchUpMultiplier = 3, -- ...sobe esta vez mais rápido
		DangerDistance = 30, -- abaixo disto o cliente mostra os efeitos de perigo
	},

	PipeDamage = 15,
	CrumbleDelay = 0.8, -- segundos entre agarrar e a agarra cair
	CrumbleRespawn = 10, -- segundos para a agarra voltar
	MovingHoldTravel = 4, -- studs que a agarra móvel desliza
	MovingHoldPeriod = 2.5, -- segundos para ir de um lado ao outro

	DataStoreName = "PocoSete_Recordes_v1",

	-- Descida do dia: o poço muda uma vez por dia (UTC) e é igual para todos os servidores.
	-- Dá para comparar tempos, compartilhar ("Poço do dia #12: 6:41") e treinar a mesma rota. false = poço novo a cada rodada.
	DailyLayout = true,
	FastEscapeSeconds = 480, -- conquista "Subida de emergência"
}

return GameConfig
