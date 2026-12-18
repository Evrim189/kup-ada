import GameKit
import UIKit
import WebKit

/// Carries Game Center real-time matches to the game page.
///
/// Page -> app: `window.webkit.messageHandlers.kupada.postMessage({t: ...})`
///   ready | auth | find | leave | send {r: reliable, d: text}
/// App -> page: `window.kupadaNative({t: ...})`
///   auth {ok, why} | match {me, players} | players {players} | data {from, d} | end | note {why}
///
/// Friends only: the matchmaker opens in invite-only mode, there is no automatic matching and no voice.
/// If sign-in is declined or fails, the game simply stays single-player.
final class GameCenterBridge: NSObject, WKScriptMessageHandler, GKMatchDelegate,
                              GKMatchmakerViewControllerDelegate, GKLocalPlayerListener {
    static let handlerName = "kupada"
    static let maxPlayers = 4
    /// Larger packets are sent reliably: unreliable data should stay small.
    static let unreliableLimit = 1000

    weak var webView: WKWebView?
    private var match: GKMatch?
    private var pageReady = false
    private var authState: [String: Any]?
    private var listening = false

    // MARK: Sign-in

    func signIn() {
        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, error in
            guard let self else { return }
            if let viewController {
                self.present(viewController)
                return
            }
            if GKLocalPlayer.local.isAuthenticated {
                if !self.listening {
                    GKLocalPlayer.local.register(self)
                    self.listening = true
                }
                var state: [String: Any] = ["t": "auth", "ok": true]
                if GKLocalPlayer.local.isMultiplayerGamingRestricted {
                    state = ["t": "auth", "ok": false, "why": "multiplayer restricted on this account"]
                }
                self.setAuth(state)
            } else {
                self.setAuth(["t": "auth", "ok": false, "why": error?.localizedDescription ?? "not signed in"])
            }
        }
    }

    private func setAuth(_ state: [String: Any]) {
        print("[GameCenter] auth \(state)")
        authState = state
        if pageReady { send(state) }
    }

    // MARK: Page -> app

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame,
              let body = message.body as? [String: Any],
              let type = body["t"] as? String else { return }
        switch type {
        case "ready":
            pageReady = true
            if let authState { send(authState) }
            if let match { send(["t": "match", "me": GKLocalPlayer.local.gamePlayerID, "players": ids(of: match)]) }
        case "auth":
            if let authState { send(authState) }
        case "find":
            findMatch()
        case "leave":
            endMatch()
        case "send":
            guard let match, let text = body["d"] as? String, let data = text.data(using: .utf8) else { return }
            let reliable = (body["r"] as? Bool ?? true) || data.count > Self.unreliableLimit
            do {
                try match.sendData(toAllPlayers: data, with: reliable ? .reliable : .unreliable)
            } catch {
                print("[GameCenter] send failed: \(error.localizedDescription)")
            }
        default:
            break
        }
    }

    // MARK: Matchmaking

    private func findMatch() {
        guard GKLocalPlayer.local.isAuthenticated else {
            send(["t": "auth", "ok": false, "why": "not signed in"])
            return
        }
        let request = GKMatchRequest()
        request.minPlayers = 2
        request.maxPlayers = Self.maxPlayers
        guard let controller = GKMatchmakerViewController(matchRequest: request) else {
            send(["t": "note", "why": "matchmaker unavailable"])
            return
        }
        controller.matchmakingMode = .inviteOnly
        controller.matchmakerDelegate = self
        present(controller)
    }

    private func begin(_ newMatch: GKMatch) {
        match?.delegate = nil
        match?.disconnect()
        match = newMatch
        newMatch.delegate = self
        send(["t": "match", "me": GKLocalPlayer.local.gamePlayerID, "players": ids(of: newMatch)])
    }

    private func endMatch() {
        match?.delegate = nil
        match?.disconnect()
        match = nil
        send(["t": "end"])
    }

    private func ids(of match: GKMatch) -> [String] { match.players.map { $0.gamePlayerID } }

    func matchmakerViewControllerWasCancelled(_ viewController: GKMatchmakerViewController) {
        viewController.dismiss(animated: true)
    }

    func matchmakerViewController(_ viewController: GKMatchmakerViewController, didFailWithError error: Error) {
        viewController.dismiss(animated: true)
        send(["t": "note", "why": error.localizedDescription])
    }

    func matchmakerViewController(_ viewController: GKMatchmakerViewController, didFind match: GKMatch) {
        viewController.dismiss(animated: true)
        begin(match)
    }

    // An invitation accepted from Messages or a notification.
    func player(_ player: GKPlayer, didAccept invite: GKInvite) {
        guard let controller = GKMatchmakerViewController(invite: invite) else { return }
        controller.matchmakerDelegate = self
        present(controller)
    }

    // MARK: Match

    func match(_ match: GKMatch, didReceive data: Data, fromRemotePlayer player: GKPlayer) {
        guard match === self.match, let text = String(data: data, encoding: .utf8) else { return }
        send(["t": "data", "from": player.gamePlayerID, "d": text])
    }

    func match(_ match: GKMatch, player: GKPlayer, didChange state: GKPlayerConnectionState) {
        guard match === self.match else { return }
        if state == .disconnected && match.players.isEmpty && match.expectedPlayerCount == 0 {
            endMatch()
        } else {
            send(["t": "players", "players": ids(of: match)])
        }
    }

    func match(_ match: GKMatch, didFailWithError error: Error?) {
        guard match === self.match else { return }
        send(["t": "note", "why": error?.localizedDescription ?? "match failed"])
        endMatch()
    }

    // MARK: Helpers

    private func send(_ event: [String: Any]) {
        DispatchQueue.main.async { [weak self] in
            guard let webView = self?.webView else { return }
            webView.callAsyncJavaScript("if (window.kupadaNative) window.kupadaNative(e)",
                                        arguments: ["e": event], in: nil, in: .page, completionHandler: nil)
        }
    }

    private func present(_ viewController: UIViewController) {
        DispatchQueue.main.async {
            let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                .first { $0.activationState == .foregroundActive }
                ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
            var top = scene?.windows.first { $0.isKeyWindow }?.rootViewController
            while let next = top?.presentedViewController { top = next }
            top?.present(viewController, animated: true)
        }
    }
}
