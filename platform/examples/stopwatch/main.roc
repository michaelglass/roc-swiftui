## Tenths of a second counted while it runs. The example of `Subscription.every`, and its test's fixture.
app [program] {
	pf: platform "../../main.roc",
	ui: "../../../packages/ui/roc/main.roc",
	view: "../../../packages/view/roc/main.roc",
}

import pf.Effect
import pf.FakeHost
import pf.Subscription
import view.View
import ui.Draw

Model : [Stopped(U64), Running(U64)]

Msg : [Start, Stop, Tick]

program = { init, update, view, opening: Closed, subscriptions, websites: Only([]) }

init : () -> (Model, List(Effect(Msg)))
init = || (Stopped(0), [])

# readme: every
## The clock goes only while the stopwatch runs: nothing starts it or stops it but the model.
subscriptions : Model -> List(Subscription(Msg))
subscriptions = |model|
	match model {
		Running(_) => [Subscription.every(Milliseconds(100), Tick)]
		Stopped(_) => []
	}

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match (msg, model) {
		(Start, Stopped(tenths)) => (Running(tenths), [])
		(Stop, Running(tenths)) => (Stopped(tenths), [])
		(Tick, Running(tenths)) => (Running(tenths + 1), [])
		_ => (model, [])
	}

# readme: end

view : Model -> View(Msg)
view = |model| {
	(tenths, button) =
		match model {
			Stopped(count) => (count, Draw.button("Start", { test_id: TestId("start") }, Start))
			Running(count) => (count, Draw.button("Stop", { test_id: TestId("stop") }, Stop))
		}
	Draw.vstack({ spacing: Points(12) }, [Draw.text("${(tenths // 10).to_str()}.${(tenths % 10).to_str()}", {}), button])
}

# readme: every-test
expect FakeHost.after(Running(0), program, [FakeHost.passed(Milliseconds(100)), FakeHost.passed(Milliseconds(100))], []) == Running(2)
expect FakeHost.after(Stopped(7), program, [FakeHost.passed(Milliseconds(100))], []) == Stopped(7)
# readme: end
