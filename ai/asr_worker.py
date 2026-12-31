#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
局域网播放器的字幕生成器（纯本地）
- 输入：视频文件 + 语言（zh / en / ja / ko / auto）
- 输出：与视频同目录的 <视频名>.orig.srt（原语言）和 <视频名>.zh.srt（中文）
- 状态：把进度写进 --status 指定的 JSON 文件，供网页播放器轮询
"""
import argparse, json, os, re, sys, time, urllib.error, urllib.parse, urllib.request

def log_status(path, **kw):
    if not path:
        return
    try:
        old = {}
        if os.path.exists(path):
            try:
                # PowerShell 5.1 写出的 JSON 带 UTF-8 BOM，用 utf-8-sig 才读得动（否则会覆盖掉 rel/lang）
                with open(path, "r", encoding="utf-8-sig") as f:
                    old = json.load(f)
            except Exception:
                old = {}
        old.update(kw)
        old["ts"] = int(time.time())
        tmp = path + ".tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            json.dump(old, f, ensure_ascii=False)
        os.replace(tmp, path)
    except Exception:
        pass

def fmt_time(t):
    if t < 0:
        t = 0
    ms = int(round(t * 1000))
    h, ms = divmod(ms, 3600000)
    m, ms = divmod(ms, 60000)
    s, ms = divmod(ms, 1000)
    return f"{h:02d}:{m:02d}:{s:02d},{ms:03d}"

def write_srt(cues, path):
    with open(path, "w", encoding="utf-8") as f:
        for i, (st, en, tx) in enumerate(cues, 1):
            f.write(f"{i}\n{fmt_time(st)} --> {fmt_time(en)}\n{tx}\n\n")

# ---------------- 翻译：腾讯交互翻译，失败退到 MyMemory ----------------
TQ_KEY = "browser-chrome-110.0.0-Win-df4bd4c5-a65d-44b2-a40f-42f34f3535f2-1677486696487"
UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/121.0 Safari/537.36"

def http_json(url, data=None, headers=None, timeout=20):
    hdr = {"User-Agent": UA}
    if headers:
        hdr.update(headers)
    body = None
    if data is not None:
        body = json.dumps(data, ensure_ascii=False).encode("utf-8")
        hdr["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=body, headers=hdr)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read().decode("utf-8", "ignore"))

def tr_transmart(texts, src, dst="zh"):
    payload = {
        "header": {"fn": "auto_translation", "client_key": TQ_KEY},
        "type": "plain", "model_category": "normal", "text_domain": "general",
        "source": {"lang": src, "text_list": texts},
        "target": {"lang": dst},
    }
    r = http_json("https://transmart.qq.com/api/imt", payload,
                  {"Referer": "https://transmart.qq.com/zh-CN/index"})
    out = r.get("auto_translation")
    if not isinstance(out, list) or len(out) != len(texts):
        raise RuntimeError("bad transmart response")
    return out

def tr_mymemory(text, src, dst="zh-CN"):
    langpair = f"{src}|{dst}"
    q = urllib.parse.quote(text[:480])
    url = (f"https://api.mymemory.translated.net/get?q={q}&langpair={langpair}"
           f"&de=lanvideo@example.com")
    r = http_json(url)
    t = r.get("responseData", {}).get("translatedText", "")
    if not t or "MYMEMORY WARNING" in t.upper():
        raise RuntimeError("mymemory limit")
    return t

# ---------------- 本地翻译：NLLB-200（离线，不联网、不限量） ----------------
NLLB_CODES = {"zh": "zho_Hans", "en": "eng_Latn", "ja": "jpn_Jpan", "ko": "kor_Hang",
              "fr": "fra_Latn", "de": "deu_Latn", "es": "spa_Latn", "ru": "rus_Cyrl",
              "it": "ita_Latn", "pt": "por_Latn", "th": "tha_Thai", "vi": "vie_Latn"}
_NLLB = {}

def load_nllb(model_dir):
    if _NLLB:
        return _NLLB
    import ctranslate2
    from tokenizers import Tokenizer
    tok = Tokenizer.from_file(os.path.join(model_dir, "tokenizer.json"))
    vocab = []
    with open(os.path.join(model_dir, "shared_vocabulary.txt"), "r", encoding="utf-8") as f:
        for line in f:
            vocab.append(line.rstrip("\n"))
    t2i = {}
    for i, t in enumerate(vocab):
        t2i.setdefault(t, i)
    threads = max(2, (os.cpu_count() or 4) // 2)
    tr = ctranslate2.Translator(model_dir, device="cpu", compute_type="int8",
                                intra_threads=threads, inter_threads=1)
    _NLLB.update(tok=tok, vocab=vocab, t2i=t2i, tr=tr)
    return _NLLB

def tr_nllb(texts, src, model_dir, status_file, base_msg):
    L = load_nllb(model_dir)
    tok, vocab, t2i, tr = L["tok"], L["vocab"], L["t2i"], L["tr"]
    src_code = NLLB_CODES.get((src or "en")[:2].lower(), "eng_Latn")
    if src_code not in t2i:
        src_code = "eng_Latn"
    tgt_code = "zho_Hans"
    src_id = t2i[src_code]
    batch = []
    for t in texts:
        ids = [src_id] + tok.encode(t).ids
        batch.append([vocab[i] if i < len(vocab) else "<unk>" for i in ids])
    log_status(status_file, stage="translating", progress=0.82, msg=f"{base_msg} 本地翻译模型已加载")
    res = tr.translate_batch(batch, target_prefix=[[tgt_code]] * len(batch),
                             beam_size=2, max_batch_size=16)
    out = []
    for r in res:
        hyp = r.hypotheses[0]
        if hyp and hyp[0] == tgt_code:
            hyp = hyp[1:]
        ids = [t2i.get(x, 0) for x in hyp]
        out.append(tok.decode(ids, skip_special_tokens=True).strip())
    return out

def translate_cues(texts, src, status_file, base_msg, tr_model=""):
    """批量翻译：优先本地 NLLB（离线不限量）→ 腾讯 → MyMemory"""
    total = len(texts)
    done = [None] * total

    # 0) 本地 NLLB-200
    if tr_model and os.path.isdir(tr_model):
        try:
            done = tr_nllb(texts, src, tr_model, status_file, base_msg)
            done = [texts[i] if not (done[i] or "").strip() else done[i] for i in range(total)]
            log_status(status_file, stage="translating", progress=0.95,
                       msg=f"{base_msg} 本地翻译完成")
            return done, "local"
        except Exception as e:
            print(f"[warn] local translate failed: {e}", flush=True)
            done = [None] * total

    # 1) 腾讯：按 20 条一批
    try:
        batch = 20
        for i in range(0, total, batch):
            chunk = texts[i:i + batch]
            res = tr_transmart([t if t.strip() else "." for t in chunk], src)
            for j, t in enumerate(res):
                done[i + j] = chunk[j] and t or chunk[j]
            log_status(status_file, stage="translating", progress=min(0.99, (i + batch) / total),
                       msg=f"{base_msg} 翻译 {min(i + batch, total)}/{total}")
        if all(x is not None for x in done):
            return done, "tencent"
    except Exception as e:
        print(f"[warn] tencent translate failed: {e}", flush=True)

    # 2) 退到 MyMemory（免费、有限流）
    cache = {}
    for i, t in enumerate(texts):
        if done[i] is not None:
            continue
        key = t.strip()
        if not key:
            done[i] = t
            continue
        if key in cache:
            done[i] = cache[key]
            continue
        for attempt in range(3):
            try:
                done[i] = tr_mymemory(key, src)
                cache[key] = done[i]
                break
            except Exception:
                time.sleep(0.8 * (attempt + 1))
        if done[i] is None:
            done[i] = t
        if i % 5 == 0:
            log_status(status_file, stage="translating", progress=min(0.99, i / max(1, total)),
                       msg=f"{base_msg} 翻译 {i}/{total}（备用通道，较慢）")
        time.sleep(0.12)
    return done, "mymemory"

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--video", required=True)
    ap.add_argument("--lang", default="auto")          # auto / zh / en / ja / ko
    ap.add_argument("--model", required=True)
    ap.add_argument("--status", default="")
    ap.add_argument("--tr-model", default="")          # 本地翻译模型（可选）
    ap.add_argument("--no-translate", action="store_true")
    ap.add_argument("--vad", action="store_true")      # 默认关闭：VAD 对低音量视频会整段误判成静音
    ap.add_argument("--device", default="auto")        # auto / cuda / cpu
    ap.add_argument("--cache", default="")             # 断点续跑缓存（JSON），关掉下次接着跑
    ap.add_argument("--fresh", action="store_true")    # 丢掉缓存，从头识别
    a = ap.parse_args()

    log_status(a.status, state="running", stage="loading", progress=0.02, msg="正在加载识别模型…",
               name=os.path.basename(a.video), video=a.video, own_pid=os.getpid())

    # CUDA 运行库路径（免安装环境需要手动告诉 Windows 去哪找 dll）
    here = os.path.dirname(os.path.abspath(__file__))
    nv = os.path.join(here, "python", "Lib", "site-packages", "nvidia")
    if os.path.isdir(nv):
        for pkg in os.listdir(nv):
            b = os.path.join(nv, pkg, "bin")
            if os.path.isdir(b):
                try:
                    os.add_dll_directory(b)
                except Exception:
                    pass
                os.environ["PATH"] = b + os.pathsep + os.environ.get("PATH", "")

    from faster_whisper import WhisperModel

    dev = a.device
    if dev == "auto":
        dev = "cuda" if os.path.isdir(nv) else "cpu"
    model = None
    try:
        model = WhisperModel(a.model, device=dev, compute_type=("float16" if dev == "cuda" else "int8"))
    except Exception as e:
        print(f"[warn] {dev} load failed ({e}); fallback to cpu", flush=True)
        model = WhisperModel(a.model, device="cpu", compute_type="int8")
        dev = "cpu"
    log_status(a.status, stage="transcribing", progress=0.05, device=dev, msg="模型已就绪，开始识别")

    # ---------------- 断点续跑 ----------------
    cache = {"cues": [], "resume_at": 0.0, "detected": "", "phase": "asr", "zh": [], "dur": 0.0}
    if a.cache and a.fresh and os.path.exists(a.cache):
        try:
            os.remove(a.cache)
        except Exception:
            pass
    elif a.cache and os.path.exists(a.cache):
        try:
            with open(a.cache, "r", encoding="utf-8") as f:
                loaded = json.load(f)
            if isinstance(loaded, dict) and isinstance(loaded.get("cues"), list):
                cache.update(loaded)
        except Exception as e:
            print(f"[warn] 读不到上次的进度：{e}", flush=True)

    def save_cache(**kw):
        if not a.cache:
            return
        try:
            cache.update(kw)
            cache["video"] = a.video
            cache["lang"] = a.lang
            cache["ts"] = int(time.time())
            d = os.path.dirname(a.cache)
            if d and not os.path.isdir(d):
                os.makedirs(d, exist_ok=True)
            tmp = a.cache + ".tmp"
            with open(tmp, "w", encoding="utf-8") as f:
                json.dump(cache, f, ensure_ascii=False)
            os.replace(tmp, a.cache)
        except Exception:
            pass

    cues = [(float(c[0]), float(c[1]), str(c[2])) for c in cache.get("cues") or []]
    resume_at = float(cache.get("resume_at") or 0.0)
    if cues:
        resume_at = max(resume_at, max(c[1] for c in cues))
    total_dur = float(cache.get("dur") or 0.0)
    detected = str(cache.get("detected") or "")
    prob = 0.0
    phase = str(cache.get("phase") or "asr")

    def decode_audio(path, sr=16000):
        import av
        import numpy as np
        c = av.open(path)
        st = c.streams.audio[0]
        rs = av.AudioResampler(format="flt", layout="mono", rate=sr)
        out = []
        n = 0
        for fr in c.decode(st):
            for f2 in rs.resample(fr):
                out.append(f2.to_ndarray().reshape(-1))
            n += 1
            if n % 600 == 0:
                got = int(sum(len(x) for x in out) / sr)
                log_status(a.status, stage="decoding", progress=0.03,
                           msg=f"正在读取音轨… 已读 {got // 60}:{got % 60:02d}")
        for f2 in rs.resample(None):
            out.append(f2.to_ndarray().reshape(-1))
        try:
            c.close()
        except Exception:
            pass
        if not out:
            return np.zeros(0, dtype="float32")
        return np.concatenate(out).astype("float32")

    lang = None if a.lang == "auto" else a.lang
    zh_cached = cache.get("zh") or []
    skip_asr = bool(cues) and (phase == "translate" or len(zh_cached) == len(cues))

    if cues:
        log_status(a.status, stage="transcribing", progress=0.06, lines=len(cues),
                   pos=round(resume_at, 1), total=round(total_dur, 1),
                   msg=f"接着上次：{fmt_time(resume_at)} · 已有 {len(cues)} 句")

    if not skip_asr:
        import numpy as np
        log_status(a.status, stage="decoding", progress=0.03, msg="正在读取音轨…")
        audio = decode_audio(a.video)
        total_dur = len(audio) / 16000.0 if len(audio) else 0.0
        start_i = int(resume_at * 16000) if resume_at > 0 else 0
        part = audio[start_i:]
        del audio
        seg_iter, info = model.transcribe(
            part if len(part) else np.zeros(16000, dtype="float32"),
            language=lang,
            beam_size=5,
            vad_filter=bool(a.vad),
            vad_parameters={"min_silence_duration_ms": 500} if a.vad else None,
            condition_on_previous_text=False,
            word_timestamps=False,
            no_speech_threshold=0.6,
            log_prob_threshold=-1.0,
        )
        detected = getattr(info, "language", "") or detected or (a.lang or "")
        prob = float(getattr(info, "language_probability", 0) or 0)
        log_status(a.status, detected=detected, lang_prob=prob,
                   msg=f"识别语言：{detected}（{prob:.0%}）")

        feed = []
        prev_end = cues[-1][1] if cues else -9.0
        t0 = time.time()
        last_save = time.time()
        for s in seg_iter:
            st = float(s.start) + resume_at
            en = float(s.end) + resume_at
            txt = (s.text or "").strip()
            if txt and not (cues and txt == cues[-1][2] and st - prev_end < 0.6):
                cues.append((st, en, txt))
                feed.append({"t": fmt_time(st).replace(",", ".")[:11], "x": txt})
                if len(feed) > 60:
                    feed = feed[-60:]
            prev_end = en
            pos = min(en, total_dur) if total_dur > 0 else en
            if total_dur > 0:
                elapsed = max(0.1, time.time() - t0)
                speed = max(0.01, (pos - resume_at) / elapsed)
                eta = (total_dur - pos) / speed if speed > 0.01 else -1
                log_status(a.status, stage="transcribing",
                           progress=min(0.75, 0.05 + 0.70 * (pos / total_dur)),
                           pos=round(pos, 1), total=round(total_dur, 1),
                           lines=len(cues), eta=int(eta) if eta >= 0 else -1,
                           feed=feed[-6:],
                           msg=f"识别中 {fmt_time(pos)} / {fmt_time(total_dur)} · 已出 {len(cues)} 句")
            if time.time() - last_save > 8:
                last_save = time.time()
                save_cache(cues=[list(c) for c in cues], resume_at=round(en, 2),
                           dur=round(total_dur, 2), detected=detected, phase="asr")
        save_cache(cues=[list(c) for c in cues], resume_at=round(total_dur if total_dur > 0 else prev_end, 2),
                   dur=round(total_dur, 2), detected=detected, phase="translate", lines=len(cues))

    if not cues:
        log_status(a.status, state="error", stage="done", progress=1.0, msg="没有识别到人声")
        return 1

    vdir = os.path.dirname(os.path.abspath(a.video))
    base = os.path.splitext(os.path.basename(a.video))[0]
    orig_path = os.path.join(vdir, base + ".orig.srt")
    write_srt(cues, orig_path)
    produced = [os.path.basename(orig_path)]
    log_status(a.status, stage="transcribing", progress=0.78,
               msg=f"识别完成，{len(cues)} 句", orig_srt=orig_path)

    # 中文：源语言是中文就不翻译，只留一条中文字幕
    if detected.startswith("zh"):
        zh_path = os.path.join(vdir, base + ".zh.srt")
        write_srt(cues, zh_path)
        produced = [os.path.basename(zh_path)]
        log_status(a.status, state="done", stage="done", progress=1.0,
                   lines=len(cues), msg=f"识别完成（中文）{len(cues)} 句", srt=[os.path.basename(p) for p in produced])
        return 0

    if a.no_translate:
        log_status(a.status, state="done", stage="done", progress=1.0,
                   msg=f"识别完成 {len(cues)} 句（未翻译）", srt=[os.path.basename(p) for p in produced])
        return 0

    log_status(a.status, stage="translating", progress=0.80,
               msg=f"把 {len(cues)} 句翻成中文…")
    texts = [c[2] for c in cues]
    if len(zh_cached) == len(cues):
        zh_texts = [str(x) for x in zh_cached]
        engine = str(cache.get("engine") or "cache")
        log_status(a.status, stage="translating", progress=0.95, msg="翻译上次已经做完了，直接写字幕文件")
    else:
        zh_texts, engine = translate_cues(texts, detected if detected else "auto", a.status, "翻译中", a.tr_model)
        save_cache(phase="translate", zh=[str(x) for x in zh_texts], engine=engine, lines=len(cues))
    zh_cues = [(cues[i][0], cues[i][1], zh_texts[i]) for i in range(len(cues))]
    zh_path = os.path.join(vdir, base + ".zh.srt")
    write_srt(zh_cues, zh_path)
    produced.append(os.path.basename(zh_path))
    log_status(a.status, state="done", stage="done", progress=1.0, engine=engine,
               lines=len(cues), msg=f"完成：{len(cues)} 句 + 中文翻译（{engine}）",
               srt=[os.path.basename(p) for p in produced])
    if a.cache and os.path.exists(a.cache):
        try:
            os.remove(a.cache)   # 全做完了，删掉断点缓存
        except Exception:
            pass
    return 0

if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as e:
        import traceback
        traceback.print_exc()
        log_status(sys.argv[sys.argv.index("--status") + 1] if "--status" in sys.argv else "",
                   state="error", stage="done", msg=f"出错：{e}")
        sys.exit(2)
