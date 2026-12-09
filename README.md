# The Living Machine

Protótipo de exploração em primeira pessoa com mundo procedural e estética PSX, feito em **Godot 4.7.2** (GL Compatibility).

> A máquina ainda respira. Recupere os núcleos espalhados pelo terreno e pelas três cavernas e reative o núcleo central. Algo cego e faminto patrulha as ruínas — encontre a pistola e cada tiro apenas compra tempo.

O cenário combina terreno, três cavernas, água e vegetação gerados por código com props PSX importados (pilares, vigas, caixotes, barris, tubulações, monitores, lâmpadas, móveis etc.), casas, um prédio de dois pavimentos e uma ruína montados com módulos do pacote. O inimigo é **The Rumbling Seeker**. Cinco registros de lore — carta, pixação, estátua, maquete e diário — espalham pistas pela megaestrutura.

## Demonstração

<video src="https://github.com/user-attachments/assets/f58f2316-72ea-4d80-a4d9-f9b2d98f6215" controls muted playsinline></video>

_Gravação de gameplay (5 min 44 s) feita jogando no **touchpad** — se o player não carregar, [assista ao vídeo em `docs/gameplay.mp4`](docs/gameplay.mp4)._

---

## Motor e versão

| Item | Valor |
|---|---|
| Engine | Godot **4.7.2-stable** |
| Renderizador | **GL Compatibility** |
| Linguagem | GDScript |
| Resolução interna | 426×240 fixos (SubViewport 1:1), upscale com filtro *nearest* e letterbox 16:9 |
| Áudio | Sintetizado em runtime (22.050 Hz, mono), sem arquivos externos |
| Plataforma testada | Windows 10/11, x86_64 |

Para abrir: importe a pasta do projeto no Godot 4.7.2 e execute `scenes/main.tscn` (já é a cena principal).

```bash
godot --path .
```

Binário exportado (quando gerado): `build/windows/TheLivingMachine.exe`.

---

## Integrantes

- **Expedito Hebert** — matrícula **20230041629**

---

## Controles

| Ação | Tecla |
|---|---|
| Mover | `W A S D` ou setas |
| Correr | `Shift` |
| Pular | `Espaço` |
| Olhar | Mouse |
| Interagir / coletar | `E` |
| Atirar / aturdir Seeker (gasta 1 munição) | Clique esquerdo |
| Lanterna | `F` |
| Inventário | `Tab` |
| Mapa topográfico | `M` |
| Mostrar objetivo (segurar) | `Q` |
| Avançar 1,5 h (dia/noite) | `T` |
| Salvar | `F5` |
| Carregar | `F9` |
| Pausar | `Esc` |
| Tela cheia | `F11` ou botão **TELA CHEIA** nos menus |
| Ligar/desligar som | botão **SOM** na pausa |
| Reiniciar (vitória/morte) | `R` |
| Começar / escolher semente | botões do terminal (mouse ou setas + `Enter`; digite 1–99999999) |

---

## Objetivo e estados

- **Início:** terminal de título com objetivo, semente, controles e botões para iniciar. A lanterna começa **desligada** e o jogador começa **desarmado e sem munição**. A pistola está sobre uma bancada improvisada a poucos metros do spawn; ao coletá-la, o jogador recebe **12 munições**. **RETOMAR ÚLTIMO SAVE** reconstrói o mundo a partir do autosave em disco; **CONTINUAR SESSÃO ATUAL** volta ao mundo em memória sem carregar o save; **NOVA EXPEDIÇÃO (SEMENTE)** gera outro mundo.
- **Nova expedição com semente digitada:** o botão **NOVA EXPEDIÇÃO (SEMENTE)** abre um diálogo onde o jogador digita de 1 a 99999999, pode sortear uma semente aleatória ou cancelar. A semente escolhida reconstrói terreno, caverna, itens e máquina de forma determinística.
- **Loop:** explorar → consultar o **mapa `M`** e segurar **`Q`** para ver a seta e a distância do objetivo → coletar os **núcleos** (4 a 8 por semente, com 2 ou 3 no fundo de cavernas) → voltar à máquina central → interagir.
- **Registros de lore:** cinco pontos fixos por semente (carta, pixação, estátua, maquete e diário) ficam longe do eixo principal. `E` abre o painel de leitura; o registro é arquivado no save e pode ser fechado com `E`, `Esc` ou `Tab`.
- **Vitória:** com todos os núcleos coletados, interagir com a máquina dispara a tela final. É possível continuar explorando ou iniciar nova partida.
- **Inimigo:** quatro **The Rumbling Seeker** patrulham a superfície e um quinto habita **cada uma das três cavernas** (7 no total). Eles são cegos, mas ouvem o jogador: detectam mais longe à noite e atacam ao encostar. Durante a caça o som cresce e a câmera treme levemente; se perderem o rastro por alguns segundos, desistem e voltam a patrulhar. O status no HUD muda para `ALERTA`/`PERIGO` conforme a proximidade.
- **Pistola e munição:** a pistola é um item único encontrado perto do spawn; antes dela, o clique esquerdo não dispara. O disparo é um hitscan de 22 m que **atordoa** o Seeker por 3,4 s, sem matá-lo; cada tiro gasta uma munição. Munições também aparecem nos chunks, ao lado da sucata, e dentro das casas, do prédio e da ruína.
- **Estamina:** correr consome fôlego; após um fôlego prolongado (~45 s de corrida contínua) surge uma barrinha discreta sob a mira, que só aparece quando o jogador está cansando. Se esgotar, o sprint fica bloqueado até recuperar.
- **Derrota:** vida chega a 0 por queda (> 20 m/s no impacto), pela água tóxica ou pelos ataques do seeker. A tela de morte permite tentar de novo; o inventário e os itens já coletados permanecem, a vida volta a 100.
- **Ciclo dia/noite:** 9 minutos por ciclo completo; o jogo começa no meio da tarde e a noite revela estrelas, lua, uma megaestrutura em anel e um buraco negro em blocos PSX, visível apenas no fundo da noite. `T` avança 1,5 h para testar a iluminação.
- **Água:** flutuação com a cabeça fora d'água, movimento reduzido, ondas circulares ao entrar/nadar e dano contínuo por toxicidade.
- **Salvar/carregar:** autosave ao coletar um núcleo e ao vencer, F5 manual e F9 para carregar. Carregar reconstrói o mundo com a mesma semente e remove os itens já coletados.
- **Áudio:** todos os sons são sintetizados em tempo de execução (sem arquivos externos), com drone ambiente, rugido/ataque do seeker e opção de ligar/desligar na pausa.

---

## Arquitetura

O projeto segue a separação pedida na Atividade 3: ruído, chunk, gerenciador e estado do mundo não se conhecem além do necessário.

| Responsabilidade | Arquivo |
|---|---|
| Ruído / curva / faixas (não conhece chunk nem malha) | `scripts/world/noise_field.gd` |
| Parâmetros expostos (Inspector/Resource) | `scripts/world/terrain_config.gd` |
| Gera malha, colisão, itens, ruínas, vegetação e aglomerados de props de **um** chunk em coordenada global | `scripts/world/chunk_builder.gd` |
| Mantém a grade 5×5, cria/descarta chunks e aplica o floating origin no pai | `scripts/world/chunk_manager.gd` |
| Catálogo de modelos importados, escala, colisão e instanciação de props | `scripts/world/asset_library.gd` |
| Vegetação low-poly procedural (árvores, arbustos, samambaias, rochas, tocos, troncos e cogumelos) | `scripts/world/vegetation_library.gd` |
| Material da vegetação com vento e vertex snap | `shaders/vegetation.gdshader` |
| Inimigo cego com patrulha, caça, ataque e áudio 3D | `scripts/world/seeker.gd` |
| Caverna por autômato celular + malha/colisão | `scripts/world/cave_generator.gd` |
| Estado do mundo: semente, chaves coletadas, inventário, vida, posição | `scripts/world/world_state.gd` |
| Modelo do inventário (dados + eventos, sem UI) | `scripts/world/inventory.gd` |
| Orquestração do mundo, caverna, núcleos, máquina e save | `scripts/world/world.gd` |
| Ciclo dia/noite, sol, lua, luz ambiente e névoa | `scripts/world/day_night.gd` |
| Jogador em primeira pessoa e pistola GLB com recuo/bob | `scripts/player/player.gd` |
| Item coletável (chave determinística) | `scripts/player/item_pickup.gd` |
| Síntese e reprodução de todos os sons (sem assets externos) | `scripts/autoload/audio_director.gd` |
| HUD de jogo (status compacto, integridade, carga e inventário) | `scripts/ui/hud.gd` |
| Indicador de objetivo sob demanda e mapa topográfico | `scripts/ui/nav_hud.gd` |
| Telas de título, pausa com telemetria, morte, vitória e diálogo de semente | `scripts/ui/menu_screen.gd` |
| Estados de jogo, screenshots e testes | `scripts/main.gd` |
| Testes de sistemas procedurais | `scripts/debug/selftest.gd` |
| Shaders PSX / céu / água / ambiente | `shaders/*.gdshader` |

O `GameWorld` mantém dois nós irmãos:

- `WorldRoot` (chunks, água, caverna, máquina, itens) — deslocado pelo floating origin;
- `Player` — recebe o deslocamento inverso, então nunca “teleporta” na tela.

A posição “verdadeira” é sempre `posição local + origin_offset`. Chunks e itens vivem em coordenadas globais verdadeiras; o deslocamento só muda o nó pai.

---

## Decisões procedurais

### 1. Terreno por fBm + curva + 5 faixas

- `FastNoiseLite` do tipo **Perlin**, fractal **fBm** com **5 oitavas**, `persistence = 0.48`, `lacunarity = 2.1`, `noise_scale = 0.0048`, `max_height = 78 m`.
- O ruído é normalizado para 0..1 e passa por uma **Curve** de 6 pontos (planícies largas, encostas suaves, picos raros) antes de virar altura.
- **Faixas:** ÁGUA (< 0.155), AREIA (< 0.215), CAMPO (< 0.56), ROCHA (< 0.84) e ESTRUTURA (≥ 0.84). A faixa define cor, vegetação, onde nascem itens e o que é caminhável.
- Terraços suaves (`terrace_strength = 0.35`, degrau 0.032) criam patamares de concreto nas elevações altas.
- Todos os parâmetros ficam em `TerrainConfig`; mudar a semente ou qualquer campo muda o terreno, manter tudo gera exatamente o mesmo.

### 2. Chunks 5×5 com coordenada global e sem costura

- Chunk de **96 m** = **48 células** de **2 m** (49×49 vértices).
- Sempre **25 chunks** ao redor do jogador (`load_radius = 2`), um construído por frame; no spawn e no load o aquecimento é síncrono para não nascer no vazio. O raio maior cobre 240 m de terreno em cada direção e evita ver o mundo sendo gerado no horizonte.
- Cada chunk é uma `ArrayMesh` própria + `ConcavePolygonShape3D` com colisão.
- Os vértices são amostrados em `chunk_origem + i * 2 m`, **nunca** em coordenada local. Como os chunks vizinhos compartilham a mesma amostra na borda, não existe degrau nem emenda. O selftest compara as alturas da borda oeste/leste (47 valores únicos) e falha se divergirem.
- Chunks que saem da grade são descartados; ao voltar, são reconstruídos com a mesma semente. Itens não coletados voltam; coletados não.

### 3. Floating origin

- Disparado quando a distância horizontal da posição **renderizada** do jogador até a origem passa de **1000 m**.
- O deslocamento é arredondado para múltiplos de **32 m**; `origin_offset` acumula o total, `WorldRoot.position = -origin_offset` e o jogador recebe `-shift`.
- O que se move: todos os chunks, água, caverna, máquina e itens (tudo sob `WorldRoot`) e o jogador em sentido contrário. A posição verdadeira em coordenada global não muda.
- A grade de chunks continua sendo calculada com a coordenada global verdadeira depois do deslocamento. O save grava a posição verdadeira; ao carregar, o offset volta a zero e o mundo é reconstruído nessa posição.
- Teste automatizado: teleporta para 1500 m, verifica que o offset deslocou 1504 m e que a posição verdadeira continuou em 1500 m.

### 4. Cavernas por autômato celular

- Três cavernas por mundo, com entradas em raios crescentes (64–118 m, 210–310 m e 360–500 m da máquina).
- Cada uma usa grade **46×38** células de **2 m** (92×76 m), paredes iniciais ~44%, **5 iterações** da vizinhança de **Moore** (> 4 paredes vira parede, < 4 vira vazio, = 4 permanece) e **flood fill** mantendo apenas a maior região vazia (mínimo de 120 células).
- Entrada no centro da grade: quadrado 5×5 escavado + **corredor garantido** até a célula mais próxima da região principal. Cada poço tem 11,8 m de lado, paredes de concreto, escada de serviço visual e uma plataforma/elevador própria no fundo, que devolve o jogador àquela entrada.
- Teto de 8 m; o piso fica 10 m abaixo da borda da clareira. Cada clareira é achatada localmente em `NoiseField.flatten_areas` e o `ChunkBuilder` escava o poço com `holes[]`.
- O autômato tenta até 6 sementes derivadas por caverna; todas as células vazias são alcançáveis (verificado no selftest).

### 5. Itens por mapa de densidade, com chave e persistência

- Ruído **independente** do terreno (`Simplex Smooth`, semente `seed + 7919`, escala 0.028, 2 oitavas).
- Amostragem de 6×6 pontos por chunk; o item nasce quando a densidade passa de **0.66**, a faixa é caminhável (areia/campo/rocha), a inclinação é baixa e o item está acima da água. No máximo 2 itens por chunk.
- **Dois tipos:** ~66% dos itens são **sucata** (cura 2 de integridade) e ~34% são **munição** da pistola (1–2 por coleta). O jogador começa com 0 munição; a pistola entrega 12 ao ser coletada.
- **Chave determinística:** `"%d:%d:%d:%d" % [semente, chunk_x, chunk_z, índice_da_amostra]`. O índice avança mesmo para itens já coletados, então as chaves dos demais nunca mudam.
- Ao coletar, a chave entra em `WorldState.collected` e o item vai para o inventário. Ao reconstruir o chunk, itens com chave coletada não são instanciados.
- Núcleos usam chaves próprias (`core:semente:índice`), são únicos (1 por slot) e não nascem pelo mapa de densidade.

### 6. Inventário separado da UI

- `Inventory` tem 12 slots, pilha de 99 para sucata e munição, e 1 para núcleo.
- Toda alteração emite `changed`; `WorldState` reemite `inventory_changed`; a HUD só redesenha quando recebe o evento — não varre objetos por frame.
- Adicionar além da capacidade retorna a quantidade que sobrou. A coleta falha com aviso e **o item permanece no chão**.
- Sucata cura 2 de integridade ao ser coletada. Munição alimenta a pistola (1 por disparo).

### 7. Save/load JSON

Arquivo: `user://the_living_machine_save.json` (`%APPDATA%\Godot\app_userdata\The Living Machine\`).

```json
{
  "version": 2,
  "seed": 20251107,
  "collected": ["20251107:0:0:12", "core:20251107:0", "weapon:0"],
  "inventory": [{"id": "sucata", "count": 3}, null],
  "cores": 1,
  "health": 84.0,
  "elapsed": 132.5,
  "has_weapon": true,
  "player": [12.5, 31.2, -8.0]
}
```

- A posição é a **coordenada global verdadeira** (já considerando o offset acumulado).
- Autosave ao coletar núcleo e ao vencer; F5 salva, F9 carrega.
- Carregar reconstrói o mundo a partir da semente, reaplica inventário/chaves/vida/tempo/arma e teleporta o jogador. Se a semente do save for diferente da atual, o mundo atual é descartado e o do save é reconstruído. Saves da versão 1 (sem `has_weapon`) assumem a arma em punho, preservando a compatibilidade.

### 8. Estética PSX

- O mundo 3D é renderizado num `SubViewport` fixo de 426×240 com upscale *nearest*; a janela pode ser redimensionada ou entrar em tela cheia (`F11`) sem alterar o enquadramento (letterbox 16:9 quando necessário).
- A HUD e os menus vivem na janela raiz, fora do `SubViewport`: usam a mesma base lógica de 426×240, mas são rasterizados na resolução nativa da tela. Textos pequenos ficam nítidos e não sofrem o upscale do mundo.
- A interface recebe uma passada PSX própria (`CanvasGroup` + `shaders/ui_psx.gdshader`): dither Bayer, quantização em 8 níveis, dithering reforçado (1,55) e scanlines mais presentes (0,24) na grade lógica de 426×240, sem vinheta, para dar textura sem sacrificar a leitura dos textos.
- Post-process do mundo aplicado somente ao `SubViewportContainer`: **dithering ordenado Bayer 4×4**, quantização em 28 níveis, vinheta, ruído fixo por pixel (sem cintilar com o tempo) e scanlines discretas.
- Vertex snapping nos shaders de terreno, concreto, item, vegetação e grama, com jitter reduzido para estabilizar a imagem sem perder o serrilhado PSX.
- Terreno, água, céu e efeitos continuam sem texturas de imagem: granulação, ferrugem, musgo, juntas de concreto e ondas são procedurais. Os props importados usam as texturas originais dos pacotes, com filtro *nearest* e sem compressão para manter o look PSX.
- **Assentamento e colisão:** cada prop amostra a pegada inteira, apoia a base no ponto mais baixo com leve enterramento e inclina o visual parcialmente para acompanhar o declive. A colisão permanece em pé e cobre **todos os props sólidos dos pools** (blocos de concreto, cactos, monitores e lâmpadas inclusive). A laje da máquina achata 14 m de terreno ao redor para não flutuar em encostas; casas, prédio e ruína já usam sapata/achatamento próprios. Monitores de tubo são centralizados no caixote pelo centro real da carcaça e girados para a área aberta, em vez de ficarem pendurados na frente dele.
- **Sombras e luzes:** o sol usa quatro splits até 95 m, com bias, normal bias, blur e opacidade calibrados para reduzir acne e sombras erradas. As luzes internas de cavernas, casas, prédio, ruína e máquina projetam sombra; as lâmpadas pequenas de fachada continuam sem sombra para não pesar no renderizador Compatibility.
- Inspiração nos shaders públicos de PS1/PSX e no post PSX/CRT de [godotshaders.com](https://godotshaders.com/), reescritos para este projeto.

### 9. Ciclo dia/noite e céu procedural

- Ciclo completo de **540 s** (9 min); começa às ~14:31 para dar tempo de explorar com luz e ver o crepúsculo chegar. `T` avança 1,5 h.
- `DayNightCycle` gira sol e lua, ajusta cor/energia da luz, ambiente, névoa e `background_energy_multiplier`.
- O céu é um `sky shader` sem texturas: gradiente dia → crepúsculo → noite, estrelas quantizadas, sol, lua com crateras, **buraco negro em blocos PSX** (horizonte chapado, anel de fótons duro, disco em cinco faixas e poeira pontilhada), um planeta anelado distante e arcos de uma megaestrutura no horizonte.
- O buraco negro, a megaestrutura e o planeta só aparecem no **fundo da noite**: o shader exige `night_factor` alto e o sol bem abaixo do horizonte. De dia o céu fica limpo, coerente com o resto do jogo.
- A lanterna passou a ser necessária: à noite a luz ambiente cai para ~13% e a lanterna tem alcance de 46 m (energia 7,8). O ciclo (fase e relógio) fica visível no painel de telemetria da pausa.
- O céu usa um caminho barato no `AT_CUBEMAP_PASS` para não pagar o custo do buraco negro em reflexos.

### 10. Água com física e resposta visual

- A água é um volume tóxico, mas o corpo **flutua** (empuxo suavizado) com a cabeça fora da superfície; pular impulsiona para cima e permite sair.
- Movimento na água fica em ~55% da velocidade; não há dano de queda dentro d'água.
- O shader recebe três `ripple_N` (entrada, natação e tempo de vida) e desenha ondas circulares, espuma e manchas de toxina.
- O plano de 1300×1300 m acompanha o jogador em passos de 64 m, então continua sob os pés mesmo após centenas de metros ou depois do floating origin.

### 11. Navegação discreta

- Os feixes verticais foram removidos: quebravam a leitura da megaestrutura e pareciam marcadores de jogo, não parte do mundo.
- A bússola superior e o radar do canto inferior direito também saíram. Durante o jogo a tela fica limpa e o HUD se resume a um painel mínimo no canto superior esquerdo.
- No centro, o **retículo de quatro cantoneiras** só aparece depois que o jogador pega a pistola; sem arma, um retículo permanente sugeriria uma ação que não existe. Ao mirar algo interativo, as cantoneiras se abrem e mudam para âmbar.
- **Segurar `Q`** mostra temporariamente uma **bússola ao redor da mira**: anel graduado, seta para o objetivo mais próximo e uma pílula central com nome e distância. Soltar a tecla esconde tudo.
- O **mapa `M`** continua disponível: miniatura topográfica do terreno, grade de 50 m, escala, lista de alvos, posição do jogador, coordenadas verdadeiras e estado (superfície/subterrâneo, hora).
- Cada tipo de alvo tem uma forma própria: losango para núcleos, triângulo para as cavernas, quadrado para a máquina.
- O mapa é norte-para-cima, usa a posição verdadeira (não a renderizada), acompanha o jogador em passos de 32 m e amplia o alcance em faixas de 300 a 1000 m para continuar mostrando os núcleos e as três cavernas.
- A HUD prioriza a máquina somente quando todos os núcleos já foram coletados.

### 12. Telas e menus

- `MenuScreen` desenha um **terminal de bordo** com fundo, grade, hachura, cantoneiras, título grande, semente, citação, cartão de objetivo, botões com foco e rodapé de controles.
- Título: **RETOMAR ÚLTIMO SAVE**, **NOVA EXPEDIÇÃO (SEMENTE)**, **CONTINUAR SESSÃO ATUAL** ou sair. Pausa: retomar, salvar, carregar, ligar/desligar som, voltar ao título ou sair. Morte: tentar de novo, título ou sair. Vitória: continuar explorando, nova expedição ou sair.
- **Telemetria na pausa:** o menu `Esc` reúne **STATUS** (seguro/alerta/perigo), **NÚCLEOS**, **CICLO** (fase + relógio), **CAMADA** (superfície/subterrâneo) e **POSIÇÃO** (X/Z/Y verdadeiros). Os controles completos ficam no rodapé da pausa.
- **Diálogo de semente:** campo `LineEdit` com filtro numérico (1–99999999), botão de semente aleatória, validação com mensagem de erro, `Enter` confirma e `Esc`/botão cancela.
- Navegação por mouse ou teclado (`Tab`/setas + `Enter`); os botões têm estados normal, hover, foco e pressionado, com sons de foco e seleção. O `SubViewportContainer` usa `MOUSE_FILTER_PASS`, então cliques e movimento chegam à interface e à câmera sem conflito.
- A HUD e os menus usam a base lógica de 426×240, mas são desenhados na janela raiz (fora do `SubViewport` do mundo), na resolução nativa da tela: o texto permanece nítido. Um `CanvasGroup` aplica à interface um passe PSX próprio (dither Bayer, quantização em 8 níveis, dithering e scanlines reforçados na grade lógica), separado do post-process do mundo. `F11` ou o botão **TELA CHEIA** alternam o modo de janela; a composição não muda porque a base lógica continua 426×240 e o upscale do mundo usa letterbox 16:9.
- A **HUD de jogo é mínima**: painel de 96×42 no canto superior esquerdo com `STATUS`, `INTEGRIDADE` (barra de 84 px) e a linha `CARGA x | MUNIÇÃO y`, em que `CARGA` é a sucata e a munição só aparece depois que a pistola está em punho; inventário de 280×132 sob demanda e retículo de quatro cantoneiras apenas quando a pistola está em punho, ampliado durante interação ou `Q`. Nada de bússola, radar, relógio ou dicas de tecla durante a exploração.
- O ícone do projeto (`icon.svg`, e `icon.ico` no executável) é **pixel art 32×32** autoral, ampliada em blocos nítidos: um núcleo âmbar num anel de concreto quebrado, com uma fenda ciano e sinais de vegetação — a mesma ideia do jogo numa silhueta que continua legível em tamanhos pequenos. `tools/build_icon.py` gera as duas versões a partir da mesma grade.
- O nome e a matrícula do integrante aparecem apenas no README/GDD, não dentro do jogo.

### 13. Áudio procedural

- `AudioDirector` (autoload) sintetiza **todos** os sons em buffers `AudioStreamWAV` de 22.050 Hz mono no primeiro uso; nenhum arquivo de áudio é importado.
- Efeitos: passos em terra (3 variações) e na água, pulo, pouso, respingo, coleta de sucata, núcleo, interação, dano, salvar, carregar, vitória, morte, máquina, **disparo/impacto da pistola** e sons de interface (foco, seleção, voltar, negado).
- O seeker tem **rugido em loop 3D** (posicional, 2 s sem emenda), um **alarido** ao detectar o jogador e um **impacto** ao atacar.
- Um drone ambiente de 8 s em loop contínuo toca durante o jogo; pode ser desligado no menu de pausa (`SOM: LIGADO/DESLIGADO`).
- O gerador usa envelopes de ataque/decay, ondas senoidais/quadradas/serra e ruído filtrado; o tom e o volume variam levemente a cada reprodução para evitar repetição mecânica.
- Os sons respeitam a pausa (`PROCESS_MODE_ALWAYS`), mas o mundo continua congelado; o drone ambiente permanece ativo para não deixar a pausa em silêncio total.

### 14. Inimigo: The Rumbling Seeker

- Modelo **The Rumbling Seeker** (GLB, escala 1,15) usado como criatura cega que patrulha pontos próximos de casa e investiga o jogador por som.
- **Animação:** o GLB traz um `AnimationPlayer` com oito clipes in-place — `Idle`, `Walk`, `Run`, `Alert`, `Attack_Left`, `Attack_Right`, `Death` e `Hit`. A IA escolhe o loop de locomoção, ajusta `speed_scale` conforme a velocidade real, dispara `Alert` ao detectar e alterna os ataques esquerdo/direito; o playtest confirma que o `AnimationPlayer` importado está dirigindo o modelo.
- **Detecção:** até 19 m de dia e 31 m à noite andando (a escuridão favorece a criatura). Parado, o alcance cai para 55%; correndo, sobe para 125%. Ao detectar, emite o alarido e passa a caçar a ~6,3–7,2 m/s, mais rápido que o passo e um pouco abaixo do sprint.
- **Ataque:** 16 de dano por toque, com recarga de 1,35 s; empurra o jogador e dispara o flash vermelho da HUD.
- **Limites:** não entra na água, evita as bocas das cavernas e fica restrito à sua camada. Cada criatura de caverna só acorda quando o jogador está **naquela** caverna; a HUD só considera perigo do seeker da mesma camada. Fora de 90 m do jogador (ou em outra camada) ele dorme ancorado em casa, evitando cair em chunks descarregados.
- **Distribuição determinística:** 4 seekers de superfície a 58–170 m da máquina (com 45 m mínimos entre eles) e 1 morador em cada uma das 3 cavernas, no meio do labirinto. Eles não entram no save; ao carregar, são recriados pela semente.
- **Desempenho e testes:** a IA pode ser suspensa por `set_seekers_active(false)`; o playtest desliga os seekers para validar o fluxo de coleta sem combate.

### 15. Pistola e munição

- A pistola é o **modelo GLB `pistol_mp_1.glb`** do PSX Mega Pack, em escala real (~11,5 cm de comprimento) e filtro *nearest*, montado no camera (`player.gd`) com `PISTOL_BASIS` para alinhar cano, empunhadura e espessura.
- O jogador **começa desarmado**. Perto do spawn há uma bancada improvisada com a pistola, uma caixa de munição, um cigarro e um isqueiro. `E` coleta a arma, equipa o modelo, entrega **12 munições** e marca `weapon:0` no save; o item não reaparece depois do load.
- **Hitscan de 22 m** a partir da câmera. Se acertar um Seeker, `Seeker.stun(3.4)` zera a velocidade, cancela a caça e mantém a criatura viva; o `AnimationPlayer` toca `Hit` e depois volta ao `Idle`.
- **Munição:** cada disparo consome 1 munição do inventário. Sem arma ou sem munição, o disparo falha com som de negação. O jogador encontra munição nos chunks e em estoques dentro das construções.
- Na HUD, o painel mostra `CARGA x | MUNIÇÃO y`; a parte da munição só entra na linha depois que a pistola está em punho, então o início da expedição exibe apenas `CARGA 0`.
- O disparo toca `pistol_shot`, o impacto toca `pistol_impact` e um **tracer** curtíssimo (≈0,1 s) liga o cano ao ponto atingido, sem poluir a leitura PSX.
- O consumo e a validação ficam em `GameWorld.fire_stun`, não no jogador, então o teste automatizado exercita o mesmo caminho do jogo.
- A pistola **não mata** e não dá recompensa: ela serve para atravessar uma rota ou ganhar distância, mantendo o seeker como ameaça de posicionamento.

### 16. Assets importados e créditos

Modelos e texturas usados no protótipo (todos com filtro *nearest*):

| Pacote | Uso no jogo | Origem |
|---|---|---|
| **PSX Mega Pack v3.2.1** | Pilares, vigas, paredes, arcos, passarelas, caixotes, barris, tubulações, monitor, lâmpada, vasos, cacto, modelos de sucata, **pistola e munição**, **módulos de construção** (paredes, pisos, janelas, portais, escadas) e **móveis/props** (cama, sofá, mesa, cadeira, armário, estante, vaso sanitário, luminárias, tapete, TV etc.) | Pacote PSX adquirido pelo autor; modelos em `assets/megapack/` |
| **PSX PROPS** | Maleta de circuitos e canivete multiferramenta (variantes de sucata) | Pacote PSX em `assets/psxprops/` |
| **PSX Combat Meds** | Maleta médica (variante de sucata) | Pacote PSX em `assets/psxprops/` |
| **The Rumbling Seeker** | Inimigo | `assets/seeker/` — licença *Asset License 1.0* em `assets/seeker/LICENSE.txt` |

- A licença do seeker permite uso em projetos pessoais/comerciais e atribuição opcional, mas **proíbe redistribuir os arquivos do modelo como pacote isolado**. Os assets estão incluídos apenas como parte do jogo; não os republicar separadamente.
- Para os demais pacotes, consulte os termos originais antes de publicar o projeto ou o build publicamente; os arquivos ficam apenas dentro do jogo.
- O código, o terreno, a caverna, os shaders, a HUD e todo o áudio são autorais e gerados no projeto.
- O pacote `artifacts/` (424 MB) contém os downloads originais e **não** é incluído no build exportado.

### 17. Vegetação procedural

- `VegetationLibrary` monta **nove silhuetas** low-poly por código: duas árvores (uma viva e uma morta com galhos bifurcados), arbusto em lóbulos, samambaia de frondes curvas, pedra pequena, pedra grande, toco, tronco caído e cogumelos. As malhas usam faces planas, cores por vértice e nenhuma textura.
- A **grama** deixou de ser três triângulos gigantes: cada tufo tem oito lâminas de três segmentos, curvas e afiladas, com flores pequenas e cores que escurecem na base. O tufo mede ~0,91 m, usa 180 vértices e é replicado por `MultiMesh` em 24 amostras por chunk.
- O material `vegetation.gdshader` aplica balanço de vento por altura (a cor alpha de cada vértice funciona como máscara), vertex snap PSX e leitura de cor por vértice; `grass.gdshader` faz o mesmo para os tufos, com vento e jitter mais suaves para a imagem não ferver.
- A vegetação nasce em grupos determinísticos por chunk, com proteção de 9 m em volta dos registros de lore, 18 m da máquina, além das bocas dos poços e **fora das áreas das construções e da bancada da pistola**. A base é amostrada na pegada inteira e inclinada conforme a normal. O playtest confirma **922 instâncias** nos 25 chunks, com as nove silhuetas e nenhuma flutuando.
- Árvores, tocos e pedras grandes têm colisão vertical; arbustos, samambaias, troncos caídos, cogumelos e pedras pequenas são atravessáveis para não travar a caminhada.

### 18. Registros de lore

- Cinco registros fixos por semente — carta, pixação, estátua, maquete e diário — são posicionados entre 52 e 118 m da máquina, em terra firme, longe dos núcleos, da caverna e uns dos outros.
- Cada registro tem um prop físico próprio (livro sobre caixote, parede pixada, estátua sem rosto, maquete da máquina com três esferas e diário de campo) e um marcador de interação.
- `E` abre um painel modal na HUD com título e texto. A leitura é marcada em `WorldState.collected` com a chave `lore:<semente>:<id>`, então o save preserva os registros já encontrados; `E`, `Esc` ou `Tab` fecham o painel e devolvem o controle.
- O `ChunkBuilder` recebe os centros de lore antes de montar os chunks, então itens, estruturas, props e vegetação não nascem em cima dos registros.

### 19. Casas, prédio e ruínas

- Quatro construções por semente — **duas casas térreas (8×8 m), um prédio de dois pavimentos (8×12 m) e uma ruína aberta** — são planejadas em `GameWorld._plan_structures` entre 88 e 380 m da máquina, em terreno firme e longe das cavernas, núcleos e registros.
- Cada construção achata localmente o terreno (`NoiseField.flatten_areas`) e entra em `ChunkBuilder.protected_areas`; itens, ruínas procedurais, props e vegetação não nascem dentro da pegada.
- As paredes, pisos, janelas, portais e escadas são módulos GLB do PSX Mega Pack combinados em `BuildNodes._build_house`, `_build_building` e `_build_ruin`. Cada módulo recebe colisão própria, e portais vazados ganham ombreiras/verga invisíveis para não abrir buracos na parede.
- O prédio tem escada de madeira visual e uma **rampa de colisão invisível** (`_add_ramp`, subida 2,6 m) que leva ao segundo pavimento, com piso, paredes e mobiliário próprios.
- O mobiliário usa os props importados: cama, sofá, mesa, cadeiras, armário, estante, vaso sanitário, luminárias, tapete e TV. Os interiores ganharam quadros, vasos, louça, comida enlatada, livro aberto e itens de mesa; as camas têm a cabeceira encostada na parede e travesseiro/livro apoiados no colchão, sem flutuar. Cada casa/prédio/ruína guarda um estoque de munição com chave determinística `structure:<índice>:ammo`, preservado pelo save.
- As construções **não substituem** as ruínas procedurais dos chunks: elas concentram leitura de arquitetura e loot, enquanto o resto do mundo continua aberto.

---

## Testes automatizados

```bash
# Sistemas procedurais: ruído, costura, itens, caverna, inventário, save
godot --headless --path . -- --selftest

# Fluxo jogável completo: spawn, pistola, núcleos sorteados, vitória, save/load, floating
# origin, estruturas, elevador e respawn após o deslocamento de origem
godot --headless --path . -- --playtest
```

Resultado atual: **SELFTEST: OK (0 falhas)** e **PLAYTEST: OK (0 falhas)**. O playtest também confere 922 instâncias de vegetação nos 25 chunks com as nove silhuetas, o tufo de grama de 0,91 m com 180 vértices, os 5 registros de lore, as 8 animações do seeker, 7 seekers (4 de superfície + 1 por caverna), 3 cavernas, um pedestal sob cada encaixe da máquina (o total é sorteado pela semente), 4 construções (124 módulos, 1 rampa), a laje da máquina e os módulos de térreo assentados (medindo a geometria real, pior folga 0,00 m), todos os props sólidos com caixa de colisão e 87 corpos estáticos nos chunks, além do ciclo de coletar a pistola/atirar/gastar munição.

Screenshots (gerados com o jogo em execução):

```bash
godot --path . -- --shot=spawn
godot --path . -- --shot=machine
godot --path . -- --shot=wide
godot --path . -- --shot=entrance
godot --path . -- --shot=cave
godot --path . -- --shot=day
godot --path . -- --shot=dusk
godot --path . -- --shot=night
godot --path . -- --shot=blackhole
godot --path . -- --shot=seeker
godot --path . -- --shot=lore
godot --path . -- --shot=objective
godot --path . -- --shot=inventory
godot --path . -- --shot=map
godot --path . -- --shot=title
godot --path . -- --shot=pause
godot --path . -- --shot=seed
godot --path . -- --shot=house
godot --path . -- --shot=weapon
```

Arquivos em `screenshots/`.

---

## Estados exigidos

| Estado | Como é tratado |
|---|---|
| Jogador cruza a borda do chunk | `ChunkManager.update_grid` troca a grade; colisão já existe antes de o jogador chegar (um chunk por frame, warmup no spawn). |
| Chunk sai e volta | Reconstruído pela mesma semente; itens não coletados reaparecem, coletados não. |
| Item coletado e chunk recriado | A chave está em `collected`; o item não é instanciado. |
| Floating origin durante salto/queda | Só o nó pai e a posição local mudam; `velocity` do `CharacterBody3D` é preservada. |
| Save com semente diferente | `load_game` descarta o mundo atual e reconstrói com a semente do arquivo. |
| Caverna sem entrada/saída | Corredor garantido + elevador em cada uma das 3 cavernas; flood fill mantém a maior região; novas tentativas de semente. |
| Inventário cheio | Coleta falha com mensagem e o item permanece no chão. |
| Munição esgotada | `fire_stun` recusa o disparo sem arma ou sem munição e toca som de negação; a pistola não trava o jogo. |
| Mapa impossível | Busca de núcleos tenta 90 posições por núcleo e usa posição de emergência documentada; cada caverna tenta 6 sementes. |

---

## Build (Windows)

```bash
godot --headless --path . --export-release "Windows Desktop" build/windows/TheLivingMachine.exe
```

Os templates de exportação 4.7.2 precisam estar instalados no Godot. O preset exclui `node_modules/`, `screenshots/`, `artifacts/`, `docs/` e `build/` do pacote.

---

## Documentos

| Arquivo | Conteúdo |
|---|---|
| `README.md` | Visão geral, arquitetura, decisões procedurais e comandos. |
| `docs/GDD.md` | Documento de design (fonte). |
| `docs/TheLivingMachine_GDD.pdf` | GDD em PDF, 6 páginas, A4 (requisito de 3 a 6 páginas). |
| `docs/CHECKLIST.md` | Rastreabilidade dos requisitos e pendências de entrega. |

Para regenerar o PDF depois de editar o GDD:

```bash
python tools/build_gdd_pdf.py
```

O script usa ReportLab e gera `docs/TheLivingMachine_GDD.pdf` com títulos, tabelas e listas formatados.

Para regenerar o ícone pixel art (SVG do projeto + ICO do executável):

```bash
python tools/build_icon.py
```

---

## Limitações conhecidas / próximos passos

- O áudio é todo sintetizado em runtime; não há trilha musical nem mixagem por categoria (apenas volume por efeito e liga/desliga geral).
- As ruínas procedurais combinam blocos de concreto com props importados; as casas, o prédio e a ruína planejada usam módulos GLB e têm interiores navegáveis, mas sem portas funcionais (as portas são visuais).
- O `AnimationPlayer` do seeker cobre locomoção, alerta e ataques, mas não há eventos de dano sincronizados aos clipes: o ataque aplica dano no início do one-shot.
- O painel de lore arquiva a leitura no save, mas não existe um diário navegável para reler os textos depois.
- Sem controle/gamepad mapeado.
- O save é um slot único.
- O céu noturno é fixo no espaço (não gira com as estações); o ciclo é apenas dia/noite.
- O visual foi validado por screenshots automatizados; ajustes finos de cor/iluminação ainda são bem-vindos.

---

## Diferenças em relação ao GDD

| GDD | Implementado | Motivo |
|---|---|---|
| Escopo mínimo com 3 núcleos, máquina e caverna | Entregue e ampliado: 4 a 8 núcleos por semente, 3 cavernas, 7 seekers e pistola com munição | — |
| Escopo desejável com áudio, clima e inimigos | Áudio procedural e 7 seekers implementados; clima não | O seeker foi integrado como ameaça principal; clima fica como próximo passo |
| Múltiplas cavernas | Três cavernas por mundo, com elevador e criatura próprios | Amplia o raio de exploração e usa o mesmo gerador com sementes distintas |
| Texturas procedurais em todos os materiais | Terreno, água, céu e efeitos procedurais; props usam texturas PSX importadas | Mantém identidade PSX e aproveita os pacotes escolhidos |
| Tela de seleção de semente | Diálogo digitável no terminal, com semente aleatória e validação | Substitui a dependência de `--seed` para o jogador final |
| Inimigos simples de perseguição | Seeker cego com patrulha, detecção maior à noite, ataque e áudio 3D | Entrega a fantasia de criatura que caça por som, sem pathfinding complexo |
| HUD com bússola e radar permanentes | HUD mínima (status/integridade/munição), objetivo sob `Q` e telemetria na pausa | Preserva a leitura do mundo e concentra informação secundária no menu `Esc` |
