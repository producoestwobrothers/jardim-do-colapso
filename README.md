# Jardim do Colapso

Fatia jogável em **Godot 4.8** (Forward+) de um mago em terceira pessoa num jardim/vila estilizado,
com câmera cinematográfica e cinco poderes colossais que destroem o cenário de verdade
(154 estruturas destrutíveis: casas, torre, moinho, ruínas, flores gigantes, árvores e rochas).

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

Ao abrir, clique na janela para capturar o mouse. `Esc` solta o mouse (`Esc` de novo fecha o jogo).

## Controles

| Tecla | Ação |
| --- | --- |
| `W A S D` | Mover |
| Mouse | Câmera |
| `Espaço` | Pulo duplo |
| `Shift` | Dash / impulso |
| `1` | **Vazio** (ultimate): domínio de colapso que suga e despedaça a vila |
| `2` ou botão esquerdo | **Colapso Púrpura**: segure para carregar, solte para lançar o orbe |
| `3` ou botão direito | **Atração**: orbe que puxa tudo para o centro e implode |
| `4` | **Repulsão**: onda de choque que arranca o que está em volta |
| `5` | **Meteoro**: rocha colossal cai do céu no ponto mirado |
| `R` | Restaurar o mundo (reconstrói tudo) |
| `Esc` | Soltar o mouse |

## Poderes e tempos

| Poder | Recarga | Comportamento |
| --- | --- | --- |
| Vazio (ultimate) | 15 s | Câmera cinematográfica em órbita, letterbox, câmera lenta; domo de energia com núcleo negro, anéis de acreção e ondas que rasgam estruturas em até 20,5 m; colapso final com cratera, fireball, choque e debris. |
| Colapso Púrpura | 2,6 s | Carga de 1,45 s; o orbe atravessa o cenário e explode ao atingir o alvo (ou o chão), destruindo estruturas num raio de até ~14 m no carregamento máximo. |
| Atração | 7 s | Orbe viaja até o ponto mirado, abre uma zona de sucção de 1,65 s que arranca e puxa estruturas, depois implode e colapsa. |
| Repulsão | 5 s | Onda de choque em cone/raio de 13,5 m à frente do mago, arrancando pilares, casas, árvores e flores. |
| Meteoro | 10 s | Rocha em chamas cai em 1,35 s sobre o ponto mirado; impacto com fireball, onda de choque, cratera, hitstop e tremor. |

As barras de baixo mostram os cinco espaços, o estado (pronto / carregando / recarga) e o tempo restante.
O contador no canto superior direito mostra o percentual de destruição e as estruturas vivas (`N de 154`).

## O que tem no mundo

- Terreno procedural com colinas, rio, ponte de madeira, estradas e floresta ao redor.
- Vila no centro: 7 casas, 2 barracas, poço, moinho de vento e torre de pedra a leste.
- Ruínas A (oeste, junto à colina) e Ruínas B (leste): pilares, lintéis e blocos.
- Jardim de flores gigantes ao sul e árvores/rochas espalhadas.
- Destruição real: cada estrutura vira escombros físicos (shards), deixa cratera e levanta poeira;
  o Vazio ainda arranca e absorve os destroços.

## Demo automática (as capturas em `capturas\`)

O jogo tem um modo demonstração que encena e fotografa os cinco poderes em 32 quadros (1600×900):

```powershell
tools\Godot_v4.8-stable_win64_console.exe --path . --resolution 1600x900 --audio-driver Dummy -- --demo
```

As imagens vão para `capturas\` (ou para a pasta definida em `JARDIM_SHOTS`). O roteiro está em
`scripts/demo.gd`; os disparos usam espera por estado (distância do orbe, tempo do domínio, queda do
meteoro etc.), não por relógio, para a captura sair sempre no momento certo.

Sequência: chegada → Colapso Púrpura nas Ruínas A → Vazio na vila → Meteoro na torre/casas a leste →
Atração no jardim → Repulsão nas Ruínas B → vista final da ponte.

## Estrutura

```
project.godot           configuração do projeto (1600x900, Forward+, cena principal main.tscn)
main.tscn               cena única: raiz + main.gd
scripts/
  main.gd               orquestrador: ambiente/céu/glow/SSAO/neblina/ACES, shards, crateras, slowmo, hitstop, flash, shake
  world.gd              cenário procedural, colisores, relevo, ponte, crateras (class_name World)
  player.gd             mago CharacterBody3D, câmera SpringArm, câmera cinematográfica, aim_point
  powers.gd             os 5 poderes, carga, domínio do Vazio, projéteis, impactos
  fx.gd                 fábrica de efeitos: explosões, fireballs, ondas, partículas, rastros, luzes
  post_fx.gd            pós-processamento: aberração, blur radial, distorção, flash, grain, vinheta, shock
  hud.gd                painel de ajuda, slots de poder, banner do poder, contador, letterbox
  destructible.gd       estrutura destrutível (shards, som, integridade)
  audio.gd              sons procedurais (síntese na hora, sem arquivos)
  util.gd               utilidades (altura do terreno, meshes, materiais)
  demo.gd               modo demonstração/captura
shaders/                energy, void_dome, post, terrain, water, rock, ring, flag, aura
capturas/               32 PNGs da última demo
tools/                  Godot 4.8 stable (win64)
```

## Notas

- Para gerar o `.exe` independente (sem depender da pasta `tools\`) use `ferramentas\build.ps1`; os
  *export templates* do Godot 4.8 ficam em `%APPDATA%\Godot\export_templates\4.8.stable\`. O `Jogar.bat`
  continua rodando o projeto direto pela pasta `tools\`.
- `JARDIM_DEMO=1` no ambiente também dispara a demo; `JARDIM_SHOTS=<pasta>` muda o destino das capturas.
- Qualidade: ~165 fps em 1600×900 na RTX 5050 Laptop.
