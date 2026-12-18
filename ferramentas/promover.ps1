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

# PowerShell 5.1 transforma stderr de comandos nativos (ex.: "Switched to branch")
# em erro fatal quando ErrorActionPreference=Stop; este wrapper isola o git.
function Invoke-Git {
    param([string[]]$GitArgs)
    $oldEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & git -C $Root @GitArgs 2>&1 | ForEach-Object { "$_" }
        $rc = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $oldEap
    }
    return [pscustomobject]@{
        Exit = [int]$rc
        Out  = @($out | Where-Object { $_ -ne $null })
    }
}

$tag = "v$Versao"
$r = Invoke-Git @('rev-parse', '--show-toplevel')
$gitTop = if ($r.Out.Count -gt 0) { ([string]$r.Out[0]).Trim() } else { '' }
if ($r.Exit -ne 0 -or -not $gitTop) { throw "Projeto nao e um repositorio git: $Root" }
$r = Invoke-Git @('rev-parse', '--abbrev-ref', 'HEAD')
$branch = if ($r.Out.Count -gt 0) { ([string]$r.Out[0]).Trim() } else { '' }
if ($branch -ne 'teste') {
    throw "Esteja no branch teste antes de promover (atual: $branch)."
}
$r = Invoke-Git @('status', '--porcelain')
$status = @($r.Out | Where-Object { ([string]$_).Trim() -ne '' })
if ($status.Count -gt 0) { throw "Working tree tem alteracoes nao commitadas. Faca commit em teste antes de promover." }
$r = Invoke-Git @('rev-parse', '-q', '--verify', "refs/tags/$tag")
if ($r.Exit -eq 0) { throw "Tag $tag ja existe. Use uma versao nova." }

Write-Output "[promover] merge teste -> main para $tag"
$r = Invoke-Git @('switch', 'main')
foreach ($line in $r.Out) { Write-Output "[promover] git: $line" }
if ($r.Exit -ne 0) { throw "Falha ao entrar no branch main." }
$r = Invoke-Git @('merge', '--no-ff', 'teste', '-m', "Promove $tag para oficial")
foreach ($line in $r.Out) { Write-Output "[promover] git: $line" }
if ($r.Exit -ne 0) { throw "Merge teste -> main falhou. Resolva os conflitos e tente de novo." }

try {
    & (Join-Path $PSScriptRoot 'build.ps1') -Canal oficial -Versao $Versao -Notas $Notas -PularDemo:$PularDemo
    & (Join-Path $PSScriptRoot 'publicar.ps1') -Canal oficial -Versao $Versao -Notas $Notas
} catch {
    Write-Output "[promover] ERRO: $($_.Exception.Message)"
    Write-Output "[promover] O branch main pode conter um merge local ainda nao publicado; verifique com 'git -C $Root log --oneline -3' e 'git -C $Root status'."
    throw
}

Write-Output "[promover] $tag publicada como oficial."
$r = Invoke-Git @('switch', 'teste')
foreach ($line in $r.Out) { Write-Output "[promover] git: $line" }
if ($r.Exit -ne 0) { throw "Oficial publicada, mas falhou voltar para o branch teste." }
$r = Invoke-Git @('merge', '--ff-only', 'main')
foreach ($line in $r.Out) { Write-Output "[promover] git: $line" }
if ($r.Exit -ne 0) { throw "Oficial publicada, mas falhou sincronizar teste com main." }
Write-Output "[promover] branch teste sincronizado com main."
