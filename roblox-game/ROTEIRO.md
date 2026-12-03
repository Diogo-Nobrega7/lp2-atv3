# POÇO-7: Roteiro

> Terror vertical em primeira pessoa. Você acorda no fundo de um poço de perfuração de 450 metros.
> Algo escuro está subindo. Suas mãos são tudo o que você tem.

---

## 1. Premissa

**Serra Funda (fictícia), interior de Minas Gerais, 1986.** A estatal Companhia Mineradora Serra Funda perfura o **Poço-7**, o buraco mais fundo já feito no país, atrás de um veio de minério "impossível". Para sustentar a obra, construíram dentro do próprio poço uma cidade vertical: galerias, uma usina, alojamentos e um duto de ventilação que vai até a superfície.

Na madrugada de 14 de agosto, a broca furou algo que **não era rocha**. Uma massa escura e viva começou a subir: os operários a chamaram de **o Breu**. O poço foi lacrado por cima. Ninguém voltou.

Você é **o(a) técnico(a) de manutenção do turno da noite**. Estava na Câmara de Perfuração quando tudo aconteceu e acorda horas depois, no escuro, com o rádio chiando. Os elevadores estão mortos. O único caminho é **escalar**.

### Tom
- Terror de atmosfera: escuro, som, escala, cansaço. **Sem sangue, sem gore** (público 13+).
- O medo vem de três lugares: **a queda** (física), **o Breu** (tempo) e **as coisas nas paredes** (o desconhecido). A IA de cada uma está em `IA_INIMIGOS.md`.
- Estética "fita VHS de arquivo da estatal": placas pintadas à mão, lâmpadas de sódio, concreto, ferrugem, fichas datilografadas.

### Pilares de design
1. **Mãos são tudo.** Cada mão é um botão. Agarrar, puxar, se lançar.
2. **O cansaço é o relógio.** A stamina só volta em chão firme. Cada viga e patamar é um alívio.
3. **Algo está subindo.** Parar demais é morrer. O Breu acelera com o tempo e alcança quem fica para trás.
4. **Sempre diferente.** A disposição das agarras muda a cada descida (seed); a história é sempre a mesma.

---

## 2. Personagens

| Personagem | Quem é | Como aparece |
|---|---|---|
| **Você** | Técnico(a) de manutenção, sem nome, sem rosto. Só as mãos (luvas gastas). | Primeira pessoa. |
| **Dona Celina** | Operadora de rádio da superfície, 60 anos, voz calma e maternal. Guia o jogador. | Rádio (texto na tela + voz opcional). |
| **Eng. Aurélio Brandão** | Engenheiro-chefe. Sabia do risco e mandou continuar. | Fichas e gravações espalhadas. |
| **Os Pendurados** | Silhuetas magras e escuras grudadas nas paredes, olhos claros. Eram operários. Só se mexem quando ninguém olha. | Primeira aparição na Usina; dominam os Alojamentos. |
| **Os Rastejantes** | Coisas de quatro patas, cegas, que correm pelas paredes atrás de barulho. Ninguém sabe o que eram. | A partir das Galerias. |
| **O Breu** | Massa escura que sobe pelo poço, com brilho vermelho na superfície. Não tem forma, só fome. | Sempre abaixo de você. |

---

## 3. Estrutura: 5 zonas + epílogo

Alturas aproximadas (1 stud ≈ 0,28 m). Os dados de cada zona ficam em `src/shared/Zones.luau`.

### Zona 1: A Câmara de Perfuração (0–56 m)
**Visual:** basalto preto e úmido, vergalhões enferrujados saindo da rocha, a broca gigante parada no chão de lama. Luz vermelha fraca vindo de baixo.
**Ensina:** agarrar com cada mão, olhar para baixo para puxar, stamina, descansar nas vigas.
**Batidas:**
1. Tela preta. Chiado de rádio. *"...alguém na Câmara? Aqui é a Celina, da superfície. Se você está me ouvindo, não fica parado."*
2. O jogador acorda no chão de lama. A mira acende quando ele olha para um vergalhão.
3. Primeira viga (~20 m): *"Isso. Descansa os braços quando der. Lá em cima não tem muita chance de descansar."*
4. **O Breu desperta** (fim do período de graça): o chão começa a borbulhar, a luz vermelha sobe. *"Ah, meu Deus. Ele está acordando de novo. Sobe. Sobe agora."*

**Ficha 1, "Ordem de serviço 7-114":** *"Prosseguir perfuração além da cota 2.100 conforme determinação da chefia. Ruídos na rocha são normais. — A. Brandão"*

### Zona 2: As Galerias (56–140 m)
**Visual:** andaimes de madeira, lampiões apagados, trilhos de carrinho de mina pendurados no vazio, faixas amarelas.
**Novidade:** **agarras de madeira podre** (mais escuras) que **rangem e caem** pouco depois de agarradas. Ensina a não confiar e a trocar de mão rápido.
**Batidas:**
1. Patamar de entrada com a placa "GALERIAS – NÍVEL 3". Lâmpada acesa: lugar seguro.
2. A primeira agarra que quebra está na rota obrigatória, logo depois do patamar, para ensinar no susto e sem matar.
3. Rádio: *"Os andaimes eram para durar três meses. Faz dois anos. Testa antes de pôr o peso."*
4. Um carrinho de mina despenca do alto e passa raspando (evento de som e partícula).
5. **Primeiro Rastejante.** Um guincho vem de cima depois que uma agarra quebra. Rádio: *"Fica quieto. Eles não enxergam... eles escutam."* Os patamares iluminados são o único lugar onde eles não chegam.

**Ficha 2, "Diário de turno, J. Paiva":** *"Hoje o Tião disse que ouviu alguém chamar o nome dele lá de baixo. Lá de baixo não tem ninguém."*

### Zona 3: A Usina (140–238 m)
**Visual:** chapas de metal, canos de vapor, engrenagens enormes girando, luz alaranjada.
**Novidades:**
- **Agarras móveis** (amareladas) que deslizam de um lado para o outro: obriga a medir o tempo.
- **Canos quentes** (neon laranja): não dá para agarrar e queimam ao toque.
**Batidas:**
1. O ruído das máquinas abafa tudo. O jogador não consegue ouvir o Breu: só vê pelo alerta na tela.
2. Rádio: *"A usina nunca foi desligada. O Brandão não deixou. Disse que o poço precisava de energia... pra quê?"*
3. Meio da zona: as luzes piscam e apagam por 3 segundos (blackout). Quando voltam, uma silhueta está numa parede distante: **primeira aparição de um Pendurado**, que some antes que dê para chegar perto. Prenuncia a zona seguinte.

**Ficha 3, "Relatório técnico RT-31":** *"A substância responde a calor e a luz. Recua diante de ambos. Recomenda-se manter a usina ativa indefinidamente."*

### Zona 4: Os Alojamentos (238–336 m)
**O clímax de terror.** **Visual:** concreto nu, beliches presos às paredes, roupas penduradas, quase nenhuma luz. Neblina fechada (visibilidade baixa).
**Novidade: os Pendurados de verdade.** Silhuetas grudadas nas paredes que **só se mexem quando ninguém está olhando**.
- Olhou: eles congelam. Desviou o olhar: eles rastejam na sua direção e, ao voltar a olhar, já estão te encarando.
- **Encarar um por muito tempo** (~2,5 s) faz ele **gritar** (todo mundo perto perde fôlego) e reaparecer mais acima, no seu caminho.
- Se chegar perto sem ser visto, **agarra**: você solta uma mão.
- A regra, dita pela Celina: *"Olha pra eles, mas não encara. Eles gostam quando a gente encara."* Em co-op, um vigia enquanto o outro sobe.

**Batidas:**
1. Patamar com placa "ALOJAMENTOS – 2º TURNO". A lâmpada do patamar falha.
2. Rádio cortado: *"Eles eram... eram o turno da noite. O seu turno. Sobe sem olhar."*
3. Revelação silenciosa: num beliche, um crachá com **o mesmo cargo do jogador** ("Técnico de Manutenção – Noturno"). Sem nome.
4. Fim da zona: o rádio fica mudo por 20 s. Só se ouve a respiração do jogador.

**Ficha 4, "Fita de Brandão, lado B" (transcrita):** *"Quem é tocado pelo Breu não morre. Fica. Fica preso nas paredes, olhando para cima. Eles querem sair também. Deus me perdoe, eu lacrei a tampa."*

### Zona 5: O Duto de Ventilação (336–448 m)
**Visual:** metal claro, hélices paradas gigantes, **ar frio e luz azulada vindo de cima**. A neblina abre: pela primeira vez dá para ver longe, inclusive o tamanho da queda.
**Novidade:** agarras mais espaçadas. Exige o **impulso** (Espaço): parkour vertical de verdade.
**Batidas:**
1. Rádio de volta, aliviado: *"Estou vendo sua lanterna daqui! Falta pouco!"*
2. Uma hélice volta a girar sozinha por alguns segundos (vento empurra, som metálico).
3. Últimos 30 m: o Breu acelera. Música sobe. As agarras finais são em sequência, sem viga para descansar.
4. **A borda vermelha da boca do poço.** O último puxão.

**Ficha 5, "Bilhete na escotilha":** *"Se você chegou até aqui, não olha para trás. Eles vão pedir. — C."*

### Epílogo: A Superfície
**Visual:** amanhecer cor de cinza, terra seca, a torre de rádio com a luz vermelha piscando, o canteiro de obras abandonado.
**Batidas:**
1. O jogador sai. Silêncio. Vento. A tela clareia.
2. Ele caminha até a torre de rádio. A cabine está vazia e coberta de poeira de anos. O microfone está ligado. Ao lado, uma fita: *"Celina – mensagem automática – repetir"*.
3. **Revelação:** a Celina nunca esteve ali naquela noite. Era uma gravação de 1986, em loop. O jogador escalou guiado por uma voz que **ajudou cada pessoa que tentou subir**, e quase ninguém conseguiu.
4. **Escolha final (co-op e solo):** ao lado da boca do poço há a alavanca da **tampa de lacre**.
   - **Fechar a tampa:** o Breu fica preso. Quem ainda está escalando fica preso também. *Final "O Lacre".*
   - **Deixar aberta:** espera os outros. O Breu também pode sair. *Final "A Espera"* (a próxima descida começa com o céu escurecendo: gancho para a temporada seguinte).
   - Em co-op a escolha é de **quem chegar primeiro**, o que gera tensão real entre os jogadores.

---

## 4. Colecionáveis: Fichas de Turno

15 fichas no total (3 por zona), em lugares fora da rota principal (recompensam explorar arriscando stamina). Ao pegar uma, a ficha aparece datilografada na tela; ler pausa o tempo **só para você** (o Breu continua subindo). Coletar todas desbloqueia o **final verdadeiro**: na torre, uma segunda fita revela onde Brandão está (gancho de sequência).

Temas das 15 fichas:
1. Ordem de serviço 7-114 (a decisão de continuar)
2. Escala do turno da noite (lista de nomes riscados)
3. Diário de J. Paiva: a voz lá de baixo
4. Inventário dos andaimes ("madeira comprometida, não substituir")
5. Carta de um operário para a filha, nunca enviada
6. Aviso: "proibido descer sem autorização da chefia"
7. Relatório técnico RT-31 (calor e luz)
8. Escala de manutenção da usina, sempre com o mesmo turno
9. Recibo de compra de 400 lâmpadas extras
10. Crachá sem nome: "Técnico de Manutenção – Noturno"
11. Bilhete: "não olhe pra eles"
12. Fita de Brandão, lado B
13. Ordem de lacre da tampa, assinada
14. Manual do duto de ventilação (o último trecho sem descanso)
15. Bilhete na escotilha, assinado "C."

---

## 5. Roteiro de rádio (falas da Celina)

Gatilhos por altura/evento. Texto curto, no máximo 2 linhas na tela.

| Gatilho | Fala |
|---|---|
| Início | "...alguém na Câmara? Aqui é a Celina, da superfície. Se você está me ouvindo, não fica parado." |
| Primeira agarra | "Isso. Uma mão de cada vez. Olha pra baixo pra puxar o corpo." |
| Primeira viga | "Descansa os braços quando der." |
| Breu desperta | "Ele está acordando de novo. Sobe. Sobe agora." |
| Stamina baixa (1ª vez) | "Respira. Acha um lugar pra apoiar o pé." |
| Entrada Galerias | "Os andaimes eram pra durar três meses. Testa antes de pôr o peso." |
| Agarra quebra (1ª vez) | "Cuidado com a madeira escura!" |
| Entrada Usina | "A usina nunca foi desligada. O Brandão não deixou." |
| Blackout | "...a luz... aguenta firme..." |
| Entrada Alojamentos | "Eles eram o turno da noite. O seu turno. Sobe sem olhar." |
| Primeiro Pendurado se mexendo | "Eles só andam quando ninguém olha. Olha de relance." |
| Grito de Pendurado (1ª vez) | "Não encara! Eles gostam quando a gente encara." |
| Primeiro Rastejante caçando | "Fica quieto. Eles não enxergam... eles escutam." |
| Maré do Breu (1ª vez) | "Segura firme! Ele está subindo mais rápido!" |
| Entrada Duto | "Estou vendo sua lanterna daqui! Falta pouco!" |
| Breu a menos de 8 m | "Mais rápido! Ele está logo abaixo de você!" |
| Morte (com vidas) | "Eu te vi cair... tenta de novo do patamar." |
| Saída | (silêncio, só vento) |

---

## 6. Multiplayer

- **Co-op de 1 a 6 jogadores** no mesmo poço. O Breu sobe para todos e acelera se todos estiverem muito acima dele.
- Vidas por rodada: renascer no último patamar **só se ele ainda estiver acima do Breu**.
- Quem morre de vez vira espectador do jogador vivo mais alto.
- A agarra que quebra quebra para todos (e volta depois de alguns segundos): gera momentos de "espera, eu ia usar essa!".
- Escolha final da tampa: decidida por quem chega primeiro.

---

## 7. Do roteiro para o código: status

| Elemento | Status |
|---|---|
| Mãos, stamina, impulso, mãos visíveis | ✅ feito (`ClimbController.client.luau`) |
| 5 zonas com clima próprio, geradas por seed | ✅ feito (`Zones.luau`, `LevelGenerator.luau`, `Effects.client.luau`) |
| Patamares (checkpoints) com placa e luz | ✅ feito |
| Vigas de descanso | ✅ feito |
| Agarras que quebram / deslizam, canos quentes | ✅ feito (`Hazards.luau`) |
| O Breu, rodadas, vidas, espectador | ✅ feito (`Threat.luau`, `Main.server.luau`, `HUD.client.luau`) |
| Pendurados com IA (andam quando ninguém olha, grito, agarrão) | ✅ feito (`server/AI/Pendurado.luau`) |
| Rastejantes com IA (caçam pelo som, evitam luz, mordida) | ✅ feito (`server/AI/Rastejante.luau`) |
| Diretor de ritmo + Maré do Breu | ✅ feito (`server/AI/Director.luau`) |
| Eco, Capataz, Gavinhas, Enxame | ⏳ planejados em `IA_INIMIGOS.md` |
| Títulos de zona, altímetro, alerta do Breu | ✅ feito |
| Recorde no DataStore + leaderstats | ✅ feito (`Progress.luau`) |
| Superfície com torre de rádio | ✅ feito (geometria básica) |
| Rádio da Celina (falas por gatilho) | ⏳ próximo |
| Fichas de turno (colecionáveis) | ⏳ próximo |
| Eventos roteirizados (carrinho, blackout, hélice) | ⏳ |
| Cena da torre + escolha da tampa | ⏳ |
| Sons (IDs da Creator Store) | ⏳ campos vazios em `ClimbConfig.Sounds` e no topo de `Effects.client.luau` |
| Arte dos módulos feita à mão no Studio | ⏳ hoje tudo é gerado por código com peças simples |
