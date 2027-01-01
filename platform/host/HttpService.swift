/// Requests over the web, as the generic host sends them (`RocApp.perform`). The live one is
/// `LiveHttp`; tests hand a fake.
@MainActor
protocol HttpService {
    /// What the server said to `request`, or why it said nothing. Its task is cancelled when the app
    /// stops the job: a service then gives up as soon as it can, and no one hears its answer.
    /// A redirect is followed to where `redirects` allows; one to anywhere else is the answer.
    func send(_ request: Http.Request, redirects: Redirects) async -> Result<Http.Response, Http.Failure>
}
