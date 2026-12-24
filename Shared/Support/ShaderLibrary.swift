import Foundation
import Metal

extension MTLDevice {
    /// Compiles a bundled .metal file at launch, so building doesn't need Xcode's Metal toolchain.
    func makeLibrary(shader name: String) throws -> MTLLibrary {
        guard let url = Bundle.main.url(forResource: name, withExtension: "metal") else { throw CocoaError(.fileNoSuchFile) }
        return try makeLibrary(source: String(contentsOf: url, encoding: .utf8), options: nil)
    }
}
