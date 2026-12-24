/// This app's connection to the window server.
enum SkyLight {
    typealias Connect = @convention(c) () -> Int32

    static let connection = privateSymbol("SLSMainConnectionID", in: "SkyLight", as: Connect.self)?() ?? 0
}
