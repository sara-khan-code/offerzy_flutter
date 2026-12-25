import SafariServices
import UIKit
import WebKit

/// The wall's screen: the hosted offerwall in a web view of our own, with a loading and an error
/// screen over it. Offers open in Safari, over this one.
final class OfferzyViewController: UIViewController {
    private enum State { case loading, showing, failed }

    private let session: Session
    private var state = State.loading

    /// Whether the wall has said it's up, and so hears messages.
    private var connected = false

    /// Behind the status bar, in the colour of the wall's top edge. The view itself takes the bottom one.
    private let above = UIView()
    /// Between the status bar and the home indicator: the wall and its cover.
    private let content = UIView()
    private lazy var cover = CoverView(retry: { [weak self] in self?.load() }, close: { [weak self] in self?.finish() })

    private(set) var web: WKWebView?
    private lazy var bridge = BridgeHandler(owner: self)

    /// The header's colour, for Safari's bars over it.
    private var colour: UIColor?
    private var statusStyle = UIStatusBarStyle.default

    /// When Safari was last opened.
    private var openedAt = Date.distantPast
    /// When the wall's web content last crashed.
    private var crashes: [Date] = []
    /// What the wall was last told.
    private var visible = false
    private var finishing = false

    private var tooSlow: DispatchWorkItem?
    private var tooSilent: DispatchWorkItem?

    /// How long the wall gets to load.
    private static let loadTime: TimeInterval = 20
    /// How long a wall that has loaded gets to say so.
    private static let silentTime: TimeInterval = 4
    /// Taps closer together than this are one.
    private static let tapTime: TimeInterval = 1
    /// Crashes further apart than this are unrelated.
    private static let crashTime: TimeInterval = 60

    init(session: Session) {
        self.session = session
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
        modalPresentationCapturesStatusBarAppearance = true
        isModalInPresentation = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Not in a storyboard.") }

    deinit {
        // Taken down some way that didn't pass through viewDidDisappear: the app still hears it closed.
        let session = session
        DispatchQueue.main.async { Sdk.shared.ended(session) }
    }

    // MARK: Screen

    override func viewDidLoad() {
        super.viewDidLoad()
        for part in [above, content] {
            part.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(part)
        }
        cover.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(cover)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            above.topAnchor.constraint(equalTo: view.topAnchor),
            above.bottomAnchor.constraint(equalTo: safe.topAnchor),
            above.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            above.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            // Clear of the status bar, the home indicator and any notch; the strips around it take the wall's colours.
            content.topAnchor.constraint(equalTo: safe.topAnchor),
            content.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
        ])
        pin(cover)
        paint(top: Theme.background, bottom: Theme.background)

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(appActive), name: UIApplication.didBecomeActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(appInactive), name: UIApplication.willResignActiveNotification, object: nil)
        if #available(iOS 17.0, *) {
            registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _: UITraitCollection) in self.schemeChanged() }
        }
        load()
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        if #available(iOS 17.0, *) { return }
        if traitCollection.userInterfaceStyle != previous?.userInterfaceStyle { schemeChanged() }
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { statusStyle }

    private func pin(_ part: UIView) {
        NSLayoutConstraint.activate([
            part.topAnchor.constraint(equalTo: content.topAnchor),
            part.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            part.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            part.trailingAnchor.constraint(equalTo: content.trailingAnchor),
        ])
    }

    private func paint(top: UIColor, bottom: UIColor) {
        above.backgroundColor = top
        view.backgroundColor = bottom
        statusStyle = Theme.isLight(top.resolvedColor(with: traitCollection)) ? .darkContent : .lightContent
        setNeedsStatusBarAppearanceUpdate()
    }

    private var isDark: Bool { traitCollection.userInterfaceStyle == .dark }

    // MARK: Loading

    private func load() {
        guard let url = URL(string: session.url) else { return failed("The wall's link didn't work.", code: .internalError) }
        state = .loading
        dropWeb()
        cover.loading()
        let view = makeWeb()
        web = view
        view.translatesAutoresizingMaskIntoConstraints = false
        content.insertSubview(view, at: 0)
        pin(view)
        schedule(&tooSlow, after: Self.loadTime) { [weak self] in self?.failed("The wall didn't load in time.") }
        view.load(URLRequest(url: url))
    }

    private func reveal() {
        guard state == .loading else { return }
        tooSlow?.cancel()
        tooSilent?.cancel()
        state = .showing
        cover.reveal()
    }

    private func failed(_ message: String, code: OfferzyErrorCode? = nil) {
        guard state != .failed, !finishing else { return }
        state = .failed
        dropWeb()
        let offline = code == nil && !Connection.shared.isOnline
        if offline {
            cover.problem(title: Theme.offlineTitle, body: Theme.offlineBody)
        } else {
            cover.problem(title: Theme.failedTitle, body: Theme.failedBody)
        }
        paint(top: Theme.background, bottom: Theme.background)
        Sdk.shared.fail(code ?? (offline ? .offline : .loadFailed), message)
    }

    private func dropWeb() {
        tooSlow?.cancel()
        tooSilent?.cancel()
        connected = false
        guard let view = web else { return }
        web = nil
        view.stopLoading()
        view.navigationDelegate = nil
        view.uiDelegate = nil
        view.configuration.userContentController.removeScriptMessageHandler(forName: BridgeHandler.name)
        view.removeFromSuperview()
    }

    /// Started again when its web content crashes; a wall that keeps crashing gets the error screen.
    private func crashed() {
        let now = Date()
        crashes = crashes.filter { now.timeIntervalSince($0) < Self.crashTime } + [now]
        Log.error("The wall's web content stopped.")
        if crashes.count > 2 { failed("The wall's web content keeps stopping.") } else { load() }
    }

    private func schedule(_ slot: inout DispatchWorkItem?, after delay: TimeInterval, _ run: @escaping () -> Void) {
        slot?.cancel()
        let work = DispatchWorkItem(block: run)
        slot = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    // MARK: Web view

    private func makeWeb() -> WKWebView {
        let config = WKWebViewConfiguration()
        // Persistent: the wall remembers the credits it has celebrated.
        config.websiteDataStore = .default()
        // "Mobile/15E148" is what WebKit puts there by default; the wall's checks expect it.
        config.applicationNameForUserAgent = "Mobile/15E148 OfferzySDK/\(Offerzy.version) (ios)"
        // iPadOS otherwise asks for the desktop site.
        config.defaultWebpagePreferences.preferredContentMode = .mobile
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = .all
        // Its links to other sites ask for a new window: createWebViewWith opens them in Safari.
        config.preferences.javaScriptCanOpenWindowsAutomatically = true

        // Only the wall itself gets to talk to the app: no other site, and none of its frames. The wall
        // looks for window.OfferzyBridge, as it does in the Android SDK.
        let origin = WallURL.origin
        let script = """
        (function () {
          if (location.origin !== \(Self.jsString(origin)) || window.OfferzyBridge) return;
          var handler = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.\(BridgeHandler.name);
          if (!handler) return;
          Object.defineProperty(window, 'OfferzyBridge', {
            value: Object.freeze({ postMessage: function (message) { handler.postMessage(String(message)); } }),
          });
        })();
        """
        config.userContentController.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        config.userContentController.add(bridge, name: BridgeHandler.name)

        let view = WKWebView(frame: .zero, configuration: config)
        view.navigationDelegate = self
        view.uiDelegate = self
        view.isOpaque = false
        view.backgroundColor = Theme.background
        view.scrollView.backgroundColor = Theme.background
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.scrollView.bounces = false
        view.allowsLinkPreview = false
        #if DEBUG
        // Safari's Web Inspector, only in an app built for debugging.
        if #available(iOS 16.4, *) { view.isInspectable = true }
        #endif
        return view
    }

    /// A message from the wall's own page, on the main thread.
    fileprivate func heard(_ message: WKScriptMessage) {
        guard message.webView === web, message.frameInfo.isMainFrame else { return }
        let from = message.frameInfo.securityOrigin
        let port = from.port == 0 ? "" : ":\(from.port)"
        guard "\(from.protocol)://\(from.host)\(port)".lowercased() == WallURL.origin.lowercased() else { return }
        guard let parsed = WallMessage.parse(message.body as? String) else { return }
        hear(parsed)
    }

    /// Sends a link where it belongs; whether that's out of the wall.
    @discardableResult
    private func leaves(_ url: String) -> Bool {
        switch URLRouter.route(url, wall: WallURL.origin) {
        case .stay:
            return false
        case .browser:
            openInBrowser(url)
        case .system:
            if let link = URL(string: url) { UIApplication.shared.open(link) }
        case .drop:
            Log.debug("Not opened: a \(url.prefix { $0 != ":" }) link.")
        }
        return true
    }

    @discardableResult
    private func openInBrowser(_ url: String) -> Bool {
        // A second tap, before Safari is up, doesn't open a second one.
        let now = Date()
        if now.timeIntervalSince(openedAt) < Self.tapTime { return true }
        guard let link = URL(string: url), link.scheme?.lowercased() == "https", presentedViewController == nil, !finishing else { return false }
        let settings = SFSafariViewController.Configuration()
        settings.entersReaderIfAvailable = false
        settings.barCollapsingEnabled = true
        let safari = SFSafariViewController(url: link, configuration: settings)
        safari.dismissButtonStyle = .close
        safari.delegate = self
        if let colour {
            safari.preferredBarTintColor = colour
            safari.preferredControlTintColor = Theme.isLight(colour) ? .black : .white
        }
        openedAt = now
        setVisible(false)
        Log.debug("Opening a link in Safari.")
        present(safari, animated: true)
        return true
    }

    // MARK: Talking with the wall

    private func hear(_ message: WallMessage) {
        Log.debug("Heard \(message.kind).")
        switch message {
        case .ready:
            connected = true
            send("context", context())
            send("visibility", ["visible": visible])
            reveal()
        case let .open(id, url):
            let opened = URLRouter.route(url, wall: WallURL.origin) == .browser && openInBrowser(url)
            if let id { send("reply", ["ok": opened], id: id) }
        case .close:
            finish()
        case let .reward(amount, currency, offerName):
            Sdk.shared.reward(OfferzyReward(amount: amount, currency: currency, offerName: offerName))
        case let .chrome(background, bottom, _):
            guard let top = Theme.colour(background), let below = Theme.colour(bottom) else { return }
            colour = top
            paint(top: top, bottom: below)
        case let .failed(reason, text):
            if reason == "PLACEMENT_NOT_FOUND" {
                Sdk.shared.fail(.invalidKey, "Check that the placement is Live and copy its public key from Integrations. While in review, test delivery in Postback. (PLACEMENT_NOT_FOUND)")
                return
            }
            // Before it's ready: the page came without its code, and this is all it can say. Our own
            // error screen instead, and the one error with it.
            if state == .loading, let web { return broke(web, "\(text) (\(reason))") }
            let offline = reason == "NETWORK" && !Connection.shared.isOnline
            Sdk.shared.fail(offline ? .offline : .loadFailed, "\(text) (\(reason))")
        case .reply:
            // Answers to Back, which iPhones don't have.
            break
        }
    }

    private func send(_ type: String, _ data: [String: Any] = [:], id: String? = nil) {
        guard connected, let web else { return }
        var message: [String: Any] = ["offerzy": 1, "type": type, "data": data]
        if let id { message["id"] = id }
        guard let json = try? JSONSerialization.data(withJSONObject: message), let text = String(data: json, encoding: .utf8) else { return }
        web.evaluateJavaScript("window.__offerzy && window.__offerzy.receive(\(text))")
    }

    private func context() -> [String: Any] {
        [
            "protocol": 1,
            "sdk": ["platform": "ios", "version": Offerzy.version],
            "app": ["id": Bundle.main.bundleIdentifier ?? ""],
            "theme": isDark ? "dark" : "light",
            "locale": Locale.preferredLanguages.first ?? "en",
            "mode": "live",
        ]
    }

    private static func jsString(_ value: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [value]), let array = String(data: data, encoding: .utf8) else { return "''" }
        return String(array.dropFirst().dropLast())
    }

    // MARK: Being shown, and closed

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Now, not once the slide-in ends: the wall is already loading, and whatever it says
        // (an unknown key, say) must reach the app after offerzyDidOpen, never before.
        if Sdk.shared.isCurrent(session) { Sdk.shared.opened(session) }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard Sdk.shared.isCurrent(session) else {
            // Closed before it was even on screen.
            return dismissSelf()
        }
        updateVisible()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        setVisible(false)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        // Not when Safari covers it: only when it's gone for good.
        if isBeingDismissed || presentingViewController == nil { ended() }
    }

    /// On its way out: still on screen, but only until it has slid away.
    var isLeaving: Bool { finishing || isBeingDismissed }

    /// Closes the wall: the X, the wall's own close, `Offerzy.close()` or another user.
    func finish() {
        guard !finishing else { return }
        finishing = true
        // The wall stays painted while the screen slides away; ended() takes it down.
        connected = false
        dismissSelf()
    }

    private func dismissSelf() {
        guard let presenter = presentingViewController else { return ended() }
        // From what presented it, so Safari over it goes too.
        presenter.dismiss(animated: true) { [weak self] in self?.ended() }
    }

    private func ended() {
        dropWeb()
        Sdk.shared.ended(session)
    }

    @objc private func appActive() { updateVisible() }

    @objc private func appInactive() { setVisible(false) }

    private func updateVisible() {
        let showing = viewIfLoaded?.window != nil && presentedViewController == nil && UIApplication.shared.applicationState == .active
        setVisible(showing)
    }

    private func setVisible(_ now: Bool) {
        guard now != visible else { return }
        visible = now
        send("visibility", ["visible": now])
    }

    private func schemeChanged() {
        send("theme", ["scheme": isDark ? "dark" : "light"])
        // The wall answers with its own colours; the loading and error screens have only these.
        if state != .showing { paint(top: Theme.background, bottom: Theme.background) }
    }
}

// MARK: - Navigation

extension OfferzyViewController: WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard webView === web, let url = action.request.url?.absoluteString else { return decisionHandler(.cancel) }
        // A frame inside the wall loads whatever it loads; only the page itself, or a new window, leaves.
        if let frame = action.targetFrame, !frame.isMainFrame { return decisionHandler(.allow) }
        if action.targetFrame != nil, URLRouter.route(url, wall: WallURL.origin) == .stay { return decisionHandler(.allow) }
        leaves(url)
        decisionHandler(.cancel)
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if webView === web, response.isForMainFrame, let http = response.response as? HTTPURLResponse, http.statusCode >= 400 {
            decisionHandler(.cancel)
            return broke(webView, "The wall answered \(http.statusCode).")
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        failedNavigation(webView, error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        failedNavigation(webView, error)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Up, but not saying so: its code didn't run. The error screen has an X and Try again; the bare page
        // may have neither. A slow wall isn't cut off: the page only finishes once its code has come.
        if webView === web, state == .loading {
            schedule(&tooSilent, after: Self.silentTime) { [weak self] in self?.failed("The wall loaded without its code.") }
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if webView === web { crashed() }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if webView === web, let url = action.request.url?.absoluteString {
            Log.debug("The wall opened a new window.")
            leaves(url)
        }
        return nil
    }

    private func failedNavigation(_ webView: WKWebView, _ error: Error) {
        let failure = error as NSError
        // Stopped by us: a link that went to Safari instead, or a response turned away above.
        if failure.domain == NSURLErrorDomain, failure.code == NSURLErrorCancelled { return }
        if failure.domain == "WebKitErrorDomain", failure.code == 102 { return }
        let offline = failure.domain == NSURLErrorDomain && [NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost, NSURLErrorDataNotAllowed].contains(failure.code)
        broke(webView, "The wall didn't load: \(failure.localizedDescription)", offline: offline)
    }

    /// A moment later: a web view can't be taken down while it's still saying what went wrong.
    private func broke(_ webView: WKWebView, _ message: String, offline: Bool = false) {
        DispatchQueue.main.async { [weak self] in
            guard let self, webView === self.web else { return }
            self.failed(message, code: offline ? .offline : nil)
        }
    }
}

// MARK: - Safari

extension OfferzyViewController: SFSafariViewControllerDelegate {
    func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
        Log.debug("Safari closed.")
        // Once it's off the screen; viewDidAppear does the same when the wall was covered.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.updateVisible() }
    }
}

/// The bridge's receiving end. WebKit keeps it strongly, so it keeps the screen weakly.
final class BridgeHandler: NSObject, WKScriptMessageHandler {
    static let name = "offerzy"

    private weak var owner: OfferzyViewController?

    init(owner: OfferzyViewController) {
        self.owner = owner
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        owner?.heard(message)
    }
}
