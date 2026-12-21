## A host in Roc for an app's tests: it answers each effect as the test says, so an app's update
## can be driven through its effects with no Swift. It makes the permission only a host's answer gives
## (an `Asker`, a `Reader`), so it is the platform's and the tests' only: a type with no values,
## so nothing can call it as a method, and `platform/scripts/leave-unforged.sh` keeps app code
## outside an `expect` from naming it.
import AddressBook
import Effect
import Service

FakeHost := [].{

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the messages a host
	## would send back for `effect`, answering every question as `fake` says: one for a question,
	## none for an effect with no answer. Each answer is made from the effect it answers, so none
	## can be for another. It takes the app's `program`, and stops, as the platform does, on an
	## effect of a service its `services` do not declare: a test cannot hand it another list.
	answered : Effect(msg), { services : List(Service), ..others }, { status : AddressBook.Status, fetched : AddressBook.Fetched } -> List(msg)
	answered = |effect, program, fake| {
		Service.declared(Effect.service(effect), program.services)
		match effect {
			CheckContacts(done) => [done(AddressBook.access_of(fake.status))]
			AskContacts({ done, .. }) => [done(AddressBook.access_of(fake.status))]
			ReadContacts({ done, .. }) => [done(AddressBook.read_of(fake.fetched))]
			OpenSettings => []
		}
	}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the model once every
	## effect of `turn` is answered as `fake` says, each answer's turn taken with `update` in
	## order, and theirs, until none asks more. An app's tests hand it their `init()` or one
	## `update`, and the app's `program` (its `update`, and its `services`, which `answered` checks).
	settled : (model, List(Effect(msg))), { update : model, msg -> (model, List(Effect(msg))), services : List(Service), ..others }, { status : AddressBook.Status, fetched : AddressBook.Fetched } -> model
	settled = |(model, effects), program, fake|
		effects.fold(
			model,
			|so_far, effect|
				FakeHost.answered(effect, program, fake).fold(so_far, |before, msg| FakeHost.settled((program.update)(before, msg), program, fake)),
		)
}
