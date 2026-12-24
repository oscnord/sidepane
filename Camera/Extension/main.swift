import CoreMediaIO

let camera = CameraProvider()
CMIOExtensionProvider.startService(provider: camera.provider)
CFRunLoopRun()
