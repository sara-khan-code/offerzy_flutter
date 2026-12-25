import UIKit

/// One showing of the wall, from ``Sdk/show(from:options:)`` to its close.
final class Session {
    let url: String
    let startedAt = Date()

    /// The screen showing it.
    weak var screen: OfferzyViewController?

    /// Whether `offerzyDidOpen` was sent, so `offerzyDidClose` is owed. Main thread only.
    var opened = false

    init(url: String) {
        self.url = url
    }
}

/// The SDK's state, kept for as long as the app runs.
final class Sdk {
    static let shared = Sdk()

    private let lock = NSLock()
    private var key: String?
    private var userId: String?
    private weak var listener: OfferzyDelegate?

    /// The wall being shown. Changed on the main thread only; read from any.
    private var current: Session?

    /// A wall asked for while the last one was still sliding away: shown once that one is gone. Main thread only.
    private var waiting: Waiting?

    private struct Waiting {
        let url: String
        weak var presenter: UIViewController?
    }

    /// How long UIKit gets to put the wall on screen before another try is let through.
    private let startWindow: TimeInterval = 3

    var delegate: OfferzyDelegate? {
        get { locked { listener } }
        set { locked { listener = newValue } }
    }

    var isShowing: Bool { locked { current != nil } }

    private var session: Session? {
        get { locked { current } }
        set { locked { current = newValue } }
    }

    func configure(placementKey: String) {
        Connection.shared.start()
        let trimmed = placementKey.trimmingCharacters(in: .whitespacesAndNewlines)
        locked { key = trimmed }
    }

    func setUser(_ id: String?) {
        let next = id?.trimmingCharacters(in: .whitespacesAndNewlines)
        let changed = locked { () -> Bool in
            defer { userId = next }
            return next != userId
        }
        // Someone else now, or no one: the open wall is the last user's.
        if changed { close() }
    }

    func show(from presenter: UIViewController?, options: ShowOptions) -> Bool {
        guard Thread.isMainThread else { return refuse(.internalError, "Call Offerzy.show on the main thread.") }
        let (key, user) = locked { (key, userId) }
        guard let key else { return refuse(.notConfigured, "Call Offerzy.configure before Offerzy.show.") }
        guard WallURL.isKey(key) else { return refuse(.invalidKey, "Copy the public key from Placements → Integrations → Public key. Keep private and API keys on your server.") }
        guard let user else { return refuse(.userNotSet, "Call Offerzy.setUser with your user's id before Offerzy.show.") }
        guard WallURL.isUserId(user) else { return refuse(.invalidUserId, "The user id must be your own id for the user, 1 to 100 characters: not a placeholder such as {USER_ID}, nor null or undefined.") }

        if waiting != nil { return refuse(.alreadyShowing, "The wall is opening already.") }
        let url = WallURL.make(key: key, userId: user, options: options)
        if let open = session {
            if open.screen?.isLeaving == true {
                // Closed a moment ago, for another user perhaps: UIKit can't show this one until that one is gone.
                waiting = Waiting(url: url, presenter: presenter)
                return true
            }
            let starting = !open.opened && Date().timeIntervalSince(open.startedAt) < startWindow
            if open.screen?.viewIfLoaded?.window != nil || starting { return refuse(.alreadyShowing, "The wall is open already.") }
            // UIKit never put it on screen (the presenter was busy), or it was taken down without telling us.
            ended(open)
        }
        return present(url, from: presenter)
    }

    private func present(_ url: String, from presenter: UIViewController?) -> Bool {
        guard let host = Presenter.top(from: presenter) else {
            return refuse(.noViewController, "No view controller is on screen to show the wall from.")
        }

        let next = Session(url: url)
        let screen = OfferzyViewController(session: next)
        next.screen = screen
        session = next
        host.present(screen, animated: true)
        return true
    }

    func close() {
        onMain {
            self.waiting = nil
            guard let open = self.session else { return }
            // Not on screen yet: it finds its session gone, and leaves.
            if let screen = open.screen { screen.finish() } else { self.ended(open) }
        }
    }

    /// The wall's screen is up: once per session.
    func opened(_ opening: Session) {
        guard session === opening, !opening.opened else { return }
        opening.opened = true
        tell { $0.offerzyDidOpen?() }
    }

    /// The wall is gone: once per session, whatever closed it. Main thread.
    func ended(_ ending: Session) {
        guard session === ending else { return }
        session = nil
        if ending.opened { tell { $0.offerzyDidClose?() } }
        // After the app has heard that, and UIKit is done with the last screen.
        if waiting != nil { DispatchQueue.main.async { self.showWaiting() } }
    }

    private func showWaiting() {
        guard let next = waiting, session == nil else { return }
        waiting = nil
        _ = present(next.url, from: next.presenter)
    }

    /// Whether this session is still the open one.
    func isCurrent(_ session: Session) -> Bool { self.session === session }

    func reward(_ reward: OfferzyReward) {
        tell { $0.offerzyDidReward?(reward) }
    }

    func fail(_ code: OfferzyErrorCode, _ message: String) {
        Log.error("\(code.name): \(message)")
        let error = OfferzyError(code: code, message: message)
        tell { $0.offerzyDidFail?(error) }
    }

    private func refuse(_ code: OfferzyErrorCode, _ message: String) -> Bool {
        fail(code, message)
        return false
    }

    /// Calls the app's delegate, in order, on the main thread.
    private func tell(_ call: @escaping (OfferzyDelegate) -> Void) {
        DispatchQueue.main.async {
            if let delegate = self.delegate { call(delegate) }
        }
    }

    private func onMain(_ run: @escaping () -> Void) {
        if Thread.isMainThread { run() } else { DispatchQueue.main.async(execute: run) }
    }

    private func locked<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }
}

/// Where the wall is shown from.
enum Presenter {
    /// The given view controller or, without one, the root of the app's key window; then whatever it presents on top.
    static func top(from given: UIViewController?) -> UIViewController? {
        guard var top = given ?? keyWindow()?.rootViewController else { return nil }
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
        guard top.viewIfLoaded?.window != nil, !top.isBeingDismissed else { return nil }
        return top
    }

    private static func keyWindow() -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let ordered = scenes.filter { $0.activationState == .foregroundActive } + scenes.filter { $0.activationState == .foregroundInactive }
        for scene in ordered {
            if let window = scene.windows.first(where: \.isKeyWindow) ?? scene.windows.first(where: { !$0.isHidden && $0.windowLevel == .normal }) {
                return window
            }
        }
        return nil
    }
}
