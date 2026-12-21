/// The phone's notifications as the generic host asks for them (`TreeApp.perform`): how access
/// stands, iOS's prompt, and the set to show. The live one is `LiveNotifications`; tests hand a
/// fake. `TreeApp` schedules one set at a time, in the order Roc asked, so a service need not
/// order them.
@MainActor
protocol NotificationsService {
    /// How access stands now. Shows no prompt.
    func status() async -> Notifications.Status
    /// iOS's prompt, then how access stands. iOS shows the prompt once per install.
    func ask() async -> Notifications.Status
    /// Has the phone show `set`, in place of the set before.
    func schedule(_ set: [Notifications.Planned]) async -> Notifications.Outcome
}
