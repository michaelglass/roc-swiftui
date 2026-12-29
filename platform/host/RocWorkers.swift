// The threads background work runs on (`Effect.in_background`): Roc called away from the app's
// `RocThread`, so a slow function delays no tap. Each has a deep stack, as `RocThread` has and for
// the same reason. Sharing Roc's values between threads is safe: Roc changes the reference count of
// whatever the host has held atomically, and changes a value in place only when it holds the one
// reference to it.
import Foundation

/// A few threads that take jobs in the order given and run them at once, as many as there are
/// threads. They are made as jobs need them, and live as long as the process.
final class RocWorkers: @unchecked Sendable {
    /// Guards every `var` below, and wakes a waiting thread when there is a job.
    private let lock = NSCondition()
    private var jobs: [@Sendable () -> Void] = []
    private var threads = 0
    private var waiting = 0
    private let limit: Int
    private let stackSize: Int

    /// Workers with `stackSize` bytes of stack each: at most `limit`, which leaves a core for the
    /// main thread and one for Roc's turns.
    init(stackSize: Int, limit: Int = max(1, min(4, ProcessInfo.processInfo.activeProcessorCount - 2))) {
        self.stackSize = stackSize
        self.limit = limit
    }

    /// Runs `job` on a worker, once one is free. Returns at once.
    func run(_ job: @escaping @Sendable () -> Void) {
        lock.withLock {
            jobs.append(job)
            if waiting >= jobs.count || threads == limit {
                lock.signal()
            } else {
                threads += 1
                start()
            }
        }
    }

    private func start() {
        let thread = Thread { [self] in serve() }
        thread.stackSize = stackSize
        thread.name = "Roc worker"
        // Below the main thread and Roc's own, so background work never competes with a tap.
        thread.qualityOfService = .utility
        thread.start()
    }

    private func serve() -> Never {
        while true { autoreleasepool { next()() } }
    }

    private func next() -> @Sendable () -> Void {
        lock.withLock {
            while jobs.isEmpty {
                waiting += 1
                lock.wait()
                waiting -= 1
            }
            return jobs.removeFirst()
        }
    }
}

/// One piece of background work, from asked to heard. The worker runs it, the main actor takes its
/// answer or, if the app goes first, abandons it; each step moves the box on, so it is used once
/// whichever thread comes first.
final class BackgroundJob: @unchecked Sendable {
    private enum Stage: ~Copyable {
        case asked(BackgroundWork)
        case running
        case answered(BackgroundAnswer)
        /// Heard, or abandoned: nothing is left to do or drop.
        case over
    }

    /// Guards `stage`.
    private let lock = NSLock()
    private var stage: Stage

    init(_ work: consuming BackgroundWork) {
        stage = .asked(work)
    }

    /// Moves to `next`, handing back the stage before.
    private func move(to next: consuming Stage) -> Stage {
        lock.lock()
        defer { lock.unlock() }
        var before = next
        swap(&stage, &before)
        return before
    }

    /// Runs the work, on the caller's thread. False if the app abandoned it before or meanwhile.
    func run() -> Bool {
        guard case .asked(let work) = move(to: .running) else {
            _ = move(to: .over)
            return false
        }
        let ran = Roc.backgroundRun(work)
        guard case .running = move(to: .answered(ran.answer)) else {
            abandon()
            return false
        }
        return true
    }

    /// The answer, taken once, after `run` said true.
    func answer() -> BackgroundAnswer {
        guard case .answered(let answer) = move(to: .over) else {
            fatalError("background work heard twice, or before it ran")
        }
        return answer
    }

    /// The app has gone: whatever the job holds is dropped through Roc, now or by the worker once
    /// the work under way ends.
    func abandon() {
        switch move(to: .over) {
        case .asked(let work): Roc.backgroundRunDrop(work)
        case .answered(let answer): Roc.backgroundHeardDrop(answer)
        case .running: break
        case .over: break
        }
    }
}
