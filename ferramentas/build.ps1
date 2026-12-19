[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][ValidateSet('teste', 'oficial')][string]$Canal,
    [Parameter(Mandatory = $true)][string]$Versao,
    [string]$Notas = '',
    [switch]$PularDemo
)

$ErrorActionPreference = 'Stop'

function Invoke-GodotLogged {
    param([string]$Exe, [string[]]$Arguments, [string]$LogPath)
    $oldEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & $Exe @Arguments *> $LogPath
        return $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $oldEap
    }
}

$Root = Split-Path -Parent $PSScriptRoot
$GodotConsole = Join-Path $Root 'tools\Godot_v4.8-stable_win64_console.exe'
if (-not (Test-Path -LiteralPath $GodotConsole)) { throw "Godot console nao encontrado: $GodotConsole" }

if ($Versao -notmatch '^\d+\.\d+\.\d+(-[0-9A-Za-z][0-9A-Za-z.\-]*)?$') {
    throw "Versao invalida: '$Versao'. Use SemVer, ex.: 0.2.0-teste.1"
}
if ($Canal -eq 'oficial' -and $Versao -match '-') {
    throw "Versao oficial nao pode ter sufixo pre-release: $Versao"
}
if ($Canal -eq 'teste' -and $Versao -notmatch '-teste\.\d+$') {
    throw "Versao de teste deve terminar em -teste.N (ex.: 0.2.0-teste.1)"
}

$gitTop = [string](& git -C $Root rev-parse --show-toplevel 2>$null)
if ($LASTEXITCODE -ne 0 -or -not $gitTop) { throw "Projeto nao e um repositorio git: $Root" }
$branch = ([string](& git -C $Root rev-parse --abbrev-ref HEAD)).Trim()
$status = @(& git -C $Root status --porcelain)
if ($status.Count -gt 0) { throw "Working tree tem alteracoes nao commitadas. Faca commit antes do build." }
if ($Canal -eq 'oficial' -and $branch -ne 'main') {
    throw "Build oficial deve rodar no branch main (atual: $branch). Use ferramentas\promover.ps1."
}
if ($Canal -eq 'teste' -and $branch -ne 'teste') {
    throw "Build de teste deve rodar no branch teste (atual: $branch)."
}

$template = Join-Path $env:APPDATA 'Godot\export_templates\4.8.stable\windows_release_x86_64.exe'
if (-not (Test-Path -LiteralPath $template)) {
    throw "Export template ausente: $template. Veja VERSIONAMENTO.md (secao Export templates)."
}
if (-not (Test-Path -LiteralPath (Join-Path $Root 'export_presets.cfg'))) {
    throw "export_presets.cfg nao encontrado em $Root"
}

$commit = ([string](& git -C $Root rev-parse --short HEAD)).Trim()
$tag = "v$Versao"
$buildDir = Join-Path $Root "versoes\$Canal\$tag"
$logDir = Join-Path $Root 'versoes\_logs'
New-Item -ItemType Directory -Force -Path $buildDir, $logDir | Out-Null
Get-ChildItem -LiteralPath $buildDir -File -ErrorAction SilentlyContinue | Remove-Item -Force

Write-Output "[build] $Canal $tag | branch=$branch commit=$commit"

# 1) Checagem headless (parse/compilacao de scripts e shaders)
$parseLog = Join-Path $logDir "$Canal-$tag-parse.log"
$parseExit = Invoke-GodotLogged -Exe $GodotConsole -Arguments @('--headless', '--path', $Root, '--quit-after', '2') -LogPath $parseLog
$parseBad = Select-String -LiteralPath $parseLog -Pattern 'SCRIPT ERROR|Parse Error|Compile Error|ERROR:|Failed to load' -Quiet -ErrorAction SilentlyContinue
if ($parseBad) { throw "Checagem headless encontrou erros. Veja $parseLog" }
Write-Output "[build] checagem headless OK (exit=$parseExit)"

# 2) Demos automaticas por kit (processos separados; estado final limpo)
$demoCases = @(
    @{ Kit = 'vazio'; Arg = '--demo'; Esperado = 32; Heroi = 'vazio' },
    @{ Kit = 'corvo'; Arg = '--demo=corvo'; Esperado = 20; Heroi = 'corvo' },
    @{ Kit = 'relampago'; Arg = '--demo=relampago'; Esperado = 18; Heroi = 'relampago' },
    @{ Kit = 'maos'; Arg = '--demo=maos'; Esperado = 22; Heroi = 'vazio' }
)
$demoInfo = 'pulada (-PularDemo)'
if (-not $PularDemo) {
    $demoResumos = @()
    foreach ($case in $demoCases) {
        $kit = $case.Kit
        $demoDir = Join-Path $logDir "demo-$Canal-$tag-$kit"
        if (Test-Path -LiteralPath $demoDir) { Remove-Item -LiteralPath $demoDir -Recurse -Force }
        New-Item -ItemType Directory -Force -Path $demoDir | Out-Null
        $demoLog = Join-Path $logDir "$Canal-$tag-demo-$kit.log"
        $oldShots = $env:JARDIM_SHOTS
        $env:JARDIM_SHOTS = $demoDir
        $demoExit = -1
        try {
            $demoExit = Invoke-GodotLogged -Exe $GodotConsole -Arguments @('--path', $Root, '--resolution', '1600x900', '--audio-driver', 'Dummy', '--', $case.Arg) -LogPath $demoLog
        } finally {
            if ([string]::IsNullOrEmpty($oldShots)) {
                Remove-Item Env:JARDIM_SHOTS -ErrorAction SilentlyContinue
            } else {
                $env:JARDIM_SHOTS = $oldShots
            }
        }
        $demoBad = Select-String -LiteralPath $demoLog -Pattern 'SCRIPT ERROR|Parse Error|Compile Error|ERROR:|Failed to load' -Quiet -ErrorAction SilentlyContinue
        if ($demoExit -ne 0 -or $demoBad) { throw "Demo $kit falhou (exit=$demoExit). Veja $demoLog" }
        $shots = @(Get-ChildItem -LiteralPath $demoDir -Filter '*.png' -ErrorAction SilentlyContinue)
        if ($shots.Count -ne [int]$case.Esperado) { throw "Demo $kit gerou $($shots.Count) capturas (esperado $($case.Esperado)). Veja $demoLog" }
        $fim = @(Select-String -LiteralPath $demoLog -Pattern '\[demo\] fim:' -ErrorAction SilentlyContinue) | Select-Object -Last 1
        $heroiOk = $true
        $heroiTxt = ''
        if ($kit -ne 'vazio') {
            $heroiOk = $fim -and ($fim.Line -match "heroi=$($case.Heroi)")
            $heroiTxt = ", heroi=$($case.Heroi)"
        }
        if (-not $fim -or $fim.Line -notmatch 'timescale=1\.00' -or $fim.Line -notmatch 'cinematic=false' -or $fim.Line -notmatch 'locked=false' -or -not $heroiOk) {
            throw "Estado final da demo $kit invalido (esperado timescale=1.00, cinematic=false, locked=false$heroiTxt). Veja $demoLog"
        }
        if ($kit -eq 'maos') {
            $resumoMaos = @(Select-String -LiteralPath $demoLog -Pattern '\[demo\] maos: resumo' -ErrorAction SilentlyContinue) | Select-Object -Last 1
            if (-not $resumoMaos -or $resumoMaos.Line -notmatch 'gatilhos=\[\s*1,\s*4,\s*2,\s*1,\s*1\s*\]' -or $resumoMaos.Line -notmatch 'cancelamentos=\[\s*0,\s*1,\s*0,\s*0,\s*0\s*\]' -or $resumoMaos.Line -notmatch 'calibrada=true') {
                throw "Demo maos: resumo de gestos inesperado (esperado gatilhos [1,4,2,1,1], cancelamentos [0,1,0,0,0], calibrada=true). Veja $demoLog"
            }
        }
        $resumo = $fim.Line -replace '^\[demo\] fim:\s*', ''
        $demoResumos += "$kit=$($shots.Count) ($resumo)"
        Write-Output "[build] demo $kit OK: $($fim.Line.Trim())"
        Remove-Item -LiteralPath $demoDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    $demoInfo = 'ok (' + ($demoResumos -join ' | ') + ')'
} else {
    Write-Output "[build] AVISO: demos puladas (-PularDemo)"
}

# 3) Export Windows x64 (PCK embutido)
$exeOut = Join-Path $buildDir 'JardimDoColapso.exe'
$exportLog = Join-Path $logDir "$Canal-$tag-export.log"
$exportExit = Invoke-GodotLogged -Exe $GodotConsole -Arguments @('--headless', '--path', $Root, '--export-release', 'Windows Desktop', $exeOut) -LogPath $exportLog
$exportBad = Select-String -LiteralPath $exportLog -Pattern 'SCRIPT ERROR|Parse Error|Compile Error|ERROR:|Failed to load' -Quiet -ErrorAction SilentlyContinue
if ($exportExit -ne 0 -or -not (Test-Path -LiteralPath $exeOut) -or $exportBad) {
    throw "Export falhou (exit=$exportExit). Veja $exportLog"
}
$exeItem = Get-Item -LiteralPath $exeOut
if ($exeItem.Length -lt 5MB) { throw "Executavel exportado suspeito de tao pequeno: $($exeItem.Length) bytes" }
Write-Output "[build] export OK: $exeOut ($([math]::Round($exeItem.Length / 1MB, 1)) MB)"

# 4) Zip
$zip = Join-Path $buildDir "JardimDoColapso-$tag-win64.zip"
$toZip = @($exeOut)
$pck = Join-Path $buildDir 'JardimDoColapso.pck'
if (Test-Path -LiteralPath $pck) { $toZip += $pck }
Compress-Archive -Path $toZip -DestinationPath $zip -CompressionLevel Optimal -Force
$zipItem = Get-Item -LiteralPath $zip
$hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower()

# 5) Metadados do build
$agora = (Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz')
$info = [ordered]@{
    projeto    = 'Jardim do Colapso'
    canal      = $Canal
    versao     = $Versao
    tag        = $tag
    branch     = $branch
    commit     = $commit
    gerado_em  = $agora
    checagem   = 'ok'
    demo       = $demoInfo
    export     = 'ok'
    exe        = 'JardimDoColapso.exe'
    exe_bytes  = $exeItem.Length
    zip        = (Split-Path -Leaf $zip)
    zip_bytes  = $zipItem.Length
    sha256     = $hash
}
$utf8 = New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllText((Join-Path $buildDir 'build.json'), ($info | ConvertTo-Json -Depth 4), $utf8)

$notas = @()
$notas += "# Jardim do Colapso $tag ($Canal)"
$notas += ""
$notas += "- Gerado em: $agora"
$notas += "- Branch: $branch | Commit: $commit"
$notas += "- Checagem headless: OK"
$notas += "- Demo: $demoInfo"
$notas += "- Export Windows x64: OK"
$notas += "- Arquivo: $(Split-Path -Leaf $zip) ($([math]::Round($zipItem.Length / 1MB, 1)) MB)"
$notas += "- SHA-256: $hash"
if ($Notas) { $notas += ""; $notas += "Notas: $Notas" }
[IO.File]::WriteAllText((Join-Path $buildDir 'NOTAS.md'), (($notas -join "`n") + "`n"), $utf8)

# 6) atual.json (estado local dos canais)
$atualPath = Join-Path $Root 'versoes\atual.json'
$of = $null
$te = $null
if (Test-Path -LiteralPath $atualPath) {
    try {
        $old = Get-Content -Raw -LiteralPath $atualPath -Encoding UTF8 | ConvertFrom-Json
        if ($null -ne $old.oficial) { $of = $old.oficial }
        if ($null -ne $old.teste) { $te = $old.teste }
    } catch { }
}
$entry = [pscustomobject][ordered]@{
    versao     = $Versao
    tag        = $tag
    canal      = $Canal
    arquivo    = "versoes/$Canal/$tag/$(Split-Path -Leaf $zip)"
    sha256     = $hash
    bytes      = $zipItem.Length
    commit     = $commit
    checagem   = 'ok'
    demo       = $demoInfo
    gerado_em  = $agora
    link       = $null
    publicado  = $null
}
$oldEntry = if ($Canal -eq 'oficial') { $of } else { $te }
if ($null -ne $oldEntry -and $oldEntry.tag -eq $tag) {
    $entry.link = $oldEntry.link
    $entry.publicado = $oldEntry.publicado
}
if ($Canal -eq 'oficial') { $of = $entry } else { $te = $entry }
$atual = [pscustomobject][ordered]@{
    projeto    = 'Jardim do Colapso'
    atualizado = $agora
    oficial    = $of
    teste      = $te
}
[IO.File]::WriteAllText($atualPath, ($atual | ConvertTo-Json -Depth 6), $utf8)

Write-Output "[build] OK $Canal $tag"
Write-Output "[build] zip: $zip ($([math]::Round($zipItem.Length / 1MB, 1)) MB)"
Write-Output "[build] sha256: $hash"
