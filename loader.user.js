// ==UserScript==
// @name         Glory Bot Loader
// @namespace    glory-bot
// @version      1.1
// @description  Glory Bot Loader 1.1
// @author       Glory Bot
// @match        https://www.chess.com/*
// @match        https://chess.com/*
// @run-at       document-idle
// @grant        GM_xmlhttpRequest
// @grant        GM_registerMenuCommand
// @connect      raw.githubusercontent.com
// @connect      unpkg.com
// @connect      cdn.jsdelivr.net
// @noframes
// ==/UserScript==
(function () {
  if (window.__covnAuto) return;
  var RAW = "https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/";
  function fetchJs(file, cb) {
    GM_xmlhttpRequest({
      method: "GET",
      url: RAW + file,
      timeout: 30000,
      onload: function (r) {
        if (r.status === 200 && r.responseText && r.responseText.length > 50000) cb(r.responseText);
        else cb(null);
      },
      onerror: function () { cb(null); },
      ontimeout: function () { cb(null); }
    });
  }
  function run(code) {
    try { eval(code); } catch (e) { console.log("GLORY: lỗi nạp — " + e.message); }
  }
  fetchJs("obf.js", function (code) {
    if (code) run(code);
    else fetchJs("main.js", function (code2) {
      if (code2) run(code2);
      else console.log("GLORY: tải code lỗi — thử tải lại trang");
    });
  });
})();
