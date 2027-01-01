## An app with a service and a view of its own, in Swift (native/): a boat that says where it is on a
## lake, and a dial. The boat's places are drawn on a plan of the lake; a tap on the lake sends the
## boat there.
app [program] { pf: platform "../../main.roc", ui: "../../../packages/ui/roc/main.roc", view: "../../../packages/view/roc/main.roc" }

import pf.Effect
import pf.FakeHost
import pf.Native
import pf.Subscription
import view.View
import ui.Draw
import ui.Ui
import ui.UiTest

## The boat at rest, on its way (the places it has been, newest last), or lost, with why.
Model : [Moored, Sailing(List(Ui.Spot)), Lost(Str)]

Msg : [Cast, Moor, Reached(Ui.Spot), Arrived, RanAground(Str), Sent(Ui.Spot)]

program = { init, update, view, opening: Closed, subscriptions, websites: Only([]) }

init : () -> (Model, List(Effect(Msg)))
init = || (Moored, [])

# readme: own-services
## The boat, as the app listens to it: asked for its places, it says each as `x,y`, in metres.
boat : Native.Listening([Places], Ui.Spot)
boat = Native.listening({ name: "boat", ask: |Places| "places", read: place_of })

## The boat, as the app tells it where to go.
helm : Native.Telling(Ui.Spot)
helm = Native.telling({ name: "boat", write: |{ x, y }| "${x.to_str()},${y.to_str()}" })

# readme: end

# readme: own-listen
## The boat is listened to while it sails: casting off starts that, and mooring stops it.
subscriptions : Model -> List(Subscription(Msg))
subscriptions = |model|
	match model {
		Sailing(_) => [Subscription.listen(boat, Places, boat_said)]
		Moored | Lost(_) => []
	}

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match (msg, model) {
		(Cast, _) => (Sailing([]), [])
		(Moor, _) => (Moored, [])
		(Sent(place), _) => (model, [Effect.tell(helm, place)])
		(Reached(place), Sailing(been)) => (Sailing(been.append(place).take_last(200)), [])
		(Reached(_), _) => (model, [])
		(Arrived, _) => (Moored, [])
		(RanAground(why), _) => (Lost(why), [])
	}

## What the boat says, as a message.
boat_said : Native.Heard(Ui.Spot) -> Msg
boat_said = |heard|
	match heard {
		Said(place) => Reached(place)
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
	sailed = |then| FakeHost.after(Sailing([]), program, [FakeHost.said(boat, "10,20"), FakeHost.said(boat, "30,40")].concat(then), [])
	sailed([]) == Sailing([{ x: 10, y: 20 }, { x: 30, y: 40 }]) and sailed([FakeHost.ended(boat, Broke("aground"))]) == Lost("aground")
}

# readme: end

# The boat is listened to only while it sails, and a tap tells it where to go.
expect {
	did = |model, msg| update(model, msg).1.map(FakeHost.did)
	going = |model| FakeHost.kept_going(model, program)
	going(Moored) == [] and going(update(Moored, Cast).0) == [Service({ to: "boat", asking: "places" })] and did(Sailing([]), Sent({ x: 200, y: -4 })) == [Told({ service: "boat", words: "200,-4" })]
}

# A plan tells a tap from a finger held still, and hears only what it is asked to.
expect {
	percent = |count| Ui.Percent.from_u8(count) ?? crash "a percent"
	place = { drawing: "lake", across: percent(50), down: percent(20) }
	tried = |touched, steps| {
		lake = |_| Draw.drawing_touched({ across: metres(200), down: metres(100), test_id: TestId("lake") }, [], touched)
		UiTest.run({ name: "touched", steps }, { model: [], view: lake, hear: |so_far, msg| so_far.append(msg) })
	}
	hold = Heard(|spot| Held(spot))
	tried({ tap: Heard(|spot| Tapped(spot)), hold }, [TapAt(place), HoldAt(place)]) == Ok([Tapped({ x: 100, y: 20 }), Held({ x: 100, y: 20 })])
		and tried({ tap: Ignored, hold }, [HoldAt(place)]) == Ok([Held({ x: 100, y: 20 })])
		and tried({ tap: Ignored, hold }, [TapAt(place)]).is_err()
}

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
