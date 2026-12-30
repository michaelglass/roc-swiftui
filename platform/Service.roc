## A native service, as each effect that needs one carries it: the app declares nothing. Roc drops
## what an app cannot reach, so an app that never makes an effect of the address book has no
## `address_book` in it, nor its call to the host; `scripts/services.sh` reads the calls that are left, and the app
## is built with those services' Swift and no other. It is opaque, and made only here.
import Uses

Service :: { use! : () => {} }.{

	## What an effect needs of iOS.
	Need := [NoService, Needs(Service)]

	## The person's contacts.
	address_book : Service
	address_book = { use!: || Uses.address_book!() }

	## This app's page in the Settings app.
	settings : Service
	settings = { use!: || Uses.settings!() }

	## A file the person picks, or opens into the app.
	file_import : Service
	file_import = { use!: || Uses.file_import!() }

	## What the app keeps between launches.
	storage : Service
	storage = { use!: || Uses.storage!() }

	## Today's date.
	dates : Service
	dates = { use!: || Uses.dates!() }

	## What the phone shows at a time the app sets.
	notifications : Service
	notifications = { use!: || Uses.notifications!() }

	## Requests over the web.
	http : Service
	http = { use!: || Uses.http!() }

	## The platform only: calls the host's empty function for the service needed. This call is what keeps
	## the service in the app.
	use! : Service.Need => {}
	use! = |need|
		match need {
			NoService => {}
			Needs(service) => (service.use!)()
		}
}
