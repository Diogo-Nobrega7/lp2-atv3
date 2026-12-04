--!strict
-- Efeito de máquina de escrever compatível com a tradução automática do Roblox.
-- O texto INTEIRO vai para `Text` de uma vez (assim o Roblox reconhece e traduz a frase) e só a quantidade
-- de letras visíveis (`MaxVisibleGraphemes`) cresce. Nunca monte o texto letra por letra: isso quebra a tradução.

local Typewriter = {}

-- Mostra `text` em `label` aos poucos. `alive()` retorna false para interromper (nova fala, nova rodada...).
-- Retorna o número de letras mostradas (para calcular quanto tempo deixar na tela).
function Typewriter.play(label: TextLabel, text: string, delay: number, alive: () -> boolean): number
	label.MaxVisibleGraphemes = 0
	label.Text = text
	task.wait() -- deixa a tradução ser aplicada
	local shown = label.LocalizedText
	if shown == nil or shown == "" then
		shown = text
	end
	local len = utf8.len(shown) or #shown
	for c = 1, len do
		if not alive() then
			break
		end
		label.MaxVisibleGraphemes = c
		task.wait(delay)
	end
	label.MaxVisibleGraphemes = -1
	return len
end

return Typewriter
