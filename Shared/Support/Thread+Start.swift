import Foundation

extension Thread {
    /// For loops that wait on the network, which would otherwise hold up a shared thread.
    static func start(named name: String, _ body: @escaping @Sendable () -> Void) {
        let thread = Thread(block: body)
        thread.name = name
        thread.qualityOfService = .userInteractive
        thread.start()
    }
}
