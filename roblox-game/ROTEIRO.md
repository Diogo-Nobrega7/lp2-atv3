# POÇO-7: Roteiro

> Terror vertical em primeira pessoa. Você acorda no fundo de um poço de perfuração de 616 metros.
> Algo escuro está subindo. Suas mãos são tudo o que você tem.

---

## 1. Premissa

**Serra Funda (fictícia), interior de Minas Gerais, 1986.** A estatal Companhia Mineradora Serra Funda perfura o **Poço-7**, o buraco mais fundo já feito no país, atrás de um veio de minério "impossível". Para sustentar a obra, construíram dentro do próprio poço uma cidade vertical: galerias, uma usina, uma cisterna, alojamentos, um poço de elevador e um duto de ventilação que vai até a superfície.

Na madrugada de 14 de agosto, a broca furou algo que **não era rocha**. Uma massa escura e viva começou a subir: os operários a chamaram de **o Breu**. O poço foi lacrado por cima. Ninguém voltou.

Você é **o(a) técnico(a) de manutenção do turno da noite**. Estava na Câmara de Perfuração quando tudo aconteceu e acorda horas depois, no escuro, com o rádio chiando. O elevador sobe e desce sozinho, vazio. O único caminho é **escalar**.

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
| **Você** | Técnico(a) de manutenção do turno da noite, sem nome, sem rosto. Só as mãos (luvas gastas). | Primeira pessoa. |
| **Dona Celina (C. Duarte)** | Operadora de rádio da superfície, voz calma e maternal. Toda fala dela termina com **"Câmbio."** | Caixa de rádio na tela. No fim, descobre-se que é uma fita de 1986 em loop. |
| **Eng. Aurélio Brandão** | Engenheiro-chefe. Sabia do risco, mandou continuar, cortou o cabo do segundo elevador e fugiu com as amostras. | Fichas, fita do lado B, diário do elevador. |
| **Os Pendurados** | Silhuetas magras grudadas nas paredes, olhos claros. Eram operários. Só se mexem quando ninguém olha. | Aparição na Usina; dominam os Alojamentos. |
| **Os Rastejantes** | Coisas de quatro patas, cegas, que correm pelas paredes atrás de barulho. | A partir das Galerias. |
| **O Capataz** | Figura enorme num trilho da Usina, com um holofote no lugar do peito. Era o encarregado do turno. | Usina. |
| **O Eco** | Algo que aprendeu a imitar a voz do rádio. Dá conselhos errados. **Nunca diz "câmbio".** | Rádio, da Usina em diante. |
| **O Breu** | Massa escura que sobe pelo poço, com brilho vermelho na superfície. Na Maré, solta **gavinhas** pretas que sujam as agarras. | Sempre abaixo de você. |

---

## 3. Estrutura: 7 zonas + epílogo (616 m)

Alturas aproximadas (1 stud ≈ 0,28 m; 2200 studs no total). Os dados de cada zona ficam em `src/shared/Zones.luau`; o texto, em `src/shared/Story.luau`. Cada zona tem 3 fichas fora da rota e um evento roteirizado (`src/server/Events.luau`).

### Zona 1: A Câmara de Perfuração (0–56 m)
**Visual:** basalto preto e úmido, vergalhões enferrujados saindo da rocha, a broca gigante parada no chão de lama. Luz vermelha fraca vindo de baixo.
**Ensina:** agarrar com cada mão, olhar para baixo para puxar, stamina, descansar nas vigas.
**Batidas:**
1. Tela preta. Chiado de rádio. *"...alguém na Câmara? Aqui é a Celina, da superfície. Se você está me ouvindo, não fica parado."*
2. O jogador acorda no chão de lama. A mira acende quando ele olha para um vergalhão.
3. Primeira viga (~20 m): *"Isso. Descansa os braços quando der. Lá em cima não tem muita chance de descansar."*
4. **O Breu desperta** (fim do período de graça): o chão começa a borbulhar, a luz vermelha sobe. *"Ah, meu Deus. Ele está acordando de novo. Sobe. Sobe agora."*

**Fichas:** 1 Ordem de serviço 7-114 · 2 Escala do turno da noite · 3 Leitura do sismógrafo, 13/08

### Zona 2: As Galerias (56–140 m)
**Visual:** andaimes de madeira, lampiões apagados, trilhos de carrinho de mina pendurados no vazio, faixas amarelas.
**Novidade:** **agarras de madeira podre** (mais escuras) que **rangem e caem** pouco depois de agarradas. Ensina a não confiar e a trocar de mão rápido.
**Batidas:**
1. Patamar de entrada com a placa "GALERIAS – NÍVEL 3". Lâmpada acesa: lugar seguro.
2. A primeira agarra que quebra está na rota obrigatória, logo depois do patamar, para ensinar no susto e sem matar.
3. Rádio: *"Os andaimes eram para durar três meses. Faz dois anos. Testa antes de pôr o peso."*
4. Um carrinho de mina despenca do alto e passa raspando (evento de som e partícula).
5. **Primeiro Rastejante.** Um guincho vem de cima depois que uma agarra quebra. Rádio: *"Fica quieto. Eles não enxergam... eles escutam."* Os patamares iluminados são o único lugar onde eles não chegam.

**Fichas:** 4 Diário de turno, J. Paiva · 5 Inventário dos andaimes · 6 Protocolo de rádio da superfície (ensina a regra do "câmbio")

### Zona 3: A Usina (140–238 m)
**Visual:** chapas de metal, canos de vapor, engrenagens enormes girando, luz alaranjada.
**Novidades:**
- **Agarras móveis** (amareladas) que deslizam de um lado para o outro: obriga a medir o tempo.
- **Canos quentes** (neon laranja): não dá para agarrar e queimam ao toque.
**Batidas:**
1. O ruído das máquinas abafa tudo. O jogador não consegue ouvir o Breu: só vê pelo alerta na tela.
2. Rádio: *"A usina nunca foi desligada. O Brandão não deixou. Disse que o poço precisava de energia... pra quê?"*
3. **O Capataz**: uma figura enorme presa a um trilho na parede varre o poço com um holofote. Ficar ~1 s no feixe dispara a sirene: o Breu dá um surto e você perde fôlego. O feixe avermelha antes de disparar. Rádio: *"Aquela luz lá em cima... não deixa ela te achar. Espera passar."*
4. Meio da zona: as luzes piscam e apagam (blackout). Quando voltam, uma silhueta está numa parede distante: **primeira aparição de um Pendurado**, que some antes que dê para chegar perto. Prenuncia os Alojamentos.
5. A partir daqui o **Eco** pode falar no rádio (ver seção 5).

**Fichas:** 7 Relatório técnico RT-31 · 8 Escala de manutenção da usina · 9 Recibo: 400 lâmpadas extras

### Zona 4: A Cisterna (238–322 m)
**Visual:** concreto encharcado, canos jorrando, água escorrendo por toda parede, correntes enormes penduradas no vazio, luz verde-azulada.
**Novidades:**
- **Agarras molhadas** (brilhantes, pingando): cansam a mão 70% mais rápido.
- **Cachoeiras**: ficar embaixo da água drena o fôlego e empurra para baixo. A tela fica azulada e borrada.
- **Correntes pendulares**: agarras que balançam. Soltar no alto do balanço com impulso lança longe.
- Agarras em forma de **volante de válvula**.

**Batidas:**
1. Rádio: *"A água da usina vinha daí. Tentaram afogar ele uma vez. Não deu certo."*
2. Primeira agarra molhada: *"Pedra molhada cansa a mão. Não fica muito tempo nela."*
3. **Evento "batidas"** (meio da zona): três pancadas metálicas dentro dos canos, a tela pisca três vezes. É quem entrou para fechar a comporta e não saiu (ficha 11).

**Fichas:** 10 Ordem de alagamento · 11 Bilhete molhado ("três batidas, sempre três") · 12 Carta para a filha (nunca enviada)

### Zona 5: Os Alojamentos (322–420 m)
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
4. **Evento "silêncio"** (85% da zona): o rádio fica mudo por 20 s. Quando volta: *"...está aí? Perdi você por um tempo."*

**Fichas:** 13 Crachá sem nome (a Celina reage ao ler) · 14 Bilhete: não olhe · 15 Fita de Brandão, lado B

### Zona 6: O Poço do Elevador (420–504 m)
**Visual:** paredes de tijolo, trilhos guia, **cabos de aço** do chão ao teto, luzes de sinalização vermelhas, uma cabine de elevador subindo e descendo sozinha.
**Novidades:**
- **Cabos**: dá para escalar, mas com uma mão só a mão escorrega para baixo; cansam 25% mais.
- **A cabine**: segure na grade e ela te leva para cima (e para baixo). Dá para ficar de pé no teto.
- Agarras em forma de **suporte de trilho**.

**Batidas:**
1. Rádio: *"O elevador ficou no automático desde aquela noite. Sobe e desce sozinho, esperando alguém."*
2. **Evento "cabine cai"**: o segundo carro, com o cabo cortado, despenca pelo poço com um clarão e um estrondo.
3. O Eco fica mais insistente aqui. Depois de cada fala dele, a Celina verdadeira corrige: *"Se não termina com câmbio... não fui eu."*

**Fichas:** 16 Diário de bordo do elevador (Brandão mandou cortar o cabo) · 17 Aviso: proibido descer · 18 Ordem de lacre da tampa (testemunha: C. Duarte)

### Zona 7: O Duto de Ventilação (504–616 m)
**Visual:** metal claro, hélices paradas gigantes, **ar frio e luz azulada vindo de cima**. A neblina abre: pela primeira vez dá para ver longe, inclusive o tamanho da queda.
**Novidades:** agarras mais espaçadas: exige o **impulso** (Espaço segurado): parkour vertical de verdade.
**O Enxame:** mariposas atraídas pela lanterna. Com a luz acesa elas se juntam e cobrem a tela; com a lanterna apagada (F) elas se dispersam, mas você escala no escuro. Rádio: *"As mariposas vão atrás da luz. Apaga a lanterna com F!"*
**Batidas:**
1. Rádio de volta, aliviado: *"Estou vendo sua lanterna daqui! Falta pouco!"*
2. Uma hélice volta a girar sozinha por ~9 s: o vento cansa as mãos 60% mais rápido e a tela treme.
3. Últimos 30 m: o Breu acelera. Música sobe. As agarras finais são em sequência, sem viga para descansar.
4. **A borda vermelha da boca do poço.** O último puxão.

**Fichas:** 19 Manual do duto, seção final · 20 Gravação transcrita, rádio da superfície (C. Duarte é a Celina) · 21 Bilhete na escotilha

### Epílogo: A Superfície
**Visual:** amanhecer cor de cinza, terra seca, a torre de rádio com a luz vermelha piscando, o canteiro de obras abandonado.
**Batidas (implementadas em `src/server/Ending.luau` e `src/client/Ending.client.luau`):**
1. O jogador sai. Silêncio. Vento. Aviso: *"A torre de rádio... e a tampa do poço. A escolha é sua."*
2. **Cabine de rádio** ao pé da torre: o prompt "Ouvir a fita" toca a cena. A cabine está vazia, o microfone ligado, uma fita gira: *"CELINA – MENSAGEM AUTOMÁTICA – REPETIR"*.
3. **Revelação:** a Celina nunca esteve ali. Era a gravação de 1986 (a ficha 20 já insinua isso).
4. **Escolha final**, do **primeiro jogador que sair**:
   - **Alavanca "Fechar a tampa"** → *Final "O Lacre"*: a tampa desliza sobre a boca em 5 s; quem ainda está escalando fica preso (vira espectador). *"Lá embaixo, alguém bate na chapa. Três batidas."*
   - **Caixote "Deixar aberta"** → *Final "A Espera"*: a rodada segue até os outros saírem ou caírem. *"Algo sobe pelo poço. Chama você pelo nome. Com a sua voz."*
   - Sem escolha, a rodada termina normalmente.
5. **Final verdadeiro**: se quem escolheu leu **todas as 21 fichas** (em qualquer rodada; fica salvo), depois do final escolhido vem *"A Segunda Fita"*: Brandão está vivo, levou as amostras e abriram o **Poço-8** (gancho de sequência). Quem leu tudo também vê, na cena da torre, a segunda fita atrás do rádio.

---

## 4. Colecionáveis: Fichas de Turno

**21 fichas** (3 por zona), em desvios fora da rota principal (com agarras-ponte até elas): recompensam explorar gastando fôlego. Uma prancheta com papel; aperte **E** para ler. A leitura abre um papel datilografado na tela **sem pausar nada**: o Breu continua subindo. Fichas já lidas ficam apagadas ("Reler ficha"). O progresso é salvo no DataStore (`PocoSete_Fichas_v1`) e soma entre rodadas. Ler todas libera o **final verdadeiro**.

| Zona | Fichas |
|---|---|
| 1 Câmara | 1 Ordem de serviço 7-114 · 2 Escala do turno da noite · 3 Leitura do sismógrafo, 13/08 |
| 2 Galerias | 4 Diário de turno, J. Paiva · 5 Inventário dos andaimes · 6 Protocolo de rádio da superfície |
| 3 Usina | 7 Relatório técnico RT-31 · 8 Escala de manutenção da usina · 9 Recibo: 400 lâmpadas extras |
| 4 Cisterna | 10 Ordem de alagamento · 11 Bilhete molhado · 12 Carta para a filha |
| 5 Alojamentos | 13 Crachá sem nome · 14 Bilhete: não olhe · 15 Fita de Brandão, lado B |
| 6 Elevador | 16 Diário de bordo do elevador · 17 Aviso: proibido descer · 18 Ordem de lacre da tampa |
| 7 Duto | 19 Manual do duto · 20 Gravação transcrita, rádio da superfície · 21 Bilhete na escotilha |

O texto completo está em `src/shared/Story.luau`.

---

## 5. Rádio: a Celina e o Eco

Caixa de rádio no canto da tela, texto datilografado, fila com prioridade. Cada gatilho toca **uma vez por rodada** (alguns se repetem com intervalo: Breu perto, morte, Maré). Todas as falas estão em `Story.Radio`.

**A regra do câmbio:** toda fala verdadeira da Celina termina com **"Câmbio."** O **Eco** (da Usina em diante, a cada 70–130 s) imita o rádio com conselhos que levam ao perigo ("Solta a mão. Pode soltar. Eu te pego.") e **nunca diz câmbio**. O texto dele sai levemente corrompido. A ficha 6 ensina a regra; depois da primeira fala do Eco, a Celina avisa: *"Se não termina com câmbio... não fui eu."*

| Gatilho | Fala (resumo) |
|---|---|
| Início | "...alguém na Câmara? Aqui é a Celina, da superfície." |
| Primeira agarra / viga / patamar | Ensina puxar, descansar e onde é seguro. |
| Breu desperta | "Ele está acordando de novo. Sobe. Sobe agora!" |
| Stamina baixa | "Respira. Segura com as duas mãos." |
| Entrada de cada zona | Uma fala por zona (ver seções acima). |
| Impulso | "Segura o Espaço pra juntar força antes de pular." |
| Agarra quebra / móvel / molhada / cabo / cabine | Uma fala ensinando cada tipo, na primeira vez. |
| Cachoeira / corrente | "Sai de baixo da água!" / "Solta lá no alto do balanço e pula." |
| Rastejante / Pendurado se mexe / grito | "Eles escutam." / "Olha de relance." / "Não encara!" |
| Capataz / sirene | "Não deixa a luz te achar." / "A sirene! Ele te viu!" |
| Gavinhas | "Não segura no que está preto! Aquilo é dele!" |
| Enxame | "Apaga a lanterna com F!" |
| Eventos | blackout (cortado), silêncio (volta depois de 20 s), cabine cai, hélice |
| Reta final | "Daqui pra cima não tem onde parar." |
| Maré / Breu perto / morte | Avisos que podem repetir. |

---

## 6. Multiplayer

- **Co-op de 1 a 6 jogadores** no mesmo poço. O Breu sobe para todos e acelera se todos estiverem muito acima dele.
- Vidas por rodada: renascer no último patamar **só se ele ainda estiver acima do Breu**.
- Quem morre de vez vira espectador do jogador vivo mais alto.
- A agarra que quebra quebra para todos (e volta depois de alguns segundos).
- Eventos de zona disparam pelo jogador mais alto e acontecem para todos.
- Pendurados: em co-op, um vigia enquanto o outro sobe.
- Escolha final da tampa: de quem sai primeiro (pode trancar os outros lá embaixo).
- **Ninguém fica de fora:** quem entra no meio nasce no patamar seguro mais alto do time; quem morreu de vez é **resgatado** quando alguém chega ao próximo patamar; enquanto espera, há a **parede de treino**.
- **Gritar** (G) mostra onde você está para todos, mas os Rastejantes ouvem. **Dar a mão** (Q) põe uma mão agarrável abaixo de você.
- **Descida do dia:** o poço é o mesmo para todo mundo no dia; o tempo de saída entra no placar do dia.

---

## 7. Do roteiro para o código: status

| Elemento | Status |
|---|---|
| Mãos, stamina, impulso carregado, mantle, escorregar, câmera com peso | ✅ `ClimbController.client.luau`, `CameraFeel.client.luau` |
| 7 zonas com clima próprio, geradas por seed | ✅ `Zones.luau`, `LevelGenerator.luau`, `Decor.luau` |
| Patamares, vigas, agarras que quebram / deslizam, canos quentes | ✅ `Hazards.luau` |
| Agarras molhadas, cachoeiras, correntes pendulares | ✅ (Cisterna) |
| Cabos de aço, cabine do elevador | ✅ (Poço do Elevador); movimento determinístico em `Motion.luau` |
| O Breu, rodadas, vidas, espectador | ✅ `Threat.luau`, `Main.server.luau`, `HUD.client.luau` |
| Pendurados, Rastejantes, Diretor + Maré | ✅ `server/AI/` |
| Capataz, Eco, Gavinhas, Enxame | ✅ `AI/Capataz.luau`, `AI/Eco.luau`, `AI/Gavinhas.luau`, `Swarm.client.luau` |
| Animações dos inimigos (respiração, trancos, boca abrindo ao encarar) | ✅ `EnemyAnimator.client.luau` |
| Rádio da Celina + regra do câmbio | ✅ `Radio.client.luau`, `Story.luau` |
| 21 fichas de turno com leitura e DataStore | ✅ `server/Fichas.luau`, `Fichas.client.luau` |
| Eventos roteirizados (carrinho, blackout, batidas, silêncio, cabine, hélice) | ✅ `server/Events.luau` |
| Cena da torre, escolha da tampa, 3 finais | ✅ `server/Ending.luau`, `Ending.client.luau` |
| Recorde no DataStore + leaderstats | ✅ `Progress.luau` |
| Sons (IDs da Creator Store) | ⏳ campos vazios (ver `ARTE.md`) |
| Arte dos módulos feita à mão no Studio | ⏳ hoje tudo é gerado por código com peças simples |
| Teste no Studio | ⏳ nada foi testado ainda: ver roteiro de teste em `IA_INIMIGOS.md` |
