## A test of an app's screens as a person uses them: steps, each a thing done or a thing seen. The
## same test runs two ways: in `roc test`, at once, on the views Roc draws (`UiTest.run`); and on a
## simulator, by real taps, by the host's RocUITests.swift (packages/ui/uitest), which reads what
## `UiTest.sent` writes.

import view.View
import Controls
import Draw
import Modifiers
import Ui

UiTest := { name : Str, steps : List(UiTest.Step) }.{

	## Controls are known by test id, and a generated one (Controls.roc) by the
	## `Modifiers.accessibility_identifier` it has; an alert's buttons, a tab and a choice by their words.
	Step := [
		## A button or a row, tapped.
		Tap(Str),

		## Words typed at the end of what a text area or a number field holds.
		Type({ into : Str, words : Str }),

		## A toggle, or a group that discloses, turned to where it was not.
		Turn({ toggle : Str, to : [On, Off] }),

		## One choice of a segmented control or a picker.
		Choose({ of : Str, choice : Str }),

		## A tab, by its title.
		OpenTab(Str),

		## A place on a drawing, tapped: how far across and down it, in percents.
		TapAt({ drawing : Str, across : Ui.Percent, down : Ui.Percent }),

		## The same place, with the finger held there.
		HoldAt({ drawing : Str, across : Ui.Percent, down : Ui.Percent }),

		## A card swiped away to a side.
		Swipe({ card : Str, to : [Left, Right, Down] }),

		## A button of the alert that is up, by its words.
		Answer(Str),

		## Some element says exactly this.
		See(Str),

		## No element says exactly this.
		Miss(Str),
	]

	## `test`'s steps taken from `model`: each event is dispatched on the view as the host would, and
	## `hear` takes its message's turn. Give a `hear` that also answers the app's effects
	## (`FakeHost.settled`). The model it ends with, or the step that could not be taken and why.
	run : UiTest, { model : model, view : model -> View(msg), hear : model, msg -> model } -> Try(model, Str)
	run = |{ name, steps }, { model, view, hear: hears_msg }| each_taken(name, steps, model, { view, hear: hears_msg })

	## A test of an app whose answers are slow: steps to do, and answers come between them.
	Slow := { name : Str, steps : List(UiTest.SlowStep) }

	SlowStep := [
		## Steps done while nothing more comes.
		Do(List(UiTest.Step)),

		## An answer the app waits for comes: of those out, the one asked for first or last.
		Arrive([First, Last]),
	]

	## As `run`, but nothing is answered until a step says so (`Arrive`), so a test can do things while the
	## app waits: type, leave the page, ask again. `arrive` takes the turn of an answer, or says why there is
	## none; the platform's `FakeHost.slowly` makes the whole of what this takes. In `roc test` only: a real
	## server answers when it will.
	run_slowly : UiTest.Slow, { model : model, view : model -> View(msg), hear : model, msg -> model, arrive : model, [First, Last] -> Try(model, Str) } -> Try(model, Str)
	run_slowly = |{ name, steps }, { model, view, hear: hears_msg, arrive }| {
		var $model = model
		for step in steps {
			next =
				match step {
					Do(done) => each_taken(name, done, $model, { view, hear: hears_msg })
					Arrive(which) => arrive($model, which).map_err(|why| "${name}: arrive ${which_word(which)}: ${why}")
				}
			$model = next?
		}
		Ok($model)
	}

	## `tests` as RocUITests.swift reads them: tests, their steps and a step's words, parted by
	## control characters no screen shows.
	sent : List(UiTest) -> Str
	sent = |tests| Str.join_with(tests.map(|{ name, steps }| Str.join_with([name].concat(steps.map(step_sent)), "\u(1e)")), "\u(1d)")
}

which_word : [First, Last] -> Str
which_word = |which|
	match which {
		First => "first"
		Last => "last"
	}

## The model `steps` lead to from `first`, or the one that could not be taken and why.
each_taken : Str, List(UiTest.Step), model, { view : model -> View(msg), hear : model, msg -> model } -> Try(model, Str)
each_taken = |name, steps, first, turns| {
	var $model = first
	for step in steps {
		said = |why| "${name}: ${step_words(step)}: ${why}"
		drawn = (turns.view)($model)
		match taken(step, on_screen(drawn, [])) {
			Ok(Saw) => {}
			Ok(Did({ path, event, payload })) =>
				match View.dispatch(drawn, path, event, payload.to_utf8()) {
					Msg(msg) => {
						$model = (turns.hear)($model, msg)
					}
					Ignored => return Err(said("it does nothing"))
				}
			Err(why) => return Err(said(why))
		}
	}
	Ok($model)
}

## An element on the screen, and where it is.
Shown(msg) : { path : List(U16), node : View(msg) }

## Each element on the screen, root first: of a tab bar's tabs the page of the chosen one, and of a
## stack of pages the top one; of what a closed popover or group holds, nothing.
on_screen : View(msg), List(U16) -> List(Shown(msg))
on_screen = |node, path|
	match View.look(node) {
		Text(_) => [{ path, node }]
		Element({ tag, attrs, kids, .. }) => {
			last = kids.len().to_i64_wrap() - 1
			shows = |kid, index|
				if tag == "ui-navigation" {
					index.to_i64_wrap() == last
				} else if tag == "ui-tab-bar" {
					index == 0 or value_of(kid, Title) == found(attrs, Value)
				} else if attrs.contains(("is-presented", "false")) or tag == "roc-swiftui-modifier(context-menu)" {
					# The view it comes up over.
					index == 0
				} else if tag == "roc-swiftui-control(menu)" {
					Bool.False
				} else {
					!attrs.contains(("is-expanded", "false"))
				}
			kids.map_with_index(|kid, index| (kid, index)).fold(
				[{ path, node }],
				|so_far, (kid, index)| if (shows(kid, index)) so_far.concat(on_screen(kid, path.append(index.to_u16_wrap()))) else so_far,
			)
		}
	}

found : List(View.Attr), Ui.AttrName -> Try(Str, [Absent])
found = |attrs, name|
	match attrs.find_first(|(known, _)| known == name.to_str()) {
		Ok((_, value)) => Ok(value)
		Err(_) => Err(Absent)
	}

value_of : View(msg), Ui.AttrName -> Try(Str, [Absent])
value_of = |node, name|
	match View.look(node) {
		Element({ attrs, .. }) => found(attrs, name)
		Text(_) => Err(Absent)
	}

hears : View(msg), Str -> Bool
hears = |node, event|
	match View.look(node) {
		Element({ on, .. }) => on.any(|listen| listen.event == event)
		Text(_) => Bool.False
	}

## The words an element says itself: a text's, an alert's, a field's, a tab's.
says : View(msg), Str -> Bool
says = |node, words|
	match View.look(node) {
		Text(text) => text == words
		Element({ tag, attrs, .. }) => {
			own =
				match tag {
					"ui-alert" => [Title, Message, Action, Cancel]
					"ui-text-area" => [Text]
					"ui-decimal-field" => [Number]
					"ui-tab" => [Title]
					"roc-swiftui-control(text-editor)" | "roc-swiftui-modifier(searchable)" => [Text]
					_ => []
				}
			# The generated controls' words are in attributes that say so (gen/EmitControls.roc).
			is_shown = !attrs.contains(("is-presented", "false")) and !["roc-swiftui-modifier(help)", "roc-swiftui-modifier(type-select-equivalent)", "roc-swiftui-modifier(accessibility-custom-content)", "roc-swiftui-modifier(accessibility-drag-point)", "roc-swiftui-modifier(accessibility-drop-point)"].contains(tag)
			own.any(|name| found(attrs, name) == Ok(words)) or is_shown and attrs.any(|(name, value)| name.starts_with("says-") and value == words)
		}
	}

## The one element shown that `which` picks.
one : List(Shown(msg)), (View(msg) -> Bool) -> Try(Shown(msg), Str)
one = |shown, which|
	match shown.keep_if(|{ node, .. }| which(node)) {
		[] => Err("it is not on the screen")
		[only] => Ok(only)
		_ => Err("there are several")
	}

## The control known as `id`, and which of `events` it hears.
hearing : List(Shown(msg)), Str, List(Str) -> Try({ path : List(U16), node : View(msg), event : Str }, Str)
hearing = |shown, id, events| {
	known = match shown.keep_if(|element| is_identified(element.node, id)) {
		[] => {
			only = one(shown, |element| value_of(element, TestId) == Ok(id))?
			[only].concat(modifying(only, shown))
		}
		# The view itself first, as a tap on the phone reaches the innermost that hears it.
		[only] => modified(only, shown).rev().concat(modifying(only, shown))
		_ => return Err("there are several")
	}
	for { path, node } in known {
		match events.find_first(|event| hears(node, event) and is_done(node, event)) {
			Ok(event) => return Ok({ path, node, event })
			Err(_) => {}
		}
	}
	Err("it is no such control")
}

## Whether a node is the `Modifiers.accessibility_identifier` that names a control `id`.
is_identified : View(msg), Str -> Bool
is_identified = |node, id|
	match View.look(node) {
		Element({ tag, attrs, .. }) => tag == "roc-swiftui-modifier(accessibility-identifier)" and attrs.contains(("identifier", id))
		Text(_) => Bool.False
	}

## A modifier, and what it is of, under any others that has: its first child, and its. Each may hear something.
modified : Shown(msg), List(Shown(msg)) -> List(Shown(msg))
modified = |{ path, node }, shown|
	match View.look(node) {
		Element({ tag, .. }) if tag.starts_with("roc-swiftui-modifier(") =>
			match shown.find_first(|other| other.path == path.append(0)) {
				Ok(child) => [{ path, node }].concat(modified(child, shown))
				Err(_) => [{ path, node }]
			}
		_ => [{ path, node }]
	}

## The modifiers about it, the nearest first.
modifying : Shown(msg), List(Shown(msg)) -> List(Shown(msg))
modifying = |{ path, .. }, shown|
	match path {
		[.. as above, 0] =>
			match shown.find_first(|other| other.path == above and is_modifier(other.node)) {
				Ok(found_above) => [found_above].concat(modifying(found_above, shown))
				Err(_) => []
			}
		_ => []
	}

is_modifier : View(msg) -> Bool
is_modifier = |node|
	match View.look(node) {
		Element({ tag, .. }) => tag.starts_with("roc-swiftui-modifier(")
		Text(_) => Bool.False
	}

## Whether `event` is of something a person does to the view itself: other modifiers hear it appear, or a form sent.
is_done : View(msg), Str -> Bool
is_done = |node, event|
	match View.look(node) {
		Element({ tag, .. }) => !["action", "perform"].contains(event) or !tag.starts_with("roc-swiftui-modifier(") or tag == "roc-swiftui-modifier(on-tap-gesture)"
		Text(_) => Bool.False
	}

## What a control shows for what it hears: a binding sends its new value under the old one's name.
word_held : View(msg), Str -> Str
word_held = |node, event|
	match View.look(node) {
		Element({ attrs, .. }) => attrs.find_first(|(name, _)| name == event).map_ok(|(_, value)| value) ?? ""
		Text(_) => ""
	}

## What a step came to: a look, or an event for an element.
Taken : [Saw, Did({ path : List(U16), event : Str, payload : Str })]

## What a step does on what is shown.
taken : UiTest.Step, List(Shown(msg)) -> Try(Taken, Str)
taken = |step, shown|
	match step {
		Tap(id) => {
			{ path, event, .. } = hearing(shown, id, ["action", "select", "perform"])?
			Ok(Did({ path, event, payload: "" }))
		}
		Type({ into, words }) => {
			{ path, node, event } = hearing(shown, into, ["text", "change"])?
			held = if (event == "text") word_held(node, event) else value_of(node, Number) ?? ""
			Ok(Did({ path, event, payload: "${held}${words}" }))
		}
		Turn({ toggle, to }) => {
			{ path, node, event } = hearing(shown, toggle, ["is-on", "is-expanded"])?
			payload = match to {
				On => "true"
				Off => "false"
			}
			if (word_held(node, event) == payload) Err("it is there already") else Ok(Did({ path, event, payload }))
		}
		Choose({ of, choice }) => {
			{ path, node, event } = hearing(shown, of, ["change", "selection"])?
			choices = (value_of(node, Choices) ?? "").drop_suffix("\n").split_on("\n")
			if (choices.contains(choice)) Ok(Did({ path, event, payload: choice })) else Err("it has no such choice")
		}
		TapAt(place) => touched_at(shown, "spot", place)
		HoldAt(place) => touched_at(shown, "held", place)
		OpenTab(title) => tab_titled(shown, title)
		Swipe({ card, to }) => {
			{ path, event, .. } = hearing(shown, card, [side_word(to)])?
			Ok(Did({ path, event, payload: "" }))
		}
		Answer(words) => {
			{ path, node } = one(shown, |element| hears(element, "confirm"))?
			if value_of(node, Action) == Ok(words) {
				Ok(Did({ path, event: "confirm", payload: "" }))
			} else if value_of(node, Cancel) == Ok(words) {
				Ok(Did({ path, event: "cancel", payload: "" }))
			} else {
				Err("the alert has no such button")
			}
		}
		See(words) => if (shown.any(|{ node, .. }| says(node, words))) Ok(Saw) else Err("nothing says it")
		Miss(words) => if (shown.any(|{ node, .. }| says(node, words))) Err("something says it") else Ok(Saw)
	}

## A place on a drawing, touched in the way its `event` hears.
touched_at : List(Shown(msg)), Str, { drawing : Str, across : Ui.Percent, down : Ui.Percent } -> Try(Taken, Str)
touched_at = |shown, heard, { drawing, across, down }| {
	{ path, node, event } = hearing(shown, drawing, [heard])?
	at = |percent, side| {
		units = I64.from_str(value_of(node, side) ?? "") ?? crash "a drawing without its size"
		(units * percent.to_u8().to_i64() // 100).to_str()
	}
	Ok(Did({ path, event, payload: "${at(across, Across)},${at(down, Down)}" }))
}

## The tab titled `title`, tapped: found through its bar, since only the chosen tab is on the screen.
tab_titled : List(Shown(msg)), Str -> Try(Taken, Str)
tab_titled = |shown, title| {
	tabs = shown.fold(
		[],
		|so_far, { path, node }| match View.look(node) {
			Element({ tag: "ui-tab-bar", kids, .. }) => so_far.concat(kids.map_with_index(|kid, index| { path: path.append(index.to_u16_wrap()), node: kid }))
			_ => so_far
		},
	)
	match tabs.find_first(|{ node, .. }| value_of(node, Title) == Ok(title)) {
		Ok({ path, .. }) => Ok(Did({ path, event: "select", payload: "" }))
		Err(_) => Err("there is no such tab")
	}
}

side_word : [Left, Right, Down] -> Str
side_word = |side|
	match side {
		Left => "left"
		Right => "right"
		Down => "down"
	}

## A step's word and what goes with it.
step_parts : UiTest.Step -> List(Str)
step_parts = |step|
	match step {
		Tap(id) => ["tap", id]
		Type({ into, words }) => ["type", into, words]
		Turn({ toggle, to: On }) => ["turn-on", toggle]
		Turn({ toggle, to: Off }) => ["turn-off", toggle]
		Choose({ of, choice }) => ["choose", of, choice]
		TapAt({ drawing, across, down }) => ["tap-at", drawing, across.to_u8().to_str(), down.to_u8().to_str()]
		HoldAt({ drawing, across, down }) => ["hold-at", drawing, across.to_u8().to_str(), down.to_u8().to_str()]
		OpenTab(title) => ["open-tab", title]
		Swipe({ card, to }) => ["swipe-${side_word(to)}", card]
		Answer(words) => ["answer", words]
		See(words) => ["see", words]
		Miss(words) => ["miss", words]
	}

step_words : UiTest.Step -> Str
step_words = |step| Str.join_with(step_parts(step), " ")

step_sent : UiTest.Step -> Str
step_sent = |step| Str.join_with(step_parts(step), "\u(1f)")

# ── Tests ─────────────────────────────────────────────────────────────────────────────────────

## A page of two tabs; the first holds a note, a toggle and a button that asks.
Held : { tab : Str, note : Str, on : Bool, asking : Bool, gone : Str }

Heard : [Chose(Str), Noted(Str), Turned(Bool), Ask, Yes, No, Went(Str)]

page : Held -> View(Heard)
page = |held|
	Draw.tab_bar(
		{ tint: Label, background: Clear },
		{
			selected: held.tab,
			above: Draw.text("Gone ${held.gone}", {}),
			tabs: [
				{
					props: { title: "One", symbol: "1.circle" },
					select: Chose("One"),
					page: [
						Draw.text_area(held.note, { test_id: TestId("note") }, |note| Noted(note)),
						Draw.toggle("On", held.on, { test_id: TestId("on") }, |on| Turned(on)),
						Draw.button("Ask", { test_id: TestId("ask") }, Ask),
					].concat(if (held.asking) [Draw.alert({ title: "Sure?", message: "Think.", action: "Yes", cancel: "No" }, { confirm: Yes, cancel: No })] else []),
				},
				{
					props: { title: "Two", symbol: "2.circle" },
					select: Chose("Two"),
					page: [Draw.swipe({ left: "Skip", right: "Keep", test_id: TestId("card") }, { left: Went("left"), right: Went("right") }, Draw.text("Ada", {}))],
				},
			],
		},
	)

hear : Held, Heard -> Held
hear = |held, msg|
	match msg {
		Chose(tab) => { ..held, tab }
		Noted(note) => { ..held, note }
		Turned(on) => { ..held, on }
		Ask => { ..held, asking: Bool.True }
		Yes => { ..held, asking: Bool.False, note: "" }
		No => { ..held, asking: Bool.False }
		Went(gone) => { ..held, gone }
	}

at_first : Held
at_first = { tab: "One", note: "", on: Bool.False, asking: Bool.False, gone: "" }

tried : List(UiTest.Step) -> Try(Held, Str)
tried = |steps| UiTest.run({ name: "t", steps }, { model: at_first, view: page, hear })

expect tried([Type({ into: "note", words: "a" }), Type({ into: "note", words: "b" }), See("ab"), Turn({ toggle: "on", to: On })]) == Ok({ ..at_first, note: "ab", on: Bool.True })
expect tried([Type({ into: "note", words: "a" }), Tap("ask"), See("Sure?"), Answer("No"), Miss("Sure?"), See("a"), Tap("ask"), Answer("Yes"), Miss("a")]) == Ok(at_first)
# Only the chosen tab's page is on the screen.
expect tried([Miss("Ada"), OpenTab("Two"), See("Ada"), Miss("Ask"), Swipe({ card: "card", to: Right }), See("Gone right")]) == Ok({ ..at_first, tab: "Two", gone: "right" })
# A step that cannot be taken says which, and why.
expect tried([Tap("card")]) == Err("t: tap card: it is not on the screen")
expect tried([Tap("note")]) == Err("t: tap note: it is no such control")
expect tried([See("Ada")]) == Err("t: see Ada: nothing says it")
expect tried([Miss("Ask")]) == Err("t: miss Ask: something says it")
expect tried([Turn({ toggle: "on", to: Off })]) == Err("t: turn-off on: it is there already")
expect tried([OpenTab("Three")]) == Err("t: open-tab Three: there is no such tab")
expect tried([Answer("Yes")]) == Err("t: answer Yes: it is not on the screen")
# An answer comes only when a step says so, and a step that fails between says which.
expect {
	slowly = |steps| UiTest.run_slowly({ name: "t", steps }, { model: at_first, view: page, hear, arrive: |held, _| if (held.note == "") Err("none is out") else Ok({ ..held, note: "come" }) })
	slowly([Do([Type({ into: "note", words: "a" }), See("a")]), Arrive(Last), Do([See("come")])]) == Ok({ ..at_first, note: "come" })
		and slowly([Arrive(First)]) == Err("t: arrive first: none is out")
		and slowly([Do([See("Ada")])]) == Err("t: see Ada: nothing says it")
}
expect UiTest.sent([{ name: "a", steps: [Tap("b"), See("c")] }, { name: "d", steps: [] }]) == "a\u(1e)tap\u(1f)b\u(1e)see\u(1f)c\u(1d)d"

# The generated controls: their words are seen, and one is known by the identifier it has, under what else modifies it.
kettle : { open : Bool, drink : Str, secret : Str } -> View([Opened(Bool), Drank(Str), Told(Str)])
kettle = |{ open, drink, secret }|
	Controls.group([
		Modifiers.accessibility_identifier(Modifiers.blur(Controls.picker("Drink", drink, { choices: ["Tea", "Water"] }, |to| Drank(to)), { radius: 1 }), "drink", {}),
		Modifiers.accessibility_identifier(Controls.disclosure_group("More", open, |to| Opened(to), []), "more", {}),
		Modifiers.accessibility_identifier(Controls.secure_field("Secret", secret, {}, |to| Told(to)), "secret", {}),
	])

brewed : List(UiTest.Step) -> Try({ open : Bool, drink : Str, secret : Str }, Str)
brewed = |steps|
	UiTest.run(
		{ name: "t", steps },
		{
			model: { open: Bool.False, drink: "Tea", secret: "" },
			view: kettle,
			hear: |held, msg|
				match msg {
					Opened(open) => { ..held, open }
					Drank(drink) => { ..held, drink }
					Told(secret) => { ..held, secret }
				},
		},
	)

expect brewed([See("Drink"), Miss("Overdue"), Choose({ of: "drink", choice: "Water" }), Turn({ toggle: "more", to: On }), Type({ into: "secret", words: "a" }), Type({ into: "secret", words: "b" })]) == Ok({ open: Bool.True, drink: "Water", secret: "ab" })
# A tap is on the view, not on what else hears of it, and reaches the modifiers around it; what a menu holds is not open.
marked : Bool -> View([Opened, Came])
marked = |_|
	Controls.group([
		Modifiers.accessibility_identifier(Modifiers.on_appear(Draw.button("Go", {}, Opened), Came), "go", {}),
		Modifiers.on_tap_gesture(Modifiers.accessibility_identifier(Draw.text("Under", {}), "under", {}), {}, Opened),
		Modifiers.help(Modifiers.context_menu(Draw.text("Held", {}), [Draw.button("Copy", {}, Came)]), "Helps"),
		Controls.text_editor("typed", |_| Came),
	])

marks : List(UiTest.Step) -> Try(Bool, Str)
marks = |steps| UiTest.run({ name: "t", steps }, { model: Bool.False, view: marked, hear: |_, msg| msg == Opened })

expect marks([Tap("go")]) == Ok(Bool.True)
expect marks([Tap("under")]) == Ok(Bool.True)
expect marks([See("Held"), Miss("Copy"), Miss("Helps"), See("typed")]) == Ok(Bool.False)

# What a closed group or popover holds is not on the screen, nor is the popover's title; what a modifier hears is done to it.
over : Bool -> View([Opened, Searched(Str)])
over = |open|
	Controls.group([
		Controls.disclosure_group("More", open, |_| Opened, [Draw.text("Inside", {})]),
		Modifiers.alert(Draw.text("Under", {}), "Sure?", open, |_| Opened, [Draw.text("Really", {})]),
		Modifiers.accessibility_identifier(Modifiers.on_tap_gesture(Draw.text("Open", {}), {}, Opened), "open", {}),
		Modifiers.accessibility_identifier(Modifiers.searchable(Draw.text("List", {}), "a", {}, |words| Searched(words)), "search", {}),
	])

opened : List(UiTest.Step) -> Try(Bool, Str)
opened = |steps| UiTest.run(
	{ name: "t", steps },
	{
		model: Bool.False,
		view: over,
		hear: |held, msg| match msg {
			Opened => Bool.True
			Searched(words) => if (words == "ab") Bool.True else held
		},
	},
)

expect opened([See("More"), See("Under"), Miss("Inside"), Miss("Sure?"), Miss("Really"), Tap("open"), See("Inside"), See("Sure?"), See("Really")]) == Ok(Bool.True)
expect opened([Type({ into: "search", words: "b" }), See("Inside")]) == Ok(Bool.True)
expect brewed([Miss("Drink")]) == Err("t: miss Drink: something says it")
expect brewed([Choose({ of: "drink", choice: "Milk" })]) == Err("t: choose drink Milk: it has no such choice")
