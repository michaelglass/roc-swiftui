## An app with a service and a view of its own, in Swift (native/): a boat that says where it is on a
## lake, and a dial. The boat's places are drawn on a plan of the lake; a tap on the lake sends the
## boat there.
app [program] { pf: platform "../../main.roc", ui: "../../../packages/ui/roc/main.roc", view: "../../../packages/view/roc/main.roc" }

import pf.Effect
import pf.FakeHost
import pf.Job
import pf.Native
import view.View
import ui.Draw
import ui.Ui
import ui.UiTest

## The boat at rest, on its way (the places it has been, newest last), or lost, with why.
Model : [Moored, Sailing(List(Ui.Spot)), Lost(Str)]

Msg : [Cast, Moor, Reached(Ui.Spot), Arrived, RanAground(Str), Sent(Ui.Spot)]

program = { init, update, view, opening: Closed, foreground: Ignored }

init : () -> (Model, List(Effect(Msg)))
init = || (Moored, [])

# readme: own-listen
update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match (msg, model) {
		(Cast, _) => (Sailing([]), [Effect.latest("boat", Job.listen({ to: "boat", asking: "places" }, boat_said))])
		(Moor, _) => (Moored, [Effect.stop("boat")])
		(Sent(place), _) => (model, [Effect.tell({ to: "boat", words: "${place.x.to_str()},${place.y.to_str()}" })])
		(Reached(place), Sailing(been)) => (Sailing(been.append(place).take_last(200)), [])
		(Reached(_), _) => (model, [])
		(Arrived, _) => (Moored, [])
		(RanAground(why), _) => (Lost(why), [])
	}

## What the boat says, parsed where it is heard: the rest of the app has places, not words.
boat_said : Native.Heard -> Msg
boat_said = |heard|
	match heard {
		Said(words) => Reached(place_of(words))
		Ended(Finished) => Arrived
		Ended(Broke(why)) => RanAground(why)
	}

# readme: end

## A place as the boat says it: `x,y`, in metres.
place_of : Str -> Ui.Spot
place_of = |words|
	match words.split_on(",").map(I64.from_str) {
		[Ok(x), Ok(y)] => { x, y }
		_ => crash "the boat said ${words}"
	}

metres : U32 -> Ui.Units
metres = |count| Ui.Units.from_u32(count) ?? crash "a length above none"

wake : Ui.HalfPoints
wake = Ui.HalfPoints.from_halves(4) ?? crash "two points are a width"

hull : Ui.HalfPoints
hull = Ui.HalfPoints.from_halves(12) ?? crash "six points are a radius"

blue : Ui.Color
blue = Adaptive({ light: 0x0a84ff, dark: 0x409cff })

pale : Ui.Color
pale = Adaptive({ light: 0xd5e9ff, dark: 0x1c2a3a })

view : Model -> View(Msg)
view = |model| {
	(words, been, button) =
		match model {
			Moored => ("Moored", [], Draw.button("Cast off", { test_id: TestId("cast") }, Cast))
			Sailing(places) => ("Sailing", places, Draw.button("Moor", { test_id: TestId("moor") }, Moor))
			Lost(why) => ("Lost: ${why}", [], Draw.button("Cast off", { test_id: TestId("cast") }, Cast))
		}
	Draw.vstack(
		{ padding: All(24), spacing: Points(16), alignment: Center, width: Fill },
		[
			Draw.text(words, { font: Style(Title2) }),
			# readme: own-view
			Draw.native({ name: "dial", words: been.len().to_str(), height: Fixed(80) }),
			# readme: end
			# readme: drawing
			# A lake 400 metres across: its shore, two buoys, and where the boat has been. A tap sends it.
			Draw.drawing_tapped(
				{ across: metres(400), down: metres(300), test_id: TestId("lake") },
				[
					Area({ corners: [{ x: 20, y: 150 }, { x: 150, y: 20 }, { x: 380, y: 60 }, { x: 330, y: 280 }, { x: 90, y: 270 }], fill: pale }),
					Squares({ centres: [{ x: 150, y: 90 }, { x: 250, y: 200 }], side: metres(12), fill: Label }),
					Path({ through: been, ends: Open, color: blue, width: wake, look: Dashed }),
					Dots({ centres: been.take_last(1), radius: hull, fill: blue }),
					Words("Lake", { at: { x: 200, y: 150 }, style: Footnote, weight: Semibold, color: Label }),
				],
				|place| Sent(place),
			),
			# readme: end
			button,
		],
	)
}

# readme: own-test
# The boat says two places, then runs aground.
expect {
	sailed = |then| FakeHost.settled(update(Moored, Cast), program, [Native({ service: "boat", says: ["10,20", "30,40"], then })])
	sailed(StillListening) == Sailing([{ x: 10, y: 20 }, { x: 30, y: 40 }]) and sailed(Ended(Broke("aground"))) == Lost("aground")
}

# readme: end

# A tap half way across the lake and a third down is a place on it, told to the boat.
expect {
	half = Ui.Percent.from_u8(50) ?? crash "50 is a percent"
	third = Ui.Percent.from_u8(33) ?? crash "33 is a percent"
	taps = { name: "sent", steps: [See("Lake"), Tap("cast"), TapAt({ drawing: "lake", across: half, down: third })] }
	heard = |(places, model), msg|
		match msg {
			Sent(place) => (places.append(place), model)
			_ => (places, update(model, msg).0)
		}
	ended = UiTest.run(taps, { model: ([], Moored), view: |(_, model)| view(model), hear: heard })
	ended == Ok(([{ x: 200, y: 99 }], Sailing([])))
}
