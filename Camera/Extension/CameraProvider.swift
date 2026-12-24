import CoreMediaIO

final class CameraProvider: NSObject, CMIOExtensionProviderSource {
    private(set) var provider: CMIOExtensionProvider!
    private let device = CameraDevice()

    override init() {
        super.init()
        provider = CMIOExtensionProvider(source: self, clientQueue: nil)
        try? provider.addDevice(device.device)
    }

    func connect(to client: CMIOExtensionClient) throws {}
    func disconnect(from client: CMIOExtensionClient) {}

    var availableProperties: Set<CMIOExtensionProperty> { [.providerManufacturer] }

    func providerProperties(forProperties properties: Set<CMIOExtensionProperty>) throws -> CMIOExtensionProviderProperties {
        let result = CMIOExtensionProviderProperties(dictionary: [:])
        result.manufacturer = "Sidepane"
        return result
    }

    func setProviderProperties(_ properties: CMIOExtensionProviderProperties) throws {}
}
