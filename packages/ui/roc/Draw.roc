## Ui's elements as views: each of Ui's native elements (`Ui`), its looks as the attributes the host
## reads (`Ui.*_attrs`), on the generic `View` (`packages/view`). A page builds its view from
## these; `View` itself knows no element and no look. Each element has its builder here, and
## its tag is spelled in one place, its builder's or, for an element generated from SwiftUI's
## interface (an hstack, a button), Elements.roc's; every look is a typed field, so a page built with them
## writes no tag and no raw word. Roc has no package-private, so `View.element`, `View.hearing` and
## `View`'s variants stay public for this module: keeping an app to `Draw` is the app's own
## check (this repository's is scripts/draw-only.sh).

import view.View
import Elements
import Ui

Draw := [].{

	## `drawn(data)`, drawn again only once `data` has moved: `Draw.lazy(task_list, model.tasks)`. For a costly
	## part beside something that changes often. `data` is what the model holds, not a value made in `view`,
	## and `drawn` a named function (`View.lazy` says why).
	lazy : (data -> View(msg)), data -> View(msg)
	lazy = |drawn, data| View.lazy(drawn, data)

	## A SwiftUI view of the app's own, which its Swift draws (the host's `Natives`), known by
	## `props.name` and told `props.words`. It says nothing back: what it finds out may come through
	## a service of the app's own (`Subscription.listen`).
	native : Ui.NativeProps -> View(msg)
	native = |props| element("ui-native", Ui.native_attrs(props), [])

	## As `native`, but it may say things: `made` makes a message of each.
	native_heard : Ui.NativeProps, (Str -> msg) -> View(msg)
	native_heard = |props, made| hearing("ui-native", Ui.native_attrs(props), [View.typed("said", made)], [])

	## `shapes`, each over the ones before, on a plan `props.across` by `props.down` units of the app's
	## own (metres, centimetres), its top left corner 0, 0. It is as large as fits the room it is
	## offered in the plan's proportions, and what lies outside the plan is cut off.
	drawing : Ui.DrawingProps, List(Ui.Shape) -> View(msg)
	drawing = |props, shapes| element("ui-drawing", Ui.drawing_attrs(props), shapes.map(shape))

	## As `drawing`, but a tap sends the message `made` makes of where on the plan it fell.
	drawing_tapped : Ui.DrawingProps, List(Ui.Shape), (Ui.Spot -> msg) -> View(msg)
	drawing_tapped = |props, shapes, made| Draw.drawing_touched(props, shapes, { tap: Heard(made), hold: Ignored })

	## As `drawing`, but each touch in `touched` that is `Heard` sends the message made of where on the plan it
	## was: a tap, or a finger held still, which is no tap as well. One `Ignored` is left to what is around the plan.
	drawing_touched : Ui.DrawingProps, List(Ui.Shape), { tap : [Heard(Ui.Spot -> msg), Ignored], hold : [Heard(Ui.Spot -> msg), Ignored] } -> View(msg)
	drawing_touched = |props, shapes, { tap, hold }| {
		listening = |event, touch|
			match touch {
				Heard(made) => [View.typed(event, |sent| made(Ui.spot_from_sent(sent)))]
				Ignored => []
			}
		hearing("ui-drawing", Ui.drawing_attrs(props), listening("spot", tap).concat(listening("held", hold)), shapes.map(shape))
	}

	## Where another slot's page is drawn (the root's tabs hold one each), by the slot's name
	## (the app's own, spelled as its host reads it): the host puts that slot's view in it, and
	## draws it in its place. The view holding it never sees inside it.
	slot : Str -> View(msg)
	slot = |name| element("ui-view-slot", [(Slot, name)], [])

	## What `vstack` takes (generated: Elements.roc).
	VStackProps : Elements.VStackProps

	## Children one above the other, laid out by `props`.
	vstack : Draw.VStackProps, List(View(msg)) -> View(msg)
	vstack = |props, kids| Elements.vstack(props, kids)

	## What `hstack` takes (generated: Elements.roc).
	HStackProps : Elements.HStackProps

	## Children side by side, laid out by `props`.
	hstack : Draw.HStackProps, List(View(msg)) -> View(msg)
	hstack = |props, kids| Elements.hstack(props, kids)

	## `content` in a box: its fill, border, corners, padding and frame.
	box : Ui.BoxProps, View(msg) -> View(msg)
	box = |props, content| element("ui-box", Ui.box_attrs(props), [content])

	## `front` over `behind`, which reaches the edges of the screen, under the safe areas: controls over a
	## camera's picture, say. The two take all the room they are offered.
	layered : { behind : View(msg), front : View(msg) } -> View(msg)
	layered = |{ behind, front }| element("ui-layered", [], [behind, front])

	## What `scroll` takes (generated: Elements.roc).
	ScrollProps : Elements.ScrollProps

	## `content` in a vertical scroll.
	scroll : Draw.ScrollProps, View(msg) -> View(msg)
	scroll = |props, content| Elements.scroll(props, [content])

	## `words`, in the text's look.
	text : Str, Ui.TextProps -> View(msg)
	text = |words, props| element("ui-text", Ui.text_attrs(props), [Text(words)])

	## A text whose letters stand `kerning` further apart than the font sets them.
	tracked : Str, Ui.Kerning, Ui.TextProps -> View(msg)
	tracked = |words, kerning, props| element("ui-text", Ui.tracked_attrs(kerning, props), [Text(words)])

	## The day `seconds` falls on, as the phone words it.
	day : I64, Ui.TextProps -> View(msg)
	day = |seconds, props| element("ui-day", Ui.day_attrs(seconds, props), [])

	## `lead`, then the day `seconds` falls on, as the phone words it.
	day_after : Str, I64, Ui.TextProps -> View(msg)
	day_after = |lead, seconds, props| element("ui-day", Ui.day_after_attrs(lead, seconds, props), [])

	## A chart of `plots`, each a line or dots, in order: a chart holds nothing else.
	chart : Ui.ChartProps, List(Ui.ChartPlot) -> View(msg)
	chart = |props, plots| element("ui-chart", Ui.chart_attrs(props), plots.map(plot))

	## A clock the host keeps going each second, with no turn of Roc's: the time since
	## `Since`, or left until `Until`, worded by the app's `ClockWords.of`.
	clock : Ui.Clock, Ui.TextProps -> View(msg)
	clock = |counting, props| element("ui-clock", Ui.clock_attrs(counting, props), [])

	## `content` until the second `seconds` (Unix), then nothing, with no turn of Roc's.
	until : I64, View(msg) -> View(msg)
	until = |seconds, content| element("ui-until", Ui.until_attrs(seconds), [content])

	## `content`, known to the app's effects as `name` (`Effect.focus`, `Effect.scroll_to`). To focus a
	## field, name the field alone.
	named : Str, View(msg) -> View(msg)
	named = |name, content| element("ui-named", [(Name, name)], [content])

	## What `symbol` takes (generated: Elements.roc).
	SymbolProps : Elements.SymbolProps

	## The SF Symbol `system_name`, as a glyph in a text style's size. VoiceOver does not read it.
	symbol : Str, Draw.SymbolProps -> View(msg)
	symbol = |system_name, props| Elements.symbol(system_name, props)

	## Empty room, taking what its stack has left.
	spacer : () -> View(msg)
	spacer = || Elements.spacer({})

	## What `button` takes (generated: Elements.roc).
	ButtonProps : Elements.ButtonProps

	## A button titled `title`: a tap sends `msg`.
	button : Str, Draw.ButtonProps, msg -> View(msg)
	button = |title, props, msg| Elements.button(title, props, msg)

	## A button whose tap does nothing (a greyed pill: its props say `enabled: Bool.False`).
	button_inert : Str, Draw.ButtonProps -> View(msg)
	button_inert = |title, props| Elements.button_inert(title, props)

	## `kids` side by side, the whole row one control: a tap sends `msg`.
	row : Ui.RowProps, msg, List(View(msg)) -> View(msg)
	row = |props, msg, kids| hearing("ui-row", Ui.row_attrs(props), [View.tap("select", msg)], kids)

	## What `text_area` takes (generated: Elements.roc).
	TextAreaProps : Elements.TextAreaProps

	## A text area showing `value`: each edit sends the message `made` makes of the text.
	text_area : Str, Draw.TextAreaProps, (Str -> msg) -> View(msg)
	text_area = |value, props, made| Elements.text_area(value, props, made)

	## What `toggle` takes (generated: Elements.roc).
	ToggleProps : Elements.ToggleProps

	## A switch titled `title`, on when `is_on`: a flip sends the message `made` makes of the
	## new state.
	toggle : Str, Bool, Draw.ToggleProps, (Bool -> msg) -> View(msg)
	toggle = |title, is_on, props, made| Elements.toggle(title, is_on, props, made)

	## A field for a number in `range`, showing `value`. The range goes with it, and the host
	## sends only a number the range holds (or no text), so what it sends is read here against
	## the same range: `made` hears the field's number, never its text.
	decimal_field : Ui.FieldRange(unit), Ui.Decimal(unit), Ui.DecimalFieldProps, (Ui.Decimal(unit) -> msg) -> View(msg)
	decimal_field = |range, value, props, made| hearing("ui-decimal-field", Ui.decimal_field_attrs(range, value, props), [View.typed("change", |sent| made(Ui.decimal_from_sent(range, sent)))], [])

	## One choice of `props.choices`, `selected` chosen: a new choice sends the message `made`
	## makes of its title.
	segmented : Str, Ui.SegmentedProps, (Str -> msg) -> View(msg)
	segmented = |selected, props, made| hearing("ui-segmented", Ui.segmented_attrs(selected, props), [View.typed("change", made)], [])

	## A tab bar: `above` stands over every tab, then `tabs`, the one titled `selected` showing.
	## A tab bar holds nothing else.
	tab_bar : Ui.TabBarProps, { selected : Str, above : View(msg), tabs : List(Draw.Tab(msg)) } -> View(msg)
	tab_bar = |props, { selected, above, tabs }| element("ui-tab-bar", Ui.tab_bar_attrs(selected, props), [above].concat(tabs.map(tab)))

	## A tab of a tab bar: its title and symbol, what it hears when the person chooses it, and
	## what it shows.
	Tab(msg) : { props : Ui.TabProps, select : msg, page : List(View(msg)) }

	## A stack of pages: `root`, then `pushed` over it in order; `back` when the person goes back.
	navigation : { back : msg, root : View(msg), pushed : List(View(msg)) } -> View(msg)
	navigation = |{ back, root, pushed }| hearing("ui-navigation", [], [View.tap("back", back)], [root].concat(pushed))

	## The end of a list shown a page at a time: it says `shown` when it is scrolled into view.
	more : msg -> View(msg)
	more = |shown| hearing("ui-more", [], [View.tap("shown", shown)], [])

	## A scroll of `count` rows, however many, of which only those about the screen are built: `drawn`
	## draws the row at an index. Keep the rows built in the model, from `Ui.first_rows`; as the person
	## scrolls, `made` makes the message that brings the next ones. All rows have the first one's
	## height. A row not built cannot be scrolled to by name.
	long_list : { count : U64, built : Ui.Rows }, (Ui.Rows -> msg), (U64 -> View(msg)) -> View(msg)
	long_list = |{ count, built }, made, drawn| {
		{ from, to } = Ui.rows_in(built, count)
		rows = List.repeat({}, to - from).map_with_index(|_, index| from + index)
		hearing("ui-long-list", Ui.long_list_attrs({ count, built }), [View.typed("rows", |sent| made(Ui.rows_from_sent(sent)))], View.keyed(rows, U64.to_str, drawn))
	}

	## A card the person swipes away to one side, `left` or `right`, which each send their message.
	## The host moves it with the finger; Roc hears only a swipe, far or fast enough, once it is
	## let go, and draws what stands there next. VoiceOver offers each side as an action, by its
	## name in `props`. A drag up or down scrolls what the card is in, unless `down` is a side too:
	## then a drag down takes the card with it, unless a scroll it is in or holds was not at its top
	## when the finger came down.
	swipe : Ui.SwipeProps, Draw.Swiped(msg), View(msg) -> View(msg)
	swipe = |props, on, content| {
		(attrs, down) =
			match on.down {
				Scrolls => ([], [])
				Leaves({ name, says }) => ([(Down, name)], [View.tap("down", says)])
			}
		hearing("ui-swipe", Ui.swipe_attrs(props).concat(attrs), [View.tap("left", on.left), View.tap("right", on.right)].concat(down), [content])
	}

	## What a swiped card says, by the side it leaves to. `down` is a side only when it `Leaves`,
	## with its name for VoiceOver.
	Swiped(msg) := { left : msg, right : msg, down : [Scrolls, Leaves({ name : Str, says : msg })] ?? Scrolls }

	## A page slid up over the others, holding `content`: `dismiss` when the person swipes it away.
	sheet : Ui.SheetProps, msg, View(msg) -> View(msg)
	sheet = |props, dismiss, content| hearing("ui-sheet", Ui.sheet_attrs(props), [View.tap("dismiss", dismiss)], [content])

	## A question asked before something that cannot be undone, as the phone's alert: `confirm`
	## when the person takes its action, `cancel` when not.
	alert : Ui.AlertProps, { confirm : msg, cancel : msg } -> View(msg)
	alert = |props, on| hearing("ui-alert", Ui.alert_attrs(props), [View.tap("confirm", on.confirm), View.tap("cancel", on.cancel)], [])
}

## A chart's plot.
plot : Ui.ChartPlot -> View(msg)
plot = |which|
	match which {
		Line(points, props) => element("ui-chart-line", Ui.chart_line_attrs(points, props), [])
		Dots(points, props) => element("ui-chart-dots", Ui.chart_dots_attrs(points, props), [])
	}

## A drawing's shape.
shape : Ui.Shape -> View(msg)
shape = |which|
	match which {
		Area(_) => element("ui-shape-area", Ui.shape_attrs(which), [])
		Path(_) => element("ui-shape-path", Ui.shape_attrs(which), [])
		Squares(_) => element("ui-shape-squares", Ui.shape_attrs(which), [])
		Dots(_) => element("ui-shape-dots", Ui.shape_attrs(which), [])
		Words(words, _) => element("ui-shape-words", Ui.shape_attrs(which), [Text(words)])
	}

## A tab bar's tab.
tab : Draw.Tab(msg) -> View(msg)
tab = |{ props, select, page }| hearing("ui-tab", Ui.tab_attrs(props), [View.tap("select", select)], page)

## An element with no key that hears nothing, its attributes `Ui.Attr`s. Private, so each tag
## is spelled once, by its builder.
element : Str, List(Ui.Attr), List(View(msg)) -> View(msg)
element = |tag, attrs, kids| View.element(tag, Ui.view_attrs(attrs), kids)

## An element with no key that hears `on`, its attributes `Ui.Attr`s.
hearing : Str, List(Ui.Attr), List(View.Listen(msg)), List(View(msg)) -> View(msg)
hearing = |tag, attrs, on, kids| View.hearing(tag, Ui.view_attrs(attrs), on, kids)

# An hstack's words, as the host reads them: its defaults, and a stack at the phone's own
# spacing (none sent), aligned on its first lines' baselines.
expect Elements.hstack_attrs({}) == [(Spacing, "8"), (Padding, "0 0 0 0"), (Alignment, "center"), (Distribution, "gravity"), (Width, "auto"), (Height, "auto"), (Squeeze, "standard")]
expect Elements.hstack_attrs({ spacing: Default, alignment: FirstTextBaseline, padding: All(4), distribution: FillEqually, width: Fill }) == [(Padding, "4 4 4 4"), (Alignment, "first-text-baseline"), (Distribution, "fill-equally"), (Width, "fill"), (Height, "auto"), (Squeeze, "standard")]

# A button's words, as the host reads them: its size, icon and title display are its bezel's,
# and its role, sent only when it has one, comes first.
expect Elements.button_attrs({ bezel: Pill({ fill: Label, ink: Clear, size: Large(Symbol("plus")) }) }).take_first(4) == [(Enabled, "true"), (Size, "large"), (Icon, "symbol:plus"), (TitleDisplay, "visible")]

expect Elements.button_attrs({ bezel: Pill({ fill: Label, ink: Clear, size: Regular }) }).take_first(4) == [(Enabled, "true"), (Size, "regular"), (Icon, "none"), (TitleDisplay, "visible")]

expect Elements.button_attrs({ bezel: CapsuleIcon({ fill: Label, ink: Clear, symbol: "minus" }) }).take_first(4) == [(Enabled, "true"), (Size, "regular"), (Icon, "symbol:minus"), (TitleDisplay, "hidden")]

expect Elements.button_attrs({}).take_first(5) == [(Enabled, "true"), (Size, "regular"), (Icon, "none"), (TitleDisplay, "visible"), (Bezel, "borderless")]

expect Elements.button_attrs({ role: Destructive }).take_first(2) == [(Role, "destructive"), (Enabled, "true")]

# Every word a button sends, in today's order: its role, enabled, its bezel's, its test id, its
# frame.
expect Elements.button_attrs({ role: Destructive, test_id: TestId("save") }) == [(Role, "destructive"), (Enabled, "true"), (Size, "regular"), (Icon, "none"), (TitleDisplay, "visible"), (Bezel, "borderless"), (TestId, "save"), (Width, "auto"), (Height, "auto"), (Squeeze, "standard")]

# A symbol's props send its style, weight and colour; its builder sends its name first, as
# SwiftUI's `systemName` (`system-name`).
expect Elements.symbol_attrs({ style: Title2, weight: Bold, color: Clear }) == [(TextStyle, "title2"), (Weight, "bold"), (Color, "clear")]

# A toggle's props send only its test id; its state is sent by the builder, as `is-on`.
expect Elements.toggle_attrs({}) == []
expect Elements.toggle_attrs({ test_id: TestId("rest") }) == [(TestId, "rest")]

# A scroll's words, as the host reads them: the opening height it draws nothing with, always 240,
# then its spacing and padding.
expect Elements.scroll_attrs({}).take_first(3) == [(OpeningHeight, "240"), (Spacing, "8"), (Padding, "0 0 0 0")]
