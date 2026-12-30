/* ALFA "ऐप के बारे में" पन्ना, हर WebView ऐप के लिए एक ही फ़ाइल। यहीं बदलें, ऐप के अंदर नहीं।
   डेटा: window.ALFA_ABOUT (stamp.py बनाता है)। संस्करण और build असली APK से; यहाँ हाथ से कभी नहीं।
   ALFAAbout.init({ css, en, back, apk, own })  ALFAAbout.open()  .back()  .ver()  .html() */
(function () {
  'use strict';
  var O = {}, box = null, last = null, D = window.ALFA_ABOUT || { name: ['', ''], v: '', code: 0, log: [], feat: [] };
  var MH = ['जनवरी', 'फ़रवरी', 'मार्च', 'अप्रैल', 'मई', 'जून', 'जुलाई', 'अगस्त', 'सितंबर', 'अक्टूबर', 'नवंबर', 'दिसंबर'],
    ME = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  function en() { return !!(O.en && O.en()); }
  function T(p) { return typeof p === 'string' ? p : en() ? p[1] : p[0]; }
  function L(h, e) { return en() ? e : h; }
  function esc(s) { return String(s).replace(/[&<>"]/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]; }); }
  function day(s) { var a = s.split('-'); return +a[2] + ' ' + (en() ? ME : MH)[a[1] - 1] + ' ' + a[0]; }
  function apk() { try { return O.apk ? O.apk() : JSON.parse(window.Android.info()).version; } catch (e) { return ''; } }
  function ver() { return apk() || D.v; }
  function same() { return ver() === D.v; }          // stamp.py के बिना बनी APK में ही अलग होगा
  function vis(p) { return !p[2] || !!(O.own && O.own()); }   // तीसरा अंक 1 = केवल मालिक के रूप में दिखे; own न दिया हो तो छिपा
  function ul(a) { return '<ul>' + a.filter(vis).map(function (x) { return '<li>' + esc(T(x)) + '</li>'; }).join('') + '</ul>'; }
  function html() {
    var g = D.log[0], old = D.log.slice(1).filter(function (x) { return x.new.some(vis); }), s = same();
    return '<div class="ab-top" translate="no"><span class="ab-n">' + esc(T(D.name)) + '</span><b class="ab-v">' + esc(ver()) + '</b><span class="ab-s">' +
      (s && g ? L('बिल्ड ', 'Build ') + D.code + '<i></i>' + day(g.d) : L('इस APK का ब्योरा दर्ज नहीं', 'No notes for this build')) + '</span></div>' +
      '<div translate="no">' + (s && g && g.new.some(vis) ? '<h3>' + L('इस संस्करण में नया', 'New in this version') + '</h3>' + ul(g.new) : '') +
      '<h3>' + L('इस ऐप में क्या-क्या है', 'What this app does') + '</h3>' + D.feat.filter(function (f) { return vis(f.h); }).map(function (f) { return '<h4>' + esc(T(f.h)) + '</h4>' + ul(f.l); }).join('') +
      (old.length ? '<h3>' + L('पिछले संस्करण', 'Earlier versions') + '</h3>' + old.map(function (x) { return '<p class="ab-o"><b>' + esc(x.v) + '</b><span>' + day(x.d) + '</span>' + esc(x.new.filter(vis).map(T).join(L('। ', '. ')).replace(/।। /g, '। ').replace(/\.\. /g, '. ')) + '</p>'; }).join('') : '') + '</div>';
  }
  function style() {
    if (document.getElementById('ab-css')) return;
    var s = document.createElement('style'); s.id = 'ab-css';
    s.textContent = '.ab{position:fixed;inset:0;z-index:99990;display:flex;flex-direction:column;background:var(--ab-bg,#fff);color:var(--ab-ink,#14213d);font-family:inherit;outline:0}' +
      '.ab-bar{display:flex;align-items:center;gap:4px;flex:none;height:calc(50px + env(safe-area-inset-top,0px));padding:env(safe-area-inset-top,0px) 12px 0 4px;border-bottom:1px solid var(--ab-line,#d5dbe8)}' +
      '.ab-bar button{width:46px;height:46px;flex:none;display:grid;place-items:center;border:0;background:none;color:inherit;padding:0}.ab-bar h2{margin:0;font-size:19px;font-weight:700;line-height:1.3;color:inherit}' +
      '.ab-body{flex:1;overflow-y:auto;-webkit-overflow-scrolling:touch}' +
      '.ab-in{padding:4px 16px calc(24px + env(safe-area-inset-bottom,0px));max-width:640px;margin:0 auto;text-align:left;font-size:15.5px;line-height:1.45;color:var(--ab-ink,#14213d)}' +
      '.ab-in .ab-top{display:grid;grid-template-columns:1fr auto;align-items:end;gap:0 12px;padding:10px 0 12px;border-bottom:2px solid var(--ab-ac,#2456b4)}' +
      '.ab-in .ab-n{font-size:20px;font-weight:700;line-height:1.3}.ab-in .ab-v{font-size:34px;line-height:1;font-weight:700;color:var(--ab-ac,#2456b4);grid-row:1/3;grid-column:2;align-self:center;font-variant-numeric:tabular-nums}' +
      '.ab-in .ab-s{font-size:14px;color:var(--ab-mut,#56617a)}.ab-in .ab-s i{display:inline-block;width:4px;height:4px;border-radius:50%;background:currentColor;margin:0 7px;vertical-align:middle}' +
      '.ab-in h3{margin:16px 0 4px;font-size:17px;font-weight:700;line-height:1.3;color:var(--ab-ac,#2456b4);background:none;padding:0;border:0}.ab-in h4{margin:9px 0 1px;font-size:15.5px;font-weight:700;line-height:1.35;color:inherit;background:none;padding:0;border:0}' +
      '.ab-in ul{margin:0;padding:0 0 0 17px;list-style:disc}.ab-in li{margin:2px 0;padding:0;list-style:inherit}.ab-in li::marker{color:var(--ab-ac,#2456b4)}' +
      '.ab-in .ab-o{margin:6px 0 0;font-size:14.5px;color:var(--ab-mut,#56617a)}.ab-in .ab-o b{color:var(--ab-ink,#14213d);margin-right:8px}.ab-in .ab-o span{margin-right:8px;font-weight:600}' +
      '.ab button:focus-visible{outline:2px solid var(--ab-ac,#2456b4);outline-offset:-3px}';
    document.head.appendChild(s);
  }
  function open() {
    close(); style(); last = document.activeElement;
    box = document.createElement('div'); box.className = 'ab'; box.setAttribute('role', 'dialog'); box.setAttribute('aria-modal', 'true'); box.setAttribute('aria-label', L('ऐप के बारे में', 'About this app'));
    if (O.css) box.style.cssText = O.css;
    box.innerHTML = '<div class="ab-bar"><button type="button" aria-label="' + L('वापस', 'Back') + '"><svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M15 5l-7 7 7 7"/></svg></button><h2 translate="no">' + L('ऐप के बारे में', 'About this app') + '</h2></div><div class="ab-body"><div class="ab-in">' + html() + '</div></div>';
    document.body.appendChild(box);
    box.querySelector('button').onclick = close; box.tabIndex = -1; try { box.focus({ preventScroll: true }); } catch (e) {}
  }
  function close() { if (!box) return false; box.remove(); box = null; try { last && last.focus({ preventScroll: true }); } catch (e) {} return true; }
  window.ALFAAbout = {
    init: function (o) {
      O = o || {}; style();
      if (O.back) { var old = window[O.back]; window[O.back] = function () { return close() || (old ? old.apply(this, arguments) : false); }; }
    },
    open: open, back: close, ver: ver, html: function () { style(); return '<div class="ab-in"' + (O.css ? ' style="' + esc(O.css) + '"' : '') + '>' + html() + '</div>'; }
  };
})();
