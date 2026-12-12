import Foundation
import Network

/// Whether the phone has a connection. Watching it uses no network.
final class Connection {
    static let shared = Connection()

    private let lock = NSLock()
    private var monitor: NWPathMonitor?
    private var online = true

    func start() {
        lock.lock()
        defer { lock.unlock() }
        guard monitor == nil else { return }
        let watching = NWPathMonitor()
        watching.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            self.lock.lock()
            self.online = path.status == .satisfied
            self.lock.unlock()
        }
        watching.start(queue: DispatchQueue(label: "io.offerzy.network"))
        monitor = watching
    }

    /// True when it can't be told.
    var isOnline: Bool {
        lock.lock()
        defer { lock.unlock() }
        return online
    }
}
