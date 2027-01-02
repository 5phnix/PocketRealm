import SwiftUI
import WebKit

final class GameWebController: ObservableObject, @unchecked Sendable {
    weak var webView: WKWebView?
    var onLog: ((String) -> Void)?

    func sendKey(down: Bool, keyCode: Int, key: String, code: String = "") {
        let eventType = down ? "keydown" : "keyup"
        let escapeJS: (String) -> String = { s in
            s.replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "'", with: "\\'")
                .replacingOccurrences(of: "\n", with: "\\n")
                .replacingOccurrences(of: "\r", with: "\\r")
        }
        let safeKey = escapeJS(key)
        let safeCode = escapeJS(code)
        let js = "if (window.__zrpgDispatchKey) { window.__zrpgDispatchKey('\(eventType)', \(keyCode), '\(safeKey)', '\(safeCode)'); }"
        DispatchQueue.main.async { [weak self] in
            self?.webView?.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    func reload() {
        DispatchQueue.main.async { [weak self] in
            self?.webView?.reload()
        }
    }

    func setMuted(_ muted: Bool) {
        DispatchQueue.main.async { [weak self] in
            self?.webView?.evaluateJavaScript("if (window.__zrpgSetMuted) { window.__zrpgSetMuted(\(muted ? "true" : "false")); }", completionHandler: nil)
        }
    }

    func setSpeed(_ speed: Double) {
        let safeSpeed = speed.isFinite ? max(0.25, min(8.0, speed)) : 1.0
        DispatchQueue.main.async { [weak self] in
            self?.webView?.evaluateJavaScript("if (window.__zrpgSetSpeed) { window.__zrpgSetSpeed(\(safeSpeed)); }", completionHandler: nil)
        }
    }

    func applyScreenFilter(_ filter: ScreenFilter) {
        let css: String
        switch filter {
        case .none:
            css = "canvas { image-rendering: auto !important; filter: none !important; }"
        case .crisp:
            css = "canvas { image-rendering: pixelated !important; image-rendering: crisp-edges !important; filter: contrast(1.04) !important; }"
        case .smooth, .hdSmooth:
            css = "canvas { image-rendering: auto !important; filter: saturate(1.06) brightness(1.02) contrast(1.04) !important; }"
        case .dmgGreen:
            css = "canvas { image-rendering: pixelated !important; filter: sepia(0.9) hue-rotate(42deg) saturate(1.35) contrast(1.06) !important; }"
        case .warmCRT, .lcdGrid, .sharpBilinear:
            css = "canvas { image-rendering: pixelated !important; filter: contrast(1.08) saturate(1.08) !important; }"
        }
        let js = """
        (function(){
          var el = document.getElementById('__zrpg_filter_style');
          if (!el) {
            el = document.createElement('style');
            el.id = '__zrpg_filter_style';
            document.head.appendChild(el);
          }
          el.textContent = "\(css)";
        })();
        """
        DispatchQueue.main.async { [weak self] in
            self?.webView?.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    func quickSave(slot: Int = 1, completion: @escaping (String) -> Void) {
        let safeSlot = max(1, slot)
        let js = """
        if (window.DataManager && window.DataManager.saveGame && window.$gameSystem) {
          try {
            $gameSystem.onBeforeSave();
            var res = DataManager.saveGame(\(safeSlot));
            if (res && typeof res.then === 'function') {
              return 'Quick Saved (Slot \(safeSlot))';
            }
            return res === false ? 'ERR: Could not save' : 'Quick Saved (Slot \(safeSlot))';
          } catch (e) {
            return 'ERR: ' + (e && e.message ? e.message : String(e));
          }
        }
        return 'ERR: Load a save/map first';
        """
        evalCheat(js, completion: completion)
    }

    func quickLoad(slot: Int = 1, completion: @escaping (String) -> Void) {
        let safeSlot = max(1, slot)
        let js = """
        if (window.DataManager && window.DataManager.loadGame && window.SceneManager && window.Scene_Map) {
          try {
            if (DataManager.isAnySavefileExists && !DataManager.isAnySavefileExists()) {
              return 'ERR: No save in Slot \(safeSlot)';
            }
            var res = DataManager.loadGame(\(safeSlot));
            if (res && typeof res.then === 'function') {
              res.then(function() {
                if (SceneManager.goto) SceneManager.goto(Scene_Map);
              });
              return 'Quick Loaded (Slot \(safeSlot))';
            }
            if (res) {
              if (SceneManager.goto) SceneManager.goto(Scene_Map);
              return 'Quick Loaded (Slot \(safeSlot))';
            }
            return 'ERR: Slot \(safeSlot) empty';
          } catch (e) {
            return 'ERR: ' + (e && e.message ? e.message : String(e));
          }
        }
        return 'ERR: Unavailable here';
        """
        evalCheat(js, completion: completion)
    }

    func takeSnapshot(completion: @escaping (UIImage?) -> Void) {
        DispatchQueue.main.async { [weak self] in
            guard let webView = self?.webView else { completion(nil); return }
            webView.takeSnapshot(with: nil) { image, error in
                if let error {
                    EngineLogger.shared.log("[WebView] Snapshot failed: \(error.localizedDescription)")
                }
                completion(image)
            }
        }
    }

    func evalCheat(_ js: String, completion: ((String) -> Void)? = nil) {
        guard !js.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion?("OK")
            return
        }
        let wrapped = """
        (function() {
          try {
            var res = (function(){ \(js)
            })();
            return res === undefined ? "OK" : String(res);
          } catch (e) {
            return "ERR: " + (e && e.message ? e.message : String(e));
          }
        })();
        """
        DispatchQueue.main.async { [weak self] in
            guard let webView = self?.webView else {
                completion?("ERR: WebView not ready")
                return
            }
            webView.evaluateJavaScript(wrapped) { value, error in
                if let error {
                    completion?("ERR: \(error.localizedDescription)")
                } else if let str = value as? String {
                    completion?(str)
                } else {
                    completion?("OK")
                }
            }
        }
    }
}

struct GameWebView: UIViewRepresentable {
    let url: URL
    let controller: GameWebController

    func makeCoordinator() -> Coordinator {
        Coordinator(onLog: { [weak controller] msg in
            controller?.onLog?(msg)
        })
    }

    final class Coordinator: NSObject, WKScriptMessageHandler {
        let onLog: (String) -> Void
        var lastLoadedURL: URL?
        init(onLog: @escaping (String) -> Void) { self.onLog = onLog }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.name == "zrpgLog", let text = message.body as? String {
                onLog(text)
            }
        }
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = false
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.userContentController.add(context.coordinator, name: "zrpgLog")

        if let shimURL = Bundle.main.url(forResource: "nw_shim", withExtension: "js"),
           let shimSource = try? String(contentsOf: shimURL, encoding: .utf8) {
            let script = WKUserScript(source: shimSource, injectionTime: .atDocumentStart, forMainFrameOnly: false)
            config.userContentController.addUserScript(script)
        }

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.allowsLinkPreview = false
        webView.scrollView.backgroundColor = .black
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.bouncesZoom = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        controller.webView = webView

        context.coordinator.lastLoadedURL = url
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        if context.coordinator.lastLoadedURL != url {
            context.coordinator.lastLoadedURL = url
            uiView.load(URLRequest(url: url))
        }
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.stopLoading()
        uiView.navigationDelegate = nil
        uiView.uiDelegate = nil
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "zrpgLog")
    }
}
