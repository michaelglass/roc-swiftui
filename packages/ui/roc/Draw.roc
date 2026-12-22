## Ui's elements as trees: each of Ui's native elements (`Ui`), its looks as the attributes the host
## reads (`Ui.*_attrs`), on the generic `Tree` (`packages/tree`). A page builds its tree from
## these; `Tree` itself knows no element and no look. Each element has its builder here, and
## its tag is spelled in one place, its builder's or, for an element generated from SwiftUI's
## interface (an hstack, a button), Elements.roc's; every look is a typed field, so a page built with them
## writes no tag and no raw word. Roc has no package-private, so `Tree.element`, `Tree.hearing` and
## `Tree.Node`'s variants stay public for this module: keeping an app to `Draw` is the app's own
## check (this repository's is scripts/draw-only.sh).

import tree.Tree
import Elements
import Ui

Draw := [].{

	## Where another slot's page is drawn (the root's tabs hold one each), by the slot's name
	## (the app's own, spelled as its host reads it): the host puts that slot's tree in it, and
	## draws it in its place. The tree holding it never sees inside it.
	slot : Str -> Tree.Node(msg)
	slot = |name| element("ui-tree-slot", [(Slot, name)], [])

	## Children one above the other, laid out by `props`.
	vstack : Elements.VStackProps, List(Tree.Node(msg)) -> Tree.Node(msg)
	vstack = |props, kids| Elements.vstack(props, kids)

	## Children side by side, laid out by `props`.
	hstack : Elements.HStackProps, List(Tree.Node(msg)) -> Tree.Node(msg)
	hstack = |props, kids| Elements.hstack(props, kids)

	## `content` in a box: its fill, border, corners, padding and frame.
	box : Ui.BoxProps, Tree.Node(msg) -> Tree.Node(msg)
	box = |props, content| element("ui-box", Ui.box_attrs(props), [content])

	## `content` in a vertical scroll.
	scroll : Elements.ScrollProps, Tree.Node(msg) -> Tree.Node(msg)
	scroll = |props, content| Elements.scroll(props, [content])

	## `words`, in the text's look.
	text : Str, Ui.TextProps -> Tree.Node(msg)
	text = |words, props| element("ui-text", Ui.text_attrs(props), [Text(words)])

	## A text whose letters stand `kerning` further apart than the font sets them.
	tracked : Str, Ui.Kerning, Ui.TextProps -> Tree.Node(msg)
	tracked = |words, kerning, props| element("ui-text", Ui.tracked_attrs(kerning, props), [Text(words)])

	## The day `seconds` falls on, as the phone words it.
	day : I64, Ui.TextProps -> Tree.Node(msg)
	day = |seconds, props| element("ui-day", Ui.day_attrs(seconds, props), [])

	## `lead`, then the day `seconds` falls on, as the phone words it.
	day_after : Str, I64, Ui.TextProps -> Tree.Node(msg)
	day_after = |lead, seconds, props| element("ui-day", Ui.day_after_attrs(lead, seconds, props), [])

	## A chart of `plots`, each a line or dots, in order: a chart holds nothing else.
	chart : Ui.ChartProps, List(Ui.ChartPlot) -> Tree.Node(msg)
	chart = |props, plots| element("ui-chart", Ui.chart_attrs(props), plots.map(plot))

	## A clock the host keeps going each second, with no turn of Roc's: the time since
	## `Since`, or left until `Until`, worded by the app's `ClockWords.of`.
	clock : Ui.Clock, Ui.TextProps -> Tree.Node(msg)
	clock = |counting, props| element("ui-clock", Ui.clock_attrs(counting, props), [])

	## `content` until the second `seconds` (Unix), then nothing, with no turn of Roc's.
	until : I64, Tree.Node(msg) -> Tree.Node(msg)
	until = |seconds, content| element("ui-until", Ui.until_attrs(seconds), [content])

	## The SF Symbol `system_name`, as a glyph in a text style's size. VoiceOver does not read it.
	symbol : Str, Elements.SymbolProps -> Tree.Node(msg)
	symbol = |system_name, props| Elements.symbol(system_name, props)

	## Empty room, taking what its stack has left.
	spacer : () -> Tree.Node(msg)
	spacer = || Elements.spacer({})

	## A button titled `title`: a tap sends `msg`.
	button : Str, Elements.ButtonProps, msg -> Tree.Node(msg)
	button = |title, props, msg| Elements.button(title, props, msg)

	## A button whose tap does nothing (a greyed pill: its props say `enabled: Bool.False`).
	button_inert : Str, Elements.ButtonProps -> Tree.Node(msg)
	button_inert = |title, props| Elements.button_inert(title, props)

	## `kids` side by side, the whole row one control: a tap sends `msg`.
	row : Ui.RowProps, msg, List(Tree.Node(msg)) -> Tree.Node(msg)
	row = |props, msg, kids| hearing("ui-row", Ui.row_attrs(props), [Tree.tap("select", msg)], kids)

	## A text area showing `value`: each edit sends the message `made` makes of the text.
	text_area : Str, Elements.TextAreaProps, (Str -> msg) -> Tree.Node(msg)
	text_area = |value, props, made| Elements.text_area(value, props, made)

	## A switch titled `title`, on when `is_on`: a flip sends the message `made` makes of the
	## new state.
	toggle : Str, Bool, Elements.ToggleProps, (Bool -> msg) -> Tree.Node(msg)
	toggle = |title, is_on, props, made| Elements.toggle(title, is_on, props, made)

	## A field for a number in `range`, showing `value`. The range goes with it, and the host
	## sends only a number the range holds (or no text), so what it sends is read here against
	## the same range: `made` hears the field's number, never its text.
	decimal_field : Ui.FieldRange(unit), Ui.Decimal(unit), Ui.DecimalFieldProps, (Ui.Decimal(unit) -> msg) -> Tree.Node(msg)
	decimal_field = |range, value, props, made| hearing("ui-decimal-field", Ui.decimal_field_attrs(range, value, props), [Tree.typed("change", |sent| made(Ui.decimal_from_sent(range, sent)))], [])

	## One choice of `props.choices`, `selected` chosen: a new choice sends the message `made`
	## makes of its title.
	segmented : Str, Ui.SegmentedProps, (Str -> msg) -> Tree.Node(msg)
	segmented = |selected, props, made| hearing("ui-segmented", Ui.segmented_attrs(selected, props), [Tree.typed("change", made)], [])

	## A tab bar: `above` stands over every tab, then `tabs`, the one titled `selected` showing.
	## A tab bar holds nothing else.
	tab_bar : Ui.TabBarProps, { selected : Str, above : Tree.Node(msg), tabs : List(Draw.Tab(msg)) } -> Tree.Node(msg)
	tab_bar = |props, { selected, above, tabs }| element("ui-tab-bar", Ui.tab_bar_attrs(selected, props), [above].concat(tabs.map(tab)))

	## A tab of a tab bar: its title and symbol, what it hears when the person chooses it, and
	## what it shows.
	Tab(msg) : { props : Ui.TabProps, select : msg, page : List(Tree.Node(msg)) }

	## A stack of pages: `root`, then `pushed` over it in order; `back` when the person goes back.
	navigation : { back : msg, root : Tree.Node(msg), pushed : List(Tree.Node(msg)) } -> Tree.Node(msg)
	navigation = |{ back, root, pushed }| hearing("ui-navigation", [], [Tree.tap("back", back)], [root].concat(pushed))

	## The end of a list shown a page at a time: it says `shown` when it is scrolled into view.
	more : msg -> Tree.Node(msg)
	more = |shown| hearing("ui-more", [], [Tree.tap("shown", shown)], [])

	## A card the person swipes away to one side, `left` or `right`, which each send their message.
	## The host moves it with the finger; Roc hears only a swipe, far or fast enough, once it is
	## let go, and draws what stands there next. VoiceOver offers each side as an action, by its
	## name in `props`. A drag up or down scrolls what the card is in, unless `down` is a side too:
	## then a drag down takes the card with it, unless a scroll it is in or holds was not at its top
	## when the finger came down.
	swipe : Ui.SwipeProps, Draw.Swiped(msg), Tree.Node(msg) -> Tree.Node(msg)
	swipe = |props, on, content| {
		(attrs, down) =
			match on.down {
				Scrolls => ([], [])
				Leaves({ name, says }) => ([(Down, name)], [Tree.tap("down", says)])
			}
		hearing("ui-swipe", Ui.swipe_attrs(props).concat(attrs), [Tree.tap("left", on.left), Tree.tap("right", on.right)].concat(down), [content])
	}

	## What a swiped card says, by the side it leaves to. `down` is a side only when it `Leaves`,
	## with its name for VoiceOver.
	Swiped(msg) := { left : msg, right : msg, down : [Scrolls, Leaves({ name : Str, says : msg })] ?? Scrolls }

	## A page slid up over the others, holding `content`: `dismiss` when the person swipes it away.
	sheet : Ui.SheetProps, msg, Tree.Node(msg) -> Tree.Node(msg)
	sheet = |props, dismiss, content| hearing("ui-sheet", Ui.sheet_attrs(props), [Tree.tap("dismiss", dismiss)], [content])

	## A question asked before something that cannot be undone, as the phone's alert: `confirm`
	## when the person takes its action, `cancel` when not.
	alert : Ui.AlertProps, { confirm : msg, cancel : msg } -> Tree.Node(msg)
	alert = |props, on| hearing("ui-alert", Ui.alert_attrs(props), [Tree.tap("confirm", on.confirm), Tree.tap("cancel", on.cancel)], [])
}

## A chart's plot.
plot : Ui.ChartPlot -> Tree.Node(msg)
plot = |which|
	match which {
		Line(points, props) => element("ui-chart-line", Ui.chart_line_attrs(points, props), [])
		Dots(points, props) => element("ui-chart-dots", Ui.chart_dots_attrs(points, props), [])
	}

## A tab bar's tab.
tab : Draw.Tab(msg) -> Tree.Node(msg)
tab = |{ props, select, page }| hearing("ui-tab", Ui.tab_attrs(props), [Tree.tap("select", select)], page)

## An element with no key that hears nothing, its attributes `Ui.Attr`s. Private, so each tag
## is spelled once, by its builder.
element : Str, List(Ui.Attr), List(Tree.Node(msg)) -> Tree.Node(msg)
element = |tag, attrs, kids| Tree.element(tag, Ui.tree_attrs(attrs), kids)

## An element with no key that hears `on`, its attributes `Ui.Attr`s.
hearing : Str, List(Ui.Attr), List(Tree.Listen(msg)), List(Tree.Node(msg)) -> Tree.Node(msg)
hearing = |tag, attrs, on, kids| Tree.hearing(tag, Ui.tree_attrs(attrs), on, kids)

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
