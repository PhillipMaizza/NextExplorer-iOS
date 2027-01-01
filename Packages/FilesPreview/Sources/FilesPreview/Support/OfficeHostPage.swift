import CoreModels
import Foundation
import WebKit

enum OfficeHostPage {
    static let messageHandler = "office"
    static let containerID = "placeholder"

    enum EventName: String {
        case ready
        case state
        case outdated
        case close
        case failed
    }

    enum Field {
        static let event = "event"
        static let modified = "modified"
    }

    private static let blankSchemes: Set<String> = ["about"]

    static func html(for launch: OfficeLaunch) -> String {
        let config = launch.config.base64EncodedString()
        let script = launch.apiScriptURL.absoluteString
        return """
        <!doctype html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no">
        <style>html, body, #\(containerID) { margin: 0; padding: 0; height: 100%; width: 100%; overflow: hidden; }</style>
        </head>
        <body>
        <div id="\(containerID)"></div>
        <script src="\(script)"></script>
        <script>
        (function () {
          var post = function (message) { window.webkit.messageHandlers.\(messageHandler).postMessage(message); };
          if (!window.DocsAPI) { post({ \(Field.event): "\(EventName.failed.rawValue)" }); return; }
          var bytes = Uint8Array.from(atob("\(config)"), function (c) { return c.charCodeAt(0); });
          var config = JSON.parse(new TextDecoder().decode(bytes));
          config.events = {
            onDocumentReady: function () { post({ \(Field.event): "\(EventName.ready.rawValue)" }); },
            onDocumentStateChange: function (e) { post({ \(Field.event): "\(EventName.state.rawValue)", \(Field.modified): !!(e && e.data) }); },
            onOutdatedVersion: function () { post({ \(Field.event): "\(EventName.outdated.rawValue)" }); },
            onRequestClose: function () { post({ \(Field.event): "\(EventName.close.rawValue)" }); }
          };
          new DocsAPI.DocEditor("\(containerID)", config);
        })();
        </script>
        </body>
        </html>
        """
    }

    static func event(from body: Any) -> OfficeEditorFeature.EditorEvent? {
        guard let message = body as? [String: Any],
              let raw = message[Field.event] as? String,
              let name = EventName(rawValue: raw)
        else { return nil }
        switch name {
        case .ready:
            return .ready
        case .state:
            guard let isModified = message[Field.modified] as? Bool else { return nil }
            return .documentStateChanged(isModified: isModified)
        case .outdated:
            return .outdatedVersion
        case .close:
            return .requestClose
        case .failed:
            return .failed
        }
    }

    static func isBlankFrame(_ url: URL) -> Bool {
        blankSchemes.contains(url.scheme?.lowercased() ?? "")
    }

    @MainActor
    static func url(of origin: WKSecurityOrigin) -> URL? {
        var components = URLComponents()
        components.scheme = origin.protocol
        components.host = origin.host
        components.port = origin.port == 0 ? nil : origin.port
        return components.url
    }
}
