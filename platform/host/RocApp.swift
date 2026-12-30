// The generic platform's host (platform/): starts the app, hands each turn's
// patches to `draw`, does each turn's effects through the services it was given, and sends each
// answer back to Roc as a turn of its own, through the entry for that kind of answer. It never
// opens the app's model or messages: they stay in Roc's boxes. Roc is called from the main actor
// on the app's `RocThread` (packages/view/host: a deep stack, one call at a time); a service's
// work runs wherever the service puts it, and its answer comes back to the main actor to be a
// turn, in the order the answers arrive. Background work is the exception to one call at a time: it
// is Roc called on a thread of `RocWorkers` while turns go on, and it touches no model.
import Foundation
import SwiftUI

/// The app, started. Only a started app exists; it owns Roc's model and drops it when it goes.
@MainActor
final class RocApp {
    /// Roc's model and its last view, passed back to each turn, which hands back the next.
    private var held: RocOpaqueBox
    private let services: Services
    /// Whether the app takes files opened into it (`program.opening`), as Roc said at launch.
    private let opening: Opening
    /// The thread every Roc call runs on.
    private let roc: RocThread
    /// The app's own services.
    private let own: OwnServices
    /// The threads background work runs on (`Job.in_background`).
    private let workers: RocWorkers
    /// Applies a turn's patches to the screen.
    private let draw: @MainActor ([UInt8]) -> Void
    /// Does what Roc asks of the screen beside what it draws.
    private let move: @MainActor (ScreenMove) -> Void
    /// The effects asked for and not yet answered, by the carrier of each one's work box: how to
    /// drop the box through Roc if the app goes first. Its answer takes the box and the entry out.
    private var inFlight: [ObjectIdentifier: @MainActor () -> Void] = [:]
    /// The task doing each effect in flight, by the same carrier: cancelled if the app goes first,
    /// so a picker left up closes rather than read a file no one will hear.
    private var tasks: [ObjectIdentifier: Task<Void, Never>] = [:]
    /// The job in flight that is the latest under each name (`Effect.latest`), by its carrier.
    private var latest: [String: ObjectIdentifier] = [:]
    /// Whether the app has been in the background since it was last active.
    private var away = false
    /// The last effect asked for in each line: the next in it waits for it, so they are done one at a
    /// time, in the order Roc asked.
    private var last: [Line: Task<Void, Never>] = [:]
    /// The task behind each subscription kept going, by the number Roc gave it.
    private var subscribed: [UInt64: Task<Void, Never>] = [:]
    private var idlers: [CheckedContinuation<Void, Never>] = []

    /// Starts the app on `roc`, a thread with the stack the app's deepest turn needs: its first
    /// view drawn, its first effects begun. First it checks that `info`, the app's Info.plist
    /// (`Bundle.main.infoDictionary`), holds the words iOS shows for every service in the
    /// app, and stops naming the keys it lacks: iOS would end the app at the service's first
    /// question, naming nothing.
    ///
    /// Each turn's patches go to `draw`, and then what the turn asks of the screen (`Effect.focus`,
    /// `scroll_to`, `hide_keyboard`) to `move`.
    ///
    /// Background work runs on `workers`, whose threads are made when there is first work for them.
    init(
        services: Services, roc: RocThread, workers: RocWorkers = RocWorkers(stackSize: 8 << 20),
        info: [String: Any], draw: @escaping @MainActor ([UInt8]) -> Void,
        move: @escaping @MainActor (ScreenMove) -> Void
    ) {
        let taken = roc.run { Roc.programOpening() }
        do throws(InfoPlist.Mistake) {
            let plist = try InfoPlist(info)
            try plist.check(words: services.uses.flatMap(\.usageKeys))
            opening = try Opening(taken: taken, in: plist)
            own = OwnServices(services.native, plist: plist)
        } catch { error.stop() }
        let started = roc.run { Roc.programInit() }
        held = started.held
        self.services = services
        self.roc = roc
        self.workers = workers
        self.draw = draw
        self.move = move
        draw(started.mount)
        perform(started.effects)
    }

    // readme: drop
    /// The app goes: the boxes of effects still in flight (a prompt still up, a read still going)
    /// are dropped, and the model. Their tasks are cancelled, and hold the app weakly, so their
    /// answers go nowhere.
    isolated deinit {
        for task in tasks.values { task.cancel() }
        for task in subscribed.values { task.cancel() }
        for drop in inFlight.values { drop() }
        let pointer = held.pointer
        roc.run { Roc.programDrop(pointer) }
    }
    // readme: end

    /// A tap or keystroke on the node at `path`.
    func event(_ path: [UInt16], _ name: String, _ payload: [UInt8] = []) {
        let pointer = held.pointer
        took(roc.run { Roc.programEvent(pointer, path, name, payload) })
    }

    /// Where the app's scene is, as SwiftUI says each time that changes (`scenePhase`). Active again
    /// after the background, the person has come back, which the app hears if it subscribes to that
    /// (`Subscription.returning`). Active at launch is no return, nor is active after only inactive (Control Centre or a
    /// call over the app).
    func scene(_ phase: ScenePhase) {
        switch phase {
        case .background: away = true
        case .active where away:
            away = false
            let pointer = held.pointer
            took(roc.run { Roc.programReturned(pointer) })
        case .active, .inactive: break
        @unknown default: break
        }
    }

    /// A file opened into the app from elsewhere (AirDrop, which on an iPhone asks which app opens
    /// what it receives; the Share sheet; Files' "Open in"). The app's host hands it each URL iOS
    /// opens it with: SwiftUI's `onOpenURL`, or a scene delegate's `openURLContexts` and, for a
    /// launch by a file, its connection options' `urlContexts`. The file is read through the file
    /// service as an effect in flight (`idle` waits for it), and heard as the message
    /// `program.opening` makes. An app that takes no files is refused the file unread: nothing would
    /// hear it.
    func open(_ url: URL) {
        guard case .takes = opening else { return }
        let reading = OpenedRead()
        let carrier = ObjectIdentifier(reading)
        // Nothing of Roc's rides with the read, so the app has nothing to drop if it goes first; the
        // entry keeps the carrier, and so its identifier, alive until the read is heard.
        inFlight[carrier] = { _ = reading }
        tasks[carrier] = Task { @MainActor [weak self, services] in
            let opened = await services.fileImport.service.open(url)
            guard let self, ended(carrier) else { return }
            let pointer = held.pointer
            took(roc.run { Roc.fileOpened(pointer, opened) })
            settled()
        }
    }

    /// Returns once no answer is in flight: every effect asked for so far has been answered, and
    /// every answer's own effects too. A subscription is no answer awaited. For tests and for a host that must wait. A caller waiting
    /// here holds the app for as long as it waits, so the app cannot go while anyone waits, and
    /// its deinit has no waiter to resume.
    func idle() async {
        while !inFlight.isEmpty {
            await withCheckedContinuation { idlers.append($0) }
        }
    }

    private func took(_ step: consuming EventStep) {
        switch consume step {
        case .ignored(let back): held = back
        case .turned(let turn): took(turn)
        }
    }

    private func took(_ turn: consuming Turn) {
        held = turn.held
        draw(turn.patches)
        perform(turn.effects)
    }

    /// Begins each effect, in the order Roc asked. A new kind of effect fails to compile here
    /// until the host does it: the switch is over the glue's `HostEffect`, and each answer entry
    /// takes its own kind of work box, so no answer can go back through another kind's entry.
    private func perform(_ effects: consuming RocMoving<HostEffect>) {
        effects.moveEach { effect in
            switch consume effect {
            case .checkContacts(let work):
                answering(InFlight(work), dropped: { Roc.contactsAccessDrop($0) }) { [services] in
                    let status = services.addressBook.service.status()
                    return { app, work in app.answered(work, status) }
                }
            case .askContacts(let work):
                answering(InFlight(work), dropped: { Roc.contactsAccessDrop($0) }) { [services] in
                    let status = await services.addressBook.service.ask()
                    return { app, work in app.answered(work, status) }
                }
            case .readContacts(let work):
                answering(InFlight(work), dropped: { Roc.contactsReadDrop($0) }) { [services] in
                    let fetched = await services.addressBook.service.read()
                    return { app, work in app.answered(work, fetched) }
                }
            case .inBackground(let place, let work):
                inBackground(work, place)
            case .wait(let milliseconds, let place, let work):
                answering(InFlight(work), place, dropped: { Roc.timerDueDrop($0) }) {
                    // Cut short only when it is stopped or the app goes, and then no one hears.
                    try? await Task.sleep(for: .milliseconds(Int64(clamping: milliseconds)))
                    return { app, work in app.answered(work) }
                }
            case .refuse(let place, let url, let work):
                // Heard as a turn of its own, as every answer is.
                answering(InFlight(work), place, dropped: { Roc.httpAnsweredDrop($0) }) {
                    { app, work in app.answered(work, .failure(.notListed(url))) }
                }
            case .fetch(let place, let redirects, let request, let work):
                answering(InFlight(work), place, dropped: { Roc.httpAnsweredDrop($0) }) { [services] in
                    let answer = await services.http.service.send(request, redirects: redirects)
                    return { app, work in app.answered(work, answer) }
                }
            case .subscribe(let id, let source):
                subscribe(id, to: source)
            case .unsubscribe(let id):
                subscribed.removeValue(forKey: id)?.cancel()
            case .tell(let to, let words):
                // No answer: nothing is in flight.
                own[to].tell(words)
            case .stop(let name):
                stop(name)
            case .move(let to):
                // After the turn's patches, so what it names may have come with them.
                move(to)
            case .openSettings:
                // No answer: nothing is in flight.
                services.settings.service.open()
            case .importFile(let work):
                answering(InFlight(work), dropped: { Roc.fileImportedDrop($0) }) { [services] in
                    let outcome = await services.fileImport.service.pick()
                    return { app, work in app.answered(work, outcome) }
                }
            case .load(let name, let work):
                answering(InFlight(work), inLine: .storage, dropped: { Roc.storageLoadedDrop($0) }) { [services] in
                    let loaded = await services.storage.service.load(name)
                    return { app, work in app.answered(work, loaded) }
                }
            case .save(let bytes, let name, let work):
                // Done though the app goes first (`StorageService.save` outlives its cancelled
                // task): what the person did is kept.
                answering(InFlight(work), inLine: .storage, dropped: { Roc.storageSavedDrop($0) }) { [services] in
                    let saved = await services.storage.service.save(bytes, as: name)
                    return { app, work in app.answered(work, saved) }
                }
            case .today(let work):
                answering(InFlight(work), dropped: { Roc.datesTodayDrop($0) }) { [services] in
                    let parts = services.dates.service.today()
                    return { app, work in app.answered(work, parts) }
                }
            case .checkNotifications(let work):
                answering(InFlight(work), dropped: { Roc.notificationsAccessDrop($0) }) { [services] in
                    let status = await services.notifications.service.status()
                    return { app, work in app.answered(work, status) }
                }
            case .askNotifications(let work):
                answering(InFlight(work), dropped: { Roc.notificationsAccessDrop($0) }) { [services] in
                    let status = await services.notifications.service.ask()
                    return { app, work in app.answered(work, status) }
                }
            case .scheduleNotifications(let set, let work):
                answering(InFlight(work), inLine: .notifications, dropped: { Roc.notificationsScheduledDrop($0) }) {
                    [services] in
                    let outcome = await services.notifications.service.schedule(set)
                    return { app, work in app.answered(work, outcome) }
                }
            }
        }
    }

    /// Asks a service on a task of its own, `work` riding with it. Once the service answers, the
    /// answer's turn is taken on the model as it then stands: answers arriving in any order each
    /// turn the latest model. An effect in a `line` waits first for the one before it there to be
    /// answered. If it is stopped or the app goes first, `work` is dropped with `drop`.
    private func answering<Work: ~Copyable>(
        _ work: InFlight<Work>, _ place: Place = .alone, inLine line: Line? = nil,
        dropped drop: @escaping (consuming Work) -> Void,
        _ ask: @escaping @MainActor () async -> @MainActor (RocApp, consuming Work) -> Void
    ) {
        let carrier = ObjectIdentifier(work)
        begin(carrier, place) { [roc] in roc.run(work.take(), drop) }
        let before = line.flatMap { last[$0] }
        let task = Task { @MainActor [weak self] in
            await before?.value
            let answer = await ask()
            // The app went while the service worked, or stopped this: the box was dropped then.
            guard let self, ended(carrier) else { return }
            answer(self, work.take())
            settled()
        }
        tasks[carrier] = task
        if let line { last[line] = task }
    }

    /// Keeps `source` going as Roc's subscription `id`: each thing it comes to is a turn, on the model as it
    /// then stands. It holds nothing of Roc's. Once Roc has no more use for it, or the app goes, its task is
    /// cancelled, which ends a service's stream.
    private func subscribe(_ id: UInt64, to source: Subscription.Source) {
        switch source {
        case .clock(let milliseconds):
            // At least one, so that a clock of no length leaves time for the taps.
            let length = Duration.milliseconds(Int64(clamping: max(milliseconds, 1)))
            subscribed[id] = Task { @MainActor [weak self] in
                let clock = ContinuousClock()
                var due = clock.now + length
                while (try? await clock.sleep(until: due)) != nil {
                    guard let self, heard(id, .passed) else { return }
                    // From when it was due, so it does not drift; from now if the next is past too.
                    due = max(due + length, clock.now)
                }
            }
        case .service(let asking, let to):
            let says = own[to].listen(asking)
            subscribed[id] = Task { @MainActor [weak self] in
                var ending = Native.Ending.finished
                do {
                    for try await words in says {
                        guard let self, heard(id, .said(words)) else { return }
                    }
                } catch {
                    ending = .broke(error.localizedDescription)
                }
                _ = self?.heard(id, .ended(ending))
            }
        }
    }

    /// The turn of what subscription `id` came to. False if it was stopped, before this or by it.
    private func heard(_ id: UInt64, _ said: SourceSaid) -> Bool {
        guard subscribed[id] != nil else { return false }
        let pointer = held.pointer
        took(roc.run { Roc.subscriptionHeard(pointer, id, said) })
        return subscribed[id] != nil
    }

    /// Runs `work` on a worker up to its next message, takes that message's turn on the model as it
    /// then stands, and goes on with the rest. If it is stopped or the app goes first, work not begun
    /// never runs, and what is under way runs to its next message (Roc cannot be stopped half way) and
    /// is dropped unheard.
    private func inBackground(_ work: consuming BackgroundWork, _ place: Place) {
        let job = BackgroundJob(work)
        let carrier = ObjectIdentifier(job)
        begin(carrier, place) { [roc] in roc.run { job.abandon() } }
        workers.run { [weak self] in
            guard job.run() else { return }
            Task { @MainActor [weak self] in
                guard let self, ended(carrier) else { return }
                let ran = job.ran()
                let answer = ran.answer
                let rest = ran.rest
                // Begun before the message is heard, so the message's turn can stop it.
                switch consume rest {
                case .rest(let work): inBackground(work, place)
                case .finished: break
                }
                let pointer = held.pointer
                took(roc.run(answer) { Roc.backgroundHeard(pointer, $0) })
                settled()
            }
        }
    }

    /// Notes a job or an effect as in flight, `drop` freeing what it holds of Roc's if it never
    /// ends. One that is the latest under a name stops the one before.
    private func begin(_ carrier: ObjectIdentifier, _ place: Place, drop: @escaping @MainActor () -> Void) {
        if case .latest(let name) = place {
            stop(name)
            latest[name] = carrier
        }
        inFlight[carrier] = drop
    }

    /// Takes `carrier` out of flight as its answer comes. False if it is not there: it was stopped,
    /// what it held is dropped, and its answer goes nowhere.
    private func ended(_ carrier: ObjectIdentifier) -> Bool {
        guard inFlight.removeValue(forKey: carrier) != nil else { return false }
        tasks[carrier] = nil
        if let name = latest.first(where: { $0.value == carrier })?.key { latest[name] = nil }
        return true
    }

    /// Stops the job that is the latest under `name`, if one is in flight.
    private func stop(_ name: String) {
        guard let carrier = latest.removeValue(forKey: name) else { return }
        tasks.removeValue(forKey: carrier)?.cancel()
        inFlight.removeValue(forKey: carrier)?()
        settled()
    }

    /// Resumes whoever waits in `idle`, once nothing is in flight.
    private func settled() {
        if inFlight.isEmpty {
            let waiting = idlers
            idlers = []
            for idler in waiting { idler.resume() }
        }
    }

    /// An answer about access: the box goes back to Roc, consumed by the entry, so the question
    /// cannot be answered again.
    private func answered(_ work: consuming AccessWork, _ status: AddressBook.Status) {
        let pointer = held.pointer
        took(roc.run(work) { Roc.contactsAccess(pointer, $0, status) })
    }

    /// A read's answer.
    private func answered(_ work: consuming ReadWork, _ fetched: AddressBook.Fetched) {
        let pointer = held.pointer
        took(roc.run(work) { Roc.contactsRead(pointer, $0, fetched) })
    }

    /// A wait over.
    private func answered(_ work: consuming TimerWork) {
        let pointer = held.pointer
        took(roc.run(work) { Roc.timerDue(pointer, $0) })
    }

    /// A request's answer.
    private func answered(_ work: consuming HttpWork, _ answer: Result<Http.Response, Http.Failure>) {
        let pointer = held.pointer
        took(roc.run(work) { Roc.httpAnswered(pointer, $0, answer) })
    }

    /// A file's outcome.
    private func answered(_ work: consuming ImportWork, _ outcome: FileImport.Outcome) {
        let pointer = held.pointer
        took(roc.run(work) { Roc.fileImported(pointer, $0, outcome) })
    }

    /// A load's answer.
    private func answered(_ work: consuming LoadWork, _ loaded: Storage.Loaded) {
        let pointer = held.pointer
        took(roc.run(work) { Roc.storageLoaded(pointer, $0, loaded) })
    }

    /// A save's answer.
    private func answered(_ work: consuming SaveWork, _ saved: Storage.Saved) {
        let pointer = held.pointer
        took(roc.run(work) { Roc.storageSaved(pointer, $0, saved) })
    }

    /// Today's date.
    private func answered(_ work: consuming TodayWork, _ parts: Dates.Parts) {
        let pointer = held.pointer
        took(roc.run(work) { Roc.datesToday(pointer, $0, parts) })
    }

    /// An answer about notifications.
    private func answered(_ work: consuming AllowedWork, _ status: Notifications.Status) {
        let pointer = held.pointer
        took(roc.run(work) { Roc.notificationsAccess(pointer, $0, status) })
    }

    /// What came of scheduling a set.
    private func answered(_ work: consuming ScheduleWork, _ outcome: Notifications.Outcome) {
        let pointer = held.pointer
        took(roc.run(work) { Roc.notificationsScheduled(pointer, $0, outcome) })
    }
}

/// A work box on its way to its answer. A box is noncopyable and an escaping closure (the task
/// doing the effect) cannot take one, so it rides in this, and the one answer takes it out; or,
/// if the app goes first, the app drops it.
@MainActor
private final class InFlight<Work: ~Copyable> {
    private var work: Work?

    /// A carrier holding `work` until it is taken.
    init(_ work: consuming Work) {
        self.work = .some(work)
    }

    /// The box. Taken once: by its answer, or by the app as it goes, whichever is first (the
    /// answer finds the app gone and takes nothing).
    func take() -> Work {
        work.take()!
    }
}

/// A file opened into the app, being read: only its identity is used, to key the read in flight.
@MainActor
private final class OpenedRead {}

/// Effects done one at a time, in the order Roc asked. The others are not: a prompt or a picker left
/// up holds nothing else back.
private enum Line {
    /// Loads and saves: a load after a save reads it, and an older save never lands over a newer one.
    case storage
    /// Sets of notifications: the newest is what is left.
    case notifications
}
