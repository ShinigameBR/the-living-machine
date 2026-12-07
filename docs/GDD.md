# THE LIVING MACHINE — GDD

**Documento de design (versão 1.5)**  
**Gênero:** exploração atmosférica em primeira pessoa / protótipo procedural  
**Engine:** Godot 4.7.2  
**Equipe:** Expedito Hebert — matrícula 20230041629

---

## 1. Conceito

*The Living Machine* é um jogo curto de exploração em primeira pessoa que se passa em uma megaestrutura de concreto tomada por vegetação, onde uma máquina central ainda pulsa. O jogador acorda diante dela sem instruções além de um objetivo simples: núcleos de energia foram espalhados pelo terreno e pelas cavernas da estrutura. Explorando um mundo gerado por código, consultando o mapa, segurando `Q` para ver a direção do objetivo e administrando a própria integridade, o jogador precisa recuperar os núcleos e voltar ao núcleo central para reativar a máquina. Pelo caminho, cinco registros — carta, pixação, estátua, maquete e diário — revelam o que a máquina faz e por que alguém tentou desligá-la. O jogo é sobre **orientação, escala e retorno**: cada partida produz um mapa novo, e o caminho de volta importa tanto quanto a ida.

A estética é PSX: baixa resolução interna, dithering, quantização de cor, vertex snapping, névoa densa e silhuetas de concreto. O post-process cobre o mundo 3D; a interface recebe uma passada PSX própria via `CanvasGroup` (dither Bayer, 10 níveis de cor, dithering e scanlines reforçados na grade lógica), para manter o clima sem sacrificar a leitura dos textos pequenos. O mundo combina terreno, três cavernas, água e vegetação gerados por código com props PSX importados — pilares, vigas, caixotes, barris, tubulações, monitores, lâmpadas e móveis —, além de casas, um prédio de dois pavimentos e uma ruína montados com módulos do mesmo pacote. A tensão vem do terreno, da queda, da água tóxica, da distância e de sete criaturas cegas que caçam por som: **The Rumbling Seeker**. A pistola dá ao jogador uma resposta limitada: compra tempo, mas não mata.

---

## 2. Público

Jogadores de 16 anos ou mais que gostam de jogos de exploração atmosféricos, mundos liminares e estética retrô — o público de *Metal Garden*, *NaissanceE*, *Signalis* e walking simulators experimentais. Essas pessoas esperam:

- um lugar estranho e coerente para explorar, mais do que combate;
- leitura ambiental (luz, névoa, marcos) em vez de setas e minimapa permanentes;
- sessões curtas, de 15 a 30 minutos, com começo, objetivo e fim claros;
- surpresa a cada partida por causa da geração procedural, sem perder legibilidade.

---

## 3. Referências

| Referência | O que foi tirado |
|---|---|
| **Metal Garden** | A imagem central: megaestrutura cinza tomada por mato, escala opressiva, névoa, exploração lenta e contemplativa. A máquina central e a megaestrutura no céu noturno são uma tradução desse vocabulário. |
| **NaissanceE** | Arquitetura brutalista como labirinto, contraste entre luz e sombra, uso de marcos gigantes para orientação e a sensação de estar dentro de uma estrutura maior do que o jogador. |
| **Signalis / jogos PSX** | O tratamento visual: baixa resolução, dithering, quantização, serrilhado intencional e desconforto silencioso. A interface diegética e minimalista. |

Não há progressão por níveis: o jogo é um protótipo de exploração e retorno. O seeker é uma ameaça de sobrevivência, não um sistema de combate — a pistola apenas o deixa inconsciente por alguns segundos, não há armas letais nem recompensa por matar.

---

## 4. Loop principal

1. **Observar** o horizonte e usar o mapa (`M`), a seta de objetivo sob demanda (`Q`) e os marcos do mundo para localizar os núcleos.
2. **Explorar** o terreno, desviando de água tóxica, encostas íngremes e quedas.
3. **Evitar ou aturdir** os seekers: eles são cegos, mas ouvem passos e ataques; à noite detectam mais longe. Depois de encontrar a pistola, o clique esquerdo dispara e gasta uma munição, congelando a criatura por 3,4 s.
4. **Coletar** sucata (reparo), munição (para a pistola) e, principalmente, **núcleos**.
5. **Gerir** a integridade: a água corrói, a queda machuca, o seeker ataca e a sucata cura pouco.
6. **Voltar** à máquina central com os núcleos — o caminho de volta é parte do desafio.
7. **Reativar** a máquina e encerrar (ou continuar explorando).

O ciclo se repete uma vez por núcleo, com o raio de busca aumentando. Cada semente sorteia de 4 a 8 núcleos: de 2 a 3 ficam no fundo de cavernas, forçando a troca do horizonte pela escuridão, e o restante se espalha pela superfície em anéis cada vez mais distantes. A cada coleta, um encaixe da máquina se acende, dando progresso visível mesmo à distância.

---

## 5. Objetivo e fim

**Objetivo:** recuperar todos os **núcleos** da expedição e interagir com a máquina central. O menu não revela a quantidade: o total é sorteado pela semente e aparece apenas no progresso (`NÚCLEOS x/y`) depois do início.

**Vitória:** com todos os núcleos coletados, a interação com a máquina dispara a sequência final (tela “A Máquina Desperta”). O jogador pode continuar explorando ou iniciar uma nova partida com outra semente.

**Nova expedição:** no terminal, o botão **NOVA EXPEDIÇÃO (SEMENTE)** abre um campo numérico (1–99999999) com validação, botão de semente aleatória e cancelamento. A semente escolhida reconstrói terreno, cavernas, itens e máquina; a mesma semente reproduz exatamente o mesmo mundo. Quando há um autosave, **RETOMAR ÚLTIMO SAVE** carrega o JSON do disco e **CONTINUAR SESSÃO ATUAL** retoma o mundo em memória sem recarregar o save.

**Derrota:** a integridade chega a 0 por queda (impacto acima de 20 m/s), por permanência em água tóxica ou por ataques do seeker (16 de dano por toque, 1,35 s de recarga). A tela "Status - Morto" permite tentar novamente: o corpo retorna à máquina, a vida volta a 100, mas **o inventário e os itens já coletados permanecem**. A morte custa tempo e distância, não progresso.

**Fim do protótipo:** a vitória encerra a experiência; não há novos objetivos após a reativação.

---

## 6. Progressão

A progressão é **espacial e informacional**, não numérica:

- **Raio de exploração:** os núcleos de superfície ficam em anéis de ~170 m a ~900 m da máquina, um por anel; de 2 a 3 núcleos ficam no fundo de cavernas sorteadas, exigindo descer e voltar pelo elevador.
- **Leitura do mundo:** o jogador aprende a usar a silhueta da máquina, a megaestrutura no céu e as faixas de vegetação como bússola, com o mapa e o indicador `Q` como apoio discreto.
- **Estado da máquina:** cada núcleo coletado acende um dos encaixes (um por núcleo da expedição) e muda a cor do núcleo central; com o total completo, a máquina “reage”.
- **Inventário:** a sucata ocupa slots e cura 2 de vida; a munição alimenta a pistola. O jogador aprende a equilibrar espaço, cura e munição.
- **Risco:** quanto mais longe, maior a chance de queda, de atravessar água ou de cruzar a rota de um seeker; a volta fica mais tensa.

Não há upgrades, níveis ou desbloqueios. A mudança percebida é o mapa sendo compreendido e a máquina sendo reconstruída.

---

## 7. Mecânicas

- **Movimento em primeira pessoa:** andar, correr, pular, olhar com mouse; cabeceio leve ao andar.
- **Lanterna:** cone de 46 m e energia 7,8, necessário à noite e na caverna; `F` liga/desliga. O jogo começa com a lanterna **desligada**, deixando a decisão de iluminar o caminho para o jogador.
- **Pistola e munição:** o jogador começa desarmado e encontra a pistola numa bancada perto do spawn; o clique esquerdo dispara um hitscan de 22 m que atordoa o Seeker por 3,4 s, sem matá-lo. Cada disparo consome uma munição; a pistola entrega 12 ao ser coletada e há mais munição nos chunks e dentro das construções. Sem arma ou sem munição, o disparo falha.
- **Estamina:** correr consome fôlego (~45 s de corrida contínua). A barra de fôlego só aparece sob a mira quando a estamina cai abaixo de ~34% ou em exaustão; sem fôlego, o sprint bloqueia até recuperar um mínimo.
- **Ciclo dia/noite:** 9 min por ciclo, com sol, lua, crepúsculo, estrelas e um céu noturno com buraco negro em blocos PSX e megaestrutura; `T` avança 1,5 h. A escuridão muda a leitura do terreno e dá função à lanterna.
- **Inimigo — The Rumbling Seeker:** criatura cega que patrulha as ruínas, detecta o jogador por som (até 19 m de dia e 31 m à noite andando; parado cai para 55%, correndo sobe para 125%), caça a 6,3–7,2 m/s e ataca ao encostar. Emite rugido 3D em loop, alarido ao detectar e impacto ao acertar; evita água e as bocas das cavernas. Quatro vivem na superfície e um habita cada uma das três cavernas (7 no total). Fora de 90 m ou em outra camada, dorme ancorado em casa.
- **Animação do seeker:** o GLB traz `Idle`, `Walk`, `Run`, `Alert`, `Attack_Left`, `Attack_Right`, `Death` e `Hit`. O `AnimationPlayer` importado dirige o modelo; a IA seleciona o loop conforme a velocidade, ajusta `speed_scale` e alterna os ataques.
- **Feedback de perigo:** o status da HUD alterna `SEGURO` → `ALERTA` → `PERIGO` conforme a distância do seeker, e um flash vermelho marca dano recebido.
- **Água tóxica com física:** empuxo mantém a cabeça fora d'água, movimento a 55%, ondas circulares ao entrar/nadar e dano contínuo. Pular ajuda a sair.
- **Interação contextual:** `E` coleta sucata, munição, pistola ou núcleo, ativa a máquina, usa o elevador da caverna ou lê um registro de lore; o prompt aparece conforme distância e direção.
- **Registros de lore:** cinco pontos fixos por semente (carta, pixação, estátua, maquete e diário) ficam entre 52 e 118 m da máquina. `E` abre um painel modal com o texto; `E`, `Esc` ou `Tab` fecha. A leitura é gravada em `WorldState.collected` e sobrevive ao save.
- **Coleta com persistência:** cada item tem chave determinística; itens coletados não reaparecem ao reconstruir o chunk.
- **Inventário:** 12 slots, pilhas de 99 (sucata e munição) e 1 (núcleo); coleta falha com aviso se estiver cheio, e o item continua no chão.
- **Integridade:** dano de queda proporcional ao excesso de velocidade; água tóxica drena vida continuamente.
- **Cura:** coletar sucata recupera 2 de integridade.
- **Navegação:** mapa `M` com miniatura topográfica, grade de 50 m, escala, lista de alvos e coordenadas verdadeiras. A mira de quatro cantoneiras só aparece depois que o jogador pega a pistola; ao mirar algo interativo ela se abre e muda para âmbar. `Q` abre uma bússola graduada ao redor da mira, com seta e pílula de nome/distância do objetivo mais próximo. Bússola, radar e minimapa permanentes foram removidos. Não há feixes de luz no mundo. O mapa acompanha o jogador e amplia o alcance para continuar mostrando os núcleos e as três cavernas.
- **Elevadores das cavernas:** cada poço tem sua própria plataforma no fundo, que devolve o jogador à entrada correspondente.
- **Salvar/carregar:** autosave ao coletar núcleo, `F5` manual, `F9` carrega; JSON com semente, chaves, inventário, vida, tempo, posse da pistola, total de núcleos e posição global. Saves antigos assumem a arma em punho e mantêm o total planejado pela semente.
- **Pausa e reinício:** `Esc` pausa; `R` reinicia na vitória/morte.
- **Menus:** terminal de bordo com botões para título, pausa, morte e vitória, navegável por mouse ou teclado, com **diálogo para digitar a semente** (1–99999999) e botão de semente aleatória. `F11` ou o botão **TELA CHEIA** alternam o modo de janela sem alterar a resolução interna.
- **Telemetria na pausa:** `Esc` reúne STATUS, NÚCLEOS, CICLO, CAMADA e POSIÇÃO, além dos controles completos no rodapé.
- **Interface mínima:** HUD e menus desenhados na janela raiz, fora do `SubViewport` do mundo, com a mesma base lógica de 426×240, mas rasterizados na resolução nativa da tela. Um passe PSX próprio (`CanvasGroup` + dither Bayer, quantização em 8 níveis, dithering 1,55 e scanlines 0,24 reforçados na grade lógica) dá textura à interface sem devolver a pixelização dos textos. A interface é limitada a um painel de 96×42 no canto superior esquerdo (`STATUS`, `INTEGRIDADE` com barra de 84 px e a linha `CARGA | MUNIÇÃO`, com a munição aparecendo só depois que a pistola está em punho), ao retículo de quatro cantoneiras (apenas com a pistola em punho), a uma barra discreta de fôlego sob a mira (só quando a estamina cai), ao inventário de 280×132 sob demanda e à bússola de `Q`; o ícone do projeto é um núcleo âmbar preso num anel de concreto quebrado, com sinais de vegetação, desenhado em pixel art 32×32.
- **Áudio procedural:** passos, pulo, pouso, respingo, coleta, dano, interface, máquina, vitória, morte, rugido/ataque do seeker, disparo/impacto da pistola e drone ambiente, todos sintetizados em runtime e com opção de ligar/desligar na pausa.

---

## 8. Geração procedural

O jogo usa **quatro** conceitos da disciplina, todos com efeito direto no gameplay.

### 8.1 Terreno por ruído (fBm + curva + faixas)

Perlin em 5 oitavas, redistribuído por uma curva de altura e dividido em 5 faixas (água, areia, campo, rocha, estrutura). **Efeito no gameplay:** cada partida tem um mapa novo; as faixas decidem onde é possível andar, onde nascem itens e onde a água mata. O jogador precisa ler o relevo para escolher rotas — subir uma faixa de rocha pode ser mais seguro do que cortar por um vale alagado.

### 8.2 Chunks 5×5 + floating origin

O mundo é dividido em chunks de 96 m, sempre 25 ao redor do jogador (`load_radius = 2`), com amostragem em coordenada global. **Efeito no gameplay:** o jogador pode caminhar centenas de metros sem costura visível, o raio maior esconde a geração no horizonte e o floating origin mantém a precisão da câmera e da física longe da origem. Sem isso, a exploração de longo raio simplesmente não funcionaria.

### 8.3 Cavernas por autômato celular

Três cavernas usam grade 46×38, 5 iterações de Moore, flood fill para manter a maior região e corredor garantido a partir do centro. **Efeito no gameplay:** de 2 a 3 núcleos exigem uma mudança de linguagem - o jogador troca o horizonte pela escuridão, usa a lanterna e precisa encontrar a saída de poços diferentes. Cada caverna é um clímax de orientação e tem sua própria criatura.

### 8.4 Itens por mapa de densidade com chave

Um ruído independente do terreno define onde a sucata e a munição nascem; cada item recebe uma chave `(semente, chunk, índice)`. **Efeito no gameplay:** os itens são recursos escassos e confiáveis; voltar a um chunk não duplica nem apaga itens, e o save restaura exatamente o que já foi coletado.

### 8.5 Extras procedurais

- **Biomas por faixa de altura:** cor, vegetação e caminhabilidade mudam sem custo de arte.
- **Vegetação procedural:** `VegetationLibrary` monta duas árvores (uma viva e uma morta), arbusto em lóbulos, samambaia, duas rochas, toco, tronco caído e cogumelos — nove silhuetas com faces planas e cores por vértice. O material aplica vento por altura, vertex snap PSX e `cull_disabled`; árvores, tocos e rochas grandes recebem colisão vertical, e a base é amostrada na pegada inteira para não flutuar. A grama é um tufo de oito lâminas de três segmentos com flores (180 vértices, ~0,91 m), replicado em 24 amostras por chunk. Com a densidade atual, os 25 chunks do playtest somam **922 instâncias** e as nove silhuetas aparecem juntas.
- **Registros de lore:** cinco sites determinísticos com prop físico próprio (livro, parede pixada, estátua, maquete e diário) e texto curto. As posições entram no `ChunkBuilder` antes dos chunks, então itens, estruturas, props e vegetação não nascem em cima deles.
- **Shaders procedurais:** granulação, ferrugem, musgo, juntas de concreto e ondas são calculados em shader, reforçando a estética PSX.
- **Variação de ruínas:** pilares, lajes e blocos com tamanho, rotação, tom e musgo sorteados por chunk. A pegada inteira é amostrada e a base fica abaixo do ponto mais alto do terreno, com uma sapata enterrada; nenhuma ruína flutua.
- **Aglomerados de props importados:** cada chunk sorteia 0–2 núcleos de suprimento, ruína, vegetação ou utilidade, com 3–5 objetos espaçados. Os props evitam a máquina (15 m), o poço, a água, encostas íngremes, itens (2,8 m), estruturas (6 m), registros de lore (14 m) e outros props (1,5 m). Cada prop amostra a pegada rotacionada no terreno: a base fica no ponto mais baixo com leve enterramento e o visual inclina parcialmente para acompanhar o declive, sem flutuar. A colisão permanece vertical para não atrapalhar o movimento e cobre todos os props sólidos dos pools (inclusive blocos de concreto, cactos, monitores e lâmpadas), cada um com caixa própria. A máquina e a boca da caverna recebem composições fixas (pórtico, estoque, parede caída, monitor, passarela, tubulação); a laje da máquina achata 14 m de terreno ao redor para não flutuar nas encostas.

### 8.6 Céu procedural dia/noite

Um shader de céu gera gradiente, estrelas, sol, lua, um buraco negro em blocos PSX (horizonte chapado, anel de fótons duro, disco em cinco faixas e poeira pontilhada), planeta anelado e arcos de megaestrutura. Um controlador (`DayNightCycle`) gira as luzes e ajusta ambiente, névoa e uniformes ao longo de um ciclo de 9 minutos; o buraco negro e a megaestrutura só aparecem no fundo da noite, com o sol bem abaixo do horizonte. O sol projeta sombras em quatro splits até 95 m, com bias e normal bias calibrados para evitar acne e sombras erradas; as luzes internas de cavernas, casas, prédio, ruína e máquina também projetam sombra, enquanto as lâmpadas pequenas de fachada ficam sem sombra para não pesar no renderizador Compatibility. **Efeito no gameplay:** a noite muda a navegação e a leitura do relevo, torna a lanterna essencial e cria um horizonte memorável que ajuda a se orientar — a megaestrutura e o buraco negro funcionam como pontos cardeais visuais.

### 8.7 Água com resposta física

O plano de água acompanha o jogador e o controlador aplica empuxo, redução de velocidade e dano tóxico. O shader recebe três ondas circulares com posição, idade e força. **Efeito no gameplay:** a água deixa de ser uma textura atravessável e vira um risco com comportamento previsível — dá para nadar, sair e medir o custo de atravessar um vale alagado.

### 8.8 Áudio procedural

Todos os sons são sintetizados em `AudioStreamWAV` de 22.050 Hz mono no primeiro uso. O gerador combina senoides, ondas quadradas/serra, ruído filtrado e envelopes de ataque/decay para criar passos, impactos, coleta, interface, máquina, vitória, morte e os sons do seeker (rugido em loop, alarido e impacto). Um drone de 8 s em loop contínuo dá ambiência ao mundo. **Efeito no gameplay:** o áudio confirma ações e distância sem depender de arquivos externos, mantendo o protótipo autocontido; o rugido posicional do seeker é a principal pista de perigo, e o jogador pode desligar todo o som na pausa.

### 8.9 Distribuição determinística do inimigo

A posição dos seekers é derivada da semente: quatro na superfície, sorteados entre 58 e 170 m da máquina (com 45 m mínimos entre eles) em terreno caminhável e seco, e um no meio de cada uma das três cavernas. **Efeito no gameplay:** cada mundo tem rotas de patrulha diferentes, mas a mesma semente reproduce os mesmos encontros. Os seekers não são gravados no save — ao carregar, voltam às posições determinísticas, coerente com a reconstrução do mundo.

### 8.10 Pistola e munição

A pistola é o modelo GLB `pistol_mp_1.glb` do PSX Mega Pack, em escala real, montado no camera com uma base que alinha cano, empunhadura e espessura. O jogador começa desarmado e a encontra numa bancada perto do spawn, junto de munição, cigarro e isqueiro. O hitscan de 22 m valida e consome a munição no `GameWorld`, e o Seeker atingido recebe `stun(3,4)`: para de caçar, toca `Hit` e volta ao `Idle`, sem morrer. O disparo toca um som de arma curta, o impacto tem resposta própria e um tracer de ~0,1 s liga o cano ao ponto atingido. Na HUD, a linha do painel mostra `CARGA` (sucata) e `MUNIÇÃO`; a munição só aparece depois que a pistola está em punho. **Efeito no gameplay:** o jogador tem uma ferramenta de posicionamento com custo — pode abrir caminho ou escapar, mas cada disparo é um recurso finito e não resolve o encontro para sempre.

### 8.11 Casas, prédio e ruínas

Quatro construções por semente — duas casas térreas, um prédio de dois pavimentos e uma ruína aberta — são posicionadas em terreno firme e achatadas localmente antes dos chunks. Paredes, pisos, janelas, portais e escadas são módulos GLB do PSX Mega Pack combinados por código, com colisão própria; o prédio ganha uma rampa invisível que leva ao segundo pavimento. Cada construção tem mobiliário (cama, sofá, mesa, cadeiras, armário, estante, luminárias, tapete, TV), quadros, vasos, louça, comida enlatada, livro aberto e itens de mesa; as camas têm a cabeceira encostada na parede e travesseiro/livro apoiados no colchão. Cada casa/prédio/ruína guarda um estoque de munição com chave determinística. **Efeito no gameplay:** o mundo deixa de ser só ruína e terreno aberto — as casas criam interiores, pontos de referência e loot, enquanto as áreas protegidas impedem que props e vegetação nasçam dentro delas.

---

## 9. Escopo

### Escopo mínimo (entregue)

- Terreno por fBm com curva, 5 faixas e parâmetros editáveis.
- Grade 5×5 de 25 chunks com malha e colisão próprias, sem costura.
- Floating origin acima de 1000 m.
- Três cavernas por autômato celular, cada uma com entrada, saída e elevador garantidos.
- Núcleos sorteados por semente (4 a 8; 2 ou 3 em cavernas) e máquina com um encaixe por núcleo.
- Itens por densidade (sucata e munição), com chave e persistência.
- Inventário com modelo separado da UI e atualização por eventos.
- Save/load em JSON com semente, chaves, inventário, vida, posse da pistola, total de núcleos e posição.
- Início, objetivo, vitória, derrota e reinício.
- HUD, lanterna (inicia desligada), jogador desarmado, pistola coletável com munição, água tóxica com flutuação, dano de queda e elevadores.
- Ciclo dia/noite com céu noturno procedural (buraco negro, lua, megaestrutura).
- Navegação por mapa topográfico e indicador de objetivo sob demanda (`Q`); menus de título/pausa/morte/vitória com telemetria na pausa.
- Áudio procedural completo (efeitos, interface, pistola e drone ambiente) com liga/desliga.
- Diálogo de nova expedição com semente digitada e semente aleatória.
- Sete inimigos The Rumbling Seeker (quatro de superfície + um por caverna) com patrulha, caça por som, ataque, áudio 3D e animações importadas (`Idle`, `Walk`, `Run`, `Alert`, `Attack_Left/Right`, `Death`, `Hit`).
- Props PSX importados (PSX Mega Pack, PSX PROPS, PSX Combat Meds) em aglomerados procedurais e na dressagem da máquina/cavernas.
- Quatro construções por semente (duas casas, um prédio de dois andares e uma ruína) montadas com módulos GLB, mobiliário interno e loot de munição.
- Vegetação low-poly procedural em nove silhuetas, com vento, vertex snap, grama em tufos e colisão nos troncos, tocos e rochas grandes.
- Cinco registros de lore por semente (carta, pixação, estátua, maquete e diário) com painel de leitura e persistência no save.

### Escopo desejável (não implementado)

- Clima dinâmico (chuva, vento, névoa variável).
- Novos tipos de ponto de interesse além dos cinco registros, das cavernas e das quatro construções.
- Criaturas passivas e variações de seeker.
- Múltiplos slots de save.
- Suporte a controle.
- Build para Linux/Web.

---

## 10. Cronograma

| Semana | Entrega |
|---|---|
| 1 | GDD; ruído, curva e faixas; primeiro chunk visível e caminhável. |
| 2 | Chunks 5×5 com coordenada global e teste de costura; floating origin. |
| 3 | Caverna por autômato celular; poço, elevador e iluminação. |
| 4 | Itens por densidade com chave; coleta; inventário e HUD. |
| 5 | Save/load; máquina central, núcleos, vitória e derrota. |
| 6 | Polimento PSX, testes, build, vídeo e apresentação. |

---

## 11. Riscos e mitigações

| Risco | Mitigação |
|---|---|
| Costura visível entre chunks | Amostragem global + teste automatizado das alturas na borda. |
| Objetivo inalcançável | Busca de posições caminháveis com tentativas; corredor garantido na caverna; fallback documentado. |
| Perda de precisão longe da origem | Floating origin com deslocamento em múltiplos de 32 m e posição verdadeira preservada. |
| Save inconsistente | Uma única fonte de estado (`WorldState`), save versionado e teste de ida e volta. |
| Estruturas ou props flutuando no terreno | Poucas ruínas por chunk, só em encostas suaves, pegada amostrada e sapata enterrada até o ponto mais baixo; a laje da máquina e as construções achatam o terreno, e props apoiam a base no mínimo da pegada, enterram alguns centímetros e inclinam o visual conforme o declive. O playtest mede a geometria real (pior folga 0,00 m). |
| Objetos sólidos atravessáveis | Todo prop sólido dos pools e todo módulo arquitetônico tem caixa em `AssetLibrary.COLLISION`; o playtest confere as dimensões e os corpos estáticos criados nos chunks. |
| Noite escura demais ou ilegível | Luz ambiente mínima, lua, céu com marcos e lanterna de 46 m; `T` permite testar o ciclo rapidamente. |
| Seeker injusto ou invisível demais | Detecção maior à noite, mas limitada a 31 m; rugido posicional, status `ALERTA`/`PERIGO` na HUD, recarga de ataque de 1,35 s, pistola com atordoamento de 3,4 s como escape limitado e possibilidade de desligar a IA nos testes. |
| Escopo grande demais | Protótipo com três cavernas, 4 a 8 núcleos sorteados, quatro construções, pistola e um único tipo de inimigo, mas com distribuição em várias cópias. |

---

## 12. Assets, créditos e licença

| Pacote | Uso | Licença/observação |
|---|---|---|
| **PSX Mega Pack v3.2.1** | Props de cenário, modelos de sucata, pistola/munição, módulos de construção e móveis | Pacote PSX adquirido pelo autor; consulte os termos originais antes de publicar. |
| **PSX PROPS** | Maleta de circuitos e multiferramenta | Pacote PSX adquirido pelo autor. |
| **PSX Combat Meds** | Maleta médica | Pacote PSX adquirido pelo autor. |
| **The Rumbling Seeker** | Inimigo | *Asset License 1.0* (`assets/seeker/LICENSE.txt`): uso em projetos pessoais/comerciais, atribuição opcional, proibida a redistribuição isolada dos arquivos. |

Todo o restante — código, geração procedural, shaders, HUD, menus e áudio — foi produzido para este projeto. O nome e a matrícula do integrante aparecem apenas no README e neste GDD, nunca dentro do jogo.
