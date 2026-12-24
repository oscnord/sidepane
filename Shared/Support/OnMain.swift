/// Calls `body` with the object that a C callback got as its context. Only for callbacks on the main thread.
func onMain<Object: AnyObject, Result: Sendable>(
    _ context: UnsafeMutableRawPointer?, _ body: @MainActor (Object) -> Result
) -> Result {
    nonisolated(unsafe) let context = context!
    return MainActor.assumeIsolated { body(Unmanaged<Object>.fromOpaque(context).takeUnretainedValue()) }
}
