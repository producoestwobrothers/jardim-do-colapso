[CmdletBinding()]
param(
    [string]$Python = '',
    [switch]$ForcarModelos
)

# Prepara o runtime local do modo camera (V4): venv Python 3.11 + MediaPipe e
# modelos .task. Rode uma vez; pode rodar de novo sem medo (idempotente).
$ErrorActionPreference = 'Stop'
$Here = $PSScriptRoot
$Venv = Join-Path $Here '.venv'
$VenvPy = Join-Path $Venv 'Scripts\python.exe'
$Models = Join-Path $Here 'models'
New-Item -ItemType Directory -Force -Path $Models | Out-Null

function Find-Python {
    $cands = @()
    if ($Python) { $cands += $Python }
    $cands += (Join-Path $env:USERPROFILE '.local\bin\python3.11.exe')
    $cands += (Join-Path $env:APPDATA 'uv\python\cpython-3.11-windows-x86_64-none\python.exe')
    foreach ($c in $cands) {
        if ($c -and (Test-Path -LiteralPath $c)) { return $c }
    }
    $py = Get-Command python -ErrorAction SilentlyContinue
    if ($py) { return $py.Source }
    throw "Python 3.11 nao encontrado. Instale o Python 3.11 ou passe -Python <caminho>."
}

if (-not (Test-Path -LiteralPath $VenvPy)) {
    $base = Find-Python
    Write-Output "[preparar] criando venv com $base"
    & $base -m venv $Venv
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $VenvPy)) { throw "Falha ao criar o venv em $Venv" }
} else {
    Write-Output "[preparar] venv ja existe: $Venv"
}

$needPip = $false
try {
    $chk = & $VenvPy -c "import mediapipe, cv2, numpy; print(mediapipe.__version__, cv2.__version__, numpy.__version__)" 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $chk) { $needPip = $true }
} catch { $needPip = $true }
if ($needPip) {
    Write-Output "[preparar] instalando dependencias (mediapipe, opencv-contrib-python, numpy)"
    & $VenvPy -m pip install --disable-pip-version-check "mediapipe==1.5.0" "opencv-contrib-python==5.1.0.95" "numpy==2.4.6"
    if ($LASTEXITCODE -ne 0) { throw "pip install falhou (exit=$LASTEXITCODE)" }
} else {
    Write-Output "[preparar] dependencias ja instaladas"
}

$Dl = Join-Path $env:USERPROFILE '.config\opencode\bin\dl.ps1'
$modelList = @(
    @{ File = 'hand_landmarker.task'; Sha = 'fbc2a30080c3c557093b5ddfc334698132eb341044ccee322ccf8bcf3607cde1'; Url = 'https://storage.googleapis.com/mediapipe-models/hand_landmarker/hand_landmarker/float16/1/hand_landmarker.task' },
    @{ File = 'face_landmarker.task'; Sha = '64184e229b263107bc2b804c6625db1341ff2bb731874b0bcc2fe6544e0bc9ff'; Url = 'https://storage.googleapis.com/mediapipe-models/face_landmarker/face_landmarker/float16/1/face_landmarker.task' }
)
foreach ($m in $modelList) {
    $dest = Join-Path $Models $m.File
    $ok = $false
    if (-not $ForcarModelos -and (Test-Path -LiteralPath $dest)) {
        $h = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash.ToLower()
        if ($h -eq $m.Sha) { $ok = $true; Write-Output "[preparar] modelo ok: $($m.File)" }
        else { Write-Output "[preparar] hash diferente, baixando de novo: $($m.File)" }
    }
    if (-not $ok) {
        if (-not (Test-Path -LiteralPath $Dl)) { throw "dl.ps1 nao encontrado em $Dl (necessario para baixar os modelos)" }
        & $Dl -Url $m.Url -Out $dest -Label ("modelo " + $m.File)
        if (-not (Test-Path -LiteralPath $dest)) { throw "Download falhou: $dest" }
        $h = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash.ToLower()
        if ($h -ne $m.Sha) { throw "Hash inesperado para $($m.File): $h (esperado $($m.Sha))" }
        Write-Output "[preparar] modelo baixado e conferido: $($m.File)"
    }
}

$ver = & $VenvPy -c "import mediapipe, cv2, numpy; print('mediapipe', mediapipe.__version__, 'cv2', cv2.__version__, 'numpy', numpy.__version__)"
if ($LASTEXITCODE -ne 0) { throw "Import de teste falhou no venv" }
Write-Output "[preparar] OK: $ver"
Write-Output "[preparar] tracker pronto em $Here"
