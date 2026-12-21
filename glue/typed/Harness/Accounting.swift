import Darwin

/// Tracks Roc's live allocations by their start addresses, so each test can check that
/// everything it made was freed, and a double free or a free at an address that is not an
/// allocation start fails the run at once.
enum Accounting {
    // Unchecked: the harness and the Roc it calls run on one thread.
    nonisolated(unsafe) private static var starts: Set<UnsafeMutableRawPointer> = []

    /// How many allocations are live.
    static var live: Int { starts.count }

    static func allocated(_ start: UnsafeMutableRawPointer) {
        guard starts.insert(start).inserted else { fail("allocated \(start) twice") }
    }

    static func freed(_ start: UnsafeMutableRawPointer, by who: String) {
        guard starts.remove(start) != nil else { fail("\(who)(\(start)): not a live allocation start") }
    }

    /// Prints `ok <label>`, or exits 1 when allocations are still live.
    static func check(_ label: String) {
        guard starts.isEmpty else { fail("leak \(label): \(live)") }
        print("ok \(label)")
    }

    private static func fail(_ message: String) -> Never {
        print("FAIL \(message)")
        exit(1)
    }
}

// The runtime symbols compiled Roc calls, with the C names and signatures that the
// generated roc_swift_abi.h declares.

@_cdecl("roc_alloc")
public func rocAlloc(_ size: Int, _ alignment: Int) -> UnsafeMutableRawPointer {
    var out: UnsafeMutableRawPointer? = nil
    guard posix_memalign(&out, max(alignment, 16), max(size, 1)) == 0, let out else {
        fatalError("Roc: out of memory allocating \(size) bytes")
    }
    Accounting.allocated(out)
    return out
}

@_cdecl("roc_realloc")
public func rocRealloc(_ ptr: UnsafeMutableRawPointer?, _ size: Int, _ alignment: Int) -> UnsafeMutableRawPointer {
    // Membership moves from the old start to the new one (checked before the old block goes).
    if let ptr { Accounting.freed(ptr, by: "roc_realloc") }
    // posix_memalign's 16-byte alignment survives realloc, and covers every layout the fixture uses.
    guard let next = realloc(ptr, max(size, 1)) else {
        fatalError("Roc: out of memory reallocating \(size) bytes")
    }
    Accounting.allocated(next)
    return next
}

@_cdecl("roc_dealloc")
public func rocDealloc(_ ptr: UnsafeMutableRawPointer?, _ alignment: Int) {
    if let ptr { Accounting.freed(ptr, by: "roc_dealloc") }
    free(ptr)
}

@_cdecl("roc_dbg")
public func rocDbg(_ bytes: UnsafePointer<UInt8>?, _ len: Int) {
    print("[roc dbg] \(rocText(bytes, len))")
}

@_cdecl("roc_expect_failed")
public func rocExpectFailed(_ bytes: UnsafePointer<UInt8>?, _ len: Int) {
    print("[roc expect failed] \(rocText(bytes, len))")
}

@_cdecl("roc_crashed")
public func rocCrashed(_ bytes: UnsafePointer<UInt8>?, _ len: Int) {
    let message = rocText(bytes, len)
    print("Roc crashed: \(message)")
    fatalError("Roc crashed: \(message)")
}

private func rocText(_ bytes: UnsafePointer<UInt8>?, _ len: Int) -> String {
    guard let bytes else { return "" }
    return String(decoding: UnsafeBufferPointer(start: bytes, count: len), as: UTF8.self)
}
