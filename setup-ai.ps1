# 一键准备识别引擎（可选）：便携 Python + faster-whisper + Whisper 模型
#
# 用法：
#   powershell -ExecutionPolicy Bypass -File .\setup-ai.ps1
#   powershell -ExecutionPolicy Bypass -File .\setup-ai.ps1 -Model small      # 更小更快，精度略降
#   powershell -ExecutionPolicy Bypass -File .\setup-ai.ps1 -SkipModel        # 只装 Python 依赖
#
# 装完结构：
#   ai\python\python.exe          便携 Python 3.11.9
#   ai\models\<model>\             CTranslate2 格式的 Whisper 模型
#   ai\asr_worker.py              仓库自带
#
# 不装这套也能用，只是播放器没有「AI 识别字幕」。

[CmdletBinding()]
param(
    [string]$AiDir = (Join-Path $PSScriptRoot 'ai'),
    [ValidateSet('tiny', 'base', 'small', 'medium', 'large-v3')]
    [string]$Model = 'medium',
    [string]$Mirror = 'https://hf-mirror.com',
    [string]$PyVersion = '3.11.9',
    [switch]$SkipPython,
    [switch]$SkipDeps,
    [switch]$SkipModel
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

function Say($msg) { Write-Host "==> $msg" -ForegroundColor Cyan }
function Ok($msg) { Write-Host "    $msg" -ForegroundColor Green }
function Warn($msg) { Write-Host "    $msg" -ForegroundColor Yellow }

function Get-File($url, $dest) {
    if (Test-Path -LiteralPath $dest) {
        if ((Get-Item -LiteralPath $dest).Length -gt 0) { Ok "已存在：$(Split-Path -Leaf $dest)"; return }
    }
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $tmp = "$dest.part"
    Say "下载 $(Split-Path -Leaf $dest)"
    Invoke-WebRequest -Uri $url -OutFile $tmp -TimeoutSec 1800 -UseBasicParsing
    Move-Item -LiteralPath $tmp -Destination $dest -Force
}

$AiDir = [System.IO.Path]::GetFullPath($AiDir)
$pyDir = Join-Path $AiDir 'python'
$pyExe = Join-Path $pyDir 'python.exe'

if (-not (Test-Path -LiteralPath $AiDir)) { New-Item -ItemType Directory -Path $AiDir -Force | Out-Null }

# ---------------- 1. 便携 Python ----------------
if ($SkipPython) {
    Warn '跳过 Python 安装'
} elseif (Test-Path -LiteralPath $pyExe) {
    Ok "已有 Python：$(& $pyExe -c "import sys;print(sys.version.split()[0])")"
} else {
    Say "下载便携 Python $PyVersion"
    $zip = Join-Path $AiDir "python-$PyVersion-embed-amd64.zip"
    Get-File "https://www.python.org/ftp/python/$PyVersion/python-$PyVersion-embed-amd64.zip" $zip
    Say '解压'
    Expand-Archive -LiteralPath $zip -DestinationPath $pyDir -Force
    Remove-Item -LiteralPath $zip -Force

    # embeddable 版默认禁用 site-packages，要手动打开，否则 pip 装的包 import 不到
    $pth = Join-Path $pyDir 'python311._pth'
    if (Test-Path -LiteralPath $pth) {
        $lines = @(Get-Content -LiteralPath $pth) -replace '^#\s*import site$', 'import site'
        if (-not ($lines -contains 'Lib\site-packages')) { $lines += 'Lib\site-packages' }
        Set-Content -LiteralPath $pth -Value $lines -Encoding ascii
        Ok '已打开 site-packages'
    } else {
        Warn "没找到 python311._pth，如果后面 pip 装完却 import 不到，检查这里"
    }

    Say '安装 pip'
    $getpip = Join-Path $AiDir 'get-pip.py'
    Get-File 'https://bootstrap.pypa.io/get-pip.py' $getpip
    & $pyExe $getpip --no-warn-script-location | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'pip 安装失败' }
    Remove-Item -LiteralPath $getpip -Force
    Ok (& $pyExe -m pip --version)
}

# ---------------- 2. faster-whisper ----------------
if (-not $SkipPython) {
    Say '安装 faster-whisper 1.2.1（含 ctranslate2 / av / onnxruntime，约 300 MB）'
    & $pyExe -m pip install --no-warn-script-location 'faster-whisper==1.2.1' | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'faster-whisper 安装失败' }
    $v = & $pyExe -c "import faster_whisper,ctranslate2;print(faster_whisper.__version__+' / ct2 '+ctranslate2.__version__)"
    Ok "faster-whisper $v"
}

# ---------------- 3. Whisper 模型 ----------------
if ($SkipModel) {
    Warn '跳过模型下载'
} else {
    $mdir = Join-Path $AiDir "models\$Model"
    if (Test-Path -LiteralPath (Join-Path $mdir 'model.bin')) {
        Ok "已有模型：$Model"
    } else {
        Say "从 $Mirror 下载 Whisper $Model（1.4 GB 左右，耐心等）"
        $base = "$Mirror/Systran/faster-whisper-$Model/resolve/main"
        foreach ($f in 'config.json', 'model.bin', 'tokenizer.json', 'vocabulary.txt') {
            Get-File "$base/$f" (Join-Path $mdir $f)
        }
        Ok "模型就位：$mdir"
    }
}

# ---------------- 4. 收尾 ----------------
Write-Host ''
Say '完成情况'
Ok "引擎目录：$AiDir"
if (-not $SkipModel) { Ok "识别模型：ai\models\$Model" }
Warn '翻译（中文）还需要本地 NLLB 模型，见 README「准备识别引擎」；没有它也只会保留原文，不影响识别。'
Warn '用显卡跑的话，把 cublas64_12.dll / cudnn_*.dll 放进 ai\ 目录（或 pip 装 nvidia-cublas-cu12、nvidia-cudnn-cu12 后拷出来）。'
Write-Host ''
Write-Host '现在可以双击 局域网看视频.exe 了。' -ForegroundColor Cyan
