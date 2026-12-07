# Checklist de requisitos

Rastreabilidade entre os critérios das atividades e o código deste protótipo.

## Atividade 3 — Mundo procedural

| Requisito | Onde está | Evidência |
|---|---|---|
| fBm com ≥ 3 oitavas | `noise_field.gd` (`FRACTAL_FBM`, 5 oitavas) | `--selftest` › ruído |
| Curva de altura antes da altura final | `terrain_config.gd` (`height_curve`), `noise_field.gd` (`_curve_sample`) | inspeção + selftest |
| ≥ 4 faixas (água, areia, campo, rocha) | `noise_field.gd` (`BAND_*`, `band_for_norm`) | selftest encontra 4 faixas |
| Parâmetros expostos e determinísticos | `terrain_config.gd` (`@export`) | selftest: mesma semente = mesma altura; semente diferente = terreno diferente |
| Cada chunk é malha própria | `chunk_builder.gd` (`ArrayMesh`), `chunk_manager.gd` | selftest › chunks |
| Grade 5×5 sempre carregada | `chunk_manager.gd` (`load_radius = 2`, `_refresh_grid`) | playtest: 25 chunks |
| Troca de chunks ao cruzar borda | `chunk_manager.gd` (`update_grid`, `_process`) | playtest percorre 44 passos e confirma a grade acompanhando o jogador |
| Costura sem degrau | amostragem global em `chunk_builder.gd` | selftest compara 47 alturas na borda |
| Chunk que sai e volta é idêntico | reconstrução determinística por semente | selftest reconstrói e compara itens |
| Floating origin acima de limite | `world.gd` (`_apply_floating_origin`, limite 1000 m) | playtest: deslocou 1504 m e preservou posição |
| Elevador e respawn após deslocamento | `world.gd` (`_to_local`, `_use_lift`, `respawn_player`) | playtest: elevador de cada caverna volta à entrada correspondente e respawn retorna ao spawn em coordenada verdadeira |
| Cavernas por autômato celular | `cave_generator.gd` (Moore, 5 iterações), `world.gd` (`caves`, `CAVE_COUNT = 3`) | selftest › caverna; playtest: 3 cavernas planejadas |
| Flood fill remove regiões menores | `cave_generator.gd` (`_largest_empty_region`) | selftest: 1091/1091 células alcançáveis |
| Entrada garantida | `cave_generator.gd` (corredor + poço) | selftest: entrada vazia e conectada; playtest coleta núcleos em duas cavernas |
| Itens por mapa de densidade | `chunk_builder.gd` (`_build_items`), `noise_field.gd` (`item_density`) | selftest: itens aparecem |
| Itens só em faixas caminháveis e no chão | `_build_items` (`is_walkable`, `height_at`, slope) | selftest: itens caminháveis |
| Chave determinística `(semente, chunk, índice)` | `_build_items` (`"%d:%d:%d:%d"`) | selftest: chunk reconstruído gera as mesmas chaves |
| Coletados não reaparecem | `WorldState.collected` + `_build_items` | selftest: item coletado não volta |
| Inventário modelo separado da UI | `inventory.gd` + `world_state.gd` | HUD só escuta `inventory_changed` |
| Capacidade e empilhamento | `Inventory.CAPACITY = 12`, `stack_limit` | selftest › inventário |
| Inventário cheio mantém item no chão | `WorldState.collect_item` + `world.gd` | selftest + mensagem na HUD |
| Save JSON com semente, chaves, inventário, posição, arma e total de núcleos | `WorldState.to_save` / `apply_save` | selftest › save (ida e volta, `has_weapon`, `total_cores` e compatibilidade v1) |
| Carregar reconstrói o mundo | `GameWorld.load_game` | playtest: mundo reconstruído, total sorteado de núcleos, 25 chunks |
| Estados da tabela | ver `README.md` › Estados exigidos | playtest cobre os principais |
| Props importados em aglomerados determinísticos | `chunk_builder.gd` (`_build_props`), `chunk_manager.gd` (`_add_prop`), `asset_library.gd` (`spawn`, `COLLISION`) | playtest: 129 props importados no mundo, 125 props rasteiros sem flutuação (pior folga 0,00 m) e a geometria real medida também assenta no terreno; todos os props sólidos têm caixa de colisão e os 87 props de chunk têm corpo estático |
| Dressagem da máquina e das cavernas | `world.gd` (`_build_machine_dressing`, `_build_entrance_dressing`, `_screen_on_crate`) | pórtico, estoque, parede, monitor, passarela, tubulação, escada com trilhos e um pedestal por encaixe; dressing repetido em cada caverna; monitores centralizados no caixote pelo centro real da carcaça |
| Vegetação e grama procedurais | `vegetation_library.gd`, `vegetation.gdshader`, `grass.gdshader`, `chunk_builder.gd` (`_build_vegetation`, `_build_grass`), `chunk_manager.gd` (`_add_vegetation`, `_build_grass_mesh`) | playtest: 922 instâncias nos 25 chunks, 9 silhuetas, todas com malha/material e nenhuma flutuando (pior 0,00 m); tufo de grama com 0,91 m e 180 vértices |
| Sombras e luzes coerentes | `world.gd` (sol com 4 splits até 95 m, `_interior_light`), `day_night.gd`, `terrain.gdshader`, `concrete.gdshader` | luz per-pixel no terreno/concreto, bias/normal bias calibrados, luzes internas com sombra e fachadas sem sombra para custo |
| Buraco negro PSX e gate noturno | `shaders/sky.gdshader` (`black_hole`, `deep`) | blocos de ~0,0135 rad, 5 faixas, anel de fótons duro; visível apenas com noite madura e sol abaixo do horizonte |
| Registros de lore com persistência | `world.gd` (`_plan_lore`, `_build_lore`, `_read_lore`), `hud.gd` (`show_lore`), `main.gd` (`_on_lore_revealed`) | playtest: 5 registros instanciados, todos abrem e são arquivados |
| Animações do seeker | `seeker.gd` (`AnimationPlayer`, `_play_loop`, `_play_once`, `_update_locomotion`) | playtest: 8 clipes disponíveis, inicia em `Idle` e mantém animação ativa |

## Trabalho final

| Requisito | Onde está | Evidência |
|---|---|---|
| Começo comunicado | `menu_screen.gd` + `hud.gd` (`show_title`), `main.gd` | terminal de título com objetivo, semente, botões e controles; **RETOMAR ÚLTIMO SAVE** e **CONTINUAR SESSÃO ATUAL** diferenciados |
| Objetivo | 4 a 8 núcleos sorteados por semente + máquina | `NÚCLEOS x/y` na telemetria da pausa, seta sob `Q`, mapa `M` e encaixes |
| Fim (vitória) | `world.gd` (`_activate_machine`), `hud.gd` (`show_victory`) | playtest: estado `WON` |
| Fim (derrota) | queda, água tóxica, ataque do seeker, `show_death`, `respawn_player` | teste manual + código |
| Inimigo | `seeker.gd`, `world.gd` (`_build_seekers`, `seeker_*`), `audio_director.gd` | playtest: 7 seekers (4 de superfície + 1 por caverna), caça com desistência por tempo/distância, tremor/áudio de perseguição, IA suspensa e perigo 0 |
| Feedback de perigo | `hud.gd` (`_status_label`, `_flash_damage`) | status `SEGURO/ALERTA/PERIGO` + flash vermelho ao levar dano |
| Pistola coletável e jogador desarmado no início | `player.gd` (`PISTOL_BASIS`, `set_armed`, `has_weapon`), `world.gd` (`_build_weapon_pickup`, `_collect_weapon`), `item_pickup.gd` (`is_weapon`), `world_state.gd` (`has_weapon`) | playtest: começa desarmado e sem munição, coleta a pistola perto do spawn, recebe 12 de munição e a mira aparece |
| Pistola com munição | `player.gd` (`_fire`), `world.gd` (`fire_stun`, `_spawn_tracer`), `seeker.gd` (`stun`) | playtest: atordoa sem matar, cada disparo consome uma munição e o tracer é gerado |
| Casas, prédio e ruína | `world.gd` (`_plan_structures`, `_build_house`, `_build_building`, `_build_ruin`, `_add_ramp`), `chunk_builder.gd` (`protected_areas`) | playtest: 4 estruturas, 124 módulos arquitetônicos e 1 rampa; mobiliário, quadros, vasos, louça, livro aberto e itens de mesa; lotes de munição com chave no save |
| Lanterna reforçada e desligada no início | `player.gd` (`_flashlight_on = false`, `light_energy = 7.8`, `spot_range = 46`) | playtest: lanterna invisível no spawn, energia ≥ 7,5 e alcance ≥ 45 m |
| Navegação sem feixes | `nav_hud.gd`, `world.gd` (`navigation_targets`, `cave_index_at`) | mapa móvel e indicador `Q` desenhados a partir da posição verdadeira; retículo em jogo |
| Ciclo dia/noite | `day_night.gd`, `shaders/sky.gdshader` | sol/lua, ciclo na telemetria da pausa, `T` avança 1,5 h |
| Água com física | `player.gd` (empuxo), `world.gd` (`_update_water_fx`), `water.gdshader` | flutuação, ondas e dano tóxico |
| Ruínas e props assentados | `chunk_builder.gd` (`_build_structures`, `_build_props`), `asset_library.gd` (`footprint`, `spawn`, `COLLISION`), `noise_field.gd` (`flatten_areas`, `normal_at`) | laje da máquina e construções achatam o terreno; cada prop amostra a pegada, enterra a base e inclina o visual no declive; playtest mede a geometria real (pior folga 0,00 m), confere colisão de todos os sólidos e 87 corpos estáticos nos chunks |
| Telas e menus | `menu_screen.gd`, `hud.gd` | título, pausa, morte e vitória navegáveis por teclado e mouse, com foco, telemetria na pausa e sons de interface |
| Tela cheia e clique de mouse | `project.godot` (base 426×240, `stretch/aspect="keep"`), `scenes/main.tscn` (`SubViewportContainer` com `MOUSE_FILTER_PASS`), `main.gd` (`_toggle_fullscreen`) | playtest: clique aciona botão do menu e movimento do mouse chega à câmera; `F11` registrado |
| Semente digitada | `menu_screen.gd` (`open_seed_dialog`, `_confirm_seed`), `main.gd` (`_new_game(seed)`) | playtest: diálogo abre, semente inválida é rejeitada e fecha |
| Áudio procedural | `audio_director.gd`, `player.gd`, `world.gd`, `seeker.gd`, `main.gd` | playtest: 25 efeitos sintetizados (inclui disparo/impacto da pistola) + liga/desliga |
| Assets e licenças | `assets/` (megapack, psxprops, seeker), `asset_library.gd`; créditos no README/GDD | `assets/seeker/LICENSE.txt`; `artifacts/` fora do build |
| Crédito apenas na documentação | README/GDD; nenhum nome/matrícula no jogo | ausência de `Expedito`/`20230041629` em `scripts/` |
| HUD legível | `hud.gd`, `nav_hud.gd`, `shaders/ui_psx.gdshader` | painel mínimo com rótulos em fonte 6 e contorno 1, desenhado na janela raiz em resolução nativa e com passe PSX próprio via `CanvasGroup` (8 níveis, dither 1,55 e scanlines 0,24); retículo de quatro cantoneiras só com a pistola em punho (ampliado ao mirar interação ou `Q`), bússola de objetivo sob `Q`, mapa topográfico móvel e barra de fôlego sob a mira (só ao cansar) |
| HUD compacta e ícone próprios | `hud.gd` (painel 96×42, barra 84 px, linha `CARGA \| MUNIÇÃO`, inventário 280×132), `nav_hud.gd` (retículo + objetivo sob demanda + mapa), `icon.svg`/`icon.ico` gerados por `tools/build_icon.py` | mundo em 426×240 com upscale *nearest*; HUD/menus na janela raiz em resolução nativa; munição só aparece com a arma em punho; ícone pixel art 32×32 autoral no projeto e no `.exe` |
| Post-process restrito ao mundo | `shaders/post_psx.gdshader`, `main.gd` (`_build_post_process` aplica o material no `Retro`, HUD na raiz) | dither/quantização/vinheta/scanlines aplicados à textura do SubViewport; HUD e menus ficam fora, com apenas o passe suave do `CanvasGroup` |
| ≥ 2 conceitos procedurais visíveis | terreno, chunks/floating origin, cavernas, itens, céu noturno, vegetação, áudio, lore, distribuição do seeker e dos props | README › Decisões procedurais |
| Escopo mínimo cumprido | ver checklist acima | testes automatizados |
| Escopo desejável: áudio e inimigo | `audio_director.gd`, `seeker.gd` | seeker com patrulha, caça por som e áudio 3D |
| Roda sem erros | — | `--selftest` e `--playtest` com 0 falhas |
| Diferenças documentadas | `README.md` › Diferenças em relação ao GDD | — |
| Build | `export_presets.cfg` + comando no README | `build/windows/TheLivingMachine.exe` |

## Comandos de verificação

```bash
godot --headless --path . --import
godot --headless --path . -- --selftest
godot --headless --path . -- --playtest
```

## Pendências de entrega (não técnicas)

- [x] Preencher nome/matrícula no README e no GDD: **Expedito Hebert — 20230041629**.
- [ ] Gravar vídeo de até 5 minutos (terreno, chunks, três cavernas, coleta dos núcleos sorteados, pistola/munição, construções, inventário, save/load, ciclo dia/noite, mapa e encontro com os seekers).
- [x] Gerar o PDF do GDD (3 a 6 páginas): `docs/TheLivingMachine_GDD.pdf` (6 páginas, A4). Regerar com `python tools/build_gdd_pdf.py`.
- [ ] Postar o checkpoint da Atividade 3 no Discord, se ainda aplicável.
- [ ] Revisar visualmente os screenshots em `screenshots/` (dia, crepúsculo, noite, `blackhole`, `lore`, seeker, mapa, título, `house`, `weapon`), o ícone pixel art e ajustar iluminação/cor se necessário.
