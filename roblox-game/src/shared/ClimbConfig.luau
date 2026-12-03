--!strict
-- Ajustes do sistema de escalada. Mexa aqui para mudar o "feel" sem tocar na lógica.

local ClimbConfig = {
	Reach = 7, -- distância máxima (studs) da câmera até a superfície que dá para agarrar
	PullResponsiveness = 35, -- quão rápido o corpo segue a mão (AlignPosition.Responsiveness)
	PullMaxForce = 60000,

	StaminaMax = 100,
	StaminaDrainPerHand = 9, -- por segundo, por mão agarrada
	StaminaDrainTwoHandsMultiplier = 0.6, -- segurar com as duas mãos cansa menos por mão
	StaminaRegenGround = 40, -- por segundo, com os pés no chão
	StaminaRegenDelay = 0.6, -- segundos no chão antes de recuperar

	LaunchSpeed = 38, -- impulso ao pular soltando a parede
	LaunchCooldown = 0.35,

	-- Partes com esta tag NÃO podem ser agarradas (ex.: superfícies escorregadias)
	NoGripTag = "NoGrip",
}

return ClimbConfig
