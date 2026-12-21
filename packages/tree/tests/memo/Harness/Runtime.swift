import Foundation

/// How this process runs its test (set once by main.swift, from the arguments).
@MainActor var running = Running.test("")

// The runtime symbols compiled Roc calls besides the allocator (TestAlloc.c).

/// How many times Roc ran a `dbg`: the fixture's `made` runs one each time.
@MainActor var dbgs = 0

@_cdecl("roc_dbg")
public func rocDbg(_ bytes: UnsafePointer<UInt8>?, _ len: Int) {
    MainActor.assumeIsolated { dbgs += 1 }
}

@_cdecl("roc_expect_failed")
public func rocExpectFailed(_ bytes: UnsafePointer<UInt8>?, _ len: Int) {
    failed("Roc's expect failed: \(rocText(bytes, len))")
}

@_cdecl("roc_crashed")
public func rocCrashed(_ bytes: UnsafePointer<UInt8>?, _ len: Int) {
    fatalError("Roc crashed: \(rocText(bytes, len))")
}

private func rocText(_ bytes: UnsafePointer<UInt8>?, _ len: Int) -> String {
    guard let bytes else { return "" }
    return String(decoding: UnsafeBufferPointer(start: bytes, count: len), as: UTF8.self)
}
