# 编译启动器：把 launcher\LanVideoLauncher.cs 编成 局域网看视频.exe
# 用法：右键「使用 PowerShell 运行」，或在 PowerShell 里执行
#   pwsh -NoProfile -ExecutionPolicy Bypass -File .\编译.ps1

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location -LiteralPath $root

$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $csc)) {
    $csc = 'C:\Windows\Microsoft.NET\Framework\v4.0.30319\csc.exe'
}
if (-not (Test-Path -LiteralPath $csc)) {
    throw '找不到 .NET Framework 4 的 csc.exe（Windows 自带，路径应为 Framework64\v4.0.30319）'
}

$src = Join-Path $root 'launcher\LanVideoLauncher.cs'
$manifest = Join-Path $root 'launcher\app.manifest'
$out = Join-Path $root '局域网看视频.exe'
if (-not (Test-Path -LiteralPath $src)) { throw "缺源码：$src" }

# 正在运行的旧 exe 会锁文件，先收掉
Get-Process | Where-Object { $_.ProcessName -eq '局域网看视频' } | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 800

$cscArgs = @(
    '/nologo', '/target:winexe', '/platform:anycpu', '/optimize+', '/utf8output',
    "/out:$out",
    '/r:System.dll', '/r:System.Core.dll', '/r:System.Drawing.dll',
    '/r:System.Windows.Forms.dll', '/r:System.Management.dll'
)
if (Test-Path -LiteralPath $manifest) { $cscArgs += "/win32manifest:$manifest" }
$cscArgs += $src

& $csc @cscArgs
if ($LASTEXITCODE -ne 0) { throw "编译失败，退出码 $LASTEXITCODE" }
if (-not (Test-Path -LiteralPath $out)) { throw '编译结束但没生成 exe' }

$f = Get-Item -LiteralPath $out
'{0} 编译完成：{1:N1} KB' -f $f.Name, ($f.Length / 1KB)
