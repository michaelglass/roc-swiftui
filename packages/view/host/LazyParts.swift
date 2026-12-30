// Whether two lazy parts of a view (`View.lazy`) are drawn from the same data, told by their memory: what a
// platform's `Same.memory!` answers with. A part is a box of the function that draws it, and that function's
// memory is its code's address, then what it was given: a list by its address and length, a number as it is.
import Darwin

enum LazyParts {
    /// What Roc's allocations begin with, before what they hold: the count of references.
    private static let counts = 16
    /// The largest function compared: `roc_alloc` clears allocations up to this size, so that bytes no one
    /// wrote are equal too (packages/view/runtime/Runtime.c). A larger one is taken to have moved.
    private static let largest = 512

    /// Whether the two boxes' functions are the same code given the same memory. Told `false` for the same
    /// data, a part is drawn for nothing; it is never told `true` for other data, since the caller holds both.
    static func same(_ one: UnsafeMutableRawPointer, _ other: UnsafeMutableRawPointer) -> Bool {
        let a = one.load(as: UnsafeRawPointer.self)
        let b = other.load(as: UnsafeRawPointer.self)
        if a == b { return true }
        // 0 for what `malloc` did not give: a function that was given nothing, which is not on the heap.
        let size = malloc_size(a - counts)
        guard size > counts, size <= largest, malloc_size(b - counts) == size else { return false }
        return memcmp(a, b, size - counts) == 0
    }
}
