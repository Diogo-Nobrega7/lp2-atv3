--!strict
-- Ajustes do sistema de escalada. Mexa aqui para mudar o "feel" sem tocar na lógica.

local ClimbConfig = {
	Reach = 7, -- distância máxima (studs) da câmera até a superfície que dá para agarrar
	MinGripDistance = 2, -- distância mínima mantida entre câmera e ponto agarrado
	PullResponsiveness = 35, -- quão rápido o corpo segue a mão (AlignPosition.Responsiveness)
	PullMaxForce = 60000,

	StaminaMax = 100,
	StaminaDrainPerHand = 9, -- por segundo, por mão agarrada
	StaminaDrainTwoHandsMultiplier = 0.6, -- segurar com as duas mãos cansa menos por mão
	StaminaRegenGround = 40, -- por segundo, com os pés no chão
	StaminaRegenDelay = 0.6, -- segundos no chão antes de recuperar
	StaminaLowThreshold = 0.3, -- fração em que começam respiração/tremor

	LaunchSpeed = 38, -- impulso ao pular soltando a parede
	LaunchUpBias = 0.35,
	LaunchCooldown = 0.35,
	LaunchStaminaCost = 12,

	ScareStaminaHit = 25, -- fôlego perdido no susto de um Pendurado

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
	},
}

return ClimbConfig
