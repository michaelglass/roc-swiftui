// The thread Roc runs on. A turn walks the whole view recursively, each level a few Roc frames,
// so a deep view needs more stack than a thread is given by default (iOS gives the main thread
// 1 MiB, and an app that overflows it vanishes). An app makes one `RocThread` with the stack its
// own deepest turn needs, measured (`stackProbe`), and calls Roc only through it. Stack is only
// reserved, so untouched pages cost nothing.
import Foundation

/// One long-lived thread with a deep stack that runs Roc's calls. `run` hands it a call
/// and waits for the result, so Roc still runs one call at a time, in its callers' order, and the
/// caller's thread (the main thread, for a host) only waits. Roc's runtime is safe on any
/// thread: the glue changes refcounts atomically.
final class RocThread: @unchecked Sendable {
    #if DEBUG
        /// Tests only: while set, each call paints this many bytes of the thread's stack first, and
        /// `deepest` keeps the most any call overwrote (`view_stack_paint`, ViewDiff.h).
        /// Written by the caller while no call is in flight; `run`'s semaphores order the reads.
        nonisolated(unsafe) static var stackProbe: Int?
        /// Tests only: the most bytes of the thread's stack any call overwrote while `stackProbe` was set.
        nonisolated(unsafe) static var deepest = 0
    #endif

    #if DEBUG
        /// The most of the stack a call may use before a debug build stops: half, so an app hears of it
        /// long before a person's phone does.
        private let budget: Int
    #endif

    /// Held by the caller for the whole of `run`, so one call is in flight at a time.
    private let callers = NSLock()
    /// Signalled by `run` once `call` is set; the thread then runs it.
    private let go = DispatchSemaphore(value: 0)
    /// Signalled by the thread once `call` has run.
    private let done = DispatchSemaphore(value: 0)
    /// The call in flight. Written by `run` before `go`, read by the thread after it; the
    /// semaphores order the two.
    private var call: (() -> Void)?

    /// The thread, started with a stack of `stackSize` bytes; it lives as long as the process.
    init(stackSize: Int) {
        #if DEBUG
            budget = stackSize / 2
        #endif
        let thread = Thread { [unowned self] in serve() }
        thread.stackSize = stackSize
        thread.name = "Roc"
        // The main thread waits on this one: running it any lower would invert their priorities.
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    private func serve() -> Never {
        #if DEBUG
            view_stack_watch()
            var painted = false
        #endif
        while true {
            go.wait()
            #if DEBUG
                if let size = Self.stackProbe {
                    // Paint is use, so the budget is not kept from here on.
                    painted = true
                    view_stack_paint(size)
                    call?()
                    Self.deepest = max(Self.deepest, view_stack_painted(size))
                } else {
                    call?()
                    if !painted { RocStack.check(budget: budget) }
                }
            #else
                call?()
            #endif
            done.signal()
        }
    }

    /// `body`'s result, `body` run on this thread while the caller waits. The result may be
    /// noncopyable (a memo's input, `RocOwned`): it is handed over once.
    ///
    /// The one place a Roc value crosses threads (`RocOwned` is not `Sendable`). `call` is not
    /// `@Sendable`, so the compiler checks nothing here; it is safe because the result is written
    /// on Roc's thread before `done` is signalled and read here only after `done.wait()`, with the
    /// caller waiting in between, so the two threads never touch it at once. A value taken here is
    /// dropped on the caller's thread, which is also safe: the glue changes refcounts atomically,
    /// and `roc_dealloc` is the app's own.
    func run<T: ~Copyable>(_ body: () -> T) -> T {
        callers.lock()
        defer { callers.unlock() }
        let result = Handoff<T>()
        withoutActuallyEscaping(body) { body in
            call = { result.value = body() }
            go.signal()
            done.wait()
            call = nil
        }
        // The call above set it before `done` was signalled.
        return result.value.take()!
    }

    /// `body(argument)`, run on this thread while the caller waits, `argument` moved into it: a
    /// typed box, which moves (the glue's boxes are noncopyable), and which a closure cannot
    /// capture to hand on. It rides across in a handoff of its own and is taken once.
    func run<Argument: ~Copyable, T: ~Copyable>(_ argument: consuming Argument, _ body: (consuming Argument) -> T)
        -> T
    {
        let handed = Handoff<Argument>()
        handed.value = consume argument
        // Set just above; `run` calls the closure once.
        return run { body(handed.value.take()!) }
    }
}

/// A call's result, made on Roc's thread and taken by the caller (`run`). A class, so the call,
/// an escaping closure, can write a noncopyable result into it.
private final class Handoff<T: ~Copyable> {
    /// The value handed over, until it is taken.
    var value: T?
}

#if DEBUG
    /// The stack budget of a thread that calls Roc, kept in debug builds.
    enum RocStack {
        /// Stops the app if this thread has used more than `budget` bytes of its stack, saying how much.
        static func check(budget: Int) {
            let used = view_stack_used()
            guard used > budget else { return }
            fatalError(
                "Roc used \(used >> 10) KB of stack, and may use \(budget >> 10) KB: a function calls itself too "
                    + "many times, or the view is nested too deep. A thread's stack is twice what it may use.")
        }
    }
#endif
