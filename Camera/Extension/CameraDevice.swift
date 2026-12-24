import CoreMediaIO

/// Passes frames from Sidepane, which writes to the sink, to the apps that read the source.
final class CameraDevice: NSObject, CMIOExtensionDeviceSource {
    private static let isUsed = CMIOExtensionProperty(rawValue: "4cc_\(CameraIdentity.isUsedSelector)_glob_0000")

    private(set) var device: CMIOExtensionDevice!
    private let source: CameraSource
    private let sink: CameraSink

    override init() {
        source = CameraSource()
        sink = CameraSink { [source] in source.send($0) }
        super.init()
        device = CMIOExtensionDevice(localizedName: "iMac Camera", deviceID: CameraIdentity.device, legacyDeviceID: nil, source: self)
        try? device.addStream(source.stream)
        try? device.addStream(sink.stream)
        source.onUseChange = { [weak self] in self?.announceUse() }
    }

    var availableProperties: Set<CMIOExtensionProperty> { [.deviceModel, Self.isUsed] }

    func deviceProperties(forProperties properties: Set<CMIOExtensionProperty>) throws -> CMIOExtensionDeviceProperties {
        let result = CMIOExtensionDeviceProperties(dictionary: [:])
        result.model = "Sidepane"
        if properties.contains(Self.isUsed) { result.setPropertyState(useState, forProperty: Self.isUsed) }
        return result
    }

    func setDeviceProperties(_ properties: CMIOExtensionDeviceProperties) throws {}

    private var useState: CMIOExtensionPropertyState<AnyObject> {
        CMIOExtensionPropertyState(value: (source.isUsed ? "1" : "0") as NSString)
    }

    private func announceUse() {
        device.notifyPropertiesChanged([Self.isUsed: useState])
    }
}
