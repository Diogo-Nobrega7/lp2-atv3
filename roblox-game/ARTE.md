# POÇO-7: bíblia visual

Estilo: realismo sujo de 1986, peças simples (blocos, cilindros, elipsoides), poucas cores fortes e luz como protagonista.
Tudo é procedural (`src/server/Decor.luau`, `LevelGenerator`), sem assets externos. Pode ser trocado por modelos feitos à mão (ver "Props substituíveis").

## Luz e pós-processamento
- `Lighting.Technology = Future`, sombras ligadas, `ClockTime 0`, ambiente quase zero: **só se vê o que alguma luz toca**.
- Câmera: ColorCorrection (tom da zona), Bloom leve, DepthOfField (fundo do poço desfocado), Blur em sustos.
- Atmosphere só perto da superfície; embaixo, a escuridão é feita pela falta de luz, não por névoa.
- Lanterna de capacete: SpotLight local que segue a câmera e falha perto do perigo (só o próprio jogador vê).

## Paleta por zona
| Zona | Altura | Tom geral | Luz | Destaque |
|---|---|---|---|---|
| Câmara de perfuração | 0–200 | cinza frio, rocha úmida | lâmpadas de emergência vermelhas | broca, poças |
| Galerias | 200–500 | marrom de madeira | lampiões âmbar (vela) | trilhos, andaimes |
| Usina | 500–850 | aço e ferrugem | sódio laranja zumbindo | faixas de perigo, engrenagens, vapor |
| Cisterna | 850–1150 | concreto encharcado, verde-azulado | lâmpadas de gaiola frias | cachoeiras, canos jorrando, correntes, volantes de válvula |
| Alojamentos | 1150–1500 | bege encardido | fluorescente esverdeada piscando | beliches, roupas no varal, papéis |
| Poço do Elevador | 1500–1800 | tijolo e graxa | sinalização vermelha | cabos de aço, trilhos guia, cabine, suportes |
| Ventilação | 1800–2200 | aço azulado | luz fria branca | hélices, grades, facho do topo |
| Superfície | topo | noite azul, estrelas | holofote da torre | cerca, barracos, árvores mortas |

Os valores ficam em `src/shared/Zones.luau` (`tint`, `lightColor`, `accent`, `holdStyle`).

## Linguagem visual (o jogador deve aprender sem tutorial)
- **Agarra quente/clara** = segura. Forma depende da zona (pedra, tábua, chapa, concreto, degrau).
- **Madeira podre escura** = quebra depois de um tempo.
- **Metal amarelo** = se move.
- **Neon laranja** = cano quente, não agarre.
- **Pedra brilhante pingando** = molhada, cansa rápido.
- **Agarra preta** = tocada por gavinha do Breu, escorrega.
- **Prancheta com papel** = ficha de turno (E para ler).
- **Faixa amarela + lâmpada de gaiola** = patamar seguro (checkpoint).
- **Silhueta escura com olhos claros** = inimigo. Nada do cenário usa olhos claros.
- Props decorativos não são agarráveis (`CanQuery = false`). Props sólidos têm a tag `NoGrip`.

## Orçamento
- Por zona: algumas centenas de peças de decoração, poucas dezenas de luzes, e só algumas com sombra.
- Modelos de decoração e inimigos usam streaming `Atomic`.
- Animações de cliente (`Ambience`) só rodam a até ~130 studs da câmera.
- **Ainda não medido no Studio**: se o FPS cair, reduza primeiro as luzes com sombra, depois a densidade de props em `Decor`.

## Animação no cliente (tags)
- `Flicker` + atributo `FlickerStyle`: `candle`, `pulse`, `broken`, `buzz`, `beacon`.
- `Spin` + atributo `SpinSpeed`: gira em torno do eixo X do pivô (`WorldPivot`).

## Props substituíveis
Coloque um Model em `ServerStorage/Props/<nome>` e o gerador o usa no lugar do procedural (pivô = ponto de apoio; frente = -Z).
Nomes: `Drill`, `EmergencyLamp`, `Scaffold`, `Lantern`, `Gear`, `SodiumLamp`, `Bunk`, `Fan`, `Shack`.
`Gear` e `Fan` recebem a tag `Spin`: modele-os girando no eixo X do pivô.

## Mãos (`src/client/HandRig.luau`)
Manga laranja com faixa refletiva, luva sem dedos, polegar e 4 dedos com 2 segmentos. `curl` 0 = aberta, 1 = fechada.
O controle de escalada usa 0.85 segurando, 0.05 mirando numa agarra e 0.4 relaxada.

## Inimigos
- **Pendurado**: corpo magro preto, camisa rasgada, braços erguidos cravados na parede, cabeça torta e alongada, boca escura, olhos neon pálidos.
- **Rastejante**: tórax e abdome elipsoides, espinha aparente, 6 pernas de 2 segmentos com passada animada.
- **Capataz**: corpo largo curvado, capacete de mina, carrinho num trilho vertical, holofote no peito (feixe vira vermelho antes do alarme).
- **Gavinhas**: segmentos pretos que crescem da superfície do Breu.
- **Enxame**: mariposas pálidas (frames na tela + partículas em volta da lanterna).
- Animações de respiração, trancos e boca: `EnemyAnimator.client.luau` (troque por animações de verdade quando houver malha com rig).

## Sons pendentes
IDs vazios em `ClimbConfig.Sounds`, em `SOUND_IDS` no `Effects.client` e em `STATIC_ID` no `Radio.client` (chiado do rádio). Use áudio próprio ou da biblioteca do Roblox com licença livre.
Faltam: agarrar/soltar, impacto, respiração (normal e cansada), madeira estalando, vapor, zumbido de lâmpada, rádio da Celina, ronco do Breu, grito do Pendurado, estalos do Rastejante, ambiente de cada zona, água caindo, corrente rangendo, cabo vibrando, motor do elevador, estrondo da cabine, sirene e zumbido do holofote do Capataz, asas de mariposa, três batidas no cano, fita rodando na torre, tampa de metal fechando, grito do jogador (`SHOUT_SOUND_ID` no `CoOp.client`).

## Para modelar à mão depois
Broca, andaime, beliche, hélice, barraco, cabine do elevador, cabine de rádio, mãos (malha com rig) e os inimigos (malha + animação de verdade).
