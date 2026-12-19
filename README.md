# Jardim do Colapso

Fatia jogável em **Godot 4.8** (Forward+) em terceira pessoa num jardim/vila estilizado, com câmera
cinematográfica e **três personagens**, cada um com 5 técnicas: o **Mago do Vazio** (o kit original),
o **Corvo** (corvos, chama negra e avatar colossal) e o **Relâmpago** (kunai marcado, teletransporte e
cortes de relâmpago). Tudo destrói o cenário de verdade em 154 estruturas destrutíveis (casas, torre,
moinho, ruínas, flores gigantes, árvores e rochas).

Projeto 100% procedural: sem assets externos, sem editor. Tudo é gerado por código (GDScript + shaders)
na inicialização.

## Jogar online (baixar)

- **Versão oficial (estável):** https://github.com/producoestwobrothers/jardim-do-colapso/releases/latest
- **Versão de teste (pode ter bugs):** https://github.com/producoestwobrothers/jardim-do-colapso/releases (tags `*-teste.*`, marcadas *Pre-release*)
- Baixe o `.zip`, extraia em uma pasta e rode `JardimDoColapso.exe` (Windows 10/11 x64 com GPU Vulkan). O jogo é **single-player**.
- Repositório e histórico: https://github.com/producoestwobrothers/jardim-do-colapso

Organização de versões (branch `teste` → aprovação → branch `main` + Release oficial), scripts em
`ferramentas\` e builds em `versoes\`: veja [`VERSIONAMENTO.md`](VERSIONAMENTO.md).

## Como jogar (local)

- Clique duas vezes em **`Jogar.bat`** (abre o jogo direto, usando o Godot 4.8 em `tools\`).
- Para mexer no projeto: **`Abrir no Editor.bat`**.
- Requisitos: Windows com GPU Vulkan (testado numa RTX 5050 Laptop). Se preferir rodar na mão:

```powershell
tools\Godot_v4.8-stable_win64.exe --path .
```

Ao abrir, o jogo mostra o **menu inicial**: escolha **Jogar sem câmera** (WASD + mouse + teclas 1–5)
ou **Jogar com câmera (mãos + cabeça)**. Em jogo, `Esc` abre a pausa (Continuar, trocar de modo ou
Sair) e o mouse é capturado de novo. O modo escolhido fica salvo em `user://camera.cfg` como sugestão
para a próxima abertura.

## Controles

Os controles de teclado e mouse funcionam sempre, inclusive no modo câmera (modo híbrido).

| Tecla | Ação |
| --- | --- |
| `W A S D` | Mover |
| Mouse | Câmera |
| `V` | Pulo duplo |
| `Espaço` | Dash / impulso |
| `Shift` (segurar) | Voar: decola e sobe; soltar paira no ar |
| `Ctrl` (segurar) | Descer voando (ao encostar no chão, pousa) |
| `1`–`5` | Técnicas do personagem atual (slots 1 a 5) |
| Botão esquerdo | Ataque básico do personagem (segure para repetir; cada um tem o seu) |
| Botão direito (segurar) | Mirar em 1ª pessoa; solte para voltar à 3ª pessoa |
| `Tab` | Troca de personagem: Vazio → Corvo → Relâmpago |
| `R` | Restaurar o mundo (reconstrói tudo) |
| `Esc` | Pausa / menu (Continuar, trocar de modo, Sair) |

Teclas extras no **modo câmera**: `H` mostra/esconde a guia de gestos, `C` recalibra a cabeça
(centraliza o olhar) e `P` alterna o tamanho da prévia da webcam.

## Modo câmera (V4)

Com a webcam, o jogo ganha duas entradas novas sem tirar nenhuma das antigas:

- **Cabeça = mira.** Inclinar/girar a cabeça soma com o mouse no olhar (câmera e ponto mirado).
  O jogo se autocalibra na pose neutra em ~0,45 s ao abrir (tecla `C` recalibra) e ignora
  micro-movimentos (zona morta). O giro lateral é contido de propósito: pequenos ajustes de olhar
  para o lado não mexem a câmera, só uma virada de cabeça de verdade gira (até ~1,3 rad/s).
  Cima/baixo continua na mesma resposta. Andar continua sendo só no `WASD`.
- **Mãos = 5 gestos = 5 técnicas** do personagem atual (os mesmos slots das teclas `1`–`5`):

| Gesto | Slot | Como fazer |
| --- | --- | --- |
| Duas mãos lado a lado | `1` | Mãos abertas, palmas à frente, lado a lado (sem encostar) na altura do peito; segure ~0,4 s |
| Punho fechado → abrir | `2` | Feche o punho e segure para carregar; abra a mão para lançar. Sumir com a mão cancela a carga sem disparar |
| Pinça | `3` | Polegar + indicador encostados por ~0,15 s |
| Empurrão | `4` | Palma aberta na frente do peito, crescendo em direção à câmera (empurra para frente) |
| Arremesso | `5` | Palma aberta ao lado da cabeça; desça a mão rápido até a altura do ombro/peito (movimento de arremessar) |

Os gestos usam o tempo real do tracker (~30 Hz) e têm trava curta (~0,3 s) depois de cada disparo:
só um gesto dispara por vez (ordem de prioridade: punho > pinça > arremesso > empurrão > duas
mãos), enquanto o punho carrega os outros ficam suspensos e, com as duas mãos lado a lado no
peito, o empurrão fica suspenso — evita emendar ou roubar técnicas. O rótulo do gesto em
andamento aparece na prévia (com a palma ao lado da cabeça: "desça rápido"; com uma mão só no
peito: "traga a outra mão"). O gatilho reconhecido aparece em destaque acima da prévia (slot +
gesto), os 3 últimos ficam no rodapé da prévia e cada disparo/cancelamento sai no log do jogo como
`[camera] gesto ...`.

O tracker local (Python + MediaPipe) roda como processo auxiliar e envia os pontos por UDP em
`127.0.0.1` (nada sai da máquina). Na primeira vez, prepare o ambiente:
`powershell -ExecutionPolicy Bypass -File tracker\preparar.ps1` (cria `tracker\.venv` e baixa os
modelos com conferência de SHA-256). O zip oficial ainda **não embute** o tracker: por enquanto o
modo câmera roda a partir da pasta do projeto (`Jogar.bat`); no zip, sem o rastreador, o jogo abre
normalmente no menu e oferece jogar sem câmera. Detalhes do protocolo: [`tracker/PROTOCOLO.md`](tracker/PROTOCOLO.md).

Se a câmera não abrir (em uso por outro programa, ausente ou sem permissão), o jogo mostra o erro e
oferece **Tentar de novo** ou **Jogar sem câmera**. O modo câmera só é suspenso automaticamente nas
técnicas com câmera cinematográfica, pausa e menus.


## Ataques básicos e mira

- **Botão esquerdo** — ataque básico do personagem atual (clique ou segure para repetir), com dano pequeno em área:
  - **Vazio — Orbe Menor:** orbe púrpura em linha reta com rastro; explode em área de ~1,9 m.
  - **Corvo — Pena Sombria:** projétil carmesim/negro mais rápido, com penas e revoada curta no impacto (~1,7 m).
  - **Relâmpago — Faísca:** raio instantâneo no ponto mirado (até 40 m), o mais rápido dos três (~1,6 m).
- **Botão direito (segurar)** — mira em 1ª pessoa: a câmera passa para os olhos do mago com a mira no centro, leve zoom e limite maior de olhar para cima/baixo; ataque básico e técnicas miram por ela. Ao soltar, a câmera volta suavemente para a 3ª pessoa.

## Voo

- Segure `Shift` para decolar e subir (funciona do chão ou no ar); ao soltar, o mago **paira** na altura em que parou.
- Segure `Ctrl` para descer; ao encostar no chão o voo termina e a movimentação normal volta.
- Técnicas com câmera cinematográfica (Vazio, Avatar Colossal, Redemoinho Relâmpago) não derrubam quem está voando: o mago continua pairando na mesma altura durante e depois da técnica.
- O **dash** passou para `Espaço` e o **pulo duplo** para `V`. Ataque básico, mira em 1ª pessoa e as 5 técnicas continuam funcionando voando.
- Há um teto de altura (~85 m) para não sair do cenário.

## Poderes e tempos

Cada personagem tem 5 técnicas nas teclas `1`–`5`, com recargas próprias; as barras de baixo mostram os espaços do kit atual.

**Mago do Vazio** (kit original, preservado)

| Tecla | Poder | Recarga | Comportamento |
| --- | --- | --- | --- |
| `1` | Vazio (ultimate) | 15 s | Câmera cinematográfica em órbita, letterbox, câmera lenta; domo de energia com núcleo negro, anéis de acreção e ondas que rasgam estruturas em até 20,5 m; colapso final com cratera, fireball, choque e debris. |
| `2` | Colapso Púrpura | 2,6 s | Segure para carregar (1,45 s) e solte: o orbe atravessa o cenário e explode ao atingir o alvo (ou o chão), destruindo estruturas num raio de até ~14 m no carregamento máximo. |
| `3` | Atração | 7 s | Orbe viaja até o ponto mirado, abre uma zona de sucção de 1,65 s que arranca e puxa estruturas, depois implode e colapsa. |
| `4` | Repulsão | 5 s | Onda de choque em cone/raio de 13,5 m à frente do mago, arrancando pilares, casas, árvores e flores. |
| `5` | Meteoro | 10 s | Rocha em chamas cai em 1,35 s sobre o ponto mirado; impacto com fireball, onda de choque, cratera, hitstop e tremor. |

**Corvo** (inspirado em illusionista de corvos; paleta carmesim/preta)

| Tecla | Poder | Recarga | Comportamento |
| --- | --- | --- | --- |
| `1` | Avatar Colossal | 16 s | Constructo gigante espectral ergue-se sobre o alvo, desce a lâmina colossal em câmera lenta (0,24x) e explode numa cratera de ~14 m, destruindo num raio de ~17 m. |
| `2` | Bola de Fogo | 3 s | Segure (até 1,1 s) para carregar e solte: projétil flamejante com rastro; impacto com explosão, cratera e destruição em área de até ~8,7 m. |
| `3` | Genjutsu dos Corvos | 8 s | Marca o alvo com anel e revoada de corvos em espiral; o rasgo central destrói estruturas num raio de ~9 m. |
| `4` | Chama Negra | 7 s | Abre uma zona de fogo que pulsa 8 vezes em ~3,4 s, incendiando e derrubando o que estiver em volta (raio de 6,5 m). |
| `5` | Clones de Corvos | 6 s | Três clones espectrais avançam em leque e explodem em penas e corvos, cada um numa cratera de 4,6 m. |

**Relâmpago** (inspirado em ninja veloz; paleta azul/dourada)

| Tecla | Poder | Recarga | Comportamento |
| --- | --- | --- | --- |
| `1` | Redemoinho Relâmpago | 15 s | Câmera cinematográfica com slowmo: 4 cortes relâmpago em sequência em volta do alvo, com afterimages, e trovão central que abre cratera de ~10 m e destrói num raio de ~11 m. |
| `2` | Kunai da Marca | 6 s | Segure para carregar de 1 a 5 kunais (1,4 s para 5/5) e solte: saem todos num único disparo num leque aberto (~82° com 5 kunais) até o ponto mirado (até 70 m). Cada kunai crava no chão e deixa uma marca de relâmpago permanente (até 5 cravadas ao mesmo tempo; a marca só sai quando usada pelo Teletransporte ou substituída pela mais antiga). |
| `3` | Teletransporte | 1 s × 5 usos · depois 10 s | Salta instantaneamente até a marca de kunai mais próxima do ponto mirado pela mira (a marca usada é consumida), com rastro de relâmpago, afterimage e impacto em raio de 4,4 m. Tem 5 usos com recarga curta de 1 s entre eles; depois do 5º uso, uma recarga longa de 10 s restaura os 5 usos. Sem marca, avisa e não gasta uso. |
| `4` | Lâmina Relâmpago | 4,5 s | Corte instantâneo em linha (até 55 m) na direção da mira, rasgando o chão em crateras e destruindo num corredor de 3,4 m para cada lado. |
| `5` | Clones Relâmpago | 8 s | Três clones espectrais atravessam o alvo em sequência, cada um com um corte em linha que rasga o chão e destrói em área. |

O contador no canto superior direito mostra o percentual de destruição e as estruturas vivas (`N de 154`).

## O que tem no mundo

- Terreno procedural com colinas, rio, ponte de madeira, estradas e floresta ao redor.
- Vila no centro: 7 casas, 2 barracas, poço, moinho de vento e torre de pedra a leste.
- Ruínas A (oeste, junto à colina) e Ruínas B (leste): pilares, lintéis e blocos.
- Jardim de flores gigantes ao sul e árvores/rochas espalhadas.
- Destruição real: cada estrutura vira escombros físicos (shards), deixa cratera e levanta poeira;
  o Vazio ainda arranca e absorve os destroços.

## Demos automáticas (capturas em `capturas\`)

O jogo tem um modo demonstração por personagem, com espera por estado (distância do orbe, tempo do
domínio, queda do meteoro etc.) para a captura sair sempre no momento certo:

| Comando (`... --`) | Personagem | Capturas |
| --- | --- | --- |
| `--demo` | Mago do Vazio (roteiro original) | 32 |
| `--demo=corvo` | Corvo | 20 |
| `--demo=relampago` | Relâmpago | 18 |
| `--demo=maos` | Modo câmera (mãos/rosto sintéticos, sem webcam) | 22 |

```powershell
tools\Godot_v4.8-stable_win64_console.exe --path . --resolution 1600x900 --audio-driver Dummy -- --demo
tools\Godot_v4.8-stable_win64_console.exe --path . --resolution 1600x900 --audio-driver Dummy -- --demo=corvo
tools\Godot_v4.8-stable_win64_console.exe --path . --resolution 1600x900 --audio-driver Dummy -- --demo=relampago
tools\Godot_v4.8-stable_win64_console.exe --path . --resolution 1600x900 --audio-driver Dummy -- --demo=maos
```

Também dá para abrir direto num modo: `-- --modo=sem` ou `-- --modo=camera` (pula o menu inicial).
Para um teste rápido do modo câmera com a webcam de verdade, `-- --modo=camera --smoke-camera=8`
mostra o estado do tracker/gestos no console e fecha sozinho.

A demo `--demo=maos` passa mãos e rosto sintéticos pelo mesmo caminho do modo câmera
(`HandFeatures` → `GestureEngine`/`HeadPose` → `Powers`), prova os 5 gestos no Vazio, o cancelamento
do punho, o Corvo e o Relâmpago, e termina com `heroi=vazio` e resumo `[demo] maos: resumo`.

As imagens vão para `capturas\` (ou para a pasta definida em `JARDIM_SHOTS`). O roteiro está em
`scripts/demo.gd`; a linha final `[demo] fim:` informa estruturas vivas, FPS, `timescale`, `cinematic`,
`locked` e shards (nos kits Corvo e Relâmpago traz também `heroi=<kit>`; o Vazio preserva a linha original).

Sequência do Vazio: chegada → Colapso Púrpura nas Ruínas Oeste → Vazio na vila → Meteoro na torre/casas
a leste → Atração no jardim → Repulsão nas Ruínas Leste → vista final da ponte.
Corvo: genjutsu na vila → chama negra a leste → clones no jardim → bola de fogo nas Ruínas Oeste →
avatar colossal nas Ruínas Leste → vista final. Relâmpago: disparo único de 5 kunais + teletransporte para
a marca mais próxima da mira na vila → lâmina nas Ruínas Oeste → clones no jardim → redemoinho nas Ruínas Leste → vistas finais.

## Estrutura

```
project.godot           configuração do projeto (1600x900, Forward+, cena principal main.tscn)
main.tscn               cena única: raiz + main.gd
scripts/
  main.gd               orquestrador: ambiente/céu/glow/SSAO/neblina/ACES, shards, crateras, slowmo, hitstop, flash, shake
  world.gd              cenário procedural, colisores, relevo, ponte, crateras (class_name World)
  characters.gd         catálogo dos 3 personagens: nome, tema, paleta e os 5 slots de cada kit
  mage_model.gd         construtor do mago procedural reutilizado pelo player, clones e avatar
  player.gd             mago CharacterBody3D, voo (Shift/Ctrl), pulo duplo (V), dash (Espaço), câmera SpringArm 3ª/1ª pessoa (mira), câmera cinematográfica, aim_point, paleta e blink
  powers.gd             maestro dos kits: cria as 5 habilidades e o ataque básico do personagem, input, cooldowns, troca com Tab
  basic_attack.gd       ataque básico do botão esquerdo (orbe do Vazio, pena do Corvo, faísca do Relâmpago)
  abilities/            uma skill por arquivo (classe base Ability + 5 do Vazio, 5 do Corvo, 5 do Relâmpago)
  fx.gd                 fábrica de efeitos: explosões, fireballs, ondas, partículas, penas/corvos, relâmpagos, rastros
  post_fx.gd            pós-processamento: aberração, blur radial, distorção, flash, grain, vinheta, shock
  hud.gd                painel de ajuda dinâmico, slots do kit, banner do poder, contador, letterbox
  destructible.gd       estrutura destrutível (shards, som, integridade)
  audio.gd              sons procedurais (síntese na hora, sem arquivos)
  util.gd               utilidades (altura do terreno, meshes, materiais)
  demo.gd               modo demonstração/captura (roteiros Vazio, Corvo, Relâmpago e mãos/câmera)
  menu.gd               menu inicial, pausa e erro da câmera (GameMenu)
  camera/               modo câmera: tracker_client.gd (UDP + processo Python), head_pose.gd (cabeça = mira),
                        hand_features.gd, hand_pose_builder.gd, gesture_engine.gd (5 gestos → slots),
                        camera_controls.gd (orquestra/suspende/dispara), camera_overlay.gd (prévia/esqueleto/guia)
shaders/                energy, void_dome, post, terrain, water, rock, ring, flag, aura
tests/                  test_gestures.gd (headless: gestos, trava/prioridade, cabeça, features e builder),
                        test_menu.gd (menu inicial, pausa/Esc, troca de modo e erro da câmera),
                        test_timing.gd (tempo real do modo câmera ao vivo x fps do jogo)
tracker/                tracker.py (MediaPipe local), PROTOCOLO.md, preparar.ps1
capturas/               PNGs da última demo
tools/                  Godot 4.8 stable (win64)
```

## Notas

- Para gerar o `.exe` independente (sem depender da pasta `tools\`) use `ferramentas\build.ps1`; os
  *export templates* do Godot 4.8 ficam em `%APPDATA%\Godot\export_templates\4.8.stable\`. O `Jogar.bat`
  continua rodando o projeto direto pela pasta `tools\`.
- `JARDIM_DEMO=1` no ambiente também dispara a demo; `JARDIM_SHOTS=<pasta>` muda o destino das capturas.
- Qualidade: ~165 fps em 1600×900 na RTX 5050 Laptop.
