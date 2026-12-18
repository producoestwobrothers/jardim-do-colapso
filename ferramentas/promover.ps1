[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Versao,
    [string]$Notas = '',
    [switch]$PularDemo
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
if ($Versao -notmatch '^\d+\.\d+\.\d+$') {
    throw "Versao oficial invalida: '$Versao'. Use X.Y.Z (sem sufixo)."
}
$tag = "v$Versao"
$gitTop = [string](& git -C $Root rev-parse --show-toplevel 2>$null)
if ($LASTEXITCODE -ne 0 -or -not $gitTop) { throw "Projeto nao e um repositorio git: $Root" }
$branch = ([string](& git -C $Root rev-parse --abbrev-ref HEAD)).Trim()
if ($branch -ne 'teste') {
    throw "Esteja no branch teste antes de promover (atual: $branch)."
}
$status = @(& git -C $Root status --porcelain)
if ($status.Count -gt 0) { throw "Working tree tem alteracoes nao commitadas. Faca commit em teste antes de promover." }
& git -C $Root rev-parse -q --verify "refs/tags/$tag" *> $null
if ($LASTEXITCODE -eq 0) { throw "Tag $tag ja existe. Use uma versao nova." }

Write-Output "[promover] merge teste -> main para $tag"
& git -C $Root switch main
if ($LASTEXITCODE -ne 0) { throw "Falha ao entrar no branch main." }
& git -C $Root merge --no-ff teste -m "Promove $tag para oficial"
if ($LASTEXITCODE -ne 0) { throw "Merge teste -> main falhou. Resolva os conflitos e tente de novo." }

try {
    & (Join-Path $PSScriptRoot 'build.ps1') -Canal oficial -Versao $Versao -Notas $Notas -PularDemo:$PularDemo
    & (Join-Path $PSScriptRoot 'publicar.ps1') -Canal oficial -Versao $Versao -Notas $Notas
} catch {
    Write-Output "[promover] ERRO: $($_.Exception.Message)"
    Write-Output "[promover] O branch main pode conter um merge local ainda nao publicado; verifique com 'git -C $Root log --oneline -3' e 'git -C $Root status'."
    throw
}

Write-Output "[promover] $tag publicada como oficial."
& git -C $Root switch teste
if ($LASTEXITCODE -ne 0) { throw "Oficial publicada, mas falhou voltar para o branch teste." }
& git -C $Root merge --ff-only main
if ($LASTEXITCODE -ne 0) { throw "Oficial publicada, mas falhou sincronizar teste com main." }
Write-Output "[promover] branch teste sincronizado com main."
