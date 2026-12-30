// The web for tests: each request waits until the test answers it, or until it is stopped.

@MainActor
final class FakeHttp: HttpService {
    /// The requests sent, in order.
    private(set) var sent: [Http.Request] = []
    /// The URLs of requests given up before an answer.
    private(set) var stopped: [String] = []
    private var waiting: [Int: CheckedContinuation<Result<Http.Response, Http.Failure>, Never>] = [:]

    func send(_ request: Http.Request, redirects: Redirects) async -> Result<Http.Response, Http.Failure> {
        let number = sent.count
        sent.append(request)
        return await withTaskCancellationHandler {
            await withCheckedContinuation { waiting[number] = $0 }
        } onCancel: {
            Task { @MainActor in
                self.stopped.append(request.url)
                self.answer(number, .failure(.failed("stopped")))
            }
        }
    }

    /// Answers the request sent `number`th, from 0, if it still waits.
    func answer(_ number: Int, _ answer: Result<Http.Response, Http.Failure>) {
        waiting.removeValue(forKey: number)?.resume(returning: answer)
    }

    /// Lets every request asked for reach the fake.
    func reached(_ count: Int) async {
        while sent.count < count { await Task.yield() }
    }
}
