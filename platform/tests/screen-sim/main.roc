## Focus, scrolls and the keyboard moved by Roc, and a list of ten thousand rows, for their test on a
## simulator (run.sh).
app [program] { pf: platform "../../main.roc", ui: "../../../packages/ui/roc/main.roc", view: "../../../packages/view/roc/main.roc" }

import pf.Effect
import pf.FakeHost
import pf.FileImport
import pf.Subscription
import view.View
import ui.Draw
import ui.Find
import ui.Ui

## The note typed; whether the page has the field; how many lines stand over the end; the list's
## rows built, none while the page shows.
Model : { note : Str, field : Field, shown : Shown }

Field : [Absent, There]

Shown : [Page, Rows({ built : Ui.Rows, count : U64 })]

Msg : [AddNote, Noted(Str), Done, ToEnd, ShowRows, Built(Ui.Rows), Fewer]

program = { init, update, view, opening, subscriptions, websites: Only([]) }

opening : FileImport.Opening(Msg)
opening = Closed

subscriptions : Model -> List(Subscription(Msg))
subscriptions = |_| []

init : () -> (Model, List(Effect(Msg)))
init = || ({ note: "", field: Absent, shown: Page }, [])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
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
					field(model)
						.concat(List.repeat("A line", 80).map(|line| Draw.text(line, {})))
						.append(Draw.named("end", Draw.text("The end", { test_id: TestId("end") }))),
				),
			),
		],
	)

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
listed = |built, count| view({ note: "", field: Absent, shown: Rows({ built, count }) })

# The named field is found and typed in as any other.
expect heard(heard(init().0, "add", "action", ""), "note", "text", "hi").note == "hi"
# A list builds the rows it is told to, and no more than it has.
expect View.dispatch(listed({ from: 0, to: 40 }, 10_000), [2], "rows", "4980,5060".to_utf8()) == Msg(Built({ from: 4980, to: 5060 }))
expect Ui.rows_in({ from: 4980, to: 5060 }, 30) == { from: 30, to: 30 }
