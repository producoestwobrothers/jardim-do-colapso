[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][ValidateSet('oficial', 'teste')][string]$Canal,
    [Parameter(Mandatory = $true)][string]$Versao,
    [string]$Notas = ''
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$tag = "v$Versao"
$buildDir = Join-Path $Root "versoes\$Canal\$tag"
$zip = Join-Path $buildDir "JardimDoColapso-$tag-win64.zip"
$infoPath = Join-Path $buildDir 'build.json'
if (-not (Test-Path -LiteralPath $zip)) {
    throw "Zip nao encontrado: $zip. Rode ferramentas\build.ps1 -Canal $Canal -Versao $Versao antes."
}
if (-not (Test-Path -LiteralPath $infoPath)) { throw "build.json nao encontrado: $infoPath." }
$info = Get-Content -Raw -LiteralPath $infoPath -Encoding UTF8 | ConvertFrom-Json

$gitTop = [string](& git -C $Root rev-parse --show-toplevel 2>$null)
if ($LASTEXITCODE -ne 0 -or -not $gitTop) { throw "Projeto nao e um repositorio git: $Root" }
$branch = ([string](& git -C $Root rev-parse --abbrev-ref HEAD)).Trim()
$status = @(& git -C $Root status --porcelain)
if ($status.Count -gt 0) { throw "Working tree tem alteracoes nao commitadas. Faca commit antes de publicar." }
if ($Canal -eq 'oficial' -and $branch -ne 'main') {
    throw "Release oficial deve ser publicado do branch main (atual: $branch)."
}
if ($Canal -eq 'teste' -and $branch -ne 'teste') {
    throw "Release de teste deve ser publicado do branch teste (atual: $branch)."
}

Push-Location $Root
try {
    $repo = [string](& gh repo view --json nameWithOwner --jq '.nameWithOwner' 2>$null)
    if ($LASTEXITCODE -ne 0 -or -not $repo) { throw "Repositorio GitHub nao encontrado (remote origin configurado?)." }
    $repo = $repo.Trim()
    Write-Output "[publicar] repo=$repo canal=$Canal tag=$tag"

    $tagExists = $false
    & git -C $Root rev-parse -q --verify "refs/tags/$tag" *> $null
    if ($LASTEXITCODE -eq 0) { $tagExists = $true }
    $head = ([string](& git -C $Root rev-parse HEAD)).Trim()
    if ($tagExists) {
        $tagCommit = ([string](& git -C $Root rev-list -n 1 $tag)).Trim()
        if ($tagCommit -ne $head) {
            throw "Tag $tag ja existe em outro commit ($($tagCommit.Substring(0, 7))). Crie uma versao nova."
        }
    } else {
        & git -C $Root tag -a $tag -m "Jardim do Colapso $tag ($Canal)"
        if ($LASTEXITCODE -ne 0) { throw "Falha ao criar tag $tag." }
        Write-Output "[publicar] tag $tag criada em $($head.Substring(0, 7))"
    }

    $oldEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $null = & gh release view $tag 2>$null
    $releaseExists = ($LASTEXITCODE -eq 0)
    $ErrorActionPreference = $oldEap
    if ($releaseExists) {
        throw "Release $tag ja existe no GitHub. Nao reutilize versao/tag; gere a proxima versao."
    }

    $oldEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    & git -C $Root push -u origin $branch 2>&1 | ForEach-Object { Write-Output "[publicar] git: $_" }
    $pushBranchRc = $LASTEXITCODE
    $pushTagRc = -1
    if ($pushBranchRc -eq 0) {
        & git -C $Root push origin $tag 2>&1 | ForEach-Object { Write-Output "[publicar] git: $_" }
        $pushTagRc = $LASTEXITCODE
    }
    $ErrorActionPreference = $oldEap
    if ($pushBranchRc -ne 0) { throw "git push do branch $branch falhou (exit=$pushBranchRc)." }
    if ($pushTagRc -ne 0) { throw "git push da tag $tag falhou (exit=$pushTagRc)." }

    $sha = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower()
    $zipMB = [math]::Round((Get-Item -LiteralPath $zip).Length / 1MB, 1)
    $lines = @()
    $lines += '## Jardim do Colapso - build Windows x64'
    $lines += ''
    if ($Notas) { $lines += $Notas; $lines += '' }
    if ($Canal -eq 'oficial') {
        $lines += "**Canal:** OFICIAL (estavel) - release marcada como Latest. Link fixo: https://github.com/$repo/releases/latest"
    } else {
        $lines += "**Canal:** TESTE (pre-release - pode ter bugs). A versao oficial fica em https://github.com/$repo/releases/latest"
    }
    $lines += ''
    $lines += "**Versao:** $tag | **Commit:** $($info.commit) | **Gerado em:** $($info.gerado_em)"
    $lines += ''
    $lines += '### Como jogar'
    $lines += "1. Baixe o arquivo ``JardimDoColapso-$tag-win64.zip`` abaixo e extraia em uma pasta."
    $lines += '2. Clique duas vezes em `JardimDoColapso.exe`.'
    $lines += '3. Requisitos: Windows 10/11 x64 com GPU Vulkan (testado em RTX 5050 Laptop). Clique na janela para capturar o mouse; Esc solta o mouse (Esc de novo fecha).'
    $lines += ''
    $lines += '### Controles'
    $lines += '| Tecla | Acao |'
    $lines += '| --- | --- |'
    $lines += '| WASD / Mouse | Mover / camera |'
    $lines += '| V | Pulo duplo |'
    $lines += '| Espaco | Dash / impulso |'
    $lines += '| Shift (segurar) | Voar: decola e sobe; soltar paira no ar |'
    $lines += '| Ctrl (segurar) | Descer voando (ao encostar no chao, pousa) |'
    $lines += '| 1 a 5 | Tecnicas do personagem atual |'
    $lines += '| Botao esquerdo | Ataque basico do personagem (segure para repetir) |'
    $lines += '| Botao direito (segurar) | Mirar em 1a pessoa; solte para voltar a 3a pessoa |'
    $lines += '| Tab | Troca de personagem |'
    $lines += '| R | Restaurar o mundo (154 estruturas) |'
    $lines += ''
    $lines += '### Verificacao deste build'
    $lines += "- Checagem headless: $($info.checagem)"
    $lines += "- Demo automatica: $($info.demo)"
    $lines += "- Export Windows: $($info.export)"
    $lines += "- SHA-256 do zip: ``$sha``"
    $lines += "- Tamanho do zip: $zipMB MB"
    $lines += ''
    $lines += 'Single-player. Historico e fluxo de versoes: VERSIONAMENTO.md no repositorio.'
    $body = $lines -join "`n"
    $notesFile = Join-Path $Root "versoes\_logs\release-$tag.md"
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [IO.File]::WriteAllText($notesFile, $body, $utf8)

    $title = if ($Canal -eq 'oficial') { "$tag - Oficial" } else { "$tag - Teste" }
    $oldEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    if ($Canal -eq 'oficial') {
        $out = & gh release create $tag $zip --title $title --notes-file $notesFile --latest 2>&1
    } else {
        $out = & gh release create $tag $zip --title $title --notes-file $notesFile --prerelease --latest=false 2>&1
    }
    $rc = $LASTEXITCODE
    $ErrorActionPreference = $oldEap
    $out | ForEach-Object { Write-Output "[publicar] $_" }
    if ($rc -ne 0) { throw "gh release create falhou (exit=$rc)." }

    $oldEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $relJson = & gh release view $tag --json url,isPrerelease,assets 2>$null
    $relRc = $LASTEXITCODE
    $ErrorActionPreference = $oldEap
    if ($relRc -ne 0 -or -not $relJson) { throw "Nao foi possivel confirmar o release $tag no GitHub." }
    $rel = ($relJson | ConvertFrom-Json)
    $link = if ($Canal -eq 'oficial') { "https://github.com/$repo/releases/latest" } else { [string]$rel.url }
    Write-Output "[publicar] release=$($rel.url) prerelease=$($rel.isPrerelease) assets=$($rel.assets.Count)"
    Write-Output "[publicar] link ${Canal}: $link"

    $atualPath = Join-Path $Root 'versoes\atual.json'
    if (Test-Path -LiteralPath $atualPath) {
        $atual = Get-Content -Raw -LiteralPath $atualPath -Encoding UTF8 | ConvertFrom-Json
        $agora = (Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz')
        if ($Canal -eq 'oficial') {
            $atual.oficial.link = $link
            $atual.oficial.publicado = $agora
        } else {
            $atual.teste.link = $link
            $atual.teste.publicado = $agora
        }
        $atual.atualizado = $agora
        [IO.File]::WriteAllText($atualPath, ($atual | ConvertTo-Json -Depth 6), $utf8)
    }
} finally {
    Pop-Location
}
