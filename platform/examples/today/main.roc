## Today's date, asked for at launch and again each time the person comes back to the app. The
## example of the platform's dates and of `Subscription.returning`, and their test's fixture.
app [program] { pf: platform "../../main.roc", view: "../../../packages/view/roc/main.roc" }

import pf.Dates
import pf.Effect
import pf.FakeHost
import pf.FileImport
import pf.Subscription
import view.View

Model : [Asking, Today(Dates.Date)]

Msg : [Returned, Told(Dates.Date)]

program = { init, update, view, opening, subscriptions, websites: Only([]) }

## The app takes no file opened into it.
opening : FileImport.Opening(Msg)
opening = Closed

# readme: today
## The date may have changed while the person was away.
subscriptions : Model -> List(Subscription(Msg))
subscriptions = |_| [Subscription.returning(Returned)]

init : () -> (Model, List(Effect(Msg)))
init = || (Asking, [Effect.today(|date| Told(date))])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Returned => (model, [Effect.today(|date| Told(date))])
		Told(date) => (Today(date), [])
	}

# readme: end

view : Model -> View(Msg)
view = |model|
	match model {
		Asking => line("Asking")
		Today(date) => line("${date.year().to_str()}-${date.month().to_u8().to_str()}-${date.day().to_u8().to_str()}")
	}

line : Str -> View(Msg)
line = |words| View.element("ui-text", [], [Text(words)])

## A date the tests tell.
real : U16, Dates.Month, U8 -> Dates.Date
real = |year, month, day| Dates.Date.of(year, month, day) ?? crash "today: the tests' dates are real"

expect FakeHost.settled(init(), program, [Date(real(2026, December, 31))]) == Today(real(2026, December, 31))
# Back after midnight: the new day.
expect FakeHost.after(Today(real(2026, December, 31)), program, [FakeHost.returned], [Date(real(2027, January, 1))]) == Today(real(2027, January, 1))
