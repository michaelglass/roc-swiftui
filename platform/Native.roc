## A service the app brings itself, written in Swift beside its Roc (the host's `NativeService`): a
## sensor, a camera, a connection to another device, whatever the platform has none for. The app
## declares it by its name (`Service.Native("compass")`), listens to it (`Job.listen`) and may tell
## it things (`Effect.tell`). What passes between the two is text, in a form the app picks (JSON,
## say): parse it once, where it is heard, into a type of the app's own.
Native := [].{

	## What a listening hears: words, any number of times; then its end, once, after which it hears no
	## more. It is `Finished` when the service had no more to say, or `Broke`, with why. One the app
	## stops or replaces hears no end.
	Heard := [Said(Str), Finished, Broke(Str)].{
		is_eq : _
	}

	## How a listening ended, as the host says it.
	Ending := [Finished, Broke(Str)].{
		is_eq : _
	}

	## Tests and the platform only: an ending as the app hears it.
	ended : Native.Ending -> Native.Heard
	ended = |ending|
		match ending {
			Finished => Finished
			Broke(why) => Broke(why)
		}
}
