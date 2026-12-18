import Foundation
import RevenueCat
import WebKit

/// Carries the premium subscription (RevenueCat) to the game page.
///
/// Page -> app: `window.webkit.messageHandlers.kupadaStore.postMessage({t: ...})`
///   state | offering | buy | restore
/// App -> page: `window.kupadaNative({t: "store", k: ...})`
///   state    {ok, premium, why}          store available?, entitlement active?; sent again whenever customer info changes
///   offering {ok, price, unit, count, trial: {unit, count} | null, eligible, why}
///            price is the store's localized string; unit is day|week|month|year; the page builds the sentences
///   result   {action: buy|restore, ok, cancelled, pending, premium, why}
///
/// With the placeholder key nothing is configured and every answer says the store is unavailable:
/// `Purchases.shared` is never touched unless `Purchases.isConfigured`.
final class PurchasesBridge: NSObject, WKScriptMessageHandler, PurchasesDelegate {
    static let handlerName = "kupadaStore"

    /// RevenueCat public SDK key for the App Store app (starts with `appl_`). Public keys are safe to ship.
    static let revenueCatAPIKey = "appl_BnMjaTsWHIihdQKsdntzvQzpIax"
    /// Entitlement that unlocks the premium worlds (RevenueCat dashboard -> Entitlements).
    static let entitlementID = "premium"
    /// The yearly auto-renewing subscription with the 1-week free trial (App Store Connect product id).
    static let yearlyProductID = "craftworld_premium_yearly"

    weak var webView: WKWebView?
    private var pageReady = false
    private var premium = false
    private var available: Bool { Purchases.isConfigured }

    // MARK: Launch

    func configure() {
        guard !Self.revenueCatAPIKey.contains("REPLACE_ME"), Self.revenueCatAPIKey.hasPrefix("appl_") else {
            print("[Store] RevenueCat key is a placeholder: store unavailable")
            return
        }
        #if DEBUG
        Purchases.logLevel = .debug
        #endif
        Purchases.configure(withAPIKey: Self.revenueCatAPIKey)
        Purchases.shared.delegate = self
        refreshState()
    }

    // MARK: Page -> app

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame,
              let body = message.body as? [String: Any],
              let type = body["t"] as? String else { return }
        switch type {
        case "state":
            pageReady = true
            sendState()
            refreshState()
        case "offering":
            Task { await sendOffering() }
        case "buy":
            Task { await buy() }
        case "restore":
            Task { await restore() }
        default:
            break
        }
    }

    // MARK: Customer info

    func purchases(_ purchases: Purchases, receivedUpdated customerInfo: CustomerInfo) {
        apply(customerInfo)
    }

    private func refreshState() {
        guard available else { return }
        Purchases.shared.getCustomerInfo { [weak self] info, error in
            if let info { self?.apply(info) }
            else if let error { print("[Store] customer info failed: \(error.localizedDescription)") }
        }
    }

    /// Stores the entitlement state (on the main queue, where the page messages arrive) and tells the page.
    @discardableResult
    private func apply(_ info: CustomerInfo) -> Bool {
        let active = info.entitlements[Self.entitlementID]?.isActive == true
        DispatchQueue.main.async { [weak self] in
            self?.premium = active
            self?.sendState()
        }
        return active
    }

    private func sendState() {
        guard pageReady else { return }
        var unlocked = available && premium
        #if DEBUG
        // Debug builds with the placeholder key have no way to buy, so nothing is locked in them.
        if !available { unlocked = true }
        #endif
        var event: [String: Any] = ["t": "store", "k": "state", "ok": available, "premium": unlocked]
        if !available { event["why"] = "store unavailable" }
        send(event)
    }

    // MARK: Offering

    /// The yearly package of the current offering; without one (or when offerings fail), the product itself.
    private func yearlyProduct() async -> (Package?, StoreProduct?) {
        do {
            if let current = try await Purchases.shared.offerings().current {
                let package = current.availablePackages.first { $0.storeProduct.productIdentifier == Self.yearlyProductID }
                    ?? current.annual
                if let package { return (package, package.storeProduct) }
            }
        } catch {
            print("[Store] offerings failed: \(error.localizedDescription)")
        }
        print("[Store] no yearly package in the current offering; asking the store for the product")
        let products = await Purchases.shared.products([Self.yearlyProductID])
        return (nil, products.first)
    }

    private func sendOffering() async {
        guard available else {
            send(["t": "store", "k": "offering", "ok": false, "why": "store unavailable"])
            return
        }
        let (_, found) = await yearlyProduct()
        guard let product = found else {
            send(["t": "store", "k": "offering", "ok": false, "why": "product not found"])
            return
        }
        var event: [String: Any] = ["t": "store", "k": "offering", "ok": true, "price": product.localizedPriceString]
        // A special-price offering: its name, and the regular yearly price as the store gives it (never a number from the code).
        if let offerings = try? await Purchases.shared.offerings(), let current = offerings.current,
           current.identifier != "default",
           current.availablePackages.contains(where: { $0.storeProduct.productIdentifier == product.productIdentifier }) {
            event["tag"] = current.identifier
            if let regular = offerings.offering(identifier: "default")?.annual?.storeProduct,
               regular.productIdentifier != product.productIdentifier,
               regular.currencyCode == product.currencyCode,
               regular.price > product.price {
                event["was"] = regular.localizedPriceString
            }
        }
        if let period = product.subscriptionPeriod {
            event["unit"] = Self.unitName(period.unit)
            event["count"] = period.value
        }
        var eligible = false
        if let intro = product.introductoryDiscount, intro.paymentMode == .freeTrial {
            event["trial"] = ["unit": Self.unitName(intro.subscriptionPeriod.unit),
                              "count": intro.subscriptionPeriod.value]
            let status = await Purchases.shared.checkTrialOrIntroDiscountEligibility(product: product)
            // Unknown: Apple decides at purchase time; the trial is shown, as the store sheet will confirm it.
            eligible = status == .eligible || status == .unknown
        }
        event["eligible"] = eligible
        send(event)
    }

    // MARK: Purchase and restore

    private func buy() async {
        guard available else {
            send(["t": "store", "k": "result", "action": "buy", "ok": false, "why": "store unavailable"])
            return
        }
        do {
            let (package, found) = await yearlyProduct()
            let result: PurchaseResultData
            if let package {
                result = try await Purchases.shared.purchase(package: package)
            } else if let product = found {
                result = try await Purchases.shared.purchase(product: product)
            } else {
                send(["t": "store", "k": "result", "action": "buy", "ok": false, "why": "product not found"])
                return
            }
            if result.userCancelled {
                send(["t": "store", "k": "result", "action": "buy", "ok": false, "cancelled": true])
                return
            }
            let active = apply(result.customerInfo)
            send(["t": "store", "k": "result", "action": "buy", "ok": true, "premium": active])
        } catch {
            send(failure("buy", error))
        }
    }

    private func restore() async {
        guard available else {
            send(["t": "store", "k": "result", "action": "restore", "ok": false, "why": "store unavailable"])
            return
        }
        do {
            let info = try await Purchases.shared.restorePurchases()
            let active = apply(info)
            send(["t": "store", "k": "result", "action": "restore", "ok": true, "premium": active])
        } catch {
            send(failure("restore", error))
        }
    }

    private func failure(_ action: String, _ error: Error) -> [String: Any] {
        var event: [String: Any] = ["t": "store", "k": "result", "action": action, "ok": false]
        switch error as? ErrorCode {
        case .purchaseCancelledError?:
            event["cancelled"] = true
        case .paymentPendingError?:
            // Ask to Buy: a parent approves later; customer info arrives through the delegate then.
            event["pending"] = true
        default:
            event["why"] = error.localizedDescription
        }
        print("[Store] \(action) failed: \(error.localizedDescription)")
        return event
    }

    // MARK: Helpers

    private static func unitName(_ unit: SubscriptionPeriod.Unit) -> String {
        switch unit {
        case .day: return "day"
        case .week: return "week"
        case .month: return "month"
        case .year: return "year"
        @unknown default: return "year"
        }
    }

    private func send(_ event: [String: Any]) {
        DispatchQueue.main.async { [weak self] in
            guard let webView = self?.webView else { return }
            webView.callAsyncJavaScript("if (window.kupadaNative) window.kupadaNative(e)",
                                        arguments: ["e": event], in: nil, in: .page, completionHandler: nil)
        }
    }
}
