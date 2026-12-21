## A count kept between launches: loaded as the app starts, saved after each tap. The example of
## the platform's storage, and its test's fixture.
app [program] { pf: platform "../../main.roc", tree: "../../../packages/tree/roc/main.roc" }

import pf.Effect
import pf.FakeHost
import pf.FileImport
import pf.Foreground
import pf.Service
import pf.Storage
import tree.Tree

## The count, once loaded. A count that is there but cannot be read shows why, and has no button:
## counting on from zero would save over it.
Model : [Loading, Counting({ count : U64, kept : Kept }), Unreadable(Str)]

## Whether the count that shows is the one the phone holds.
Kept : [Kept, Keeping, NotKept(Str)]

## `Saved` carries the count it saved: the answer to an older save says nothing of a newer one.
Msg : [Loaded(Storage.Loaded), Added, Saved({ count : U64, saved : Storage.Saved })]

program = { init, update, view, services, opening, foreground }

services : List(Service)
services = [Storage]

## The app takes no file opened into it.
opening : FileImport.Opening(Msg)
opening = Closed

## Coming back to the app changes nothing.
foreground : Foreground(Msg)
foreground = Ignored

# readme: storage
init : () -> (Model, List(Effect(Msg)))
init = || (Loading, [Effect.load("count", |loaded| Loaded(loaded))])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match (model, msg) {
		(_, Loaded(NothingSaved)) => (Counting({ count: 0, kept: Kept }), [])
		(_, Loaded(Loaded(bytes))) => (counted(bytes), [])
		(_, Loaded(Unreadable(why))) => (Unreadable(why), [])
		(Counting({ count, .. }), Added) => {
			next = count + 1
			(Counting({ count: next, kept: Keeping }), [Effect.save({ name: "count", bytes: next.to_str().to_utf8() }, |saved| Saved({ count: next, saved }))])
		}
		(Counting({ count, .. }), Saved({ count: asked, saved })) if asked == count => (Counting({ count, kept: kept_of(saved) }), [])
		_ => (model, [])
	}

# readme: end

## The count the phone held: its digits, or why they are none.
counted : List(U8) -> Model
counted = |bytes|
	match Str.from_utf8(bytes) {
		Ok(digits) =>
			match U64.from_str(digits) {
				Ok(count) => Counting({ count, kept: Kept })
				Err(_) => Unreadable("not a count: ${digits}")
			}
		Err(_) => Unreadable("not words")
	}

kept_of : Storage.Saved -> Kept
kept_of = |saved|
	match saved {
		Saved => Kept
		Unsaved(why) => NotKept(why)
	}

view : Model -> Tree.Node(Msg)
view = |model|
	match model {
		Loading => page([line("Loading")])
		Unreadable(why) => page([line("Could not read the count: ${why}")])
		Counting({ count, kept }) => page([line(count.to_str()), Tree.hearing("ui-button", [], [Tree.tap("action", Added)], [Text("+")]), line(kept_words(kept))])
	}

kept_words : Kept -> Str
kept_words = |kept|
	match kept {
		Kept => "Kept"
		Keeping => "Keeping"
		NotKept(why) => "Not kept: ${why}"
	}

page : List(Tree.Node(Msg)) -> Tree.Node(Msg)
page = |kids| Tree.element("ui-vstack", [], kids)

line : Str -> Tree.Node(Msg)
line = |words| Tree.element("ui-text", [], [Text(words)])

expect FakeHost.settled(init(), program, [Loaded(NothingSaved)]) == Counting({ count: 0, kept: Kept })
expect FakeHost.settled(init(), program, [Loaded(Loaded("41".to_utf8()))]) == Counting({ count: 41, kept: Kept })
expect FakeHost.settled(init(), program, [Loaded(Loaded("x".to_utf8()))]) == Unreadable("not a count: x")
expect FakeHost.settled(init(), program, [Loaded(Unreadable("locked"))]) == Unreadable("locked")
expect FakeHost.settled(update(Counting({ count: 41, kept: Kept }), Added), program, [Saved(Saved)]) == Counting({ count: 42, kept: Kept })
expect FakeHost.settled(update(Counting({ count: 41, kept: Kept }), Added), program, [Saved(Unsaved("full"))]) == Counting({ count: 42, kept: NotKept("full") })
# An older save's answer does not say the newer count is kept.
expect update(Counting({ count: 2, kept: Keeping }), Saved({ count: 1, saved: Saved })).0 == Counting({ count: 2, kept: Keeping })
