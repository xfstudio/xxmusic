import Cocoa
import Foundation
import WebKit

final class AppDelegate: NSObject, NSApplicationDelegate, WKScriptMessageHandler {
    private static let minimumDownloadBytes: UInt64 = 200 * 1024
    private var window: NSWindow!
    private var webView: WKWebView!
    private var regularWindowFrame: NSRect?
    private let regularMinimumSize = NSSize(width: 900, height: 560)
    private let minimalWindowSize = NSSize(width: 760, height: 240)
    private let minimalMinimumSize = NSSize(width: 540, height: 190)

    func applicationDidFinishLaunching(_ notification: Notification) {
        let userContentController = WKUserContentController()
        userContentController.add(self, name: "nativeFetch")
        userContentController.add(self, name: "nativeDownload")
        userContentController.add(self, name: "nativeProbe")
        userContentController.add(self, name: "nativeWindowMode")

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = userContentController
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false

        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.setValue(false, forKey: "drawsBackground")

        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.center()
        window.title = "笑笑音乐"
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = NSColor(red: 9 / 255, green: 13 / 255, blue: 18 / 255, alpha: 1)
        window.minSize = regularMinimumSize
        window.contentView = webView
        window.makeKeyAndOrderFront(nil)

        guard let pageURL = Bundle.main.url(forResource: "index", withExtension: "html") else {
            showFailure("没有找到应用页面")
            return
        }
        webView.loadFileURL(pageURL, allowingReadAccessTo: pageURL.deletingLastPathComponent())
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "nativeFetch" {
            handleFetch(message)
            return
        }
        if message.name == "nativeProbe" {
            handleProbe(message)
            return
        }
        if message.name == "nativeDownload" {
            handleDownload(message)
            return
        }
        if message.name == "nativeWindowMode" {
            handleWindowMode(message)
        }
    }

    private func handleWindowMode(_ message: WKScriptMessage) {
        guard let body = message.body as? [String: Any] else {
            return
        }
        let minimal = body["minimal"] as? Bool ?? false
        DispatchQueue.main.async { [weak self] in
            self?.applyWindowMode(minimal: minimal)
        }
    }

    private func applyWindowMode(minimal: Bool) {
        guard let window else {
            return
        }

        if minimal {
            if regularWindowFrame == nil {
                regularWindowFrame = window.frame
            }
            window.minSize = minimalMinimumSize
            let current = window.frame
            let target = NSRect(
                x: current.midX - minimalWindowSize.width / 2,
                y: current.midY - minimalWindowSize.height / 2,
                width: minimalWindowSize.width,
                height: minimalWindowSize.height
            )
            window.setFrame(constrainedFrame(target), display: true, animate: true)
            return
        }

        window.minSize = regularMinimumSize
        if let frame = regularWindowFrame {
            window.setFrame(constrainedFrame(frame), display: true, animate: true)
        }
        regularWindowFrame = nil
    }

    private func constrainedFrame(_ frame: NSRect) -> NSRect {
        guard let visibleFrame = (window.screen ?? NSScreen.main)?.visibleFrame else {
            return frame
        }

        var next = frame
        next.size.width = min(next.width, visibleFrame.width)
        next.size.height = min(next.height, visibleFrame.height)
        if next.maxX > visibleFrame.maxX {
            next.origin.x = visibleFrame.maxX - next.width
        }
        if next.minX < visibleFrame.minX {
            next.origin.x = visibleFrame.minX
        }
        if next.maxY > visibleFrame.maxY {
            next.origin.y = visibleFrame.maxY - next.height
        }
        if next.minY < visibleFrame.minY {
            next.origin.y = visibleFrame.minY
        }
        return next
    }

    private func handleFetch(_ message: WKScriptMessage) {
        guard
              let body = message.body as? [String: Any],
              let requestId = body["id"] as? String,
              let urlText = body["url"] as? String,
              let url = URL(string: urlText),
              isAllowed(url: url) else {
            completeFetch(id: messageId(from: message.body), ok: false, payload: "请求地址不被允许")
            return
        }

        var request = URLRequest(url: url, timeoutInterval: 20)
        request.httpMethod = "GET"
        request.setValue("Mozilla/5.0 XiaoXiaoMusic/1.3", forHTTPHeaderField: "User-Agent")
        request.setValue("*/*", forHTTPHeaderField: "Accept")

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            if let error = error {
                self?.completeFetch(id: requestId, ok: false, payload: error.localizedDescription)
                return
            }

            if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
                self?.completeFetch(id: requestId, ok: false, payload: "HTTP \(http.statusCode)")
                return
            }

            let text = String(data: data ?? Data(), encoding: .utf8) ?? ""
            self?.completeFetch(id: requestId, ok: true, payload: text)
        }.resume()
    }

    private func handleProbe(_ message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let requestId = body["id"] as? String,
              let urlText = body["url"] as? String,
              let url = URL(string: urlText),
              isAllowed(url: url) else {
            completeProbe(id: messageId(from: message.body), ok: false, payload: "请求地址不被允许")
            return
        }

        var request = URLRequest(url: url, timeoutInterval: 18)
        request.httpMethod = "HEAD"
        request.setValue("Mozilla/5.0 XiaoXiaoMusic/1.3", forHTTPHeaderField: "User-Agent")
        request.setValue("*/*", forHTTPHeaderField: "Accept")

        URLSession.shared.dataTask(with: request) { [weak self] _, response, error in
            if error == nil,
               let http = response as? HTTPURLResponse,
               http.statusCode < 400 {
                let bytes = Self.contentLength(from: http)
                if bytes > 0 {
                    self?.completeProbe(id: requestId, ok: true, payload: Self.probePayload(bytes: bytes, sampleBytes: 0, complete: false, contentType: http.value(forHTTPHeaderField: "Content-Type") ?? ""))
                    return
                }
            }
            self?.probeRange(id: requestId, url: url)
        }.resume()
    }

    private func probeRange(id requestId: String, url: URL) {
        var request = URLRequest(url: url, timeoutInterval: 22)
        request.httpMethod = "GET"
        request.setValue("Mozilla/5.0 XiaoXiaoMusic/1.3", forHTTPHeaderField: "User-Agent")
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.setValue("bytes=0-\(Self.minimumDownloadBytes - 1)", forHTTPHeaderField: "Range")

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            if let error = error {
                self?.completeProbe(id: requestId, ok: false, payload: error.localizedDescription)
                return
            }
            guard let http = response as? HTTPURLResponse else {
                self?.completeProbe(id: requestId, ok: false, payload: "链接检查失败")
                return
            }
            if http.statusCode >= 400 {
                self?.completeProbe(id: requestId, ok: false, payload: "HTTP \(http.statusCode)")
                return
            }

            let sampleBytes = UInt64(data?.count ?? 0)
            let rangeTotal = Self.contentRangeTotal(from: http.value(forHTTPHeaderField: "Content-Range"))
            let declared = Self.contentLength(from: http)
            let complete = sampleBytes < Self.minimumDownloadBytes && (declared == 0 || declared <= Self.minimumDownloadBytes)
            let bytes = rangeTotal > 0 ? rangeTotal : (http.statusCode == 200 && declared > 0 ? declared : (complete ? sampleBytes : 0))
            self?.completeProbe(id: requestId, ok: true, payload: Self.probePayload(bytes: bytes, sampleBytes: sampleBytes, complete: complete, contentType: http.value(forHTTPHeaderField: "Content-Type") ?? ""))
        }.resume()
    }

    private func handleDownload(_ message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let requestId = body["id"] as? String,
              let urlText = body["url"] as? String,
              let fileName = body["fileName"] as? String,
              let url = URL(string: urlText),
              isAllowed(url: url) else {
            completeDownload(id: messageId(from: message.body), ok: false, payload: "下载地址不被允许")
            return
        }

        var request = URLRequest(url: url, timeoutInterval: 60)
        request.httpMethod = "GET"
        request.setValue("Mozilla/5.0 XiaoXiaoMusic/1.3", forHTTPHeaderField: "User-Agent")
        request.setValue("*/*", forHTTPHeaderField: "Accept")

        URLSession.shared.downloadTask(with: request) { [weak self] tempURL, response, error in
            if let error = error {
                self?.completeDownload(id: requestId, ok: false, payload: error.localizedDescription)
                return
            }

            if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
                self?.completeDownload(id: requestId, ok: false, payload: "HTTP \(http.statusCode)")
                return
            }

            guard let tempURL else {
                self?.completeDownload(id: requestId, ok: false, payload: "下载文件为空")
                return
            }

            do {
                let fileManager = FileManager.default
                let fileSize = try Self.fileSize(at: tempURL)
                if fileSize > 0 && fileSize < Self.minimumDownloadBytes {
                    try? fileManager.removeItem(at: tempURL)
                    self?.completeDownload(id: requestId, ok: false, payload: "文件小于 200K，已自动删除")
                    return
                }

                let downloadsURL = fileManager.urls(for: .downloadsDirectory, in: .userDomainMask).first
                    ?? fileManager.homeDirectoryForCurrentUser
                let targetDir = downloadsURL.appendingPathComponent("笑笑音乐", isDirectory: true)
                try fileManager.createDirectory(at: targetDir, withIntermediateDirectories: true)
                let targetURL = self?.uniqueFileURL(in: targetDir, fileName: fileName)
                    ?? targetDir.appendingPathComponent(Self.sanitizeFileName(fileName))
                try fileManager.moveItem(at: tempURL, to: targetURL)
                self?.completeDownload(id: requestId, ok: true, payload: Self.downloadPayload(path: targetURL.path, bytes: fileSize))
            } catch {
                self?.completeDownload(id: requestId, ok: false, payload: error.localizedDescription)
            }
        }.resume()
    }

    private func isAllowed(url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(),
              let host = url.host?.lowercased() else {
            return false
        }
        return scheme == "https"
            && ((host == "kuwo.cn" || host.hasSuffix(".kuwo.cn"))
                || (host == "lrclib.net" || host.hasSuffix(".lrclib.net")))
    }

    private func completeFetch(id: String, ok: Bool, payload: String) {
        completeJavaScript(callback: "NativeFetchResult", id: id, ok: ok, payload: payload)
    }

    private func completeDownload(id: String, ok: Bool, payload: String) {
        completeJavaScript(callback: "NativeDownloadResult", id: id, ok: ok, payload: payload)
    }

    private func completeProbe(id: String, ok: Bool, payload: String) {
        completeJavaScript(callback: "NativeProbeResult", id: id, ok: ok, payload: payload)
    }

    private func completeJavaScript(callback: String, id: String, ok: Bool, payload: String) {
        DispatchQueue.main.async { [weak self] in
            let script = "window.\(callback)(\(Self.jsString(id)), \(ok ? "true" : "false"), \(Self.jsString(payload)));"
            self?.webView.evaluateJavaScript(script, completionHandler: nil)
        }
    }

    private func uniqueFileURL(in directory: URL, fileName: String) -> URL {
        let safeName = Self.sanitizeFileName(fileName)
        let base = (safeName as NSString).deletingPathExtension
        let ext = (safeName as NSString).pathExtension
        var candidate = directory.appendingPathComponent(safeName)
        var index = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            let nextName = ext.isEmpty ? "\(base) \(index)" : "\(base) \(index).\(ext)"
            candidate = directory.appendingPathComponent(nextName)
            index += 1
        }
        return candidate
    }

    private func messageId(from body: Any) -> String {
        guard let dict = body as? [String: Any], let id = dict["id"] as? String else {
            return ""
        }
        return id
    }

    private func showFailure(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "启动失败"
        alert.informativeText = message
        alert.runModal()
    }

    private static func sanitizeFileName(_ value: String) -> String {
        let forbidden = CharacterSet(charactersIn: "\\/:*?\"<>|")
        let parts = value.components(separatedBy: forbidden)
        let cleaned = parts.joined(separator: " ")
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty {
            return "music.mp3"
        }
        return String(cleaned.prefix(120))
    }

    private static func fileSize(at url: URL) throws -> UInt64 {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        return (attributes[.size] as? NSNumber)?.uint64Value ?? 0
    }

    private static func downloadPayload(path: String, bytes: UInt64) -> String {
        let payload: [String: Any] = ["path": path, "bytes": NSNumber(value: bytes)]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let text = String(data: data, encoding: .utf8) else {
            return path
        }
        return text
    }

    private static func probePayload(bytes: UInt64, sampleBytes: UInt64, complete: Bool, contentType: String) -> String {
        let payload: [String: Any] = [
            "ok": true,
            "bytes": NSNumber(value: bytes),
            "sampleBytes": NSNumber(value: sampleBytes),
            "complete": complete,
            "contentType": contentType,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let text = String(data: data, encoding: .utf8) else {
            return "{\"ok\":false,\"error\":\"链接检查失败\"}"
        }
        return text
    }

    private static func contentLength(from response: HTTPURLResponse) -> UInt64 {
        if response.expectedContentLength > 0 {
            return UInt64(response.expectedContentLength)
        }
        guard let value = response.value(forHTTPHeaderField: "Content-Length"),
              let bytes = UInt64(value.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return 0
        }
        return bytes
    }

    private static func contentRangeTotal(from value: String?) -> UInt64 {
        guard let value,
              let slash = value.lastIndex(of: "/") else {
            return 0
        }
        let suffix = value[value.index(after: slash)...].trimmingCharacters(in: .whitespacesAndNewlines)
        return UInt64(suffix) ?? 0
    }

    private static func jsString(_ value: String) -> String {
        let data = try? JSONEncoder().encode(value)
        return String(data: data ?? Data("\"\"".utf8), encoding: .utf8) ?? "\"\""
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.activate(ignoringOtherApps: true)
app.run()
