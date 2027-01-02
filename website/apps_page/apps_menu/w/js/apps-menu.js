/* "ऐप्स" मेनू: सारे ऐप के नाम /data/apps.json से।
   नया ऐप जोड़ना हो तो बस उस फ़ाइल में एक प्रविष्टि: id, name, page, icon, menu:true (केवल छात्रों वाले ऐप; निजी ऐप कभी नहीं)।
   फ़ाइल न मिले तो पन्ने में लिखे नाम ही दिखते हैं। */
(function () {
  if (window.__alfaApps) return;
  window.__alfaApps = true;
  /* जो पन्ने Play वाला ऐप खोलता है, उन पर ऐप्स का मेनू नहीं (Play की नीति) */
  if (/^\/(oprep-(privacy|terms|delete-account)|refund-policy|contact-us|job)(-preview)?(\.html|\/|$)/.test(location.pathname)) return;
  var esc = function (s) { return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;"); };
  var here = location.pathname.replace(/\.html$/, "").replace(/\/$/, "");
  var apps = null;
  function paint() {
    document.querySelectorAll("[data-apps]").forEach(function (box) {
      if (!apps) return;
      var key = apps.map(function (a) { return a.page + "|" + a.name; }).join();
      var now = [].map.call(box.querySelectorAll("a"), function (a) { return a.getAttribute("href") + "|" + a.getAttribute("data-n"); }).join();
      if (key === now) return;
      var pics = box.classList.contains("apd-p");
      box.innerHTML = apps.map(function (a) {
        return '<a href="' + esc(a.page) + '" data-n="' + esc(a.name) + '"' + (a.page === here ? ' aria-current="page"' : "") + ">" +
          (pics && a.icon ? '<img src="' + esc(a.icon) + '" width="30" height="30" alt="" loading="lazy">' : "") + "<span>" + esc(a.name) + "</span></a>";
      }).join("");
    });
  }
  document.addEventListener("click", function (e) {
    document.querySelectorAll("details.apd-t[open]").forEach(function (d) { if (!d.contains(e.target)) d.removeAttribute("open"); });
  });
  document.addEventListener("keydown", function (e) {
    if (e.key !== "Escape") return;
    document.querySelectorAll("details.apd[open]").forEach(function (d) { d.removeAttribute("open"); });
  });
  window.alfaAppsPaint = paint;
  fetch("/data/apps.json", { cache: "no-cache" }).then(function (r) { return r.ok ? r.json() : null; }).then(function (j) {
    var l = j && j.apps && j.apps.filter(function (a) { return a.menu === true && a.name && /^\/[a-z0-9-]+$/.test(a.page || ""); });
    if (l && l.length) { apps = l; paint(); }
  }).catch(function () {});
})();
