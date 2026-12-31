<#
  局域网看视频 —— 电脑开一个小网页服务，手机浏览器直接打开播放
  不需要安装任何软件，纯 Windows 自带 PowerShell。

  用法：
    pwsh -ExecutionPolicy Bypass -File "局域网看视频.ps1"
    pwsh -ExecutionPolicy Bypass -File "局域网看视频.ps1" -Root "D:\电影"
    pwsh -ExecutionPolicy Bypass -File "局域网看视频.ps1" -Port 8090
#>
[CmdletBinding()]
param(
    [string]$Root = "",
    [int]$Port = 8080
)

$ErrorActionPreference = 'Stop'

# 被启动器重定向读取时，输出按 UTF-8 走，避免中文变成乱码
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }

if ([string]::IsNullOrWhiteSpace($Root)) {
    $Root = Join-Path $env:USERPROFILE 'Videos'
}
if (-not (Test-Path -LiteralPath $Root)) {
    Write-Host "找不到文件夹：$Root" -ForegroundColor Red
    Write-Host "请用 -Root 指定视频所在文件夹，例如：" -ForegroundColor Yellow
    Write-Host '  pwsh -ExecutionPolicy Bypass -File "局域网看视频.ps1" -Root "D:\电影"' -ForegroundColor Yellow
    exit 1
}
$Root = (Resolve-Path -LiteralPath $Root).ProviderPath.TrimEnd('\')

# 播放器资源目录（与本脚本同级的 web 文件夹）
$UiRoot = $null
if ($PSScriptRoot) {
    $cand = Join-Path $PSScriptRoot 'web'
    if (Test-Path -LiteralPath (Join-Path $cand 'player.js')) { $UiRoot = (Resolve-Path -LiteralPath $cand).ProviderPath }
}

# 语音识别引擎目录（与本脚本同级的 ai 文件夹：便携 Python + 模型）
$AiRoot = $null
if ($PSScriptRoot) {
    $aiCand = Join-Path $PSScriptRoot 'ai'
    if (Test-Path -LiteralPath (Join-Path $aiCand 'asr_worker.py')) { $AiRoot = (Resolve-Path -LiteralPath $aiCand).ProviderPath }
}

# ---------- 请求处理逻辑（在独立运行空间里跑，互不阻塞） ----------
$HandlerText = @'
param($ctx, $root, $uiRoot, $aiRoot)

$req = $ctx.Request
$res = $ctx.Response

function Esc([string]$s) {
    if ($null -eq $s) { return '' }
    return $s.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;')
}
function EncPath([string]$p) {
    $parts = $p -split '/' | Where-Object { $_ -ne '' }
    $out = @()
    foreach ($x in $parts) { $out += [System.Uri]::EscapeDataString($x) }
    return ($out -join '/')
}
function SizeText([long]$n) {
    if ($n -ge 1073741824) { return ('{0:N2} GB' -f ($n / 1073741824)) }
    if ($n -ge 1048576) { return ('{0:N1} MB' -f ($n / 1048576)) }
    if ($n -ge 1024) { return ('{0:N0} KB' -f ($n / 1024)) }
    return "$n B"
}
function ContentType([string]$name) {
    switch ([System.IO.Path]::GetExtension($name).ToLower()) {
        '.mp4'  { return 'video/mp4' }
        '.m4v'  { return 'video/mp4' }
        '.mov'  { return 'video/mp4' }
        '.webm' { return 'video/webm' }
        '.m4a'  { return 'audio/mp4' }
        '.mp3'  { return 'audio/mpeg' }
        '.aac'  { return 'audio/aac' }
        '.mkv'  { return 'video/x-matroska' }
        '.avi'  { return 'video/x-msvideo' }
        '.srt'  { return 'text/plain; charset=utf-8' }
        '.vtt'  { return 'text/vtt; charset=utf-8' }
        '.jpg'  { return 'image/jpeg' }
        '.jpeg' { return 'image/jpeg' }
        '.png'  { return 'image/png' }
        '.gif'  { return 'image/gif' }
        '.webp' { return 'image/webp' }
        '.html' { return 'text/html; charset=utf-8' }
        default { return 'application/octet-stream' }
    }
}
function IsVideo([string]$name) {
    $e = [System.IO.Path]::GetExtension($name).ToLower()
    return (@('.mp4', '.m4v', '.mov', '.webm', '.mkv', '.avi', '.ts') -contains $e)
}
function PageStart([string]$title) {
    return @"
<!DOCTYPE html>
<html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<meta name="apple-mobile-web-app-capable" content="yes">
<title>$(Esc $title)</title>
<style>
 *{box-sizing:border-box;-webkit-tap-highlight-color:transparent}
 body{margin:0;padding:16px 14px 40px;font-family:-apple-system,"PingFang SC",sans-serif;
   background:#111214;color:#e8e8ea}
 h1{font-size:17px;font-weight:600;margin:0 0 4px}
 .sub{font-size:12px;color:#8b8d93;margin:0 0 16px;word-break:break-all}
 .item{display:flex;align-items:center;gap:12px;padding:14px 12px;margin-bottom:8px;
   background:#1b1d21;border-radius:12px;text-decoration:none;color:#e8e8ea}
 .item:active{background:#26292e}
 .ico{width:26px;text-align:center;font-size:18px;flex:0 0 auto}
 .txt{flex:1;min-width:0}
 .nam{font-size:15px;line-height:1.35;word-break:break-all}
 .meta{font-size:11px;color:#8b8d93;margin-top:3px}
 .back{display:inline-block;margin-bottom:14px;color:#7aa2ff;text-decoration:none;font-size:14px}
 .empty{color:#8b8d93;font-size:14px;padding:24px 0;text-align:center}
 .warn{background:#2a2120;border:1px solid #4a3230;color:#f0b6ae;font-size:12px;
   padding:10px 12px;border-radius:10px;margin-bottom:14px;line-height:1.5}
</style></head><body>
"@
}
function PageEnd() {
    return @"
<style>
 .asrw{position:fixed;right:12px;bottom:calc(env(safe-area-inset-bottom,0px) + 12px);z-index:50;
   display:flex;flex-direction:column;align-items:flex-end;gap:8px}
 .asrb{font-family:inherit;font-size:12.5px;font-weight:600;color:#fff;cursor:pointer;
   padding:9px 14px;border-radius:999px;border:0;
   background:linear-gradient(135deg,#7d6bff,#a06bff);box-shadow:0 6px 18px rgba(0,0,0,.45)}
 .asrb:active{opacity:.85}
 .asrp{display:none;width:min(340px,calc(100vw - 24px));background:#1b1d21;border-radius:14px;
   border:1px solid rgba(255,255,255,.08);padding:10px 10px 6px;box-shadow:0 10px 28px rgba(0,0,0,.5)}
 .asrp.on{display:block}
 .asrhd{display:flex;align-items:center;justify-content:space-between;padding:2px 4px 8px;
   font-size:12px;color:#8b8d93}
 .asrhd b{color:#f0f0f4;font-size:13px;font-weight:600}
 .asrrow{display:flex;align-items:center;gap:8px;padding:8px 6px;border-radius:10px}
 .asrrow + .asrrow{border-top:1px solid rgba(255,255,255,.06)}
 .asrn{flex:1 1 auto;min-width:0;font-size:12px;color:#e6e6ec;
   white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
 .asrs{flex:0 0 auto;font-size:11px;color:#9a9ca4;font-variant-numeric:tabular-nums}
 .asrx{flex:0 0 auto;font-family:inherit;font-size:11.5px;font-weight:600;cursor:pointer;
   padding:6px 10px;border-radius:8px;color:#ff9a9a;background:rgba(255,90,90,.12);
   border:1px solid rgba(255,120,120,.45)}
 .asrx:active{opacity:.8}
 .asrz{flex:none;margin-left:8px;padding:5px 11px;font-size:12px;border-radius:9px;background:transparent;
   color:#8fe0a8;border:1px solid rgba(120,220,150,.55)}
 .asrz:active{opacity:.8}
</style>
<div class="asrw" id="asrw" style="display:none">
  <div class="asrp" id="asrPanel">
    <div class="asrhd"><b>识别任务</b><span id="asrMeta"></span></div>
    <div id="asrList"></div>
  </div>
  <button class="asrb" id="asrBadge" type="button">识别中</button>
</div>
<script>
(function(){
  var box=document.getElementById('asrw'), badge=document.getElementById('asrBadge'),
      panel=document.getElementById('asrPanel'), list=document.getElementById('asrList'),
      meta=document.getElementById('asrMeta'), tasks=[], isOpen=false, timer=0;
  function fmtLeft(s){ s=Math.round(s); if(!(s>0)) return ''; if(s<60) return s+' 秒';
    var m=Math.floor(s/60); if(m<60) return m+' 分钟';
    var h=Math.floor(m/60); return h+' 小时 '+(m%60)+' 分'; }
  function esc(t){ var d=document.createElement('div'); d.textContent=(t===null||t===undefined)?'':String(t);
    return d.innerHTML.replace(/"/g,'&quot;'); }
  function paint(){
    var run=tasks.filter(function(t){ return t.state==='running'; });
    var keep=tasks.filter(function(t){ return t.state==='running'||t.state==='paused'||t.state==='error'; });
    if(!keep.length){ box.style.display='none'; isOpen=false; panel.className='asrp'; return; }
    box.style.display='';
    var pz=keep.filter(function(t){ return t.state==='paused'; });
    if(run.length){ badge.textContent='识别中 '+Math.round((run[0].progress||0)*100)+'%'; }
    else if(pz.length){ badge.textContent='识别已暂停'; }
    else { badge.textContent='识别任务'; }
    meta.textContent = run.length ? (run.length+' 个在跑') : (pz.length ? (pz.length+' 个已暂停') : '已结束');
    var html='';
    keep.slice(0,4).forEach(function(t){
      var st='', btn='';
      if(t.state==='running'){
        st=(t.stage==='translating'?'翻译中 ':'识别中 ')+Math.round((t.progress||0)*100)+'%'+
           (t.lines?' · 已出 '+t.lines+' 句':'')+(t.eta>0?' · 还要 '+fmtLeft(t.eta):'');
        btn='<button class="asrx" type="button" data-id="'+t.id+'">暂停</button>';
      } else if(t.state==='paused'){
        st='已暂停 · 已完成 '+Math.round((t.progress||0)*100)+'%'+(t.lines?' · 已出 '+t.lines+' 句':'');
        if(t.rel){ btn='<button class="asrz" type="button" data-rel="'+esc(t.rel)+'">继续</button>'; }
      } else { st=(t.msg||'出错了'); }
      html += '<div class="asrrow"><div class="asrn">'+esc(t.name||t.rel||'未知视频')+'</div>'+
              '<div class="asrs">'+esc(st)+'</div>'+btn+'</div>';
    });
    list.innerHTML=html;
    var bs=list.querySelectorAll('.asrx');
    for(var i=0;i<bs.length;i++){
      bs[i].onclick=function(e){ e.stopPropagation(); cancel(this.getAttribute('data-id')); };
    }
    var zs=list.querySelectorAll('.asrz');
    for(var j=0;j<zs.length;j++){
      zs[j].onclick=function(e){ e.stopPropagation(); resume(this.getAttribute('data-rel')); };
    }
    panel.className='asrp'+(isOpen?' on':'');
  }
  function load(){
    fetch('/asr/tasks',{cache:'no-store'}).then(function(r){return r.json();}).then(function(d){
      tasks=(d&&d.tasks)?d.tasks:[];
      paint();
      clearTimeout(timer);
      var anyRun=false;
      for(var i=0;i<tasks.length;i++){ if(tasks[i].state==='running'){ anyRun=true; break; } }
      timer=setTimeout(load, anyRun?3000:8000);
    }).catch(function(){ clearTimeout(timer); timer=setTimeout(load, 10000); });
  }
  function cancel(id){
    fetch('/asr/cancel?id='+encodeURIComponent(id)).then(function(r){return r.json();}).then(function(){ load(); }).catch(function(){});
  }
  function resume(rel){
    if(!rel) return;
    fetch('/asr/start?p='+encodeURIComponent(rel)+'&lang=auto').then(function(r){return r.json();}).then(function(){ load(); }).catch(function(){});
  }
  window.asrToggle=function(){ isOpen=!isOpen; paint(); if(isOpen) load(); };
  badge.onclick=function(){ window.asrToggle(); };
  panel.onclick=function(e){ e.stopPropagation(); };
  load();
})();
</script>
</body></html>
"@
}

try {
    $rawPath = $req.Url.AbsolutePath
    $path = [System.Uri]::UnescapeDataString($rawPath)

    # 播放器自身的静态资源
    if ($path -like '/_ui/*') {
        $af = $path.Substring(5).TrimStart('/')
        if ($uiRoot -and (Test-Path -LiteralPath $uiRoot)) {
            $ap = [System.IO.Path]::GetFullPath((Join-Path $uiRoot ($af.Replace('/', '\'))))
            if ($ap.StartsWith($uiRoot) -and (Test-Path -LiteralPath $ap -PathType Leaf)) {
                $bytes = [System.IO.File]::ReadAllBytes($ap)
                $ext = [System.IO.Path]::GetExtension($ap).ToLower()
                $res.ContentType = switch ($ext) {
                    '.css' { 'text/css; charset=utf-8' }
                    '.js' { 'application/javascript; charset=utf-8' }
                    '.html' { 'text/html; charset=utf-8' }
                    '.svg' { 'image/svg+xml' }
                    default { 'application/octet-stream' }
                }
                $res.AddHeader('Cache-Control', 'no-cache')
                $res.ContentLength64 = $bytes.Length
                if ($req.HttpMethod -ne 'HEAD') { $res.OutputStream.Write($bytes, 0, $bytes.Length) }
                $res.Close()
                return
            }
        }
        $res.StatusCode = 404
        $b = [System.Text.Encoding]::UTF8.GetBytes('404 player asset')
        $res.ContentType = 'text/plain; charset=utf-8'
        $res.OutputStream.Write($b, 0, $b.Length)
        $res.Close()
        return
    }

    # ---------- 语音识别（本地跑，网页上点一下就开始） ----------
    if ($path -like '/asr/*') {
        $act = $path.Substring(5).Trim('/')
        $qp = @{}
        $rawQ = $req.Url.Query
        if ($rawQ -and $rawQ.Length -gt 1) {
            foreach ($pair in $rawQ.TrimStart('?').Split('&')) {
                $kv = $pair.Split('=', 2)
                if ($kv.Count -eq 2) {
                    $qp[[System.Uri]::UnescapeDataString($kv[0].Replace('+', ' '))] = [System.Uri]::UnescapeDataString($kv[1].Replace('+', ' '))
                }
            }
        }
        $asrDir = Join-Path $env:TEMP 'lanvideo-asr'
        if (-not (Test-Path -LiteralPath $asrDir)) { New-Item -ItemType Directory -Path $asrDir -Force | Out-Null }

        $sendJson = {
            param($txt, $code)
            $res.StatusCode = $code
            $res.ContentType = 'application/json; charset=utf-8'
            $res.AddHeader('Cache-Control', 'no-store')
            $bb = [System.Text.Encoding]::UTF8.GetBytes($txt)
            $res.ContentLength64 = $bb.Length
            if ($req.HttpMethod -ne 'HEAD') { $res.OutputStream.Write($bb, 0, $bb.Length) }
            $res.Close()
        }

        if ($act -eq 'status') {
            $jid = $qp['id']
            if (-not $jid -or $jid -notmatch '^[0-9a-f]{6,32}$') { & $sendJson '{"state":"error","msg":"参数不对"}' 400; return }
            $sf = Join-Path $asrDir ($jid + '.json')
            if (-not (Test-Path -LiteralPath $sf)) { & $sendJson '{"state":"none","msg":"没有这个任务"}' 404; return }
            $st = Get-Content -LiteralPath $sf -Raw -Encoding UTF8
            # 进程崩了也要有个交代：状态很久没更新就报错
            try {
                $o = $st | ConvertFrom-Json
                $age = [int]([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - [long]$o.ts)
                if ($o.state -eq 'running' -and $age -gt 150) {
                    $o.state = 'error'; $o.msg = '识别进程好像停了（可能内存不够），再点一次试试'
                    $st = ($o | ConvertTo-Json -Compress)
                    Set-Content -LiteralPath $sf -Value $st -Encoding UTF8
                }
            } catch { }
            & $sendJson $st 200
            return
        }

        if ($act -eq 'start') {
            if (-not $aiRoot) { & $sendJson '{"state":"error","msg":"识别引擎没装好（缺少 ai 文件夹）"}' 200; return }
            $rrel = $qp['p']
            if (-not $rrel) { & $sendJson '{"state":"error","msg":"没给视频路径"}' 400; return }
            $rrel = $rrel.Trim('/')
            $vlocal = [System.IO.Path]::GetFullPath((Join-Path $root ($rrel.Replace('/', '\'))))
            if (-not ($vlocal -eq $root -or $vlocal.StartsWith($root + '\'))) { & $sendJson '{"state":"error","msg":"路径不合法"}' 403; return }
            if (-not (Test-Path -LiteralPath $vlocal -PathType Leaf)) { & $sendJson '{"state":"error","msg":"文件不存在"}' 404; return }

            $lang = $qp['lang']
            if ($lang -notin @('auto', 'zh', 'en', 'ja', 'ko')) { $lang = 'auto' }
            $force = ($qp['force'] -eq '1')

            # 已经识别过就别再跑一遍（除非明确要求重来）
            $vdir0 = [System.IO.Path]::GetDirectoryName($vlocal)
            $vbase0 = [System.IO.Path]::GetFileNameWithoutExtension($vlocal)
            $existSrt = @()
            foreach ($cand in @(($vbase0 + '.zh.srt'), ($vbase0 + '.orig.srt'))) {
                if (Test-Path -LiteralPath (Join-Path $vdir0 $cand)) { $existSrt += $cand }
            }
            if (-not $force -and $existSrt.Count -gt 0) {
                # 字幕已经有了：把之前暂停留下的断点清掉，别让它一直挂在"已暂停"里
                try {
                    $shaX = [System.Security.Cryptography.SHA1]::Create()
                    $jidX = -join ($shaX.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($vlocal.ToLower()))[0..3] | ForEach-Object { $_.ToString('x2') })
                    $pcX = Join-Path (Join-Path $aiRoot 'cache') ($jidX + '.json')
                    if (Test-Path -LiteralPath $pcX) { Remove-Item -LiteralPath $pcX -Force -ErrorAction SilentlyContinue }
                    $sfX = Join-Path $asrDir ($jidX + '.json')
                    if (Test-Path -LiteralPath $sfX) {
                        $oX = Get-Content -LiteralPath $sfX -Raw -Encoding UTF8 | ConvertFrom-Json
                        if ($oX.state -ne 'done') {
                            $nX = [ordered]@{}
                            foreach ($ppX in $oX.PSObject.Properties) { $nX[$ppX.Name] = $ppX.Value }
                            $nX['state'] = 'done'
                            $nX['stage'] = 'done'
                            $nX['progress'] = 1.0
                            $nX['msg'] = '已经有字幕文件了，之前暂停的进度已作废'
                            $nX['ts'] = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
                            Set-Content -LiteralPath $sfX -Value ($nX | ConvertTo-Json -Compress -Depth 5) -Encoding UTF8
                        }
                    }
                } catch { }
                & $sendJson (([ordered]@{ state = 'exists'; srt = @($existSrt); msg = '这个视频已经识别过，直接用现成字幕' } | ConvertTo-Json -Compress)) 200
                return
            }

            $pyexe = Join-Path $aiRoot 'python\python.exe'
            $worker = Join-Path $aiRoot 'asr_worker.py'
            $modelDir = Join-Path $aiRoot 'models\medium'
            if (-not (Test-Path -LiteralPath $pyexe) -or -not (Test-Path -LiteralPath (Join-Path $modelDir 'model.bin'))) {
                & $sendJson '{"state":"error","msg":"识别引擎还没装完整"}' 200; return
            }

            $sha = [System.Security.Cryptography.SHA1]::Create()
            $jid = -join ($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($vlocal.ToLower()))[0..3] | ForEach-Object { $_.ToString('x2') })
            $sf = Join-Path $asrDir ($jid + '.json')

            # 断点缓存：关掉窗口后下次接着跑就靠它
            $cacheDir = Join-Path $aiRoot 'cache'
            if (-not (Test-Path -LiteralPath $cacheDir)) { [void](New-Item -ItemType Directory -Path $cacheDir -Force -ErrorAction SilentlyContinue) }
            $cpath = Join-Path $cacheDir ($jid + '.json')

            if (Test-Path -LiteralPath $sf) {
                try {
                    $o = Get-Content -LiteralPath $sf -Raw -Encoding UTF8 | ConvertFrom-Json
                    $alive0 = $false
                    if ($o.pid) { $alive0 = [bool](Get-Process -Id ([int]$o.pid) -ErrorAction SilentlyContinue) }
                    if (-not $alive0 -and $o.own_pid) { $alive0 = [bool](Get-Process -Id ([int]$o.own_pid) -ErrorAction SilentlyContinue) }
                    if ($o.state -eq 'running' -and $alive0) { & $sendJson (([ordered]@{ state = 'running'; id = $jid } | ConvertTo-Json -Compress)) 200; return }
                } catch { }
            }

            # 同时只跑一个（显卡/内存吃不消）
            foreach ($f in @(Get-ChildItem -LiteralPath $asrDir -Filter '*.json' -ErrorAction SilentlyContinue)) {
                if ($f.Name -eq ($jid + '.json')) { continue }
                try {
                    $o2 = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
                    $alive2 = $false
                    if ($o2.pid) { $alive2 = [bool](Get-Process -Id ([int]$o2.pid) -ErrorAction SilentlyContinue) }
                    if (-not $alive2 -and $o2.own_pid) { $alive2 = [bool](Get-Process -Id ([int]$o2.own_pid) -ErrorAction SilentlyContinue) }
                    if ($o2.state -eq 'running' -and $alive2) {
                        & $sendJson '{"state":"busy","msg":"别的视频正在识别，等那个完事再点"}' 200; return
                    }
                } catch { }
            }

            $queued = [ordered]@{
                state = 'running'; stage = 'starting'; progress = 0.01
                msg = '已排队，正在启动识别引擎…'; rel = $rrel; lang = $lang
                name = [System.IO.Path]::GetFileName($vlocal)
                pid = 0; ts = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
            }
            Set-Content -LiteralPath $sf -Value ($queued | ConvertTo-Json -Compress) -Encoding UTF8

            $argStr = '"{0}" --video "{1}" --lang {2} --model "{3}" --status "{4}" --device auto --tr-model "{5}" --cache "{6}"' -f $worker, $vlocal, $lang, $modelDir, $sf, (Join-Path $aiRoot 'models\nllb-ct2'), $cpath
            if ($force) { $argStr = $argStr + ' --fresh' }
            $proc = Start-Process -FilePath $pyexe -ArgumentList $argStr -WorkingDirectory $aiRoot -WindowStyle Hidden -PassThru
            $queued.pid = $proc.Id
            Set-Content -LiteralPath $sf -Value ($queued | ConvertTo-Json -Compress) -Encoding UTF8

            & $sendJson (([ordered]@{ state = 'started'; id = $jid; lang = $lang } | ConvertTo-Json -Compress)) 200
            return
        }

        if ($act -eq 'tasks' -or $act -eq 'tasks.txt') {
            $out = New-Object System.Collections.ArrayList
            $nowT = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
            foreach ($f in @(Get-ChildItem -LiteralPath $asrDir -Filter '*.json' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)) {
                try {
                    $o = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
                    $age = $nowT - [long]$o.ts
                    if ($age -gt 43200) { continue }
                    $st = [string]$o.state
                    if ($st -eq 'running') {
                        $aliveT = $false
                        $wpT = 0
                        if ($o.pid) { $wpT = [int]$o.pid } elseif ($o.own_pid) { $wpT = [int]$o.own_pid }
                        if ($wpT -gt 0) { $aliveT = [bool](Get-Process -Id $wpT -ErrorAction SilentlyContinue) }
                        if (-not $aliveT -and $age -gt 10) { $st = 'paused' }
                        elseif ($age -gt 150) { $st = 'error' }
                    }
                    if ($st -eq 'cancelled') { $st = 'paused' }
                    $nm = ''
                    if ($o.rel) { $nm = [System.IO.Path]::GetFileName([string]$o.rel) }
                    if (-not $nm -and $o.name) { $nm = [string]$o.name }
                    [void]$out.Add([ordered]@{
                        id = $f.BaseName; rel = [string]$o.rel; name = $nm; state = $st
                        stage = [string]$o.stage; progress = [double]$o.progress
                        lines = [int]$o.lines; eta = [int]$o.eta; msg = [string]$o.msg
                        age = [int]$age
                    })
                } catch { }
            }
            $list = @($out | Select-Object -First 12)
            $runningCnt = @($list | Where-Object { $_.state -eq 'running' }).Count
            if ($act -eq 'tasks.txt') {
                $sb = New-Object System.Text.StringBuilder
                [void]$sb.AppendLine('running=' + $runningCnt)
                foreach ($t in $list) {
                    $nmT = [string]$t.name
                    if ($nmT -eq '') { $nmT = [string]$t.rel }
                    if ($nmT -eq '') { $nmT = '未知视频' }
                    $pct = [int]([math]::Round(([double]$t.progress) * 100))
                    [void]$sb.AppendLine(($t.id + '|' + $t.state + '|' + $pct + '|' + $t.lines + '|' + $t.eta + '|' + $nmT + '|' + [string]$t.rel))
                }
                $res.StatusCode = 200
                $res.ContentType = 'text/plain; charset=utf-8'
                $res.AddHeader('Cache-Control', 'no-store')
                $bt = [System.Text.Encoding]::UTF8.GetBytes($sb.ToString())
                $res.ContentLength64 = $bt.Length
                if ($req.HttpMethod -ne 'HEAD') { $res.OutputStream.Write($bt, 0, $bt.Length) }
                $res.Close()
                return
            }
            & $sendJson (([ordered]@{ tasks = $list; running = $runningCnt } | ConvertTo-Json -Compress -Depth 4)) 200
            return
        }

        if ($act -eq 'cancel') {
            $jid = $qp['id']
            if (-not $jid -or $jid -notmatch '^[0-9a-f]{6,32}$') { & $sendJson '{"state":"error","msg":"参数不对"}' 400; return }
            $sf = Join-Path $asrDir ($jid + '.json')
            $killed = 0
            $wpid = 0
            if (Test-Path -LiteralPath $sf) {
                try {
                    $o = Get-Content -LiteralPath $sf -Raw -Encoding UTF8 | ConvertFrom-Json
                    if ($o.pid) { $wpid = [int]$o.pid }
                    elseif ($o.own_pid) { $wpid = [int]$o.own_pid }
                } catch { }
            }
            # 按 pid 杀，外加按命令行里的任务 id 兜底（启动瞬间还没写 pid 时也能收掉）
            $targets = @()
            if ($wpid -gt 0) { $targets += $wpid }
            try {
                $targets += @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue |
                              Where-Object { $_.Name -eq 'python.exe' -and $_.CommandLine -and $_.CommandLine.Contains($jid) } |
                              Select-Object -ExpandProperty ProcessId)
            } catch { }
            foreach ($tp in @($targets | Sort-Object -Unique)) {
                if ($tp -le 0) { continue }
                try {
                    $kids = @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$tp" -ErrorAction SilentlyContinue)
                    foreach ($k in $kids) { try { Stop-Process -Id $k.ProcessId -Force -ErrorAction SilentlyContinue } catch { } }
                } catch { }
                try { (Get-Process -Id $tp -ErrorAction Stop).Kill(); $killed++ } catch { }
            }
            if (Test-Path -LiteralPath $sf) {
                try {
                    $o2 = Get-Content -LiteralPath $sf -Raw -Encoding UTF8 | ConvertFrom-Json
                    $n = [ordered]@{}
                    foreach ($pp in $o2.PSObject.Properties) { $n[$pp.Name] = $pp.Value }
                    $n['state'] = 'cancelled'
                    $n['stage'] = 'cancelled'
                    $n['msg'] = '已暂停（下次接着跑）'
                    $n['eta'] = -1
                    $n['feed'] = @()
                    $n['pid'] = 0
                    $n['ts'] = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
                    Set-Content -LiteralPath $sf -Value ($n | ConvertTo-Json -Compress -Depth 5) -Encoding UTF8
                } catch { }
            }
            & $sendJson (([ordered]@{ state = 'cancelled'; killed = $killed } | ConvertTo-Json -Compress)) 200
            return
        }

        if ($act -eq 'partial') {
            $prel = ''
            if ($qp['p']) { $prel = ([string]$qp['p']).Trim('/') }
            $plocal = ''
            if ($prel -ne '') { try { $plocal = [System.IO.Path]::GetFullPath((Join-Path $root ($prel.Replace('/', '\')))) } catch { $plocal = '' } }
            if ($plocal -eq '' -or -not $plocal.StartsWith($root + '\') -or -not (Test-Path -LiteralPath $plocal -PathType Leaf)) { & $sendJson '{"has":false}' 200; return }
            $psha = [System.Security.Cryptography.SHA1]::Create()
            $pjid = -join ($psha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($plocal.ToLower()))[0..3] | ForEach-Object { $_.ToString('x2') })
            $pc = Join-Path (Join-Path $aiRoot 'cache') ($pjid + '.json')
            if (-not (Test-Path -LiteralPath $pc)) { & $sendJson '{"has":false}' 200; return }
            try {
                $cc = Get-Content -LiteralPath $pc -Raw -Encoding UTF8 | ConvertFrom-Json
                $cn = 0; if ($cc.cues) { $cn = @($cc.cues).Count }
                $dd = [double]$cc.dur; $aa = [double]$cc.resume_at
                $ppct = 0; if ($dd -gt 0) { $ppct = [int][math]::Round([math]::Min(100, 100 * $aa / $dd)) }
                & $sendJson (([ordered]@{ has = [bool]($cn -gt 0); id = $pjid; cues = $cn; pct = $ppct
                                          dur = [math]::Round($dd, 1); at = [math]::Round($aa, 1)
                                          phase = [string]$cc.phase; updated = [long]$cc.ts } | ConvertTo-Json -Compress)) 200
                return
            } catch { & $sendJson '{"has":false}' 200; return }
        }

        & $sendJson '{"state":"error","msg":"不认识这个接口"}' 404
        return
    }

    # ---------- 电脑上的字幕文件列表 ----------
    if ($path -eq '/subslist') {
        $qp = @{}
        $rawQ = $req.Url.Query
        if ($rawQ -and $rawQ.Length -gt 1) {
            foreach ($pair in $rawQ.TrimStart('?').Split('&')) {
                $kv = $pair.Split('=', 2)
                if ($kv.Count -eq 2) {
                    $qp[[System.Uri]::UnescapeDataString($kv[0].Replace('+', ' '))] = [System.Uri]::UnescapeDataString($kv[1].Replace('+', ' '))
                }
            }
        }
        $prel = ''
        if ($qp['p']) { $prel = $qp['p'].Trim('/') }
        $vlocal = if ($prel -eq '') { $root } else { [System.IO.Path]::GetFullPath((Join-Path $root ($prel.Replace('/', '\')))) }
        if (-not ($vlocal -eq $root -or $vlocal.StartsWith($root + '\'))) { $vlocal = $root }
        $vdir = if (Test-Path -LiteralPath $vlocal -PathType Leaf) { [System.IO.Path]::GetDirectoryName($vlocal) } else { $vlocal }
        $baseName = [System.IO.Path]::GetFileNameWithoutExtension($vlocal)

        $items = New-Object System.Collections.ArrayList
        $seen = @{}
        $addSub = {
            param($file, $isSame)
            $full = $file.FullName
            if ($seen.ContainsKey($full)) { return }
            $seen[$full] = 1
            $rel2 = $full.Substring($root.Length).TrimStart('\').Replace('\', '/')
            $dirRel = ($rel2 -split '/'); if ($dirRel.Count -gt 1) { $dirRel = ($dirRel[0..($dirRel.Count - 2)] -join '/') } else { $dirRel = '' }
            [void]$items.Add([ordered]@{
                name = $file.Name
                path = $rel2
                dir  = $dirRel
                same = [bool]$isSame
                size = (SizeText $file.Length)
            })
        }
        foreach ($f in @(Get-ChildItem -LiteralPath $vdir -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in '.srt', '.vtt' } | Sort-Object Name)) {
            & $addSub $f $true
        }
        foreach ($f in @(Get-ChildItem -LiteralPath $root -Recurse -File -ErrorAction SilentlyContinue |
                        Where-Object { $_.Extension -in '.srt', '.vtt' } | Select-Object -First 300)) {
            & $addSub $f $false
        }
        $out = [ordered]@{ base = $baseName; items = @($items) } | ConvertTo-Json -Compress -Depth 4
        $res.StatusCode = 200
        $res.ContentType = 'application/json; charset=utf-8'
        $res.AddHeader('Cache-Control', 'no-store')
        $bb = [System.Text.Encoding]::UTF8.GetBytes($out)
        $res.ContentLength64 = $bb.Length
        if ($req.HttpMethod -ne 'HEAD') { $res.OutputStream.Write($bb, 0, $bb.Length) }
        $res.Close()
        return
    }

    # 根目录跳转
    if ($path -eq '/' -or $path -eq '') {
        $res.StatusCode = 302
        $res.RedirectLocation = '/browse/'
        $res.Close()
        return
    }

    $kind = ''
    $rel = ''
    if ($path -like '/browse/*') { $kind = 'browse'; $rel = $path.Substring(8) }
    elseif ($path -like '/play/*') { $kind = 'play'; $rel = $path.Substring(6) }
    elseif ($path -like '/f/*') { $kind = 'file'; $rel = $path.Substring(3) }
    elseif ($path -like '/dl/*') { $kind = 'dl'; $rel = $path.Substring(4) }
    elseif ($path -eq '/favicon.ico') { $res.StatusCode = 404; $res.Close(); return }
    else { $res.StatusCode = 404; $res.ContentType = 'text/plain; charset=utf-8'
           $b = [System.Text.Encoding]::UTF8.GetBytes('404 Not Found')
           $res.OutputStream.Write($b, 0, $b.Length); $res.Close(); return }

    $rel = $rel.Trim('/')
    $local = if ($rel -eq '') { $root } else { Join-Path $root ($rel.Replace('/', '\')) }
    $local = [System.IO.Path]::GetFullPath($local)

    # 防目录穿越
    if (-not ($local -eq $root -or $local.StartsWith($root + '\'))) {
        $res.StatusCode = 403
        $res.ContentType = 'text/plain; charset=utf-8'
        $b = [System.Text.Encoding]::UTF8.GetBytes('403 Forbidden')
        $res.OutputStream.Write($b, 0, $b.Length); $res.Close(); return
    }

    if (-not (Test-Path -LiteralPath $local)) {
        $res.StatusCode = 404
        $res.ContentType = 'text/html; charset=utf-8'
        $html = (PageStart '找不到') + '<h1>找不到这个文件</h1><p class="sub">' + (Esc $rel) + '</p><a class="back" href="/browse/">← 回到目录</a>' + (PageEnd)
        $b = [System.Text.Encoding]::UTF8.GetBytes($html)
        $res.OutputStream.Write($b, 0, $b.Length); $res.Close(); return
    }

    # ---------- 播放页 ----------
    if ($kind -eq 'play') {
        $name = [System.IO.Path]::GetFileName($local)
        $parts = @($rel -split '/')
        if ($parts.Count -gt 1) { $parentRel = ($parts[0..($parts.Count - 2)] -join '/') } else { $parentRel = '' }
        $parentDir = [System.IO.Path]::GetDirectoryName($local)
        $baseName = [System.IO.Path]::GetFileNameWithoutExtension($local)

        # 同目录所有视频 → 播放列表 / 自动连播
        $vids = @(Get-ChildItem -LiteralPath $parentDir -File -ErrorAction SilentlyContinue |
                  Where-Object { IsVideo $_.Name } | Sort-Object Name)
        $playlist = New-Object System.Collections.ArrayList
        $idx = -1
        $n = 0
        foreach ($f in $vids) {
            $r2 = if ($parentRel -eq '') { $f.Name } else { $parentRel + '/' + $f.Name }
            [void]$playlist.Add([ordered]@{ title = $f.Name; url = ('/play/' + (EncPath $r2)) })
            if ($f.FullName -eq $local) { $idx = $n }
            $n++
        }

        # 同名字幕（xxx.srt / xxx.vtt，含自动识别生成的 xxx.orig.srt / xxx.zh.srt）
        $subs = New-Object System.Collections.ArrayList
        $subFiles = @()
        foreach ($pat in ($baseName + '*.srt'), ($baseName + '*.vtt')) {
            $subFiles += @(Get-ChildItem -LiteralPath $parentDir -File -Filter $pat -ErrorAction SilentlyContinue)
        }
        $subFiles = @($subFiles | Sort-Object Name -Unique)
        foreach ($sf1 in $subFiles) {
            $suf = $sf1.Name.Substring($baseName.Length)
            if ($suf -notmatch '^(\.[A-Za-z0-9_-]{1,12})?\.(srt|vtt)$') { continue }
            $tag = if ($suf -match '^\.([A-Za-z0-9_-]+)\.') { $matches[1].ToLower() } else { '' }
            $label = switch ($tag) {
                ''     { '字幕' }
                'zh'   { '中文' }
                'orig' { '原文' }
                'en'   { '英文' }
                'ja'   { '日文' }
                default { $tag.ToUpper() + ' 字幕' }
            }
            $r3 = if ($parentRel -eq '') { $sf1.Name } else { $parentRel + '/' + $sf1.Name }
            [void]$subs.Add([ordered]@{ label = $label; url = ('/f/' + (EncPath $r3)); tag = $tag })
        }

        $dirLabel = if ($parentRel -eq '') { '电脑上的视频' } else { $parts[$parts.Count - 2] }

        # 这个视频是不是已经用 AI 识别过（有 .orig.srt / .zh.srt）
        $aiFiles = @()
        foreach ($cand in @(($baseName + '.orig.srt'), ($baseName + '.zh.srt'))) {
            if (Test-Path -LiteralPath (Join-Path $parentDir $cand)) { $aiFiles += $cand }
        }
        $aiLines = 0
        $aiDetected = ''
        if ($aiFiles.Count -gt 0) {
            try {
                $shaP = [System.Security.Cryptography.SHA1]::Create()
                $jidP = -join ($shaP.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($local.ToLower()))[0..3] | ForEach-Object { $_.ToString('x2') })
                $sfP = Join-Path (Join-Path $env:TEMP 'lanvideo-asr') ($jidP + '.json')
                if (Test-Path -LiteralPath $sfP) {
                    $oP = Get-Content -LiteralPath $sfP -Raw -Encoding UTF8 | ConvertFrom-Json
                    if ($oP.lines) { $aiLines = [int]$oP.lines }
                    if ($oP.detected) { $aiDetected = [string]$oP.detected }
                }
            } catch { }
        }
        # 状态文件里没记句数时，直接从字幕文件数一遍，免得界面显示「0 句」
        if ($aiLines -le 0 -and $aiFiles.Count -gt 0) {
            try {
                $pickSrt = @($aiFiles | Where-Object { $_ -match '\.(zh|orig)\.srt$' })
                if ($pickSrt.Count -eq 0) { $pickSrt = @($aiFiles) }
                $txtSrt = Get-Content -LiteralPath (Join-Path $parentDir $pickSrt[0]) -Raw -Encoding UTF8
                $aiLines = ([regex]::Matches($txtSrt, '(?m)^\d+\s*$')).Count
            } catch { }
        }
        # 上次识别到一半（断点缓存还在）→ 界面上给「继续上次识别」
        $partHas = $false; $partCues = 0; $partPct = 0; $partAt = 0
        try {
            $shaC = [System.Security.Cryptography.SHA1]::Create()
            $jidC = -join ($shaC.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($local.ToLower()))[0..3] | ForEach-Object { $_.ToString('x2') })
            $pcC = Join-Path (Join-Path $aiRoot 'cache') ($jidC + '.json')
            if (Test-Path -LiteralPath $pcC) {
                $cC = Get-Content -LiteralPath $pcC -Raw -Encoding UTF8 | ConvertFrom-Json
                if ($cC.cues) { $partCues = @($cC.cues).Count }
                $durC = [double]$cC.dur
                $atC = [double]$cC.resume_at
                $partAt = [int][math]::Round($atC)
                if ($durC -gt 0) { $partPct = [int][math]::Round([math]::Min(100, 100 * $atC / $durC)) }
                if ($partCues -gt 0) { $partHas = $true }
            }
        } catch { }
        $aiInfo = [ordered]@{ exists = [bool]($aiFiles.Count -gt 0); lines = $aiLines
                              detected = $aiDetected; files = @($aiFiles)
                              partial = $partHas; partCues = $partCues; partPct = $partPct; partAt = $partAt }

        $payload = [ordered]@{
            src         = '/f/' + (EncPath $rel)
            title       = $name
            sizeText    = (SizeText (Get-Item -LiteralPath $local).Length)
            dirName     = $dirLabel
            dirUrl      = '/browse/' + (EncPath $parentRel)
            downloadUrl = '/dl/' + (EncPath $rel)
            index       = $idx
            playlist    = @($playlist)
            subs        = @($subs)
            aiSubs      = $aiInfo
            asr         = [bool]$aiRoot
            asrPath     = $rel
        }
        $json = ($payload | ConvertTo-Json -Compress -Depth 5).Replace('</', '<\/')

        $useUi = ($uiRoot -and (Test-Path -LiteralPath (Join-Path $uiRoot 'player.js')))
        if ($useUi) {
            $html = @"
<!DOCTYPE html>
<html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,viewport-fit=cover">
<meta name="theme-color" content="#000000">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<title>$(Esc $name)</title>
<link rel="stylesheet" href="/_ui/player.css">
</head><body>
<div id="app"></div>
<script>window.CLIP=$json;</script>
<script src="/_ui/player.js"></script>
</body></html>
"@
        } else {
            # 播放器资源缺失时的兜底：系统自带播放器
            $html = PageStart $name
            $html += '<a class="back" href="/browse/' + (EncPath $parentRel) + '">← 返回</a>'
            $html += '<h1>' + (Esc $name) + '</h1><p class="sub">' + (SizeText (Get-Item -LiteralPath $local).Length) + '</p>'
            $html += '<video controls autoplay playsinline preload="metadata" style="width:100%;border-radius:12px;background:#000" src="/f/' + (EncPath $rel) + '"></video>'
            $html += '<p class="sub" style="margin-top:14px">播放不了？多半是编码不受支持（MKV / AVI / 某些 HEVC 版本）：<br><a class="back" href="/dl/' + (EncPath $rel) + '">下载原文件</a></p>'
            $html += PageEnd
        }
        $b = [System.Text.Encoding]::UTF8.GetBytes($html)
        $res.ContentType = 'text/html; charset=utf-8'
        $res.AddHeader('Cache-Control', 'no-cache')
        $res.ContentLength64 = $b.Length
        if ($req.HttpMethod -ne 'HEAD') { $res.OutputStream.Write($b, 0, $b.Length) }
        $res.Close(); return
    }

    # ---------- 目录列表 ----------
    if ($kind -eq 'browse') {
        if (-not (Test-Path -LiteralPath $local -PathType Container)) {
            $res.StatusCode = 302
            $res.RedirectLocation = '/play/' + (EncPath $rel)
            $res.Close(); return
        }
        $dirs = @(Get-ChildItem -LiteralPath $local -Directory -ErrorAction SilentlyContinue | Sort-Object Name)
        $files = @(Get-ChildItem -LiteralPath $local -File -ErrorAction SilentlyContinue | Sort-Object Name)
        # 默认只列视频：字幕（.srt/.vtt）是给播放器用的，不混在列表里
        $showAll = ($req.Url.Query -match '(^|[?&])all=1(&|$)')
        $vids = @($files | Where-Object { IsVideo $_.Name })
        $others = @($files | Where-Object { -not (IsVideo $_.Name) })
        $title = if ($rel -eq '') { '电脑上的视频' } else { ($rel -split '/')[-1] }
        $html = PageStart $title
        if ($rel -ne '') {
            $up = ($rel -split '/'); if ($up.Count -gt 1) { $upRel = ($up[0..($up.Count-2)] -join '/') } else { $upRel = '' }
            $html += '<a class="back" href="/browse/' + (EncPath $upRel) + '">← 上一级</a>'
        }
        $shown = if ($showAll) { $vids.Count + $others.Count } else { $vids.Count }
        $html += '<h1>' + (Esc $title) + '</h1><p class="sub">' + $dirs.Count + ' 个文件夹 · ' + $vids.Count + ' 个视频'
        if (-not $showAll -and $others.Count -gt 0) { $html += '（另有 ' + $others.Count + ' 个其它文件已隐藏）' }
        $html += '</p>'
        foreach ($d in $dirs) {
            $r = if ($rel -eq '') { $d.Name } else { $rel + '/' + $d.Name }
            $html += '<a class="item" href="/browse/' + (EncPath $r) + '"><div class="ico">📁</div><div class="txt"><div class="nam">' + (Esc $d.Name) + '</div><div class="meta">文件夹</div></div></a>'
        }
        $visFiles = if ($showAll) { $files } else { $vids }
        foreach ($f in $visFiles) {
            $r = if ($rel -eq '') { $f.Name } else { $rel + '/' + $f.Name }
            $v = IsVideo $f.Name
            $ico = if ($v) { '🎬' } else { '📄' }
            $href = if ($v) { '/play/' + (EncPath $r) } else { '/dl/' + (EncPath $r) }
            $html += '<a class="item" href="' + $href + '"><div class="ico">' + $ico + '</div><div class="txt"><div class="nam">' + (Esc $f.Name) + '</div><div class="meta">' + (SizeText $f.Length) + '</div></div></a>'
        }
        if ($dirs.Count -eq 0 -and $shown -eq 0) { $html += '<div class="empty">这个文件夹里没有视频</div>' }
        if ($others.Count -gt 0) {
            $baseRel = if ($rel -eq '') { '' } else { $rel }
            if ($showAll) {
                $html += '<div style="margin-top:14px"><a class="back" href="/browse/' + (EncPath $baseRel) + '">← 只看视频</a></div>'
            } else {
                $html += '<div style="margin-top:14px"><a class="back" href="/browse/' + (EncPath $baseRel) + '?all=1">显示全部文件（+' + $others.Count + '）</a></div>'
            }
        }
        $html += '<div class="warn" style="margin-top:18px">小提示：MP4 / MOV（H.264 或 HEVC）能直接播；MKV、AVI 这类 iPhone 自带的播放器不支持，需要先转成 MP4。</div>'
        $html += PageEnd
        $b = [System.Text.Encoding]::UTF8.GetBytes($html)
        $res.ContentType = 'text/html; charset=utf-8'
        $res.ContentLength64 = $b.Length
        if ($req.HttpMethod -ne 'HEAD') { $res.OutputStream.Write($b, 0, $b.Length) }
        $res.Close(); return
    }

    # ---------- 文件本体（支持拖动进度条） ----------
    if ($kind -eq 'file' -or $kind -eq 'dl') {
        if (Test-Path -LiteralPath $local -PathType Container) {
            $res.StatusCode = 302
            $res.RedirectLocation = '/browse/' + (EncPath $rel)
            $res.Close(); return
        }
        $fi = Get-Item -LiteralPath $local
        $len = [long]$fi.Length
        $name = $fi.Name

        $res.ContentType = ContentType $name
        $res.AddHeader('Accept-Ranges', 'bytes')
        if ($kind -eq 'dl') {
            $res.AddHeader('Content-Disposition', "attachment; filename*=UTF-8''" + [System.Uri]::EscapeDataString($name))
        }

        $start = [long]0
        $end = $len - 1
        $isRange = $false
        $rangeHeader = $req.Headers['Range']
        if ($rangeHeader -and $rangeHeader -match 'bytes\s*=\s*(\d*)\s*-\s*(\d*)') {
            $g1 = $matches[1]; $g2 = $matches[2]
            if ($g1 -eq '' -and $g2 -ne '') {
                $suffix = [long]$g2
                if ($suffix -gt 0) { $start = [Math]::Max([long]0, $len - $suffix); $end = $len - 1; $isRange = $true }
            }
            elseif ($g1 -ne '') {
                $start = [long]$g1
                if ($g2 -ne '') { $end = [long]$g2 }
                if ($end -ge $len) { $end = $len - 1 }
                $isRange = $true
            }
            if ($start -gt $end -or $start -ge $len) {
                $res.StatusCode = 416
                $res.AddHeader('Content-Range', "bytes */$len")
                $res.ContentLength64 = 0
                $res.Close(); return
            }
        }

        $count = $end - $start + 1
        if ($isRange) {
            $res.StatusCode = 206
            $res.AddHeader('Content-Range', "bytes $start-$end/$len")
        }
        $res.ContentLength64 = $count

        if ($req.HttpMethod -eq 'HEAD') { $res.Close(); return }

        $fs = [System.IO.File]::Open($local, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try {
            $fs.Position = $start
            $out = $res.OutputStream
            $buf = New-Object byte[] 262144
            $remain = $count
            while ($remain -gt 0) {
                $toRead = [int][Math]::Min([long]$buf.Length, $remain)
                $n = $fs.Read($buf, 0, $toRead)
                if ($n -le 0) { break }
                $out.Write($buf, 0, $n)
                $remain -= $n
            }
            $out.Flush()
        } finally {
            $fs.Close()
        }
        $res.Close(); return
    }

    $res.StatusCode = 404
    $res.Close()
} catch {
    try {
        if ($res.OutputStream) { $res.Abort() } 
    } catch { }
} finally {
    try { $ctx.Close() } catch { }
}
'@

# ---------- 启动监听 ----------
$listener = New-Object System.Net.HttpListener
$started = $false
for ($i = 0; $i -lt 12; $i++) {
    $tryPort = $Port + $i
    try {
        $listener = New-Object System.Net.HttpListener
        $listener.Prefixes.Add("http://+:$tryPort/")
        $listener.Start()
        $Port = $tryPort
        $started = $true
        break
    } catch {
        try { $listener.Close() } catch { }
        $listener = $null
    }
}
if (-not $started) {
    Write-Host "端口 $Port 附近都启动失败。请用管理员身份运行，或换一个 -Port。" -ForegroundColor Red
    exit 1
}

# 运行空间池，保证多个请求（网页 + 视频流）互不阻塞
$iss = [System.Management.Automation.Runspaces.InitialSessionState]::CreateDefault()
$pool = [runspacefactory]::CreateRunspacePool(1, 8, $iss, $Host)
$pool.Open()

$ips = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
         Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } |
         Sort-Object -Property @{Expression = { if ($_.InterfaceAlias -match 'WLAN|Wi-Fi|无线') { 0 } else { 1 } } } |
         Select-Object -ExpandProperty IPAddress -Unique)

Write-Host ''
Write-Host '  局域网看视频  已启动' -ForegroundColor Green
Write-Host ('  共享文件夹：' + $Root) -ForegroundColor DarkGray
Write-Host ''
Write-Host '  手机上用 Safari 打开下面任一地址：' -ForegroundColor Cyan
foreach ($ip in $ips) { Write-Host ("     http://{0}:{1}" -f $ip, $Port) -ForegroundColor White }
Write-Host ''
Write-Host '  需和电脑连同一个 WiFi；首次连不上就去允许 Windows 防火墙提示。' -ForegroundColor DarkGray
Write-Host '  按 Ctrl + C 停止。' -ForegroundColor DarkGray
Write-Host ''

$jobs = New-Object System.Collections.ArrayList

try {
    while ($listener.IsListening) {
        $ctx = $listener.GetContext()
        $ps = [PowerShell]::Create()
        $ps.RunspacePool = $pool
        $null = $ps.AddScript($HandlerText).AddArgument($ctx).AddArgument($Root).AddArgument($UiRoot).AddArgument($AiRoot)
        $h = [pscustomobject]@{ PS = $ps; Handle = $ps.BeginInvoke() }
        [void]$jobs.Add($h)

        if ($jobs.Count -gt 24) {
            $done = @($jobs | Where-Object { $_.Handle.IsCompleted })
            foreach ($d in $done) { try { $d.PS.EndInvoke($d.Handle) } catch { }; $d.PS.Dispose(); [void]$jobs.Remove($d) }
        }
    }
} finally {
    try { $listener.Stop() } catch { }
    try { $listener.Close() } catch { }
    try { $pool.Close() } catch { }
    Write-Host '已停止。' -ForegroundColor Yellow
}

