# 局域网看视频 · Lan Video Player

用手机（iPhone Safari）看 Windows 电脑里的视频，**不装任何 App**、不走任何云。
电脑上双击一个 exe 起个本地网页服务，手机连同一个 Wi-Fi 打开网址即可。

配套的语音识别字幕是**本机跑的**（faster-whisper + 显卡），不联网、不上传，识别完还能翻成本地中文。

## 特性

- **零安装播放**：手机只用浏览器；HTTP Range / 206 支持随意拖动进度
- **完整播放器**：手势调亮度/音量、长按 2×、倍速、连播、续播（记住上次看到哪）、画中画、MediaSession 锁屏控制、伪横屏（横竖一键切换）
- **网页端浏览目录**：按文件夹进，只列视频文件，其他文件默认隐藏
- **AI 字幕**：播放前选择「不要字幕 / 用电脑上的字幕文件 / AI 识别字幕」，识别整段跑完再开播（不会边播边卡）
- **识别语言可选**：中文 / 英文 / 日文 / 自动
- **字幕翻译**：识别出的外语自动翻成中文（本地 NLLB 模型），可切原文/中文
- **识别过就不重来**：有字幕文件或已有识别结果时，直接给「使用已识别的字幕」按钮
- **断点续跑**：识别跑到一半关掉程序，下次打开自动接着跑；手机浏览页、播放页、电脑面板都能看到「已暂停 · 已完成 N% · 已出 X 句」并点「继续」
- **命令行式进度**：当前几分几秒、识别出的文字、百分比、还剩多久
- **关窗即全停**：启动器把服务与识别进程挂进 Job Object，关掉窗口（或点退出）整棵进程树一起结束，不留后台
- **绿色目录**：识别引擎全在 `ai\` 里，删掉 `ai\` 就是一个纯播放器

## 目录结构

```
lan-video.ps1              服务端：HttpListener + RunspacePool（browse/play/asr 三套接口）
web\player.js              网页播放器（原生 JS，无依赖）
web\player.css
launcher\LanVideoLauncher.cs   exe 启动器（WinForms，单实例 + Job Object + 托盘 + 识别任务面板）
launcher\app.manifest          requireAdministrator + dpiAware
ai\asr_worker.py           识别 + 翻译 worker（faster-whisper / PyAV / NLLB）
```

`ai\` 下的运行时（便携 Python、模型、CUDA 库）不进仓库，需要自己准备，见下节。

## 编译启动器

改完 `launcher\LanVideoLauncher.cs` 后重新出 exe：

```powershell
powershell -ExecutionPolicy Bypass -File .\编译.ps1
```

用 Windows 自带的 .NET Framework 4 的 `csc.exe`，不需要装 Visual Studio；会先收掉正在跑的旧 exe 再编译。

## 使用

1. 双击 `局域网看视频.exe`（首次会请求管理员权限，为了开防火墙端口）
2. 面板上选视频根目录，点启动
3. 手机 Safari 打开面板上显示的地址，例如 `http://192.168.0.102:8080/`

端口默认 8080，被占用会往上试到 8091；防火墙只放行 TCP 8080。

## 准备识别引擎（可选）

不装也能当纯播放器用，只是没有 AI 字幕。装的时候一条命令：

```powershell
powershell -ExecutionPolicy Bypass -File .\setup-ai.ps1
```

它会做三件事（约 1.8 GB，全部走 `hf-mirror.com` 镜像，国内可用）：

1. 下载便携 Python 3.11.9 到 `ai\python\`，打开 embeddable 版默认关掉的 `site-packages`
2. `pip install faster-whisper==1.2.1`（含 ctranslate2 / av / onnxruntime，约 300 MB）
3. 下载 CTranslate2 格式的 Whisper `medium` 到 `ai\models\medium\`（1.4 GB）

参数：`-Model small` 换小模型（484 MB，快但精度降）、`-SkipModel` 只装依赖、`-SkipPython -SkipDeps` 只下模型、`-AiDir D:\ai` 装到别处。

### 翻译成中文（可选，需要另外准备）

识别是纯本地的，翻译默认会先找本地 NLLB 模型 `ai\models\nllb-ct2\`；没有它时会退回在线翻译（网易/MyMemory），断网就只保留原文。

想要纯离线中文翻译，自己转一份 NLLB（约 600 MB）：

```powershell
python -m pip install ctranslate2 transformers sentencepiece torch
ct2-transformers-converter --model facebook/nllb-200-distilled-600M --output_dir ai\models\nllb-ct2 --quantization int8 --force
# tokenizer 还需要 sentencepiece 的 ai\models\nllb-ct2\sentencepiece.bpe.model（从原模型拷过来）
```

### 用显卡跑

`asr_worker.py` 默认 `--device auto`，找不到 CUDA 会自己退到 CPU。要用 GPU：

- 装 `nvidia-cublas-cu12`、`nvidia-cudnn-cu12`，把两个包里的 `*.dll`（`cublas64_12.dll`、`cudnn_*.dll`）放进 `ai\` 根目录
- 没显卡也能用，CPU 上 medium 大约是实时的 1/3 速度

## 接口速览

| 接口 | 作用 |
|---|---|
| `/browse/*` | 目录浏览（`?all=1` 显示非视频文件） |
| `/play/*` | 播放页（Range/206、`aiSubs`、`partial` 断点信息） |
| `/asr/start?p=&lang=&force=` | 开始/续跑识别（`force=1` 丢弃断点从头跑） |
| `/asr/status` | 当前任务状态（pos/total/lines/eta/feed） |
| `/asr/tasks.txt` | 任务列表（`id\|state\|pct\|lines\|eta\|name\|rel`，首行 `running=N`） |
| `/asr/partial?p=` | 查某个视频的断点（`has/id/cues/pct/dur/at/phase`） |
| `/asr/cancel?id=` | 暂停（进度保留，下次接着跑） |

状态目录 `%TEMP%\lanvideo-asr\<sha1(路径)>8位>.json`，断点缓存 `ai\cache\<同 id>.json`。

## 已知坑（改代码时注意）

- `lan-video.ps1` **必须带 UTF-8 BOM**：Windows PowerShell 5.1 会把无 BOM 的中文脚本按 GBK 解析，中文吃掉引号后报「字符串缺少终止符」，行号还是错的。启动器每次启动会自己补 BOM。
- worker 读状态 JSON 要用 `utf-8-sig`：PowerShell 写出来的带 BOM，按 `utf-8` 读会解析失败并把 `rel` 字段冲成 null，表现为「这个任务没记下视频路径」。
- 关掉识别不要用「超时判死」，要判 pid 是否真活着，否则会误判。
