(function () {
  'use strict';

  var C = window.CLIP || {};
  var app = document.getElementById('app');
  var IOS = /iP(hone|ad|od)/.test(navigator.userAgent) ||
            (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  var HOVER = window.matchMedia && window.matchMedia('(hover: hover)').matches;

  var IC = {
    play: '<svg class="sv" viewBox="0 0 24 24"><path d="M8 5.62v12.76c0 .8.87 1.29 1.55.88l10.1-6.38a1.03 1.03 0 0 0 0-1.76L9.55 4.74A1.03 1.03 0 0 0 8 5.62z"/></svg>',
    pause: '<svg class="sv" viewBox="0 0 24 24"><rect x="6.5" y="5" width="4" height="14" rx="1.6"/><rect x="13.5" y="5" width="4" height="14" rx="1.6"/></svg>',
    back: '<svg class="sv" viewBox="0 0 24 24"><path d="M13.9 4.3a1.1 1.1 0 0 0-1.55 0l-7 7a1.1 1.1 0 0 0 0 1.55l7 7A1.1 1.1 0 0 0 13.9 19l-6.2-6.2h12.3a1.1 1.1 0 0 0 0-2.2H7.7L13.9 4.3z"/></svg>',
    next: '<svg class="sv" viewBox="0 0 24 24"><path d="M5 5.6v12.8c0 .8.9 1.3 1.55.85l8.2-6.4a1.04 1.04 0 0 0 0-1.7l-8.2-6.4A1.03 1.03 0 0 0 5 5.6z"/><rect x="16.6" y="4.5" width="2.6" height="15" rx="1.2"/></svg>',
    vol: '<svg class="sv" viewBox="0 0 24 24"><path d="M11.2 4.6 6.6 8.4H3.9c-.8 0-1.4.6-1.4 1.4v4.4c0 .8.6 1.4 1.4 1.4h2.7l4.6 3.8c.7.6 1.7.1 1.7-.8V5.4c0-.9-1-1.4-1.7-.8z"/><path d="M16.5 8.5a1.1 1.1 0 0 0 0 1.6 2.7 2.7 0 0 1 0 3.8 1.1 1.1 0 0 0 1.6 1.6 4.9 4.9 0 0 0 0-7 1.1 1.1 0 0 0-1.6 0z"/><path d="M19 5.9a1.1 1.1 0 0 0 0 1.6 7 7 0 0 1 0 10 1.1 1.1 0 0 0 1.6 1.6 9.2 9.2 0 0 0 0-13.2 1.1 1.1 0 0 0-1.6 0z"/></svg>',
    mute: '<svg class="sv" viewBox="0 0 24 24"><path d="M11.2 4.6 6.6 8.4H3.9c-.8 0-1.4.6-1.4 1.4v4.4c0 .8.6 1.4 1.4 1.4h2.7l4.6 3.8c.7.6 1.7.1 1.7-.8V5.4c0-.9-1-1.4-1.7-.8z"/><path d="M20.6 9.3a1.1 1.1 0 0 0-1.6 0L17.2 11 15.4 9.3a1.1 1.1 0 1 0-1.6 1.6l1.8 1.7-1.8 1.8a1.1 1.1 0 0 0 1.6 1.6l1.8-1.8 1.8 1.8a1.1 1.1 0 0 0 1.6-1.6L18.8 12.6l1.8-1.7a1.1 1.1 0 0 0 0-1.6z"/></svg>',
    cc: '<svg viewBox="0 0 24 24"><rect x="2.6" y="5" width="18.8" height="14" rx="3.2"/><path d="M5.6 14.4h5.2v1.9H5.6zM13 14.4h5.4v1.9H13zM5.6 9.4h12.8v1.9H5.6z" class="sv"/></svg>',
    pip: '<svg viewBox="0 0 24 24"><path d="M3 5.5h18c.8 0 1.5.7 1.5 1.5v10c0 .8-.7 1.5-1.5 1.5H3c-.8 0-1.5-.7-1.5-1.5V7c0-.8.7-1.5 1.5-1.5zm0 2v9h18v-9H3z" class="sv"/><rect x="12.4" y="12" width="8" height="5.6" rx="1.2" class="sv"/></svg>',
    fs: '<svg class="sv" viewBox="0 0 24 24"><path d="M4 9.3V6a2 2 0 0 1 2-2h3.3v2.4H6.4v2.9H4zM14.7 4H18a2 2 0 0 1 2 2v3.3h-2.4V6.4h-2.9V4zM4 14.7h2.4v2.9h2.9V20H6a2 2 0 0 1-2-2v-3.3zM17.6 14.7H20V18a2 2 0 0 1-2 2h-3.3v-2.4h2.9v-2.9z"/></svg>',
    list: '<svg class="sv" viewBox="0 0 24 24"><rect x="3" y="5" width="18" height="2.4" rx="1.2"/><rect x="3" y="10.8" width="18" height="2.4" rx="1.2"/><rect x="3" y="16.6" width="18" height="2.4" rx="1.2"/></svg>',
    sub: '<svg class="sv" viewBox="0 0 24 24"><path d="M6 3h3.2v11.6a3.4 3.4 0 1 1-2.4-3.26V3z"/><path d="M14.6 5.5h4.3a2 2 0 0 1 2 2v9.9a3.3 3.3 0 1 1-2.6-3.23V7.9h-3.7V5.5z"/></svg>',
    land: '<svg viewBox="0 0 24 24"><rect x="2.4" y="6.8" width="19.2" height="10.4" rx="2.8"/><circle cx="18.2" cy="12" r="1.1" fill="currentColor" stroke="none"/></svg>',
    portrait: '<svg viewBox="0 0 24 24"><rect x="6.8" y="2.4" width="10.4" height="19.2" rx="2.8"/><circle cx="12" cy="18.2" r="1.1" fill="currentColor" stroke="none"/></svg>'
  };

  var T = '';
  T += '<div class="stage" id="stage">';
  T += '  <video id="v" playsinline webkit-playsinline preload="metadata" crossorigin="anonymous"></video>';
  T += '  <div class="center"><button class="bigplay" id="bigplay" aria-label="播放">' + IC.play + '</button>';
  T += '    <div class="spinner" id="spin"></div></div>';
  T += '  <div class="rip left" id="ripL"><span class="big">«</span><span>10 秒</span></div>';
  T += '  <div class="rip right" id="ripR"><span class="big">»</span><span>10 秒</span></div>';
  T += '  <div class="hud" id="hud"><div class="bi" id="hudI"></div><div class="bt" id="hudT"></div>';
  T += '    <div class="track" id="hudTrack" style="display:none"><div class="fill" id="hudFill"></div></div></div>';
  T += '  <div class="top">';
  T += '    <button class="iconbtn" id="bBack" aria-label="返回">' + IC.back + '</button>';
  T += '    <div class="titlewrap"><div class="title" id="tTitle"></div><div class="meta" id="tMeta"></div></div>';
  T += '    <button class="iconbtn" id="bRot" aria-label="横竖切换">' + IC.land + '</button>';
  T += '  </div>';
  T += '  <div class="ctrl" id="ctrl">';
  T += '    <div class="barwrap" id="barwrap"><div class="bar" id="bar">';
  T += '      <div class="buf" id="buf"></div><div class="played" id="played"></div><div class="knob" id="knob"></div></div>';
  T += '      <div class="tip" id="tip"></div></div>';
  T += '    <div class="row">';
  T += '      <button class="iconbtn" id="bPlay" aria-label="播放/暂停">' + IC.play + '</button>';
  T += '      <span class="time" id="tTime">0:00 / 0:00</span>';
  T += '      <span class="spacer"></span>';
  T += '      <button class="speedbtn" id="bSpeed">1×</button>';
  T += '      <button class="iconbtn" id="bCC" aria-label="字幕">' + IC.cc + '</button>';
  T += '      <button class="iconbtn" id="bPip" aria-label="画中画" style="display:none">' + IC.pip + '</button>';
  T += '      <button class="iconbtn" id="bList" aria-label="播放列表" style="display:none">' + IC.list + '</button>';
  T += '      <button class="iconbtn" id="bNext" aria-label="下一集" style="display:none">' + IC.next + '</button>';
  T += '      <button class="iconbtn" id="bVol" aria-label="静音">' + IC.vol + '</button>';
  T += '      <button class="iconbtn" id="bFs" aria-label="全屏">' + IC.fs + '</button>';
  T += '    </div>';
  T += '  </div>';
  T += '  <div class="err" id="err"><div class="et">这个视频播不了</div>';
  T += '    <div class="ed" id="errMsg"></div><a class="btn" id="errDl" href="#">下载原文件</a></div>';
  T += '</div>';
  T += '<div class="mask" id="mask"></div>';
  T += '<div class="sheet" id="sheetSpeed"><div class="hd"><b>播放速度</b>拖太快也别慌</div><div class="list" id="speedList"></div></div>';
  T += '<div class="sheet" id="sheetList"><div class="hd"><b>播放列表</b><span id="sheetListMeta"></span></div><div class="list" id="playList"></div></div>';
  T += '<div class="sheet" id="sheetSub"><div class="hd"><b>字幕</b><span id="subHint">没有字幕？让电脑自己听</span></div><div class="list" id="subList"></div></div>';
  T += '<div class="pre" id="pre"><div class="prebox"><div class="ptitle" id="preTitle"></div>';
  T += '  <div class="pdesc" id="preDesc"></div><div id="preBody"></div></div></div>';
  T += '<div class="toast" id="toast"></div>';
  app.innerHTML = T;

  var $ = function (id) { return document.getElementById(id); };
  var v = $('v'), stage = $('stage'), ctrl = $('ctrl'), hud = $('hud');
  var bigplay = $('bigplay'), spin = $('spin'), barwrap = $('barwrap'), bar = $('bar');
  var buf = $('buf'), played = $('played'), knob = $('knob'), tip = $('tip');
  var tTime = $('tTime'), bPlay = $('bPlay'), bSpeed = $('bSpeed'), bCC = $('bCC');
  var bPip = $('bPip'), bList = $('bList'), bNext = $('bNext'), bVol = $('bVol'), bFs = $('bFs');
  var mask = $('mask'), sheetSpeed = $('sheetSpeed'), sheetList = $('sheetList'), sheetSub = $('sheetSub');
  var pre = $('pre'), preTitle = $('preTitle'), preDesc = $('preDesc'), preBody = $('preBody');
  var toastEl = $('toast'), errEl = $('err'), appEl = app;
  var bRot = $('bRot');

  var clamp = function (n, a, b) { return Math.min(b, Math.max(a, n)); };
  var fmt = function (s) {
    if (!isFinite(s) || s < 0) s = 0;
    s = Math.floor(s);
    var h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), x = s % 60;
    return h > 0 ? h + ':' + (m < 10 ? '0' : '') + m + ':' + (x < 10 ? '0' : '') + x
                 : m + ':' + (x < 10 ? '0' : '') + x;
  };

  /* ---------------- 横竖切换 / 坐标换算 ---------------- */
  var ROT = 0;   // 0 = 正常，90 = 整个播放器顺时针转 90°
  var appW = function () { return appEl.offsetWidth; };
  var appH = function () { return appEl.offsetHeight; };

  function setRot(on) {
    if (on) {
      ROT = 90;
      appEl.style.width = window.innerHeight + 'px';
      appEl.style.height = window.innerWidth + 'px';
      appEl.classList.add('rot');
      bRot.innerHTML = IC.portrait;
      toast('已横置画面 · 再点一次竖回来');
    } else {
      ROT = 0;
      appEl.classList.remove('rot');
      appEl.style.width = '';
      appEl.style.height = '';
      bRot.innerHTML = IC.land;
    }
    setTimeout(function () { render(); poke(); }, 80);
  }

  function toggleRot() {
    if (ROT) { setRot(false); return; }
    var so = window.screen && screen.orientation;
    var isAndroid = /Android/i.test(navigator.userAgent);
    if (isAndroid && so && so.lock) {
      // 安卓 Chrome 能真正锁屏幕方向；iOS 和其他浏览器走下面的 CSS 旋转
      so.lock('landscape').then(function () { toast('已横屏'); }).catch(function () { setRot(true); });
    } else {
      setRot(true);
    }
  }
  bRot.onclick = function (e) { e.stopPropagation(); toggleRot(); };

  window.addEventListener('resize', function () {
    if (ROT) {
      appEl.style.width = window.innerHeight + 'px';
      appEl.style.height = window.innerWidth + 'px';
    }
    setTimeout(render, 120);
  });
  window.addEventListener('orientationchange', function () {
    if (ROT) setRot(true);
    setTimeout(render, 260);
  });

  // 屏幕坐标 → 播放器内部坐标（旋转后 x/y 会互换，手势才不会反向）
  function local(e) {
    var r = appEl.getBoundingClientRect();
    if (!ROT) return { x: e.clientX - r.left, y: e.clientY - r.top };
    var dx = e.clientX - r.left, dy = e.clientY - r.top;
    return { x: dy, y: r.height - dx };
  }
  // 累加 offset，拿到元素在播放器里的布局位置（不受 transform 影响）
  function chainPos(el) {
    var x = 0, y = 0;
    while (el && el !== appEl) { x += el.offsetLeft; y += el.offsetTop; el = el.offsetParent; }
    return { x: x, y: y };
  }

  /* ---------------- 标题 / 元信息 ---------------- */
  $('tTitle').textContent = C.title || '视频';
  var metaBase = C.sizeText || '';
  $('tMeta').textContent = metaBase;
  $('errMsg').textContent = '常见原因：MKV / AVI / 特殊 HEVC 编码。iPhone 自带的播放器不认这些格式，转成 MP4（H.264）就能播。';
  $('errDl').href = C.downloadUrl || '#';
  $('bBack').onclick = function () { location.href = C.dirUrl || '/browse/'; };

  /* ---------------- 播放控制 ---------------- */
  var speed = 1;
  var uiHidden = false, hideTimer = null, hudTimer = null;

  function poke() {
    if (uiHidden) { showUI(); }
    clearTimeout(hideTimer);
    if (!v.paused) hideTimer = setTimeout(hideUI, 3200);
  }
  function showUI() { uiHidden = false; appEl.classList.remove('hideui'); }
  function hideUI() {
    if (v.paused) return;
    if (open || preMode) return;
    uiHidden = true; appEl.classList.add('hideui');
  }
  function toggleUI() { if (uiHidden) { showUI(); poke(); } else hideUI(); }

  function toast(msg) {
    toastEl.textContent = msg;
    toastEl.classList.add('on');
    clearTimeout(toastEl._t);
    toastEl._t = setTimeout(function () { toastEl.classList.remove('on'); }, 1600);
  }
  function hudOn(icon, text, ratio) {
    $('hudI').textContent = icon;
    $('hudT').textContent = text;
    var tr = $('hudTrack');
    if (typeof ratio === 'number' && isFinite(ratio)) {
      tr.style.display = ''; $('hudFill').style.width = Math.round(clamp(ratio, 0, 1) * 100) + '%';
    } else { tr.style.display = 'none'; }
    hud.classList.add('on');
    clearTimeout(hudTimer);
    hudTimer = setTimeout(function () { hud.classList.remove('on'); }, 700);
  }
  function hudOff() { clearTimeout(hudTimer); hudTimer = setTimeout(function () { hud.classList.remove('on'); }, 250); }

  function play() {
    var p = v.play();
    if (p && p.catch) p.catch(function () { bigplay.classList.remove('hide'); });
  }
  function togglePlay() { if (v.paused) play(); else v.pause(); }
  function seekRel(d) {
    var t = clamp((v.currentTime || 0) + d, 0, v.duration || 1e9);
    v.currentTime = t; toast((d > 0 ? '+' : '') + d + 's'); poke();
  }

  bigplay.onclick = function (e) { e.stopPropagation(); togglePlay(); };
  bPlay.onclick = function (e) { e.stopPropagation(); togglePlay(); poke(); };
  v.addEventListener('play', function () {
    bPlay.innerHTML = IC.pause; bigplay.innerHTML = IC.pause;
    bigplay.classList.add('hide'); poke();
    if ('mediaSession' in navigator) { try { navigator.mediaSession.playbackState = 'playing'; } catch (e) {} }
  });
  v.addEventListener('pause', function () {
    bPlay.innerHTML = IC.play; bigplay.innerHTML = IC.play;
    bigplay.classList.remove('hide'); showUI();
    clearTimeout(hideTimer);
    if ('mediaSession' in navigator) { try { navigator.mediaSession.playbackState = 'paused'; } catch (e) {} }
    savePos(true);
  });
  v.addEventListener('waiting', function () { spin.classList.add('on'); });
  v.addEventListener('playing', function () { spin.classList.remove('on'); });
  v.addEventListener('canplay', function () { spin.classList.remove('on'); });
  v.addEventListener('timeupdate', function () {
    render();
    if (Date.now() - lastSave > 5000) savePos();
  });
  v.addEventListener('durationchange', render);
  v.addEventListener('progress', render);

  function render() {
    var d = v.duration || 0, c = v.currentTime || 0;
    var pr = d ? clamp(c / d, 0, 1) * 100 : 0;
    played.style.width = pr + '%';
    knob.style.left = pr + '%';
    var b = 0;
    try {
      for (var i = 0; i < v.buffered.length; i++) {
        if (v.buffered.start(i) <= c && v.buffered.end(i) >= c) { b = v.buffered.end(i); break; }
      }
    } catch (e) {}
    buf.style.width = (d ? clamp(b / d, 0, 1) * 100 : 0) + '%';
    tTime.textContent = fmt(c) + ' / ' + fmt(d);
    $('tMeta').textContent = metaBase + (d ? ' · ' + fmt(d) : '');
  }

  /* ---------------- 进度条 ---------------- */
  var dragging = false;
  function ratioAt(e) {
    var p = local(e), gb = chainPos(bar);
    return clamp((p.x - gb.x) / Math.max(1, bar.offsetWidth), 0, 1);
  }
  function showTip(e, t) {
    var p = local(e), gb = chainPos(bar);
    tip.textContent = fmt(t);
    tip.style.left = clamp(p.x - gb.x, 18, bar.offsetWidth - 18) + 'px';
    tip.classList.add('on');
  }
  barwrap.addEventListener('pointerdown', function (e) {
    e.stopPropagation();
    dragging = true; barwrap.classList.add('expand');
    try { barwrap.setPointerCapture(e.pointerId); } catch (err) {}
    v.currentTime = ratioAt(e) * (v.duration || 0);
    showTip(e, v.currentTime); poke();
  });
  barwrap.addEventListener('pointermove', function (e) {
    var t = ratioAt(e) * (v.duration || 0);
    if (dragging) { v.currentTime = t; }
    if (dragging || HOVER) showTip(e, t);
  });
  barwrap.addEventListener('pointerup', function (e) {
    dragging = false; barwrap.classList.remove('expand');
    tip.classList.remove('on'); e.stopPropagation(); poke();
  });
  barwrap.addEventListener('pointercancel', function () {
    dragging = false; barwrap.classList.remove('expand'); tip.classList.remove('on');
  });

  /* ---------------- 速度 ---------------- */
  var SPEEDS = [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2, 2.5];
  var sl = $('speedList');
  SPEEDS.forEach(function (s) {
    var row = document.createElement('div');
    row.className = 'row2'; row.dataset.s = s;
    row.innerHTML = '<span class="nm">' + (s === 1 ? '正常' : s + ' 倍速') + '</span>';
    row.onclick = function () {
      speed = s; v.playbackRate = s;
      bSpeed.textContent = (s === 1 ? '1×' : s + '×');
      bSpeed.classList.toggle('on', s !== 1);
      closeSheet(); poke();
    };
    sl.appendChild(row);
  });
  bSpeed.onclick = function (e) { e.stopPropagation(); openSheet('speed'); };
  function markSpeed() {
    Array.prototype.forEach.call(sl.children, function (r) {
      r.classList.toggle('cur', parseFloat(r.dataset.s) === speed);
    });
  }

  /* ---------------- 弹层 ---------------- */
  var open = null;
  function openSheet(which) {
    closeSheet();
    open = which;
    var el = which === 'speed' ? sheetSpeed : (which === 'list' ? sheetList : sheetSub);
    if (which === 'speed') markSpeed();
    if (which === 'sub') renderSubSheet();
    el.classList.add('on'); mask.classList.add('on'); showUI(); clearTimeout(hideTimer);
  }
  function closeSheet() {
    mask.classList.remove('on');
    if (!open) return;
    sheetSpeed.classList.remove('on'); sheetList.classList.remove('on'); sheetSub.classList.remove('on');
    open = null;
    // 关掉弹层后把控件重新亮出来，否则遮罩挡住手势会以为点不动
    showUI();
    clearTimeout(hideTimer);
    if (!v.paused) hideTimer = setTimeout(hideUI, 3200);
  }
  mask.onclick = function () { closeSheet(); mask.classList.remove('on'); };

  /* ---------------- 播放列表 / 下一集 ---------------- */
  var PL = C.playlist || [], IDX = typeof C.index === 'number' ? C.index : -1;
  if (PL.length > 1) {
    bList.style.display = ''; mask.style.display = '';
    $('sheetListMeta').textContent = (IDX + 1) + ' / ' + PL.length;
    PL.forEach(function (item, i) {
      var row = document.createElement('div');
      row.className = 'row2' + (i === IDX ? ' cur' : '');
      row.innerHTML = '<span class="no">' + (i + 1) + '</span><span class="nm"></span>';
      row.querySelector('.nm').textContent = item.title;
      row.onclick = function () { location.href = item.url; };
      $('playList').appendChild(row);
      if (i === IDX) setTimeout(function () { row.scrollIntoView({ block: 'center' }); }, 60);
    });
    bList.onclick = function (e) { e.stopPropagation(); if (open === 'list') closeSheet(); else openSheet('list'); };
  }
  function hasNext() { return IDX >= 0 && IDX + 1 < PL.length; }
  if (hasNext()) { bNext.style.display = ''; bNext.onclick = function () { location.href = PL[IDX + 1].url; }; }
  v.addEventListener('ended', function () {
    localStorage.removeItem(posKey());
    if (hasNext()) {
      toast('即将播放：' + PL[IDX + 1].title);
      setTimeout(function () {
        if (!v.paused || v.ended) location.href = PL[IDX + 1].url;
      }, 2000);
    } else { showUI(); }
  });
  if (PL.length < 2) mask.style.display = '';

  /* ---------------- 字幕 ---------------- */
  var subs = C.subs || [], subIdx = -1;
  function decodeBuf(b) {
    try { return new TextDecoder('utf-8', { fatal: true }).decode(b); }
    catch (e) {
      try { return new TextDecoder('gbk').decode(b); } catch (e2) { return new TextDecoder('utf-8').decode(b); }
    }
  }
  function toVtt(text) {
    text = text.replace(/^\uFEFF/, '').replace(/\r\n?/g, '\n');
    if (/^WEBVTT/.test(text)) return text;
    return 'WEBVTT\n\n' + text.replace(/(\d{2}:\d{2}:\d{2}),(\d{3})/g, '$1.$2');
  }
  function addTrack(vttText, label, kind) {
    var blob = new Blob([vttText], { type: 'text/vtt' });
    var tr = document.createElement('track');
    tr.kind = 'subtitles'; tr.label = label || '字幕';
    tr.srclang = 'zh'; tr.src = URL.createObjectURL(blob);
    tr.dataset.kind = kind || 'local';
    v.appendChild(tr);
    tr.addEventListener('load', function () { applySub(); });
    setTimeout(function () { applySub(); }, 80);
    return tr;
  }
  function applySub() {
    for (var i = 0; i < v.textTracks.length; i++) {
      v.textTracks[i].mode = (i === subIdx) ? 'showing' : 'disabled';
    }
    bCC.classList.toggle('on', subIdx >= 0);
  }
  function loadSubs() {
    if (!subs.length) return;
    var done = 0, zhIdx = -1, firstIdx = -1;
    subs.forEach(function (s) {
      fetch(s.url).then(function (r) { return r.arrayBuffer(); }).then(function (b) {
        addTrack(toVtt(decodeBuf(b)), s.label, 'srv');
        var idx = v.textTracks.length - 1;
        if (firstIdx < 0) firstIdx = idx;
        if ((s.tag || '') === 'zh') zhIdx = idx;
        done++;
        if (done === subs.length && subIdx < 0 && !manualSub) {
          subIdx = zhIdx >= 0 ? zhIdx : firstIdx;
          applySub();
        }
      }).catch(function () { done++; });
    });
  }
  /* ---------------- AI 识别字幕（本地跑，选语言） ---------------- */
  var asrLang = 'auto';
  try { asrLang = localStorage.getItem('lvs:asrlang') || 'auto'; } catch (e0) {}
  var asrRunning = false, asrId = null, asrTimer = null, asrMsg = '', asrProgVal = 0;
  var asrForceOnce = false;
  var asrDetected = '', asrProb = 0;
  var asrStage = '', asrPos = 0, asrTotal = 0, asrLines = 0, asrEta = -1, asrFeed = [];
  var aiInfo = (C.aiSubs && C.aiSubs.exists) ? C.aiSubs : null;
  // 上次识别到一半就关掉电脑的（断点还在）→ 给「继续上次识别」
  var partInfo = (C.aiSubs && C.aiSubs.partial && !(C.aiSubs.exists)) ? C.aiSubs : null;
  function fmtDur(s) {
    s = Math.max(0, Math.round(Number(s) || 0));
    var h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), q = s % 60;
    var p = function (n) { return (n < 10 ? '0' : '') + n; };
    return h > 0 ? h + ':' + p(m) + ':' + p(q) : m + ':' + p(q);
  }
  function fmtLeft(s) {
    s = Math.max(0, Math.round(Number(s) || 0));
    if (s < 45) return '马上就完';
    if (s < 90) return '约 1 分钟';
    if (s < 3600) return '约 ' + Math.round(s / 60) + ' 分钟';
    return '约 ' + Math.floor(s / 3600) + ' 小时 ' + Math.round((s % 3600) / 60) + ' 分';
  }
  var LANG_CN = { zh: '中文', en: '英文', ja: '日文', ko: '韩文', yue: '粤语', fr: '法文', de: '德文', es: '西文', ru: '俄文', it: '意文', pt: '葡文', th: '泰文', vi: '越南文' };
  function langCN(code) { return LANG_CN[(code || '').slice(0, 2)] || code || '?'; }

  /* ---- 播放前的选择层（无字幕时）---- */
  var preMode = null;
  function subKey() { return 'lvs:sub:' + location.pathname; }

  function preShow(mode) {
    preMode = mode;
    pre.classList.add('on');
    try { v.pause(); } catch (e) {}
    preRender();
  }
  function preHide() {
    preMode = null;
    pre.classList.remove('on');
    preBody.innerHTML = '';
  }
  function pbtn(label, fn, cls) {
    var b = document.createElement('button');
    b.className = 'pbtn ' + (cls || '');
    b.textContent = label;
    b.onclick = function (e) { e.stopPropagation(); fn(); };
    preBody.appendChild(b);
    return b;
  }
  function pnote(text) {
    var d = document.createElement('div');
    d.className = 'pnote';
    d.textContent = text;
    preBody.appendChild(d);
  }
  function refreshSubUI() {
    if (preMode) preRender(); else renderSubSheet();
  }

  function preRender() {
    if (!preMode) return;
    preBody.innerHTML = '';
    if (preMode === 'choose') {
      preTitle.textContent = '这个视频还没有字幕';
      preDesc.textContent = '先挑一种方式，再开始播放';
      pbtn('先看，不要字幕', function () { preHide(); play(); }, 'ghost');
      pbtn('用电脑上的字幕文件', function () { preMode = 'pick'; preRender(); });
      if (C.asr) {
        if (partInfo) {
          preDesc.textContent = '上次没识别完就关掉了，进度还留着';
          pbtn('接着上次的识别继续跑（已完成 ' + (Number(partInfo.partPct) || 0) + '%' +
            (partInfo.partCues ? ' · 已出 ' + partInfo.partCues + ' 句' : '') + '）', function () {
            asrLang = 'auto';
            asrStart(false);
          }, 'primary');
          pbtn('丢掉进度，从头重新识别', function () { preMode = 'lang'; preRender(); }, 'ghost');
          pnote('接着跑只识别没做完的那一段，之前识别过的不会重来');
        } else {
          pbtn('AI 识别字幕（识别完再播）', function () { preMode = 'lang'; preRender(); }, 'primary');
          pnote('识别在电脑显卡上跑，全程不联网、不上传');
        }
      } else {
        pnote('这台电脑没装识别引擎，只能自己找字幕');
      }
    } else if (preMode === 'lang' || preMode === 'asr') {
      preTitle.textContent = preMode === 'asr' ? '重新识别字幕' : '选识别语言';
      preDesc.textContent = '电脑本地听写，外文会自动翻成中文';
      var chips = document.createElement('div');
      chips.className = 'chips';
      chipRow(chips);
      preBody.appendChild(chips);
      if (asrRunning) {
        pbtn('暂停正在跑的识别', function () { asrCancel(); }, 'ghost');
      } else {
        pbtn('开始识别并翻译', function () { asrStart(!!aiInfo || asrForceOnce); asrForceOnce = false; }, 'primary');
      }
      pbtn('返回', function () {
        if (preMode === 'asr') { preHide(); openSheet('sub'); }
        else { preMode = 'choose'; preRender(); }
      }, 'ghost');
    } else if (preMode === 'pick') {
      preTitle.textContent = '选电脑上的字幕';
      preDesc.textContent = '同一个文件夹的字幕排在前面，点一下就用';
      pnote('正在读取…');
      loadSubsList();
    } else if (preMode === 'busy') {
      preTitle.textContent = asrStage === 'translating' ? '正在翻译成中文…' : '正在识别字幕…';
      preDesc.textContent = '识别完会自动开始播放，这期间可以先干别的';
      var pr = document.createElement('div');
      pr.className = 'pprog';
      pr.innerHTML = '<div class="pbar"><div class="pfill" id="preFill"></div></div>' +
                     '<div class="pdet" id="preDet"></div>';
      preBody.appendChild(pr);
      var logBox = document.createElement('div');
      logBox.className = 'plog';
      logBox.id = 'preLog';
      preBody.appendChild(logBox);
      $('preFill').style.width = Math.round((asrProgVal || 0) * 100) + '%';
      drawAsrDetail();
      pbtn('暂停识别（下次接着跑）', function () { asrCancel(); }, 'ghost');
      pbtn('不等了，先看画面', function () { preHide(); play(); }, 'ghost');
    }
  }

  function drawAsrDetail() {
    var det = $('preDet'), log = $('preLog');
    if (det) {
      var parts = [];
      if (asrStage === 'translating') {
        parts.push(asrMsg || '正在把识别结果翻成中文…');
      } else if (asrTotal > 0) {
        parts.push(fmtDur(asrPos) + ' / ' + fmtDur(asrTotal));
        if (asrLines) parts.push('已出 ' + asrLines + ' 句');
        if (asrEta >= 0) parts.push('预计还要 ' + fmtLeft(asrEta));
      } else {
        parts.push(asrMsg || '正在启动…');
      }
      det.textContent = parts.join(' · ');
    }
    if (log) {
      while (log.firstChild) log.removeChild(log.firstChild);
      if (!asrFeed.length) {
        var w = document.createElement('div');
        w.className = 'pl dim';
        w.textContent = asrMsg || '等待第一句…';
        log.appendChild(w);
      } else {
        for (var i = 0; i < asrFeed.length; i++) {
          var d = document.createElement('div');
          d.className = 'pl' + (i === asrFeed.length - 1 ? ' cur' : '');
          var t = document.createElement('span');
          t.className = 'plt';
          t.textContent = asrFeed[i].t || '';
          d.appendChild(t);
          d.appendChild(document.createTextNode(asrFeed[i].x || ''));
          log.appendChild(d);
        }
      }
    }
  }

  function useSubtitle(rel, name) {
    var url = '/f/' + rel.split('/').map(encodeURIComponent).join('/');
    fetch(url).then(function (r) {
      if (!r.ok) throw new Error('404');
      return r.arrayBuffer();
    }).then(function (b) {
      addTrack(toVtt(decodeBuf(b)), name.replace(/\.[^.]+$/, ''), 'picked');
      subIdx = v.textTracks.length - 1;
      applySub();
      try { localStorage.setItem(subKey(), rel); } catch (e) {}
      preHide();
      toast('已加载字幕：' + name);
      play();
    }).catch(function () { toast('这个字幕文件读不了'); });
  }

  function loadSubsList() {
    fetch('/subslist?p=' + encodeURIComponent(C.asrPath || ''))
      .then(function (r) { return r.json(); })
      .then(function (d) {
        preBody.innerHTML = '';
        var items = d.items || [];
        var same = items.filter(function (x) { return x.same; });
        var others = items.filter(function (x) { return !x.same; });
        var box = document.createElement('div');
        box.className = 'plist';
        preBody.appendChild(box);
        var section = function (title, arr) {
          if (!arr.length) return;
          var h = document.createElement('div');
          h.className = 'psech';
          h.textContent = title;
          box.appendChild(h);
          arr.forEach(function (it) {
            var r = document.createElement('div');
            r.className = 'pitem';
            var nm = document.createElement('span');
            nm.className = 'pnm'; nm.textContent = it.name;
            var mt = document.createElement('span');
            mt.className = 'pmeta';
            mt.textContent = (it.same ? '同目录' : (it.dir || '共享根目录')) + ' · ' + it.size;
            r.appendChild(nm); r.appendChild(mt);
            r.onclick = function (e) { e.stopPropagation(); useSubtitle(it.path, it.name); };
            box.appendChild(r);
          });
        };
        if (aiInfo) {
          var h0 = document.createElement('div');
          h0.className = 'psech';
          h0.textContent = '这个视频已经识别过 · 不用再跑';
          box.appendChild(h0);
          var r0 = document.createElement('div');
          r0.className = 'pitem';
          var n0 = document.createElement('span');
          n0.className = 'pnm';
          n0.textContent = '直接用 AI 已识别的字幕';
          var m0 = document.createElement('span');
          m0.className = 'pmeta';
          m0.textContent = (aiInfo.lines ? aiInfo.lines + ' 句' : '已生成') +
            (aiInfo.detected ? ' · ' + langCN(aiInfo.detected) : '');
          r0.appendChild(n0); r0.appendChild(m0);
          r0.onclick = function (e) {
            e.stopPropagation();
            var idx = aiZhTrack();
            if (idx < 0) { toast('字幕还没加载好，稍等一下'); return; }
            subIdx = idx; applySub(); preHide(); play();
            toast('已用上现成的 AI 字幕');
          };
          box.appendChild(r0);
        }
        section('和视频同一个文件夹', same);
        section('共享目录里的其它字幕', others);
        if (!items.length) pnote('这个共享目录里没有 .srt / .vtt 文件');
        pbtn('从手机里选字幕文件', function () { preHide(); fileInput.click(); }, 'ghost');
        pbtn('返回', function () { preMode = 'choose'; preRender(); }, 'ghost');
      })
      .catch(function () {
        preBody.innerHTML = '';
        pnote('读取失败：服务可能已经关了');
        pbtn('返回', function () { preMode = 'choose'; preRender(); }, 'ghost');
      });
  }

  function chipRow(el) {
    [['auto', '自动'], ['zh', '中文'], ['en', '英文'], ['ja', '日文'], ['ko', '韩文']].forEach(function (p) {
      var b = document.createElement('button');
      b.className = 'chip' + (asrLang === p[0] ? ' on' : '');
      b.textContent = p[1];
      b.onclick = function (e) {
        e.stopPropagation();
        if (asrRunning) return;
        asrLang = p[0];
        try { localStorage.setItem('lvs:asrlang', asrLang); } catch (e1) {}
        refreshSubUI();
      };
      el.appendChild(b);
    });
  }

  function renderSubSheet() {
    var box = $('subList');
    if (!box) return;
    var hint = $('subHint');
    if (hint) hint.textContent = v.textTracks.length ? (v.textTracks.length + ' 条字幕轨') : '没有字幕？让电脑自己听';
    box.innerHTML = '';
    var mk = function (label, cur, fn) {
      var r = document.createElement('div');
      r.className = 'row2' + (cur ? ' cur' : '');
      var sp = document.createElement('span');
      sp.className = 'nm'; sp.textContent = label;
      r.appendChild(sp);
      r.onclick = function (e) { e.stopPropagation(); fn(); };
      box.appendChild(r);
      return r;
    };
    mk('关闭字幕', subIdx < 0, function () { subIdx = -1; applySub(); renderSubSheet(); });
    for (var i = 0; i < v.textTracks.length; i++) {
      (function (i) {
        mk(v.textTracks[i].label || ('字幕 ' + (i + 1)), i === subIdx, function () {
          subIdx = i; applySub(); renderSubSheet(); toast('字幕：' + (v.textTracks[i].label || '开'));
        });
      })(i);
    }

    var sec = document.createElement('div');
    sec.className = 'subsec';
    sec.innerHTML = 'AI 识别字幕<span class="ssub">' +
      (!C.asr ? '这台电脑没装识别引擎'
        : (aiInfo ? '这个视频识别过了，直接用现成的，不用再跑一遍'
          : (partInfo ? '上次没识别完就关掉了，进度存着，可以接着跑'
            : '电脑本地听写，选语言后开始；外文会自动翻成中文'))) + '</span>';
    box.appendChild(sec);

    if (partInfo && C.asr) {
      var contBtn = document.createElement('button');
      contBtn.className = 'asrbtn';
      contBtn.style.background = 'transparent';
      contBtn.style.border = '1px solid rgba(120,220,150,.5)';
      contBtn.style.color = '#8fe0a8';
      contBtn.textContent = '接着上次的识别继续跑' +
        '（已完成 ' + (Number(partInfo.partPct) || 0) + '%' +
        (partInfo.partCues ? ' · 已出 ' + partInfo.partCues + ' 句' : '') + '）';
      contBtn.onclick = function (e) {
        e.stopPropagation();
        closeSheet();
        asrLang = 'auto';
        asrStart(false);   // 不带 force → 服务端会从断点接着跑
      };
      box.appendChild(contBtn);
    }

    if (aiInfo && C.asr) {
      var useBtn = document.createElement('button');
      useBtn.className = 'asrbtn';
      useBtn.style.background = 'transparent';
      useBtn.style.border = '1px solid rgba(255,255,255,.16)';
      useBtn.textContent = '直接使用 AI 已识别的字幕' +
        (aiInfo.lines ? '（' + aiInfo.lines + ' 句' + (aiInfo.detected ? ' · ' + langCN(aiInfo.detected) : '') + '）' : '');
      useBtn.onclick = function (e) {
        e.stopPropagation();
        var idx = aiZhTrack();
        if (idx < 0) { toast('字幕轨还没加载好，稍等一下'); return; }
        subIdx = idx; applySub(); renderSubSheet();
        preHide();
        toast('已切到 AI 字幕（没重新识别）');
        play();
      };
      box.appendChild(useBtn);
    }

    if (C.asr) {
      var go = document.createElement('button');
      go.className = 'asrbtn';
      go.textContent = asrRunning ? '正在识别 · 看一眼进度'
        : (aiInfo ? '重新识别（换语言）'
          : (partInfo ? '从头重新识别（丢掉上次进度）' : 'AI 识别字幕（选语言）'));
      go.onclick = function (e) {
        e.stopPropagation();
        if (asrRunning) { closeSheet(); preShow('busy'); return; }
        closeSheet();
        if (partInfo && !aiInfo) { asrForceOnce = true; }   // 用户点了"从头重新识别"
        preShow('asr');
      };
      box.appendChild(go);

      if (asrRunning) {
        var stopBtn = document.createElement('button');
        stopBtn.className = 'asrbtn';
        stopBtn.style.background = 'transparent';
        stopBtn.style.border = '1px solid rgba(255,120,120,.55)';
        stopBtn.style.color = '#ff9a9a';
        stopBtn.textContent = '暂停识别（下次接着跑）';
        stopBtn.onclick = function (e) { e.stopPropagation(); asrCancel(); };
        box.appendChild(stopBtn);
      }

      var taskBox = document.createElement('div');
      taskBox.className = 'asrtasks';
      taskBox.id = 'asrTasks';
      box.appendChild(taskBox);
      loadAsrTasks();

      if (asrDetected && hasSrvSub()) {
        var hint = document.createElement('div');
        hint.className = 'asrhint';
        hint.style.margin = '2px 14px 12px';
        var weak = asrProb > 0 && asrProb < 0.75;
        hint.textContent = '上次识别的语言：' + langCN(asrDetected) + (asrProb ? '（' + Math.round(asrProb * 100) + '%）' : '') +
          (weak ? ' · 把握不大，听着不对就换个语言重来' : '');
        box.appendChild(hint);
      }
    }

    mk('用电脑上的字幕文件…', false, function () { closeSheet(); preShow('pick'); });
    mk('从手机里选字幕文件…', false, function () { closeSheet(); fileInput.click(); });
  }

  var asrTasksTimer = 0;

  function loadAsrTasks() {
    fetch('/asr/tasks').then(function (r) { return r.json(); }).then(function (d) {
      var holder = $('asrTasks');
      if (!holder) { clearTimeout(asrTasksTimer); return; }
      var all = d.tasks || [];
      var ts = all.filter(function (t) {
        return t.state === 'running' || t.state === 'paused' || t.state === 'error';
      }).slice(0, 6);
      var busyCount = all.filter(function (t) { return t.state === 'running'; }).length;
      holder.innerHTML = '';
      if (!ts.length) { clearTimeout(asrTasksTimer); return; }
      var h = document.createElement('div');
      h.className = 'psech';
      h.textContent = busyCount ? ('识别中的任务（' + busyCount + '）') : '刚才的识别任务';
      holder.appendChild(h);
      ts.forEach(function (t) {
        var row = document.createElement('div');
        row.className = 'asrtask' + (t.state === 'running' ? ' run' : '');
        var nm = document.createElement('div');
        nm.className = 'asrtn';
        nm.textContent = t.name || t.rel || '未知视频';
        row.appendChild(nm);
        var st = document.createElement('div');
        st.className = 'asrts';
        if (t.state === 'running') {
          var pct = (t.stage === 'starting') ? 0 : Math.round((Number(t.progress) || 0) * 100);
          st.textContent = (t.stage === 'translating' ? '正在翻译 ' : '识别中 ') + pct + '%' +
            (t.lines ? ' · 已出 ' + t.lines + ' 句' : '') +
            (Number(t.eta) > 0 ? ' · 还要 ' + fmtLeft(Number(t.eta)) : '');
        } else if (t.state === 'paused') {
          var pctP = Math.round((Number(t.progress) || 0) * 100);
          st.textContent = '已暂停 · 已完成 ' + pctP + '%' +
            (t.lines ? ' · 已出 ' + t.lines + ' 句' : '') + ' · 点「继续」接着跑';
        } else {
          st.textContent = t.msg || '出错了';
        }
        row.appendChild(st);
        if (t.state === 'running') {
          var bx = document.createElement('button');
          bx.className = 'asrtx';
          bx.textContent = '暂停';
          bx.onclick = function (e) { e.stopPropagation(); cancelTask(t.id); };
          row.appendChild(bx);
        } else if (t.state === 'paused' && t.rel) {
          var bResume = document.createElement('button');
          bResume.className = 'asrtx';
          bResume.style.borderColor = 'rgba(120,220,150,.55)';
          bResume.style.color = '#8fe0a8';
          bResume.textContent = '继续';
          bResume.onclick = function (e) { e.stopPropagation(); resumeTask(t.rel); };
          row.appendChild(bResume);
        }
        holder.appendChild(row);
      });
      clearTimeout(asrTasksTimer);
      if (busyCount) asrTasksTimer = setTimeout(loadAsrTasks, 3000);
    }).catch(function () { });
  }

  function cancelTask(id) {
    fetch('/asr/cancel?id=' + encodeURIComponent(id))
      .then(function (r) { return r.json(); })
      .then(function (d) {
        if (asrId && asrId === id) { asrRunning = false; clearTimeout(asrTimer); asrId = ''; }
        toast(d && d.killed ? '已暂停，下次打开可以接着跑' : '已暂停');
        if (preMode === 'busy') { preHide(); openSheet('sub'); }
        loadAsrTasks();
      })
      .catch(function () { toast('取消失败：连不上电脑上的服务'); });
  }

  function asrCancel() {
    var id = asrId;
    if (!id && !asrRunning) { toast('现在没有在识别的任务'); return; }
    asrRunning = false;
    clearTimeout(asrTimer);
    asrMsg = '';
    toast('正在取消…');
    if (id) { cancelTask(id); asrId = ''; }
    if (preMode === 'busy') { preHide(); openSheet('sub'); }
  }

  function resumeTask(rel) {
    if (!rel) { toast('拿不到这个视频的路径'); return; }
    fetch('/asr/start?p=' + encodeURIComponent(rel) + '&lang=auto')
      .then(function (r) { return r.json(); })
      .then(function (d) {
        if (d.state === 'busy') { toast(d.msg || '还有别的视频在识别，等那个完事'); return; }
        if (d.state === 'exists') { toast('这个视频已经有字幕了'); loadAsrTasks(); return; }
        toast('接着上次的进度继续跑');
        if (d.id) { asrId = d.id; asrRunning = true; }
        loadAsrTasks();
      })
      .catch(function () { toast('连不上电脑上的服务'); });
  }

  function asrStart(force) {
    if (asrRunning) return;
    if (!C.asrPath) { toast('拿不到这个视频的路径'); return; }
    asrRunning = true; asrMsg = '正在启动识别引擎…'; asrProgVal = 0.02;
    asrDetected = ''; asrProb = 0;
    asrStage = ''; asrPos = 0; asrTotal = 0; asrLines = 0; asrEta = -1; asrFeed = [];
    preShow('busy');
    fetch('/asr/start?p=' + encodeURIComponent(C.asrPath) + '&lang=' + asrLang + (force ? '&force=1' : ''))
      .then(function (r) { return r.json(); })
      .then(function (d) {
        if (d.state === 'exists') { asrRunning = false; asrDone({ srt: d.srt || [] }); toast('已经识别过，直接用现成的字幕'); return; }
        if (d.id && (d.state === 'started' || d.state === 'running')) { asrId = d.id; asrPoll(); return; }
        asrRunning = false;
        preMode = 'lang'; preRender(); toast(d.msg || '启动失败');
      })
      .catch(function () {
        asrRunning = false;
        preMode = 'lang'; preRender(); toast('连不上电脑上的服务');
      });
  }

  function asrPoll() {
    clearTimeout(asrTimer);
    fetch('/asr/status?id=' + asrId).then(function (r) { return r.json(); }).then(function (d) {
      asrProgVal = Math.max(0.02, Math.min(1, Number(d.progress) || 0));
      asrMsg = d.msg || '识别中…';
      if (d.stage) asrStage = d.stage;
      if (d.pos !== undefined && d.pos !== null) asrPos = Number(d.pos) || 0;
      if (d.total !== undefined && d.total !== null) asrTotal = Number(d.total) || 0;
      if (d.lines !== undefined && d.lines !== null) asrLines = Number(d.lines) || 0;
      if (d.eta !== undefined && d.eta !== null) asrEta = Number(d.eta);
      if (d.feed && d.feed.length) asrFeed = d.feed;
      if (d.detected) asrDetected = d.detected;
      if (d.lang_prob !== undefined && d.lang_prob !== null) asrProb = Number(d.lang_prob) || 0;
      if (d.state === 'done') { asrRunning = false; asrDone(d); }
      else if (d.state === 'cancelled') {
        asrRunning = false;
        asrMsg = '';
        if (preMode === 'busy') { preHide(); openSheet('sub'); }
        toast('已暂停，下次接着跑');
      }
      else if (d.state === 'error' || d.state === 'none') {
        asrRunning = false;
        preMode = 'lang'; preRender(); toast(d.msg || '识别失败');
      } else {
        if (preMode === 'busy') {
          if ($('preFill')) $('preFill').style.width = Math.round(asrProgVal * 100) + '%';
          drawAsrDetail();
        }
        asrTimer = setTimeout(asrPoll, 1200);
      }
    }).catch(function () { asrTimer = setTimeout(asrPoll, 2000); });
  }

  function aiZhTrack() {
    var els = v.querySelectorAll('track'), first = -1, i, lb;
    for (i = 0; i < els.length; i++) {
      if ((els[i].dataset.kind || '') !== 'srv') continue;
      lb = els[i].getAttribute('label') || '';
      if (first < 0) first = i;
      if (lb === '中文' || lb === '字幕' || /\.zh\.srt$/i.test(els[i].getAttribute('src') || '')) return i;
    }
    return first;
  }

  function hasSrvSub() {
    var els = v.querySelectorAll('track'), i;
    for (i = 0; i < els.length; i++) { if ((els[i].dataset.kind || '') === 'srv') return true; }
    return false;
  }

  function dropAiTracks() {
    var els = Array.prototype.slice.call(v.querySelectorAll('track')), kill = [];
    for (var i = 0; i < els.length; i++) {
      var kindAttr = els[i].dataset ? els[i].dataset.kind : '';
      var lb = els[i].getAttribute('label') || '';
      if (kindAttr === 'srv' || lb.indexOf('AI') >= 0) kill.push(els[i]);
    }
    for (var k = 0; k < kill.length; k++) {
      if (kill[k].parentNode) kill[k].parentNode.removeChild(kill[k]);
    }
    if (kill.length) { subIdx = -1; applySub(); }
  }

  function asrDone(d) {
    var files = d.srt || [];
    asrDetected = d.detected || '';
    asrProb = Number(d.lang_prob) || 0;
    var dir = C.src.slice(0, C.src.lastIndexOf('/') + 1);
    if (!files.length) { preHide(); renderSubSheet(); toast('识别完了，但没生成字幕文件'); return; }
    dropAiTracks();
    var n = 0, pick = -1;
    files.forEach(function (fn) {
      var isZh = /\.zh\.srt$/i.test(fn);
      var label = isZh ? '中文' : (/\.orig\.srt$/i.test(fn) ? '原文' : fn);
      fetch(dir + encodeURIComponent(fn)).then(function (r) { return r.arrayBuffer(); }).then(function (b) {
        addTrack(toVtt(decodeBuf(b)), label, 'srv');
        var idx = v.textTracks.length - 1;
        if (isZh) pick = idx;
        else if (pick < 0) pick = idx;
        n++;
        if (isZh || n === files.length) {
          if (pick >= 0) { subIdx = pick; applySub(); }
          renderSubSheet();
          preHide();
          play();
        }
      }).catch(function () { n++; });
    });
    toast('字幕生成好了');
  }

  var manualSub = false;
  var fileInput = document.createElement('input');
  fileInput.type = 'file'; fileInput.accept = '.srt,.vtt,text/vtt,application/x-subrip';
  fileInput.style.display = 'none';
  document.body.appendChild(fileInput);
  fileInput.addEventListener('change', function () {
    var f = fileInput.files && fileInput.files[0];
    if (!f) return;
    var fr = new FileReader();
    fr.onload = function () {
      addTrack(toVtt(decodeBuf(fr.result)), f.name.replace(/\.[^.]+$/, ''), 'local');
      manualSub = true;
      bCC.style.display = '';
      subIdx = v.textTracks.length - 1;
      applySub();
      toast('已加载字幕：' + f.name);
      fileInput.value = '';
    };
    fr.readAsArrayBuffer(f);
  });
  bCC.onclick = function (e) {
    e.stopPropagation();
    if (open === 'sub') closeSheet(); else openSheet('sub');
    poke();
  };
  bCC.style.display = '';
  loadSubs();

  /* 没带字幕就先把选择摆出来；记住上次用过的字幕文件 */
  function openStartChoice() {
    var rem = null;
    try { rem = localStorage.getItem(subKey()); } catch (e) {}
    if (!rem) { preShow('choose'); return; }
    var url = '/f/' + rem.split('/').map(encodeURIComponent).join('/');
    fetch(url).then(function (r) {
      if (!r.ok) throw new Error('404');
      return r.arrayBuffer();
    }).then(function (b) {
      addTrack(toVtt(decodeBuf(b)), rem.split('/').pop().replace(/\.[^.]+$/, ''), 'picked');
      subIdx = v.textTracks.length - 1;
      applySub();
      play();
    }).catch(function () {
      try { localStorage.removeItem(subKey()); } catch (e) {}
      preShow('choose');
    });
  }
  if (!(C.subs || []).length) setTimeout(openStartChoice, 60);
  if (aiInfo && (C.subs || []).length) {
    setTimeout(function () {
      toast('这个视频识别过了' + (aiInfo.lines ? '（' + aiInfo.lines + ' 句）' : '') + '，直接用现成字幕');
    }, 700);
  }

  /* ---------------- 画中画 / 全屏 / 音量 ---------------- */
  if (document.pictureInPictureEnabled && v.requestPictureInPicture) {
    bPip.style.display = '';
    bPip.onclick = function (e) {
      e.stopPropagation();
      if (document.pictureInPictureElement) document.exitPictureInPicture();
      else v.requestPictureInPicture().catch(function () { toast('这个浏览器不支持画中画'); });
    };
  }
  function toggleFs() {
    var d = document;
    if (d.fullscreenElement || d.webkitFullscreenElement) {
      (d.exitFullscreen || d.webkitExitFullscreen || function () {}).call(d);
    } else if (IOS && v.webkitEnterFullscreen) {
      v.webkitEnterFullscreen();
    } else if (appEl.requestFullscreen || appEl.webkitRequestFullscreen) {
      (appEl.requestFullscreen || appEl.webkitRequestFullscreen).call(appEl);
    } else if (v.webkitEnterFullscreen) {
      v.webkitEnterFullscreen();
    } else { toast('这个浏览器不支持全屏'); }
  }
  bFs.onclick = function (e) { e.stopPropagation(); toggleFs(); poke(); };
  bVol.onclick = function (e) {
    e.stopPropagation();
    v.muted = !v.muted;
    bVol.innerHTML = v.muted ? IC.mute : IC.vol;
    hudOn(v.muted ? '🔇' : '🔊', v.muted ? '已静音' : '声音已开', v.muted ? 0 : v.volume);
  };
  v.addEventListener('volumechange', function () {
    bVol.innerHTML = (v.muted || v.volume === 0) ? IC.mute : IC.vol;
  });

  /* ---------------- 手势 ---------------- */
  var g = null, bri = 1, lastTap = { t: 0, x: 0, timer: null };

  function applyBri() { v.style.filter = bri < 0.995 ? 'brightness(' + bri.toFixed(3) + ')' : 'none'; }

  stage.addEventListener('pointerdown', function (e) {
    if (e.target.closest && e.target.closest('.ctrl,.top,.sheet,.err,.bigplay')) return;
    if (e.button && e.button !== 0) return;
    var sp = local(e);
    g = {
      x: sp.x, y: sp.y, t: Date.now(), mode: null, moved: false,
      startT: v.currentTime || 0, startVol: v.volume, startBri: bri,
      left: sp.x < appW() / 2
    };
    try { stage.setPointerCapture(e.pointerId); } catch (err) {}
    clearTimeout(g.holdTimer);
    if (!v.paused) {
      g.holdTimer = setTimeout(function () {
        if (g && !g.moved && !g.mode) {
          g.mode = 'hold'; v.playbackRate = 2;
          hudOn('▶▶', '2× 倍速中');
        }
      }, 420);
    }
  });

  stage.addEventListener('pointermove', function (e) {
    if (!g) return;
    var sp = local(e);
    var dx = sp.x - g.x, dy = sp.y - g.y;
    if (!g.moved && (Math.abs(dx) > 8 || Math.abs(dy) > 8)) {
      g.moved = true; clearTimeout(g.holdTimer);
    }
    if (!g.mode && g.moved) {
      if (Math.abs(dx) > Math.abs(dy) * 1.2) g.mode = 'seek';
      else if (Math.abs(dy) > 12) g.mode = g.left ? 'bright' : 'vol';
    }
    var H = appH() * 0.92;
    if (g.mode === 'seek') {
      var span = clamp((v.duration || 0) * 0.5, 40, 150);
      var nt = clamp(g.startT + (dx / Math.max(1, appW())) * span, 0, v.duration || 0);
      g.target = nt;
      hudOn(dx > 0 ? '»' : '«', fmt(nt) + (dx > 0 ? '  +' : '  -') + Math.abs(Math.round(nt - g.startT)) + 's',
            v.duration ? nt / v.duration : 0);
    } else if (g.mode === 'bright') {
      bri = clamp(g.startBri - dy / H, 0.18, 1);
      applyBri();
      hudOn('☀', Math.round((bri - 0.18) / 0.82 * 100) + '%', (bri - 0.18) / 0.82);
    } else if (g.mode === 'vol') {
      if (IOS) {
        hudOn('🔊', 'iPhone 用侧边键调音量', null);
      } else {
        var nv = clamp(g.startVol - dy / H, 0, 1);
        try { v.volume = nv; v.muted = nv === 0; } catch (err) {}
        hudOn(nv === 0 ? '🔇' : '🔊', Math.round(nv * 100) + '%', nv);
      }
    }
    if (g.mode) e.preventDefault();
  }, { passive: false });

  function endGesture(e) {
    if (!g) return;
    clearTimeout(g.holdTimer);
    var dur = Date.now() - g.t, wasMode = g.mode;
    if (wasMode === 'seek' && typeof g.target === 'number') {
      v.currentTime = g.target; toast(fmt(g.target));
    } else if (wasMode === 'hold') {
      v.playbackRate = speed;
    }
    hudOff();
    if (!g.moved && dur < 320 && !wasMode) {
      var now = Date.now(), px = local(e).x;
      if (now - lastTap.t < 320 && Math.abs(px - lastTap.x) < 80) {
        clearTimeout(lastTap.timer);
        var d = (px < appW() / 2) ? -10 : 10;
        seekRel(d);
        var rip = $(d < 0 ? 'ripL' : 'ripR');
        rip.classList.add('on');
        setTimeout(function () { rip.classList.remove('on'); }, 380);
        lastTap.t = 0;
      } else {
        lastTap.t = now; lastTap.x = px;
        clearTimeout(lastTap.timer);
        lastTap.timer = setTimeout(toggleUI, 240);
      }
    }
    g = null;
  }
  stage.addEventListener('pointerup', endGesture);
  stage.addEventListener('pointercancel', function () {
    if (g) { clearTimeout(g.holdTimer); hudOff(); if (g.mode === 'hold') v.playbackRate = speed; g = null; }
  });

  /* ---------------- 续播 ---------------- */
  function posKey() { return 'lvs:' + location.pathname; }
  var lastSave = 0;
  function savePos(force) {
    if (!v.duration || v.currentTime < 5) return;
    if (!force && Date.now() - lastSave < 5000) return;
    lastSave = Date.now();
    try { localStorage.setItem(posKey(), String(Math.floor(v.currentTime))); } catch (e) {}
  }
  window.addEventListener('pagehide', function () { savePos(true); });
  v.addEventListener('loadedmetadata', function () {
    var s = parseFloat(localStorage.getItem(posKey()) || '0');
    if (s > 8 && s < (v.duration || 0) - 12) {
      v.currentTime = s;
      toast('已从 ' + fmt(s) + ' 继续播放');
    }
    render();
  });

  /* ---------------- 键盘（电脑上用） ---------------- */
  document.addEventListener('keydown', function (e) {
    if (e.target && /input|textarea/i.test(e.target.tagName)) return;
    var k = e.key;
    if (k === ' ' || k === 'k') { e.preventDefault(); togglePlay(); poke(); }
    else if (k === 'ArrowLeft') { e.preventDefault(); seekRel(-5); }
    else if (k === 'ArrowRight') { e.preventDefault(); seekRel(5); }
    else if (k === 'ArrowUp') { e.preventDefault(); try { v.volume = clamp(v.volume + .1, 0, 1); } catch (x) {} }
    else if (k === 'ArrowDown') { e.preventDefault(); try { v.volume = clamp(v.volume - .1, 0, 1); } catch (x) {} }
    else if (k === 'm') { v.muted = !v.muted; }
    else if (k === 'f') { toggleFs(); }
    else if (k === 'Escape') { closeSheet(); }
    else if (k === 's') { bCC.click(); }
  });

  /* ---------------- 锁屏控制 ---------------- */
  if ('mediaSession' in navigator) {
    try {
      navigator.mediaSession.metadata = new MediaMetadata({
        title: C.title || '视频', artist: '局域网播放', album: C.dirName || ''
      });
      navigator.mediaSession.setActionHandler('play', play);
      navigator.mediaSession.setActionHandler('pause', function () { v.pause(); });
      navigator.mediaSession.setActionHandler('seekbackward', function () { seekRel(-10); });
      navigator.mediaSession.setActionHandler('seekforward', function () { seekRel(10); });
      if (hasNext()) navigator.mediaSession.setActionHandler('nexttrack', function () { location.href = PL[IDX + 1].url; });
    } catch (e) {}
  }

  /* ---------------- 出错兜底 ---------------- */
  v.addEventListener('error', function () {
    errEl.classList.add('on');
    $('errMsg').textContent = '常见原因：MKV / AVI / 特殊 HEVC 编码，iPhone 自带播放器不认。' +
      (C.sizeText ? '文件大小 ' + C.sizeText + '。' : '') + '转成 MP4（H.264 + AAC）就能直接播。';
  });

  /* ---------------- 初始化 ---------------- */
  v.src = C.src || '';
  bigplay.classList.remove('hide');
  render();
  window.addEventListener('orientationchange', function () { setTimeout(render, 200); });
})();
