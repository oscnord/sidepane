import CoreVideo

/// A camera picture on the wire: the brightness rows, then the colour rows, without padding.
enum CameraFrame {
    static let format = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
    static let byteCount = CameraIdentity.width * CameraIdentity.height * 3 / 2

    static func copy(from image: CVPixelBuffer, to bytes: UnsafeMutableRawBufferPointer) -> Bool {
        eachRow(of: image, flags: .readOnly) { row, offset, count in
            bytes.baseAddress!.advanced(by: offset).copyMemory(from: row, byteCount: count)
        }
    }

    static func copy(from bytes: UnsafeRawBufferPointer, to image: CVPixelBuffer) -> Bool {
        eachRow(of: image, flags: []) { row, offset, count in
            row.copyMemory(from: bytes.baseAddress!.advanced(by: offset), byteCount: count)
        }
    }

    private static func eachRow(
        of image: CVPixelBuffer, flags: CVPixelBufferLockFlags, _ body: (UnsafeMutableRawPointer, Int, Int) -> Void
    ) -> Bool {
        guard CVPixelBufferGetPixelFormatType(image) == format, CVPixelBufferGetWidth(image) == CameraIdentity.width,
              CVPixelBufferGetHeight(image) == CameraIdentity.height,
              CVPixelBufferLockBaseAddress(image, flags) == kCVReturnSuccess
        else { return false }
        defer { CVPixelBufferUnlockBaseAddress(image, flags) }
        var offset = 0
        for plane in 0..<2 {
            guard let base = CVPixelBufferGetBaseAddressOfPlane(image, plane) else { return false }
            for row in 0..<CVPixelBufferGetHeightOfPlane(image, plane) {
                body(base + row * CVPixelBufferGetBytesPerRowOfPlane(image, plane), offset, CameraIdentity.width)
                offset += CameraIdentity.width
            }
        }
        return true
    }
}
