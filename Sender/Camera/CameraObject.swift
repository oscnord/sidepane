import CoreMediaIO

extension CMIOObjectPropertyAddress {
    static let devices = CMIOObjectPropertyAddress(kCMIOHardwarePropertyDevices)
    static let isUsed = CMIOObjectPropertyAddress(CameraIdentity.isUsedSelector.utf8.reduce(0) { $0 << 8 | Int($1) })

    init(_ selector: Int) {
        self.init(
            mSelector: CMIOObjectPropertySelector(selector), mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
            mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain)
        )
    }
}

extension CMIOObjectID {
    static let system = CMIOObjectID(kCMIOObjectSystemObject)

    /// The camera that Sidepane's extension provides.
    static var camera: CMIOObjectID? {
        system.objects(.devices).first { $0.string(.init(kCMIODevicePropertyDeviceUID)) == CameraIdentity.device.uuidString }
    }

    /// The stream that takes frames instead of giving them.
    var sink: CMIOStreamID? {
        objects(.init(kCMIODevicePropertyStreams)).first { $0.value(.init(kCMIOStreamPropertyDirection), default: UInt32(1)) == 0 }
    }

    func string(_ address: CMIOObjectPropertyAddress) -> String? {
        value(address, default: UInt(0)).flatMap(UnsafeRawPointer.init(bitPattern:))
            .map { Unmanaged<CFString>.fromOpaque($0).takeRetainedValue() as String }
    }

    private func value<Value: BitwiseCopyable>(_ address: CMIOObjectPropertyAddress, default value: Value) -> Value? {
        var address = address, value = value, used: UInt32 = 0
        let size = UInt32(MemoryLayout<Value>.size)
        return CMIOObjectGetPropertyData(self, &address, 0, nil, size, &used, &value) == noErr ? value : nil
    }

    private func objects(_ address: CMIOObjectPropertyAddress) -> [CMIOObjectID] {
        var address = address, size: UInt32 = 0, used: UInt32 = 0
        CMIOObjectGetPropertyDataSize(self, &address, 0, nil, &size)
        var objects = [CMIOObjectID](repeating: 0, count: Int(size) / MemoryLayout<CMIOObjectID>.size)
        return CMIOObjectGetPropertyData(self, &address, 0, nil, size, &used, &objects) == noErr ? objects : []
    }
}
