# Jardim do Colapso - regras para agentes

- Jogo em **Godot 4.8** (Forward+), 100% procedural, em `E:\PROJETOS\jardim-do-colapso`. Engine local em `tools\Godot_v4.8-stable_win64.exe` / `..._console.exe`.
- **Canais:** branch `main` = versao oficial (estavel); branch `teste` = desenvolvimento. Nunca commitar direto em `main`: cada update nasce e e commitado em `teste`.
- **Build de teste:** `.\ferramentas\build.ps1 -Canal teste -Versao X.Y.Z-teste.N` (roda checagem headless, demos `-- --demo` 32 capturas, `-- --demo=corvo` 20 e `-- --demo=relampago` 18 em processos separados, export Windows e zip em `versoes\teste\`).
- **Publicar teste:** `.\ferramentas\publicar.ps1 -Canal teste -Versao X.Y.Z-teste.N -Notas "..."` (cria tag, push e Release Pre-release no GitHub).
- **Promover para oficial:** `.\ferramentas\promover.ps1 -Versao X.Y.Z -Notas "..."` (merge `teste` -> `main`, build oficial com demo, tag `vX.Y.Z`, push e Release Latest). So promover com ok explicito do Gerson de que a versao de teste esta aprovada.
- **Nunca** usar force push nem reaproveitar tag/release; correcao = nova versao. `git push` e publicacao online so com ok do Gerson.
- **Nao versionar:** `tools/`, `.godot/`, `versoes/`, `capturas/` (ja estao no `.gitignore`). Nao mover `tools\` para fora: `Jogar.bat` e `Abrir no Editor.bat` dependem dele.
- Detalhes do fluxo, pastas e links online: `VERSIONAMENTO.md`. Controles e poderes: `README.md`.
- Demos automaticas (cada kit num processo): `tools\Godot_v4.8-stable_win64_console.exe --path . --resolution 1600x900 --audio-driver Dummy -- --demo` (Vazio, 32 capturas), `-- --demo=corvo` (20) e `-- --demo=relampago` (18); `JARDIM_SHOTS=<pasta>` muda o destino das capturas; nos kits Corvo e Relampago a linha `[demo] fim:` traz `heroi=<kit>`.
- Maquina com 15,6 GB: jobs longos (demo/export/publicacao) podem rodar com `background: true`; um render/jogo por vez.
