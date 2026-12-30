## A service the app brings itself, written in Swift beside its Roc (the host's `NativeService`): a
## sensor, a camera, a connection to another device, whatever the platform has none for. What passes
## between the two is text, in a form the app picks (JSON, say). The app writes that form down once for each
## way it goes, and the rest of its Roc has types of its own: `Native.listening` for what the service says
## (`Subscription.listen`), `Native.telling` for what it is told (`Effect.tell`). One that does both has both, under
## the one name.
Native := [].{

	## A service the app listens to: it is asked for an `asked`, and says any number of `said`.
	Listening(asked, said) :: { name : Str, ask : asked -> Str, read : Str -> said }.{

		## The platform and its fake host only: the service's name.
		name : Native.Listening(asked, said) -> Str
		name = |service| service.name

		## The platform only: `asking`, as the service reads it.
		ask : Native.Listening(asked, said), asked -> Str
		ask = |service, asking| (service.ask)(asking)

		## The platform only: what the service said, parsed.
		read : Native.Listening(asked, said), Str -> said
		read = |service, words| (service.read)(words)
	}

	## The service `name` as the app listens to it: `ask` writes what it is asked for, and `read` parses each
	## thing it says. What `read` makes of words it does not know is the app's to say: a case of its
	## own, or a `crash`.
	listening : { name : Str, ask : asked -> Str, read : Str -> said } -> Native.Listening(asked, said)
	listening = |{ name, ask, read }| { name, ask, read }

	## A service the app tells things: each a `told`.
	Telling(told) :: { name : Str, write : told -> Str }.{

		## The platform only: the service's name.
		name : Native.Telling(told) -> Str
		name = |service| service.name

		## The platform only: `thing`, as the service reads it.
		write : Native.Telling(told), told -> Str
		write = |service, thing| (service.write)(thing)
	}

	## The service `name` as the app tells it things, each written by `write`.
	telling : { name : Str, write : told -> Str } -> Native.Telling(told)
	telling = |{ name, write }| { name, write }

	## What a listening hears: things said, any number of times; then how it ended, once, after which it
	## hears no more. One the app no longer asks for hears no end.
	Heard(said) := [Said(said), Ended(Native.Ending)]

	## How a listening ended: `Finished` when the service had no more to say, or `Broke`, with why.
	Ending := [Finished, Broke(Str)].{
		is_eq : _
	}
}
