# Jardim do Colapso - versoes, build e publicacao online

## Canais

| Canal | Branch | Onde aparece | Quando usar |
| --- | --- | --- | --- |
| **oficial** | `main` | [Releases - Latest](https://github.com/producoestwobrothers/jardim-do-colapso/releases/latest) | versao estavel, aprovada, link fixo para o amigo |
| **teste** | `teste` | [Pre-releases](https://github.com/producoestwobrothers/jardim-do-colapso/releases) (tag `*-teste.*`, marcada Pre-release) | desenvolvimento e testes antes de promover |

- Repositorio: https://github.com/producoestwobrothers/jardim-do-colapso
- Link fixo da versao oficial (sempre aponta para a Latest): https://github.com/producoestwobrothers/jardim-do-colapso/releases/latest
- O jogo e **single-player**: cada um baixa o zip, extrai e roda `JardimDoColapso.exe` (Windows x64 com Vulkan).

## Pastas

```
E:\PROJETOS\jardim-do-colapso\
  project.godot, main.tscn, scripts\, shaders\, icon.svg   fonte do jogo (versionada no git)
  README.md, VERSIONAMENTO.md, AGENTS.md                    documentacao (versionada)
  export_presets.cfg                                        preset de export Windows (versionado)
  Jogar.bat, Abrir no Editor.bat                            atalhos locais (usam tools\)
  ferramentas\
    build.ps1        checagem headless + demo + export + zip + atual.json
    publicar.ps1     cria tag, faz push e publica o Release no GitHub
    promover.ps1     merge teste -> main, build oficial e publica
  versoes\           NAO versionado (gitignore); guarda os builds e o estado local
    atual.json       versao oficial e de teste atuais + links + sha256
    oficial\vX.Y.Z\  JardimDoColapso.exe, zip, NOTAS.md, build.json
    teste\vX.Y.Z-teste.N\ ...
    _logs\           logs de checagem, demo, export e notas de release
  tools\             NAO versionado; Godot 4.8 + export templates (.tpz)
  capturas\          NAO versionado; PNGs das demos (regeneraveis)
```

## Ciclo de um update (exemplo: personagens novos em `0.2.0`)

1. Trabalhe no branch `teste`:
   ```powershell
   cd E:\PROJETOS\jardim-do-colapso
   git switch teste
   # ... editar, testar ...
   git add -A; git commit -m "Personagens: Corvo e Relampago"
   ```
2. Gere e valide o build de teste (roda parse headless, demos automaticas por kit com 32/20/18 capturas + demo `maos` com 22, export Windows e zip):
   ```powershell
   .\ferramentas\build.ps1 -Canal teste -Versao 0.2.0-teste.1
   ```
3. Se quiser que o amigo ja teste online, publique o pre-release:
   ```powershell
   .\ferramentas\publicar.ps1 -Canal teste -Versao 0.2.0-teste.1 -Notas "Personagens Corvo e Relampago, correcoes X e Y"
   ```
4. Quando voce aprovar ("esta certinho, sem bugs"), promova para oficial:
   ```powershell
   .\ferramentas\promover.ps1 -Versao 0.2.0 -Notas "Primeira leva de personagens: Corvo e Relampago"
   ```
   O `promover.ps1` faz merge `teste` -> `main`, roda o build oficial com as mesmas checagens, cria a tag `v0.2.0`, faz push e publica o Release marcado como **Latest**. O link oficial continua o mesmo (`/releases/latest`).
5. Volte a desenvolver no `teste` (o script ja retorna para ele sincronizado com o `main`).

## Regras

- **Nunca** commitar direto em `main`; desenvolvimento sempre em `teste`. `main` so recebe merge via `promover.ps1`.
- **Nunca** force push, nem reaproveitar tag/release ja publicada: para corrigir, gere a proxima versao (`0.2.0-teste.2` ou `0.2.1`).
- Versionamento SemVer: teste com sufixo (`0.2.0-teste.1`), oficial sem sufixo (`0.2.0`).
- `git push` e publicacao em Release so com o pedido/ok do Gerson.
- `tools/`, `.godot/`, `versoes/` e `capturas/` ficam fora do git; o progresso do codigo vive nos commits e tags, e os builds ficam em `versoes\`.
- Rollback: a versao oficial anterior continua em `versoes\oficial\vX.Y.Z\` e nos Releases antigos do GitHub; para voltar, publique um release novo a partir da tag anterior (nao apague Release).

## O que o build verifica

- Checagem headless do projeto (`--headless --quit-after 2`) sem `SCRIPT ERROR`/`Parse Error`/`ERROR:`.
- Demos automaticas por kit (1600x900, audio Dummy, cada uma em processo separado): `-- --demo` (Vazio, 32 capturas), `-- --demo=corvo` (Corvo, 20), `-- --demo=relampago` (Relampago, 18) e `-- --demo=maos` (modo camera com maos/rosto sinteticos, sem webcam, 22): exit 0, contagem exata de PNGs e linha final com `timescale=1.00`, `cinematic=false`, `locked=false`, `heroi=vazio` em vazio/maos e `heroi=<kit>` nos demais; a demo `maos` tambem exige `[demo] maos: resumo` com `gatilhos=[1,4,2,1,1]`, `cancelamentos=[0,1,0,0,0]` e `calibrada=true`.
  Use `-PularDemo` apenas em teste rapido; o build oficial sai por `promover.ps1` (demo roda por padrao).
- Export Windows x64 com PCK embutido: um unico `JardimDoColapso.exe`; zip com o mesmo nome dentro de `versoes\<canal>\v<versao>\`.
- SHA-256 registrado em `versoes\atual.json`, `NOTAS.md` e nas notas do Release.

## Export templates (uma vez por maquina)

Os templates do Godot 4.8 ficam em `%APPDATA%\Godot\export_templates\4.8.stable\`.
O `.tpz` baixado via `dl.ps1` esta em `tools\Godot_v4.8-stable_export_templates.tpz` (ignorado pelo git).
Se trocar de maquina, baixe de novo pelo `dl.ps1` e extraia a pasta `templates\` para `%APPDATA%\Godot\export_templates\4.8.stable\`.

## Estado atual neste disco

- `versoes\atual.json` mostra a versao oficial e a de teste vigentes, com link, commit e sha256.
- `versoes\_logs\` guarda os logs de cada build (parse, demo, export, release).
