## A native service an app on the platform uses. The app declares each one it uses
## (`program.services`), so the host can check at launch that the app's Info.plist holds the
## words iOS shows when the service asks the person: iOS ends an app that asks without them,
## naming no line of its own. An effect of a service the app did not declare stops the app.
## `AddressBook` is the person's contacts; `Settings`, this app's page in the Settings app;
## `FileImport`, a file the person picks; `Storage`, what the app keeps between launches; `Dates`,
## today's date; `Notifications`, what the phone shows at a time the app sets; `Http`, requests over the web; `Native`, one the app brings itself, by its name (Native.roc). All but
## AddressBook and `Native` (whose Swift names its own) have no Info.plist words (opening Settings, keeping the app's own files,
## reading the clock and using the web ask nothing; picking a file is the permission; iOS's prompt for
## notifications has words of its own), so declaring them checks nothing at
## launch. They are declared all the same, so `services` is the whole of what the app asks of the
## host, which a reader (or a review of an app's reach) can take from one line; and the platform's
## one rule stays one rule.
Service := [AddressBook, Settings, FileImport, Storage, Dates, Notifications, Http, Native(Str)].{
	is_eq : _

	## The service's name, as the app writes it.
	to_str : Service -> Str
	to_str = |service|
		match service {
			AddressBook => "AddressBook"
			Settings => "Settings"
			FileImport => "FileImport"
			Storage => "Storage"
			Dates => "Dates"
			Notifications => "Notifications"
			Http => "Http"
			Native(name) => "Native(\"${name}\")"
		}

	## Stops the app when the service an effect uses (`Effect.service`) is not among `declared` (`program.services`): the host checked
	## the Info.plist words of the declared ones only. The platform and its fake host both stop so,
	## so an app's own `roc test` meets an undeclared service before a phone does.
	declared : [Uses(Service), NoService], List(Service) -> {}
	declared = |used, services|
		match used {
			NoService => {}
			Uses(service) =>
				if services.contains(service) {
					{}
				} else {
					crash "the app asks the host for ${Service.to_str(service)}, which program.services does not declare"
				}
		}
}
