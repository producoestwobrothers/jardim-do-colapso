# Tracker local — protocolo e operação

Processo auxiliar em Python que é dono da webcam no **modo câmera** do Jardim do
Colapso (V4). Usa MediaPipe (HandLandmarker + FaceLandmarker) e envia os pontos
para o jogo por **UDP em `127.0.0.1`**. Nada sai desta máquina, nada é gravado:
o processo nasce com o jogo (quando o modo câmera é ativado) e morre com ele.

## Como o jogo liga o tracker

`scripts/camera/tracker_client.gd`:

1. Faz `bind` em `127.0.0.1:47610` (dados) e `127.0.0.1:47611` (prévia JPEG).
2. Executa `tracker/.venv/Scripts/python.exe -u tracker/tracker.py --data-port 47610 --preview-port 47611 --log <user://tracker.log> --parent-pid <pid do jogo>`.
3. `--parent-pid` faz o tracker sair sozinho se o jogo morrer (checagem a cada 15 quadros). Ao desligar o modo câmera, o jogo encerra o processo com `taskkill /PID <pid> /T /F`.
4. Estado no jogo: `starting` → `ready` (ao receber `"ready": 1`) ou `error`
   (`"err"` do tracker, timeout de 13 s sem ready, ou 4 s sem dados). Erro abre
   o painel com "Tentar de novo" / "Jogar sem câmera".

Portas ocupadas (outro Jardim aberto no modo câmera) viram erro `porta_ocupada`
antes de lançar o Python.

## Porta de dados (UDP 47610, JSON, ~30 Hz)

Todas as coordenadas estão em **altura de imagem** (`y` em 0..1; `x` e `z` já
multiplicados pelo aspecto `asp`, então `x` vai de 0 a `asp`). A imagem é
**espelhada** (como num espelho: a mão direita aparece do lado direito da tela).

```json
{"t": 0, "ready": 1, "camera": 0}
{"t": 0, "err": "no_camera", "msg": "Nenhuma camera disponivel (ou em uso por outro programa)."}
{"t": 1234, "asp": 1.3333,
 "h": [{"l": "R", "s": 0.983, "p": [x0,y0,z0, x1,y1,z1, ... x20,y20,z20]}],
 "f": {"ok": 1, "m": [16 floats], "k": [[x,y], [x,y], [x,y], [x,y], [x,y]]}}
```

- `h`: lista de 0 a 2 mãos, 21 landmarks do MediaPipe HandLandmarker (pulso 0,
  polegar 1–4, indicador 5–8, médio 9–12, anelar 13–16, mínimo 17–20).
  `l` = mão (`L`/`R`/`?`), `s` = confiança.
- `f`: rosto. `ok: 0` quando não há rosto. `k` tem 5 pontos-chave na ordem
  **testa (10), queixo (152), lateral esquerda (234), lateral direita (454),
  nariz (1)**. `m` é a matriz de transformação facial 4×4 (linha a linha, 16
  floats) — reservada para uso futuro; o jogo usa só `k`.
- Códigos de saída do tracker: `0` normal, `2` modelos ausentes/falha ao
  carregar (`no_model`), `3` nenhuma câmera (`no_camera`), `4` câmera parou
  durante o uso (`no_camera`).

## Porta de prévia (UDP 47611, JPEG binário, ~15 Hz)

Um datagrama = um JPEG (320×180 por padrão, qualidade 62, já espelhado). O jogo
decodifica e desenha na prévia com o esqueleto das mãos e os 5 pontos do rosto.

## Opções de linha de comando

| Opção | Padrão | Para que serve |
|---|---|---|
| `--data-port` | 47610 | porta UDP de dados |
| `--preview-port` | 47611 | porta UDP da prévia JPEG |
| `--camera` | -1 | índice da webcam; `-1` varre 0..4 e prefere imagem colorida |
| `--width` / `--height` | 640 / 480 | resolução de captura |
| `--fps` | 30 | quadros por segundo alvo |
| `--preview` | 1 | 0 desliga o envio da prévia |
| `--preview-fps` / `--preview-width` | 15 / 320 | taxa e largura da prévia |
| `--model-dir` | `tracker/models` | pasta dos `.task` |
| `--delegate` | auto | `auto` tenta GPU (WebGPU) e cai para CPU; `gpu`; `cpu` |
| `--log` | vazio | grava log com horário |
| `--parent-pid` | 0 | PID do jogo; sai quando ele morre |
| `--max-seconds` | 0 | encerra sozinho depois de N segundos (0 = infinito) |
| `--stats` | 1 | imprime fps/inferência a cada 3 s no log |
| `--replay` | vazio | grava cada payload recebido em JSONL (fixture para testes) |

## Desempenho e escolhas (medidas nesta máquina)

- **MSMF** como backend (DSHOW abre, mas fica em ~19,8 fps; MSMF ~29,9 fps).
- **Delegate GPU** do MediaPipe (WebGPU): ~29,8 fps com inferência ~21 ms
  (mão ~? + rosto ~?); em CPU puro a mão leva ~46 ms e o rosto ~27 ms.
  `auto` cai para CPU sozinho se a GPU falhar no início ou em runtime.
- Webcam índice 0 = ASUS FHD (colorida). Índice 1 costuma ser a câmera virtual do
  OBS (imagem preta/azul); `looks_color()` rejeita imagens cinza (ex.: IR do
  Windows Hello).
- O tracker não interpreta gestos: quem transforma landmarks em gestos é o
  `GestureEngine`/`HeadPose` no jogo (veja `tests/test_gestures.gd`).

## Teste manual (fora do jogo)

Use portas alternativas para não conflitar com o jogo:

```powershell
tracker\.venv\Scripts\python.exe -u tracker\tracker.py --max-seconds 8 --preview 0 --data-port 47699 --preview-port 47698 --log "$env:TEMP\tracker-teste.log"
Get-Content "$env:TEMP\tracker-teste.log"
```

O log mostra a câmera escolhida, o delegate, a resolução real e linhas
`fps=... infer=... maos=... rosto=...` a cada 3 s.

## Preparação do ambiente (`preparar.ps1`)

Rode uma vez (ou de novo se apagar `.venv`/`models`):

```powershell
powershell -ExecutionPolicy Bypass -File tracker\preparar.ps1
```

O script:

1. Cria `tracker/.venv` com Python 3.11 (`%USERPROFILE%\.local\bin\python3.11.exe`,
   `uv\python\...3.11...`, `py -3.11` ou `python` 3.11/3.12 do PATH).
2. Instala `mediapipe==1.5.0`, `opencv-contrib-python==5.1.0.95`, `numpy==2.4.6`.
3. Baixa os modelos pelo `dl.ps1` e confere o SHA-256:
   - `models/hand_landmarker.task` — `fbc2a30080c3c557093b5ddfc334698132eb341044ccee322ccf8bcf3607cde1`
   - `models/face_landmarker.task` — `64184e229b263107bc2b804c6625db1341ff2bb731874b0bcc2fe6544e0bc9ff`

`.venv/`, `models/` e `__pycache__/` **não são versionados**.

> **Distribuição:** por enquanto o tracker roda local a partir do projeto
> (o jogo procura `tracker/` ao lado do executável ou na raiz do projeto). O zip
> final com o tracker embutido (Python + modelos) fica para quando o jogo for
> fechado — veja `AGENTS.md`.
