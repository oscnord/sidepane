import Darwin

/// A C function from a private framework, or nil where macOS no longer has it.
func privateSymbol<Function>(_ name: String, in framework: String, as type: Function.Type) -> Function? {
    let path = "/System/Library/PrivateFrameworks/\(framework).framework/\(framework)"
    guard let handle = dlopen(path, RTLD_LAZY), let symbol = dlsym(handle, name) else { return nil }
    return unsafeBitCast(symbol, to: type)
}
