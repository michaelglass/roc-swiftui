## A service the app brings itself, written in Swift beside its Roc (the host's `NativeService`): a
## sensor, a camera, a connection to another device, whatever the platform has none for. The app
## listens to it by its name (`Job.listen`) and may tell it things (`Effect.tell`). What passes between the two is text, in a form the app picks (JSON,
## say): parse it once, where it is heard, into a type of the app's own.
Native := [].{

	## What a listening hears: words, any number of times; then how it ended, once, after which it hears
	## no more. One the app stops or replaces hears no end.
	Heard := [Said(Str), Ended(Native.Ending)].{
		is_eq : _
	}

	## How a listening ended: `Finished` when the service had no more to say, or `Broke`, with why.
	Ending := [Finished, Broke(Str)].{
		is_eq : _
	}
}
