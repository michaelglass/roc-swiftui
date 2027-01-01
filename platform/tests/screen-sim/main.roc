## Focus, scrolls and the keyboard moved by Roc, a plan tapped and held, and a list of ten thousand rows,
## for their test on a simulator (run.sh).
app [program] { pf: platform "../../main.roc", ui: "../../../packages/ui/roc/main.roc", view: "../../../packages/view/roc/main.roc" }

import pf.Effect
import pf.FakeHost
import pf.FileImport
import pf.Subscription
import view.View
import ui.Draw
import ui.Find
import ui.Ui

## The note typed; whether the page has the field; what the plan heard, in order; the list's
## rows built, none while the page shows.
Model : { note : Str, field : Field, touches : List(Touch), shown : Shown }

Touch : [Tap, Hold]

Field : [Absent, There]

Shown : [Page, Rows({ built : Ui.Rows, count : U64 })]

Msg : [Touched(Touch), AddNote, Noted(Str), Done, ToEnd, ShowRows, Built(Ui.Rows), Fewer]

program = { init, update, view, opening, subscriptions, websites: Only([]) }

opening : FileImport.Opening(Msg)
opening = Closed

subscriptions : Model -> List(Subscription(Msg))
subscriptions = |_| []

init : () -> (Model, List(Effect(Msg)))
init = || ({ note: "", field: Absent, touches: [], shown: Page }, [])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Touched(touch) => ({ ..model, touches: model.touches.append(touch) }, [])
		# readme: focus
		# The field comes with this turn, and takes focus.
		AddNote => ({ ..model, field: There }, [Effect.focus("note")])
		Noted(note) => ({ ..model, note }, [])
		Done => (model, [Effect.hide_keyboard])
		ToEnd => (model, [Effect.scroll_to("end")])
		# readme: end
		ShowRows => ({ ..model, shown: Rows({ built: Ui.first_rows, count: 10_000 }) }, [])
		Built(built) => ({ ..model, shown: with_built(model.shown, built) }, [])
		Fewer => ({ ..model, shown: with_count(model.shown, 30) }, [])
	}

with_built : Shown, Ui.Rows -> Shown
with_built = |shown, built|
	match shown {
		Rows(rows) => Rows({ ..rows, built })
		Page => Page
	}

with_count : Shown, U64 -> Shown
with_count = |shown, count|
	match shown {
		Rows(rows) => Rows({ ..rows, count })
		Page => Page
	}

view : Model -> View(Msg)
view = |model|
	match model.shown {
		Page => page(model)
		Rows({ built, count }) =>
			Draw.vstack(
				{ height: Fill },
				[
					Draw.button("Fewer", { test_id: TestId("fewer") }, Fewer),
					Draw.text("Built ${(built.to - built.from).to_str()}", { test_id: TestId("built") }),
					Draw.long_list({ count, built }, |rows| Built(rows), |index| Draw.text("Row ${index.to_str()}", {})),
				],
			)
	}

page : Model -> View(Msg)
page = |model|
	Draw.vstack(
		{ padding: All(16), height: Fill },
		[
			Draw.button("Add a note", { test_id: TestId("add") }, AddNote),
			Draw.button("Done", { test_id: TestId("done") }, Done),
			Draw.button("To the end", { test_id: TestId("to-end") }, ToEnd),
			Draw.button("Rows", { test_id: TestId("rows") }, ShowRows),
			Draw.scroll(
				{ height: Fill },
				Draw.vstack(
					{},
					[plan, held_plan, Draw.text(touches_word(model.touches), { test_id: TestId("touches") })]
						.concat(field(model))
						.concat(List.repeat("A line", 80).map(|line| Draw.text(line, {})))
						.append(Draw.named("end", Draw.text("The end", { test_id: TestId("end") }))),
				),
			),
		],
	)

## Two plans in the page that scrolls: one hears a tap and a finger held still, the other only a finger held.
plan : View(Msg)
plan = plan_of("plan", 200, { tap: Heard(|_| Touched(Tap)), hold: Heard(|_| Touched(Hold)) })

held_plan : View(Msg)
held_plan = plan_of("held-plan", 60, { tap: Ignored, hold: Heard(|_| Touched(Hold)) })

plan_of : Str, U32, { tap : [Heard(Ui.Spot -> Msg), Ignored], hold : [Heard(Ui.Spot -> Msg), Ignored] } -> View(Msg)
plan_of = |id, down, touched| {
	units = |count| Ui.Units.from_u32(count) ?? crash "a length above none"
	corners = [{ x: 0, y: 0 }, { x: 400, y: 0 }, { x: 400, y: down.to_i64() }, { x: 0, y: down.to_i64() }]
	Draw.drawing_touched(
		{ across: units(400), down: units(down), spoken: Spoken("A plan"), test_id: TestId(id) },
		[Area({ corners, fill: Label })],
		touched,
	)
}

touches_word : List(Touch) -> Str
touches_word = |touches| "Heard: ${
	Str.join_with(
		touches.map(
			|touch| match touch {
				Tap => "tap"
				Hold => "hold"
			},
		),
		" ",
	)
}"

field : Model -> List(View(Msg))
field = |model|
	match model.field {
		There => {
			note = View.keyed_one("note", Draw.named("note", Draw.text_area(model.note, { test_id: TestId("note") }, |typed| Noted(typed))))
			other = View.keyed_one("other", Draw.text("Another row", { test_id: TestId("other") }))
			# A "!" sends the note's row below the other, in the middle of the typing.
			if (model.note.contains("!")) [other, note] else [note, other]
		}
		Absent => []
	}

## `model` after the control known as `id` hears `event` with `payload`.
heard : Model, Str, Str, Str -> Model
heard = |model, id, event, payload|
	match View.dispatch(view(model), Find.path_of(view(model), id), event, payload.to_utf8()) {
		Msg(msg) => FakeHost.settled(update(model, msg), program, [])
		Ignored => crash "test: ${id} ignored ${event}"
	}

listed : Ui.Rows, U64 -> View(Msg)
listed = |built, count| view({ note: "", field: Absent, touches: [], shown: Rows({ built, count }) })

# The named field is found and typed in as any other.
expect heard(heard(init().0, "add", "action", ""), "note", "text", "hi").note == "hi"
# A list builds the rows it is told to, and no more than it has.
expect View.dispatch(listed({ from: 0, to: 40 }, 10_000), [2], "rows", "4980,5060".to_utf8()) == Msg(Built({ from: 4980, to: 5060 }))
expect Ui.rows_in({ from: 4980, to: 5060 }, 30) == { from: 30, to: 30 }
