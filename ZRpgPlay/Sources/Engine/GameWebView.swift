import SwiftUI
import WebKit

final class GameWebController: ObservableObject {
    weak var webView: WKWebView?
    var onLog: ((String) -> Void)?

    func sendKey(down: Bool, keyCode: Int, key: String, code: String = "") {
        let eventType = down ? "keydown" : "keyup"
        let js = "if (window.__zrpgDispatchKey) { window.__zrpgDispatchKey('\(eventType)', \(keyCode), '\(key)', '\(code)'); }"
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
        DispatchQueue.main.async { [weak self] in
            self?.webView?.evaluateJavaScript("if (window.__zrpgSetSpeed) { window.__zrpgSetSpeed(\(speed)); }", completionHandler: nil)
        }
    }

    func takeSnapshot(completion: @escaping (UIImage?) -> Void) {
        DispatchQueue.main.async { [weak self] in
            guard let webView = self?.webView else { completion(nil); return }
            webView.takeSnapshot(with: nil) { image, _ in
                completion(image)
            }
        }
    }

    func evalCheat(_ js: String, completion: ((String) -> Void)? = nil) {
        let wrapped = """
        (function() {
          try {
            var res = (function(){ \(js) })();
            return res === undefined ? "OK" : String(res);
          } catch (e) {
            return "ERR: " + (e && e.message ? e.message : String(e));
          }
        })();
        """
        DispatchQueue.main.async { [weak self] in
            self?.webView?.evaluateJavaScript(wrapped) { value, error in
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
        webView.scrollView.backgroundColor = .black
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        controller.webView = webView

        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        if uiView.url == nil {
            uiView.load(URLRequest(url: url))
        }
    }
}
