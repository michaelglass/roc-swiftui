## A gallery of `packages/ui`: every element `Draw` builds, on three tabs. Words shows texts, a
## day, clocks, a symbol, a box and an empty slot; Controls a number field, a choice, a note, a
## toggle, buttons, a sheet and a question before clearing; Log a chart over a list of days, a
## page at a time, each day opened on a page of its own. The example of `ui` on the view
## platform, and its test's fixture.
# readme: header
app [program] { pf: platform "../../main.roc", ui: "../../../packages/ui/roc/main.roc", view: "../../../packages/view/roc/main.roc" }

import pf.Effect
import pf.FakeHost
import pf.FileImport
import pf.Subscription
import view.View
import ui.Controls
import ui.Draw
import ui.Find
import ui.Modifiers
import ui.Ui
# readme: end
import ui.UiTest
import Tour

## What the gallery shows. A sheet, the question and a day's page each stand over the page; only
## one can at a time.
Model : {
	tab : Tab,
	litres : Ui.Decimal([Litres]),
	size : Size,
	note : Str,
	drink : Str,
	reminded : Bool,
	shown : U64,
	over : Over,
}

## The tab that shows.
Tab : [Words, Controls, Log]

## A glass, as the choice picks it.
Size : [Small, Large]

## What stands over the page: nothing, the sheet, the question before clearing, or a day's page.
Over : [Nothing, Sheet, Asking, Opened(Day)]

## A day of the log: when (Unix seconds, noon), and the litres drunk.
Day : { at : I64, litres : Dec }

Msg : [
	Chose(Tab),
	Drank(Ui.Decimal([Litres])),
	Poured,
	Sized(Str),
	Filled(Str),
	Noted(Str),
	Reminded(Bool),
	ShowSheet,
	Dismissed,
	Clear,
	Cleared,
	Kept,
	More,
	Open(Day),
	Back,
]

program = { init, update, view, opening, subscriptions, websites: Only([]) }

## The gallery takes no file opened into it.
opening : FileImport.Opening(Msg)
opening = Closed

## The app listens to nothing.
subscriptions : Model -> List(Subscription(Msg))
subscriptions = |_| []

init : () -> (Model, List(Effect(Msg)))
init = || ({ tab: Words, litres: Ui.decimal_from_dec(litres, 0.5), size: Small, note: "", drink: "Water", reminded: Bool.True, shown: page_length, over: Nothing }, [])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Chose(tab) => ({ ..model, tab }, [])
		Drank(drunk) => ({ ..model, litres: drunk }, [])
		Poured => ({ ..model, litres: poured(model.litres, model.size) }, [])
		Sized(title) => ({ ..model, size: size_of(title) }, [])
		Filled(drink) => ({ ..model, drink }, [])
		Noted(note) => ({ ..model, note }, [])
		Reminded(reminded) => ({ ..model, reminded }, [])
		ShowSheet => ({ ..model, over: Sheet }, [])
		Clear => ({ ..model, over: Asking }, [])
		Cleared => ({ ..model, litres: Empty, note: "", over: Nothing }, [])
		Dismissed | Kept | Back => ({ ..model, over: Nothing }, [])
		More => ({ ..model, shown: if (model.shown + page_length < log.len()) model.shown + page_length else log.len() }, [])
		Open(day) => ({ ..model, over: Opened(day) }, [])
	}

# ── The app's own values, each parsed once: a bad one fails `roc check` ─────────────────────────

# readme: range
## The litres the field takes: none to ten, to two places.
litres : Ui.FieldRange([Litres])
litres = Ui.FieldRange.from_bounds({ min: 0, max: 10, places: 2 }) ?? crash "gallery: 0 is not above 10"

# readme: end

## The day's goal, in the field's range.
goal : Ui.Bounded([Litres])
goal = Ui.Bounded.from_dec(litres, 2) ?? crash "gallery: 2 litres are in the range"

## Half: of a box over what is behind it, of a translucent colour, and of a text's size at most
## shrunk.
half : Ui.Percent
half = Ui.Percent.from_u8(50) ?? crash "gallery: 50 is not a percent"

wide : Ui.Kerning
wide = Ui.Kerning.from_points(4) ?? crash "gallery: 4 points of tracking are some"

hairline : Ui.HalfPoints
hairline = Ui.HalfPoints.from_halves(1) ?? crash "gallery: half a point is a width"

dot : Ui.SquarePoints
dot = Ui.SquarePoints.from_points(60) ?? crash "gallery: 60 square points are an area"

note_lines : Ui.LineBounds
note_lines = Ui.LineBounds.from_bounds({ min: 2, max: 4 }) ?? crash "gallery: 2 lines are not above 4"

blue : Ui.Color
blue = Adaptive({ light: 0x0a84ff, dark: 0x409cff })

pale : Ui.Color
pale = Adaptive({ light: 0xe5f1ff, dark: 0x1c2a3a })

white : Ui.Color
white = Adaptive({ light: 0xffffff, dark: 0xffffff })

red : Ui.Color
red = Adaptive({ light: 0xff3b30, dark: 0xff453a })

## The gallery's first day: 1 December 2026, noon UTC.
first_day : I64
first_day = 1796126400

## 1 January 2030, UTC.
decade_end : I64
decade_end = 1893456000

## The log's days, newest first.
log : List(Day)
log = [1.75, 3, 1.25, 2, 0.75, 2.25, 1.5].map_with_index(|drunk, index| { at: first_day + 86400 * (6 - index.to_i64_wrap()), litres: drunk })

## How many more days the list shows each time its end is scrolled into view.
page_length : U64
page_length = 3

# ── Turns ──────────────────────────────────────────────────────────────────────────────────────

## A glass poured into `before`: its litres, unless the field could not hold them.
poured : Ui.Decimal([Litres]), Size -> Ui.Decimal([Litres])
poured = |before, size| {
	so_far =
		match before {
			Empty => 0
			Number(held) => held.to_dec()
		}
	match Ui.Bounded.from_dec(litres, so_far + glass(size)) {
		Ok(held) => Number(held)
		Err(OutOfRange) => before
	}
}

glass : Size -> Dec
glass = |size|
	match size {
		Small => 0.25
		Large => 0.5
	}

## The size the choice sent: one of its titles, or a broken contract.
size_of : Str -> Size
size_of = |title|
	match title {
		"Small" => Small
		"Large" => Large
		_ => crash "contract: the choice sent ${title}, which is not one of its titles"
	}

size_title : Size -> Str
size_title = |size|
	match size {
		Small => "Small"
		Large => "Large"
	}

# ── Views ──────────────────────────────────────────────────────────────────────────────────────

view : Model -> View(Msg)
view = |model|
	Draw.tab_bar(
		{ tint: blue, background: Clear },
		{
			selected: tab_title(model.tab),
			above: Draw.text("Gallery", { font: Style(Headline), weight: Bold }),
			tabs: [
				{ props: { title: tab_title(Words), symbol: "textformat" }, select: Chose(Words), page: [words] },
				{ props: { title: tab_title(Controls), symbol: "slider.horizontal.3" }, select: Chose(Controls), page: [controls(model)] },
				{ props: { title: tab_title(Log), symbol: "chart.xyaxis.line" }, select: Chose(Log), page: [log_page(model)] },
			],
		},
	)

tab_title : Tab -> Str
tab_title = |tab|
	match tab {
		Words => "Words"
		Controls => "Controls"
		Log => "Log"
	}

## Texts, a day, clocks, a symbol, a box and a slot. Nothing here hears a tap. The slot is where a
## platform that draws more than one view draws another (the host's `AppSlot.footer`); this
## platform draws one, so the slot stays empty.
words : View(Msg)
words =
	Draw.scroll(
		{ padding: All(16), height: Fill },
		Draw.vstack(
			{ spacing: Points(12) },
			[
				Draw.text("Words", { font: Style(LargeTitle), weight: Bold }),
				Draw.tracked("TRACKED", wide, { font: Style(Footnote), weight: Semibold }),
				Draw.day(first_day, {}),
				Draw.day_after("Started ", first_day, { font: Style(Subheadline) }),
				Draw.clock(Since(first_day), { font: Fixed(34), design: RoundedMonospacedDigits }),
				Draw.clock(Until(decade_end), { design: Monospaced }),
				Draw.until(decade_end, Draw.text("Shown until 2030", { color: Translucent({ light: 0x000000, dark: 0xffffff, opacity: half }) })),
				Draw.hstack({ spacing: Default }, [Draw.symbol("drop.fill", { color: blue }), Draw.text("A symbol, then words", {}), Draw.spacer()]),
				# readme: opacity
				# Half of the box shows over what is behind it.
				Draw.box(
					{ fill: pale, border: Line({ color: blue, width: hairline }), radius: Points(12), spoken: Spoken("A box read as one sentence"), test_id: TestId("card"), opacity: Translucent(half) },
					Draw.text("A long line that shrinks to fit rather than wrap onto the next", { overflow: Shrink(half) }),
				),
				# readme: end
				# In a box, so it takes that room and no more of the page.
				Draw.box(
					{ height: Fixed(80), width: Fill },
					Draw.layered({
						behind: Draw.box({ fill: blue, height: Fill, width: Fill }, Draw.text("", {})),
						front: Draw.box({ backdrop: Frosted, padding: All(8), radius: Points(12) }, Draw.text("Over the blue, through frosted glass", {})),
					}),
				),
				Draw.slot("footer"),
			],
		),
	)

## A number field, a glass poured into it, a choice, a note, a toggle and buttons; the sheet or the
## question when one is up.
controls : Model -> View(Msg)
controls = |model|
	Draw.vstack(
		{ padding: All(16), spacing: Points(16) },
		[
			Draw.hstack(
				{},
				[
					Draw.text("Litres", {}),
					Draw.spacer(),
					# readme: field
					Draw.decimal_field(litres, model.litres, { placeholder: Placeholder("0.0"), design: RoundedMonospacedDigits, width: Fixed(80), test_id: TestId("litres") }, |drunk| Drank(drunk)),
					# readme: end
					Draw.button("Pour", { bezel: CapsuleIcon({ fill: pale, ink: blue, symbol: "plus" }), test_id: TestId("pour") }, Poured),
				],
			),
			Draw.text(of_goal(model.litres), { test_id: TestId("of-goal") }),
			Draw.segmented(
				size_title(model.size),
				{
					choices: [size_title(Small), size_title(Large)],
					style: Colored({ chosen_fill: blue, chosen_ink: white, fill: pale, ink: Label, spoken: { subject: "Glass", say: |subject, title| "${subject}: ${title}" } }),
					test_id: TestId("size"),
				},
				|title| Sized(title),
			),
			Modifiers.accessibility_identifier(Controls.picker("Drink", model.drink, { choices: ["Water", "Tea"] }, |drink| Filled(drink)), "drink", {}),
			Draw.text("A glass of ${model.drink}", {}),
			Draw.text_area(model.note, { placeholder: Placeholder("A note"), lines: Between(note_lines), test_id: TestId("note") }, |note| Noted(note)),
			# readme: toggle
			Draw.toggle("Remind me", model.reminded, { test_id: TestId("remind") }, |on| Reminded(on)),
			# readme: end
			Draw.hstack(
				{},
				[
					Draw.button("Sheet", { bezel: Pill({ fill: blue, ink: white, size: Regular }), test_id: TestId("show-sheet") }, ShowSheet),
					Draw.button("Clear", { bezel: BorderlessIcon({ ink: red, symbol: "trash" }), role: Destructive, test_id: TestId("clear") }, Clear),
					Draw.button_inert("Saved", { enabled: Bool.False, bezel: Pill({ fill: pale, ink: blue, size: Large(Symbol("checkmark")) }) }),
				],
			),
		].concat(presented(model.over)),
	)

## The litres drunk, against the day's goal.
of_goal : Ui.Decimal([Litres]) -> Str
of_goal = |drunk|
	match drunk {
		Empty => "Nothing yet of ${goal.to_dec().to_str()} litres"
		Number(held) => "${held.to_dec().to_str()} of ${goal.to_dec().to_str()} litres"
	}

## The sheet or the question, keyed, so the controls beside them are never taken for them.
presented : Over -> List(View(Msg))
presented = |over|
	match over {
		Sheet => [View.keyed_one("sheet", Draw.sheet({ detent: Medium, padding: All(24) }, Dismissed, sheet_page))]
		Asking => [View.keyed_one("asking", Draw.alert({ title: "Clear?", message: "The litres and the note go.", action: "Clear", cancel: "Keep", test_id: TestId("clear-asked") }, { confirm: Cleared, cancel: Kept }))]
		Nothing | Opened(_) => []
	}

sheet_page : View(Msg)
sheet_page = Draw.vstack({}, [Draw.text("A sheet", { font: Style(Title2) }), Draw.button("Done", { bezel: BorderlessHeadline, test_id: TestId("done") }, Dismissed)])

## A chart of the days over the list of them, a page at a time; a day opened is pushed over it.
log_page : Model -> View(Msg)
log_page = |model| {
	pushed =
		match model.over {
			Opened(day) => [day_page(day)]
			Nothing | Sheet | Asking => []
		}
	Draw.navigation({ back: Back, root: days_list(model), pushed })
}

days_list : Model -> View(Msg)
days_list = |{ shown, litres: drunk, .. }| {
	points = log.map(|day| { at: day.at, value: day.litres })
	more = if (shown < log.len()) [Draw.more(More)] else []
	Draw.scroll(
		{ padding: All(16), height: Fill },
		Draw.vstack(
			{ alignment: Fill },
			[
				Draw.chart(
					{ x_label: "Day", y_label: "Litres", scale: Fitted, height: 160, test_id: TestId("chart") },
					[Line(points, { color: blue, shape: Smooth, series: Named("Litres") }), Dots(points, { color: blue, size: Area(dot) })],
				),
				# readme: swipe
				# Swiped right, a glass is poured; swiped left, the day starts again.
				Draw.swipe(
					{ left: "Start again", right: "Pour", test_id: TestId("glass") },
					{ left: Cleared, right: Poured },
					Draw.box({ fill: pale, radius: Points(12), padding: All(24), width: Fill }, Draw.text(of_goal(drunk), {})),
				),
				# readme: end
				Draw.vstack({ alignment: Fill }, View.keyed(log.take_first(shown), |day| day.at.to_str(), day_row)),
			].concat(more),
		),
	)
}

day_row : Day -> View(Msg)
day_row = |day| Draw.row({ test_id: TestId("day-${day.at.to_str()}") }, Open(day), [Draw.day(day.at, {}), Draw.spacer(), Draw.text("${day.litres.to_str()} l", { design: Monospaced })])

day_page : Day -> View(Msg)
day_page = |day| Draw.vstack({ padding: All(16) }, [Draw.day_after("Logged ", day.at, { font: Style(Title2) }), Draw.text("${day.litres.to_str()} litres", {})])

# ── Tests: each control found as a UI test finds it (`Find`), and heard as the host sends it ──

# readme: find
## `model` after the control known as `id` hears `event` with `payload`.
heard : Model, Str, Str, List(U8) -> Model
heard = |model, id, event, payload|
	match View.dispatch(view(model), Find.path_of(view(model), id), event, payload) {
		Msg(msg) => update(model, msg).0
		Ignored => crash "test: ${id} ignored ${event}"
	}

# readme: end

start : Model
start = init().0

on_controls : Model
on_controls = { ..start, tab: Controls }

# Each of the gallery's UI tests, on the views Roc draws. On a simulator they are real taps
# (platform/tests/gallery-sim).
# readme: ui-test-run
expect {
	tried = |test| UiTest.run(test, { model: start, view, hear: |model, msg| FakeHost.settled(update(model, msg), program, []) })
	Tour.tests.map(tried).all(|end| end.is_ok())
}

# readme: end

# The field hears a number its range holds, as the host sends it; an empty field is no number.
expect heard(on_controls, "litres", "change", Str.to_utf8("1.5")).litres == Ui.decimal_from_dec(litres, 1.5)
expect heard(on_controls, "litres", "change", []).litres == Empty

# A glass pours into the field; one the field cannot hold leaves it as it was.
expect heard(on_controls, "pour", "action", []).litres == Ui.decimal_from_dec(litres, 0.75)
expect heard({ ..on_controls, litres: Ui.decimal_from_dec(litres, 10) }, "pour", "action", []).litres == Ui.decimal_from_dec(litres, 10)

# The choice sends a title; a large glass pours half a litre.
expect {
	large = heard(on_controls, "size", "change", Str.to_utf8("Large"))
	large.size == Large and heard(large, "pour", "action", []).litres == Ui.decimal_from_dec(litres, 1)
}

# Clearing asks first: keeping changes nothing, clearing empties the field and the note.
expect {
	asked = heard({ ..on_controls, note: "Hot day" }, "clear", "action", [])
	kept = heard(asked, "clear-asked", "cancel", [])
	cleared = heard(asked, "clear-asked", "confirm", [])
	asked.over == Asking and kept.over == Nothing and kept.note == "Hot day" and cleared.litres == Empty and cleared.note == ""
}

# The toggle shows the model's flag, and a flip sends the new state, as the host sends it.
expect heard(on_controls, "remind", "is-on", Str.to_utf8("false")).reminded == Bool.False

# The sheet goes with its button or a swipe.
expect heard(heard(on_controls, "show-sheet", "action", []), "done", "action", []).over == Nothing

# The inert button is a control that does nothing with its tap.
expect Find.controls(view(on_controls)).any(|control| control.test_id == Untested and control.events == ["action"])

# The list shows a page of days; its end, scrolled into view, shows the next; then it has no end.
expect {
	on_log = { ..start, tab: Log }
	ends = |model| Find.controls(view(model)).count_if(|control| control.events == ["shown"])
	once = update(on_log, More).0
	twice = update(once, More).0
	ends(on_log) == 1 and once.shown == 6 and twice.shown == log.len() and ends(twice) == 0
}

# The card swiped right pours a glass; swiped left, it empties the field.
expect {
	on_log = { ..start, tab: Log }
	heard(on_log, "glass", "right", []).litres == Ui.decimal_from_dec(litres, 0.75) and heard(on_log, "glass", "left", []).litres == Empty
}

# A day's row opens its page; going back closes it.
expect {
	on_log = { ..start, tab: Log }
	newest = log.first() ?? crash "test: the log has days"
	opened = heard(on_log, "day-${newest.at.to_str()}", "select", [])
	opened.over == Opened(newest) and update(opened, Back).0.over == Nothing
}

# The card is known by its test id. The view a test reads hears nothing (`View.unheard`): its
# controls are all there, and a tap on one is ignored.
expect {
	unheard : View([None])
	unheard = View.unheard(view(start))
	pour = Find.path_of(view(on_controls), "pour")
	found(view(start), "card") and Find.controls(unheard) == Find.controls(view(start)) and View.dispatch(View.unheard(view(on_controls)), pour, "action", []) == Ignored
}

## Whether `node`, or a node in it, is known as `id`.
found : View(msg), Str -> Bool
found = |node, id|
	if Find.known_as(node, id) {
		Bool.True
	} else {
		match View.look(node) {
			Element({ kids, .. }) => kids.any(|kid| found(kid, id))
			Text(_) => Bool.False
		}
	}
