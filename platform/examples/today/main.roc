## Today's date, asked for at launch and again each time the person comes back to the app. The
## example of the platform's dates and of `foreground`, and their test's fixture.
app [program] { pf: platform "../../main.roc", tree: "../../../packages/tree/roc/main.roc" }

import pf.AddressBook
import pf.Dates
import pf.Effect
import pf.FakeHost
import pf.FileImport
import pf.Foreground
import pf.Service
import tree.Tree

Model : [Asking, Today(Dates.Date)]

Msg : [Returned, Told(Dates.Date)]

program = { init, update, view, services, opening, foreground }

services : List(Service)
services = [Dates]

## The app takes no file opened into it.
opening : FileImport.Opening(Msg)
opening = Closed

# readme: today
## The date may have changed while the person was away.
foreground : Foreground(Msg)
foreground = Heard(Returned)

init : () -> (Model, List(Effect(Msg)))
init = || (Asking, [Effect.today(|date| Told(date))])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Returned => (model, [Effect.today(|date| Told(date))])
		Told(date) => (Today(date), [])
	}

# readme: end

view : Model -> Tree.Node(Msg)
view = |model|
	match model {
		Asking => line("Asking")
		Today(date) => line("${date.year().to_str()}-${date.month().to_u8().to_str()}-${date.day().to_u8().to_str()}")
	}

line : Str -> Tree.Node(Msg)
line = |words| Tree.element("ui-text", [], [Text(words)])

## A date the tests tell.
real : U16, AddressBook.Month, U8 -> Dates.Date
real = |year, month, day| Dates.Date.of(year, month, day) ?? crash "today: the tests' dates are real"

expect FakeHost.settled(init(), program, [Date(real(2026, December, 31))]) == Today(real(2026, December, 31))
# Back after midnight: the new day.
expect FakeHost.returned(program).fold(Today(real(2026, December, 31)), |model, msg| FakeHost.settled(update(model, msg), program, [Date(real(2027, January, 1))])) == Today(real(2027, January, 1))
