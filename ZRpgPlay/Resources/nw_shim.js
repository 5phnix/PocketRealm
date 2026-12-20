(function () {
  "use strict";

  // Forward JS errors/warnings to native iOS Debug Console
  function sendLog(level, msg) {
    try {
      if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.zrpgLog) {
        window.webkit.messageHandlers.zrpgLog.postMessage("[" + level + "] " + String(msg));
      }
    } catch (_) {}
  }

  window.addEventListener("error", function (e) {
    sendLog("ERR", (e.message || "Error") + " @ " + (e.filename || "") + ":" + (e.lineno || 0));
  });

  window.addEventListener("unhandledrejection", function (e) {
    const r = e.reason;
    sendLog("REJ", r && r.stack ? r.stack : String(r));
  });

  const origConsoleError = console.error.bind(console);
  console.error = function (...args) {
    sendLog("CON.ERR", args.map(String).join(" "));
    origConsoleError(...args);
  };

  function bridgeSync(endpoint, payload) {
    const xhr = new XMLHttpRequest();
    xhr.open("POST", "/__fs/" + endpoint, false);
    xhr.setRequestHeader("Content-Type", "application/json");
    xhr.send(JSON.stringify(payload));
    if (xhr.status >= 400) {
      throw new Error("FS bridge error (" + endpoint + "): " + xhr.status);
    }
    return JSON.parse(xhr.responseText || "{}");
  }

  function bytesToBase64(bytes) {
    let bin = "";
    const chunk = 0x8000;
    for (let i = 0; i < bytes.length; i += chunk) {
      bin += String.fromCharCode.apply(null, bytes.subarray(i, i + chunk));
    }
    return btoa(bin);
  }

  function base64ToBytes(b64) {
    const bin = atob(b64);
    const bytes = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) {
      bytes[i] = bin.charCodeAt(i);
    }
    return bytes;
  }

  const fsShim = {
    existsSync(p) {
      try {
        return !!bridgeSync("existsSync", { path: String(p) }).exists;
      } catch (_) {
        return false;
      }
    },
    readFileSync(p, encoding) {
      const res = bridgeSync("readFileSync", { path: String(p) });
      const bytes = base64ToBytes(res.data || "");
      const enc = typeof encoding === "string" ? encoding.toLowerCase() : (encoding && encoding.encoding ? String(encoding.encoding).toLowerCase() : null);
      if (enc === "utf8" || enc === "utf-8") {
        return new TextDecoder("utf-8").decode(bytes);
      }
      return bytes;
    },
    writeFileSync(p, data) {
      let bytes;
      if (typeof data === "string") {
        bytes = new TextEncoder().encode(data);
      } else if (data instanceof ArrayBuffer) {
        bytes = new Uint8Array(data);
      } else if (ArrayBuffer.isView(data)) {
        bytes = new Uint8Array(data.buffer, data.byteOffset, data.byteLength);
      } else {
        bytes = new TextEncoder().encode(String(data));
      }
      bridgeSync("writeFileSync", { path: String(p), data: bytesToBase64(bytes) });
    },
    mkdirSync(p) {
      try { bridgeSync("mkdirSync", { path: String(p) }); } catch (_) {}
    },
    unlinkSync(p) {
      try { bridgeSync("unlinkSync", { path: String(p) }); } catch (_) {}
    },
    readdirSync(p) {
      try { return bridgeSync("readdirSync", { path: String(p) }).entries || []; } catch (_) { return []; }
    },
    statSync(p) {
      return {
        isDirectory: () => false,
        isFile: () => fsShim.existsSync(p),
        size: 0
      };
    },
    accessSync(p) {
      if (!fsShim.existsSync(p)) throw new Error("ENOENT: " + p);
    },
    constants: { F_OK: 0, R_OK: 4, W_OK: 2, X_OK: 1 }
  };

  const pathShim = {
    sep: "/",
    join(...args) {
      return args.filter(Boolean).join("/").replace(/\/+/g, "/");
    },
    resolve(...args) {
      return pathShim.join(...args);
    },
    dirname(p) {
      const parts = String(p).split("/");
      parts.pop();
      return parts.join("/") || ".";
    },
    basename(p, ext) {
      let base = String(p).split("/").pop() || "";
      if (ext && base.endsWith(ext)) base = base.slice(0, -ext.length);
      return base;
    },
    extname(p) {
      const base = pathShim.basename(p);
      const idx = base.lastIndexOf(".");
      return idx > 0 ? base.slice(idx) : "";
    }
  };

  // Safe Buffer shim for MV/MZ plugins
  if (typeof window.Buffer === "undefined") {
    window.Buffer = {
      from(input, encoding) {
        if (typeof input === "string") {
          if (encoding === "base64") return base64ToBytes(input);
          return new TextEncoder().encode(input);
        }
        return new Uint8Array(input);
      },
      isBuffer: (x) => x instanceof Uint8Array
    };
  }

  // Proxy-backed NW.js Window object so plugins calling moveBy/resizeBy/setMaximumSize/etc. never throw
  const noop = function () {};
  function makeSafeProxy(target) {
    return new Proxy(target, {
      get(obj, prop) {
        if (prop in obj) return obj[prop];
        if (prop === Symbol.toPrimitive) return () => "";
        return noop;
      },
      set(obj, prop, value) {
        obj[prop] = value;
        return true;
      }
    });
  }

  const nwWindowInstance = makeSafeProxy({
    x: 0,
    y: 0,
    width: window.innerWidth || 816,
    height: window.innerHeight || 624,
    zoomLevel: 0,
    title: "",
    isFullscreen: true,
    isKioskMode: false,
    isAlwaysOnTop: false,
    isDevToolsOpen: () => false,
    window: window,
    showDevTools: noop,
    closeDevTools: noop,
    focus: noop,
    blur: noop,
    show: noop,
    hide: noop,
    close: noop,
    reload: () => window.location.reload(),
    reloadDev: () => window.location.reload(),
    maximize: noop,
    unmaximize: noop,
    minimize: noop,
    restore: noop,
    moveTo: noop,
    moveBy: noop,
    resizeTo: noop,
    resizeBy: noop,
    setPosition: noop,
    setMaximumSize: noop,
    setMinimumSize: noop,
    setResizable: noop,
    setAlwaysOnTop: noop,
    setShowInTaskbar: noop,
    setTransparent: noop,
    enterFullscreen: noop,
    leaveFullscreen: noop,
    toggleFullscreen: noop,
    enterKioskMode: noop,
    leaveKioskMode: noop,
    on: noop,
    once: noop,
    removeListener: noop,
    removeAllListeners: noop
  });

  if (typeof window.process === "undefined") {
    window.process = {
      mainModule: { filename: "/index.html" },
      platform: "darwin",
      arch: "arm64",
      versions: { node: "16.0.0", nw: "0.50.0" },
      cwd: () => "/",
      env: {},
      nextTick: (fn, ...args) => Promise.resolve().then(() => fn(...args))
    };
  }

  const nwObj = makeSafeProxy({
    App: makeSafeProxy({
      manifest: { window: {} },
      argv: [],
      fullArgv: [],
      dataPath: "/",
      quit: noop,
      closeAllWindows: noop,
      on: noop
    }),
    Window: makeSafeProxy({
      get: () => nwWindowInstance
    }),
    Screen: makeSafeProxy({
      Init: noop,
      screens: [{
        bounds: { x: 0, y: 0, width: window.screen.width || 816, height: window.screen.height || 624 },
        work_area: { x: 0, y: 0, width: window.screen.width || 816, height: window.screen.height || 624 }
      }],
      on: noop
    }),
    Shell: makeSafeProxy({
      openExternal: noop,
      openItem: noop,
      showItemInFolder: noop
    }),
    Menu: function () { return makeSafeProxy({ append: noop, popup: noop }); },
    MenuItem: function () { return makeSafeProxy({}); }
  });

  if (typeof window.nw === "undefined") {
    window.nw = nwObj;
  }

  // Safe browser window resize/move stubs (called by Community_Basic / YEP_CoreEngine / initNwjs)
  window.resizeTo = window.resizeTo || noop;
  window.resizeBy = window.resizeBy || noop;
  window.moveTo = window.moveTo || noop;
  window.moveBy = window.moveBy || noop;

  const origRequire = window.require;
  window.require = function (name) {
    if (name === "fs") return fsShim;
    if (name === "path") return pathShim;
    if (name === "nw.gui") return window.nw;
    if (name === "os") {
      return {
        platform: () => "darwin",
        homedir: () => "/",
        tmpdir: () => "/tmp"
      };
    }
    if (name === "process") return window.process;
    if (name === "crypto") return makeSafeProxy({ randomBytes: (n) => new Uint8Array(n) });
    if (name === "zlib") return makeSafeProxy({});
    if (typeof origRequire === "function") return origRequire(name);
    // Return safe proxy instead of crashing entire game boot for optional desktop plugins (e.g. greenworks)
    console.warn("ZRpg Play: stubbed unknown module '" + name + "'");
    return makeSafeProxy({});
  };

  // Native virtual gamepad dispatcher (fixes WebKit zeroing keyCode/which)
  window.__zrpgDispatchKey = function (type, keyCode, key, code) {
    const ev = new KeyboardEvent(type, {
      key: key || "",
      code: code || "",
      bubbles: true,
      cancelable: true
    });
    Object.defineProperty(ev, "keyCode", { get: () => keyCode });
    Object.defineProperty(ev, "which", { get: () => keyCode });
    document.dispatchEvent(ev);
    window.dispatchEvent(ev);
  };

  // Keep canvas crisp, prevent selection, and keep #ErrorPrinter readable on mobile
  window.addEventListener("DOMContentLoaded", function () {
    const style = document.createElement("style");
    style.textContent = [
      "html, body { margin: 0; padding: 0; background: #000; overflow: hidden; touch-action: none; -webkit-user-select: none; user-select: none; -webkit-touch-callout: none; }",
      "canvas { -webkit-tap-highlight-color: transparent; }",
      "#ErrorPrinter { padding: 36px 20px 140px !important; box-sizing: border-box !important; overflow-y: auto !important; -webkit-overflow-scrolling: touch !important; touch-action: pan-y !important; text-align: left !important; }"
    ].join("\n");
    document.head.appendChild(style);
  });

  // Unlock WebAudio cleanly on first user gesture on iOS
  function unlockAudio() {
    try {
      const ctx = window.WebAudio && window.WebAudio._context;
      if (ctx && ctx.state === "suspended") ctx.resume();
    } catch (_) {}
  }
  window.addEventListener("touchstart", unlockAudio, { passive: true });
  window.addEventListener("pointerdown", unlockAudio, { passive: true });

  // Live Mute toggle hook (WebAudio master gain + HTMLMediaElement fallback)
  let zrpgMuted = false;
  window.__zrpgSetMuted = function (muted) {
    zrpgMuted = !!muted;
    try {
      if (window.WebAudio && window.WebAudio._masterGainNode) {
        window.WebAudio._masterGainNode.gain.value = zrpgMuted ? 0 : (window.WebAudio._masterVolume || 1);
      }
      if (window.AudioManager && typeof window.AudioManager.bgmVolume !== "undefined") {
        window.AudioManager._zrpgSavedVol = window.AudioManager._zrpgSavedVol || {
          bgm: window.AudioManager.bgmVolume,
          bgs: window.AudioManager.bgsVolume,
          me: window.AudioManager.meVolume,
          se: window.AudioManager.seVolume
        };
        if (zrpgMuted) {
          window.AudioManager.bgmVolume = 0;
          window.AudioManager.bgsVolume = 0;
          window.AudioManager.meVolume = 0;
          window.AudioManager.seVolume = 0;
        } else {
          const s = window.AudioManager._zrpgSavedVol;
          window.AudioManager.bgmVolume = s.bgm;
          window.AudioManager.bgsVolume = s.bgs;
          window.AudioManager.meVolume = s.me;
          window.AudioManager.seVolume = s.se;
        }
      }
      document.querySelectorAll("audio, video").forEach(function (el) {
        el.muted = zrpgMuted;
      });
    } catch (_) {}
  };

  // Safe Speed Multiplier (1x - 4x)
  window.__zrpgSpeed = 1;
  const origPerfNow = performance.now.bind(performance);
  let virtualNow = origPerfNow();
  let lastRealNow = origPerfNow();
  performance.now = function () {
    const real = origPerfNow();
    const dt = real - lastRealNow;
    lastRealNow = real;
    virtualNow += dt * (window.__zrpgSpeed || 1);
    return virtualNow;
  };
  window.__zrpgSetSpeed = function (speed) {
    window.__zrpgSpeed = Math.max(0.5, Math.min(4, Number(speed) || 1));
  };
})();
