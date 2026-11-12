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
| Grade 3×3 sempre carregada | `chunk_manager.gd` (`load_radius = 1`, `_refresh_grid`) | playtest: 9 chunks |
| Troca de chunks ao cruzar borda | `chunk_manager.gd` (`update_grid`, `_process`) | playtest + uso manual |
| Costura sem degrau | amostragem global em `chunk_builder.gd` | selftest compara 47 alturas na borda |
| Chunk que sai e volta é idêntico | reconstrução determinística por semente | selftest reconstrói e compara itens |
| Floating origin acima de limite | `world.gd` (`_apply_floating_origin`, limite 1000 m) | playtest: deslocou 1504 m e preservou posição |
| Elevador e respawn após deslocamento | `world.gd` (`_to_local`, `_use_lift`, `respawn_player`) | playtest: elevador volta à superfície e respawn retorna ao spawn em coordenada verdadeira |
| Caverna por autômato celular | `cave_generator.gd` (Moore, 5 iterações) | selftest › caverna |
| Flood fill remove regiões menores | `cave_generator.gd` (`_largest_empty_region`) | selftest: 1091/1091 células alcançáveis |
| Entrada garantida | `cave_generator.gd` (corredor + poço) | selftest: entrada vazia e conectada; playtest coleta núcleo na caverna |
| Itens por mapa de densidade | `chunk_builder.gd` (`_build_items`), `noise_field.gd` (`item_density`) | selftest: itens aparecem |
| Itens só em faixas caminháveis e no chão | `_build_items` (`is_walkable`, `height_at`, slope) | selftest: itens caminháveis |
| Chave determinística `(semente, chunk, índice)` | `_build_items` (`"%d:%d:%d:%d"`) | selftest: chunk reconstruído gera as mesmas chaves |
| Coletados não reaparecem | `WorldState.collected` + `_build_items` | selftest: item coletado não volta |
| Inventário modelo separado da UI | `inventory.gd` + `world_state.gd` | HUD só escuta `inventory_changed` |
| Capacidade e empilhamento | `Inventory.CAPACITY = 12`, `stack_limit` | selftest › inventário |
| Inventário cheio mantém item no chão | `WorldState.collect_item` + `world.gd` | selftest + mensagem na HUD |
| Save JSON com semente, chaves, inventário, posição | `WorldState.to_save` / `apply_save` | selftest › save (ida e volta) |
| Carregar reconstrói o mundo | `GameWorld.load_game` | playtest: mundo reconstruído, 3 núcleos, 9 chunks |
| Estados da tabela | ver `README.md` › Estados exigidos | playtest cobre os principais |
| Props importados em aglomerados determinísticos | `chunk_builder.gd` (`_build_props`), `chunk_manager.gd` (`_add_prop`), `asset_library.gd` (`spawn`) | playtest: 50 props importados no mundo, 60 props rasteiros sem flutuação (pior folga 0,00 m); selftest/import sem erros |
| Dressagem da máquina e da caverna | `world.gd` (`_build_machine_dressing`, `_build_entrance_dressing`) | pórtico, estoque, parede, monitor, passarela, tubulação, escada com trilhos e pedestais dos 3 encaixes |
| Vegetação procedural | `vegetation_library.gd`, `vegetation.gdshader`, `chunk_builder.gd` (`_build_vegetation`), `chunk_manager.gd` (`_add_vegetation`) | playtest: 268 instâncias nos 9 chunks, 6 silhuetas, todas com malha/material e nenhuma flutuando (pior 0,00 m) |
| Buraco negro PSX e gate noturno | `shaders/sky.gdshader` (`black_hole`, `deep`) | blocos de ~0,0135 rad, 5 faixas, anel de fótons duro; visível apenas com noite madura e sol abaixo do horizonte |
| Registros de lore com persistência | `world.gd` (`_plan_lore`, `_build_lore`, `_read_lore`), `hud.gd` (`show_lore`), `main.gd` (`_on_lore_revealed`) | playtest: 5 registros instanciados, todos abrem e são arquivados |
| Animações do seeker | `seeker.gd` (`AnimationPlayer`, `_play_loop`, `_play_once`, `_update_locomotion`) | playtest: 8 clipes disponíveis, inicia em `Idle` e mantém animação ativa |

## Trabalho final

| Requisito | Onde está | Evidência |
|---|---|---|
| Começo comunicado | `menu_screen.gd` + `hud.gd` (`show_title`), `main.gd` | terminal de título com objetivo, semente, botões e controles; **RETOMAR ÚLTIMO SAVE** e **CONTINUAR SESSÃO ATUAL** diferenciados |
| Objetivo | 3 núcleos + máquina | `NÚCLEOS` na telemetria da pausa, seta sob `Q`, mapa `M` e encaixes |
| Fim (vitória) | `world.gd` (`_activate_machine`), `hud.gd` (`show_victory`) | playtest: estado `WON` |
| Fim (derrota) | queda, água tóxica, ataque do seeker, `show_death`, `respawn_player` | teste manual + código |
| Inimigo | `seeker.gd`, `world.gd` (`_build_seekers`, `seeker_*`), `audio_director.gd` | playtest: 3 seekers, superfície + caverna, IA suspensa e perigo 0 |
| Feedback de perigo | `hud.gd` (`_status_label`, `_flash_damage`) | status `SEGURO/ALERTA/PERIGO` + flash vermelho ao levar dano |
| Lanterna reforçada | `player.gd` (`light_energy = 7.8`, `spot_range = 46`) | playtest: energia ≥ 7,5 e alcance ≥ 45 m |
| Navegação sem feixes | `nav_hud.gd`, `world.gd` (`navigation_targets`, `is_player_underground`) | mapa e indicador `Q` desenhados a partir da posição verdadeira |
| Ciclo dia/noite | `day_night.gd`, `shaders/sky.gdshader` | sol/lua, ciclo na telemetria da pausa, `T` avança 1,5 h |
| Água com física | `player.gd` (empuxo), `world.gd` (`_update_water_fx`), `water.gdshader` | flutuação, ondas e dano tóxico |
| Estruturas e props assentados | `chunk_builder.gd` (`_build_structures`, `_build_props`), `asset_library.gd` (`footprint`, `spawn`), `noise_field.gd` (`normal_at`) | sapata enterrada nas ruínas; cada prop amostra a pegada, enterra a base e inclina o visual no declive; playtest: pior folga 0,00 m |
| Telas e menus | `menu_screen.gd`, `hud.gd` | título, pausa, morte e vitória navegáveis por teclado e mouse, com foco, telemetria na pausa e sons de interface |
| Tela cheia e clique de mouse | `project.godot` (base 426×240, `stretch/aspect="keep"`), `scenes/main.tscn` (`SubViewportContainer` com `MOUSE_FILTER_PASS`), `main.gd` (`_toggle_fullscreen`) | playtest: clique aciona botão do menu e movimento do mouse chega à câmera; `F11` registrado |
| Semente digitada | `menu_screen.gd` (`open_seed_dialog`, `_confirm_seed`), `main.gd` (`_new_game(seed)`) | playtest: diálogo abre, semente inválida é rejeitada e fecha |
| Áudio procedural | `audio_director.gd`, `player.gd`, `world.gd`, `seeker.gd`, `main.gd` | playtest: 23 efeitos sintetizados + liga/desliga |
| Assets e licenças | `assets/` (megapack, psxprops, seeker), `asset_library.gd`; créditos no README/GDD | `assets/seeker/LICENSE.txt`; `artifacts/` fora do build |
| Crédito apenas na documentação | README/GDD; nenhum nome/matrícula no jogo | ausência de `Expedito`/`20230041629` em `scripts/` |
| HUD legível | `hud.gd`, `nav_hud.gd` | painel mínimo com rótulos em fonte 6 e contorno 1, mira contextual (interação ou `Q`), bússola de objetivo sob `Q` e mapa topográfico |
| HUD compacta e ícone próprios | `hud.gd` (painel 96×42, barra 84 px, inventário 280×132), `nav_hud.gd` (mira + objetivo sob demanda + mapa), `icon.svg`/`icon.ico` gerados por `tools/build_icon.py` | resolução fixa 426×240 com upscale *nearest* em qualquer tela; ícone pixel art 32×32 autoral no projeto e no `.exe` |
| ≥ 2 conceitos procedurais visíveis | terreno, chunks/floating origin, caverna, itens, céu noturno, vegetação, áudio, lore, distribuição do seeker e dos props | README › Decisões procedurais |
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
- [ ] Gravar vídeo de até 5 minutos (terreno, chunks, caverna, coleta, inventário, save/load, ciclo dia/noite, mapa e encontro com o seeker).
- [x] Gerar o PDF do GDD (3 a 6 páginas): `docs/TheLivingMachine_GDD.pdf` (6 páginas, A4). Regerar com `python tools/build_gdd_pdf.py`.
- [ ] Postar o checkpoint da Atividade 3 no Discord, se ainda aplicável.
- [ ] Revisar visualmente os screenshots em `screenshots/` (dia, crepúsculo, noite, `blackhole`, `lore`, seeker, mapa, título), o ícone pixel art e ajustar iluminação/cor se necessário.
