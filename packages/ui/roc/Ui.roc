## The native elements a SwiftUI host draws: their looks, and the attributes each sends
## (`*_attrs`), which `Draw`'s builders write on a view (`packages/view`). Each element's look is a
## Roc record or union; each `*_attrs` turns it into `(name, value)` pairs, each name one of
## `AttrName`'s and each value a plain string the host parses once into its own type.
##
## Cut down from Luke Boswell's roc-native-macos, platform/Ui.roc at 1b4142f
## (https://github.com/lukewilliamboswell/roc-native-macos; Copyright © 2026 Luke Boswell;
## Universal Permissive License v1.0, UPL-1.0, LICENSES/UPL-1.0.txt): the element names, the
## attribute names and the looks' words are his, with additions made for a phone (each marked
## "Added:"): the `Rounded` and `RoundedMonospacedDigits` designs; the `Pill`, `BorderlessInk`,
## `BorderlessIcon`, `BorderlessHeadline` and `CapsuleIcon` bezels; test ids and spoken words; a
## row's `width`; a text area's `Placeholder` and `LineLimit`; a segmented control's spoken names
## and `ChoiceStyle`; Swift Charts' charts; the clock, `until` and the decimal field with its range;
## a box's border, `alignment` and `Radius.Square`; the parsed numbers (`Percent`, `Kerning`,
## `HalfPoints`, `SquarePoints`); and elements only a phone has: the tab bar and its tabs,
## `navigation`, `more`, `sheet`, `alert`, `day`, `symbol` and the slots; `drawing` and its shapes; and
## `native`, a view of the app's own. A colour, label or
## placeholder lives only in the variant it means something in.
##
## What is pinned where: the tests below pin each look's words and the attributes each
## `*_attrs` sends.

import view.View
import Values

Ui := [].{

	# --- Shared looks ---

	## A side of an element's frame. `Auto` is its natural size; `Fill` takes the room its stack
	## offers on that side; `Fixed` and `AtLeast` bound it, in points. (Upstream's
	## `FillAtLeast`, `AtMost` and `Between` are bounds the host does not draw.)
	Length : [Auto, Fill, Fixed(U32), AtLeast(U32)]

	## Added: a box's corners: square (a screen's background, whose fill reaches under the
	## phone's safe areas where it meets them), rounded by a radius in points, or a capsule (half
	## its shorter side, whatever its size). His `radius: 8` is `radius: Points(8)`.
	Radius : [Square, Points(U32), Capsule]

	## Each edge of an inset, in points; name only those that are not zero (generated:
	## Values.roc).
	Edges : Values.Edges

	## Space inside a container's edges: `All(12)`, `Axes({ horizontal: 12, vertical: 4 })` or
	## `Each({ top: 8 })`.
	Insets : [Zero, All(U32), Axes({ horizontal : U32, vertical : U32 }), Each(Edges)]

	## Where a vertical stack places its children across its width; `Fill` stretches each to it.
	HorizontalAlign : [Leading, Center, Fill]

	## Added: where a box places its child across its width (generated: Values.roc). A centred
	## child's lines stay leading, as a SwiftUI text's do in a wider frame.
	BoxAlign : Values.BoxAlign

	## Where a horizontal stack places its children across its height (generated: Values.roc).
	VerticalAlign : Values.VerticalAlign

	## How a stack shares out its length: by its children's own sizes, or equally.
	Distribution : [Gravity, FillEqually]

	## A system text style (generated: Values.roc).
	TextStyle : Values.TextStyle

	## A text's font: a text style, at its own size (which follows the reader's text size), or a
	## fixed point size for a large readout (which does not). One choice, not a style and a size
	## beside it: the host draws a fixed size in no style but the body's.
	FontSize : [Style(TextStyle), Fixed(U32)]

	## A weight over the text style's: `Default` keeps the style's own and sends no attribute;
	## the others are SwiftUI's (generated: Values.roc).
	Weight : Values.Weight

	## Figures and face. Added: `Rounded`, the system's rounded face, and
	## `RoundedMonospacedDigits`, that face with every digit one width (so a number that
	## changes does not shift what is beside it). Upstream's `MonospacedDigits` in the plain face
	## is one the host does not draw.
	Design : [Proportional, Monospaced, Rounded, RoundedMonospacedDigits]

	## What text does when it does not fit its width. Added: `Shrink(scale)`, one line whose
	## text is scaled down, as far as `scale`, to fit; `Whole`, one line as wide as its text,
	## taking its width before anything beside it (a number between two buttons).
	## `Shrink`'s percent is the smallest it may scale to. One line truncated at its tail, or
	## wrapped: the host draws no other of upstream's.
	TextOverflow : [TruncateTail, Wrap, Shrink(Ui.Percent), Whole]

	## Added: a share above none and below all, as a whole percentage from 1 to 99: a shrinking
	## text's smallest scale, a translucent colour's opacity, a box's opacity. Only
	## `Percent.from_u8` makes one, so none is 0 (nothing shown) or 100 (a shrink to 100% is no
	## shrink, a colour or a box at 100% is not translucent); the host refuses both (generated:
	## Values.roc).
	Percent : Values.Percent

	## Added: how many points further apart than the font sets them a tracked text's letters
	## stand. Only `Kerning.from_points` makes one, so none is 0 (no kerning is a plain `text`,
	## which sends no `kerning` attribute; the host refuses `kerning` 0) (generated: Values.roc).
	Kerning : Values.Kerning

	## A colour, each one the host draws: the label colour (the system's, which follows light and
	## dark mode), none (`Clear`), a `0xRRGGBB` for light and one for dark (`Adaptive`), or such a
	## pair at an opacity (`Translucent`). Upstream's other named colours are AppKit's and have no
	## iOS meaning, so they are not here.
	Color : [
		Label,
		Clear,
		Adaptive({ light : U32, dark : U32 }),
		Translucent({ light : U32, dark : U32, opacity : Ui.Percent }),
	]

	## How a button is drawn, each a way the host draws, with what that way shows: its size, its
	## icon and whether its title shows live in the bezel that has them, so no button pairs a
	## bezel with a size, icon or title the host does not draw it with. `Borderless` draws only
	## its title, in its role's tint. Added: `Pill`, a capsule filled with `fill`, its title in
	## `ink` (`Large`, 56 points high, its icon if any before its title; `Regular`, 44, its title
	## alone); `BorderlessInk`, a `Borderless` button whose title is in the given colour;
	## `BorderlessIcon`, only its SF Symbol, in `ink` (a close button); `BorderlessHeadline`, a
	## `Borderless` button whose title is a bold rounded headline in its role's tint (a sheet's
	## last action); and `CapsuleIcon`, its SF Symbol in `ink` on a capsule of `fill` (a minus or
	## a plus). An icon-only button's title is hidden but still names it to VoiceOver.
	## Upstream's other bezels (`Push`, `Toolbar`, …) and control sizes are AppKit's, which the
	## host does not draw.
	Bezel : [
		Pill({ fill : Color, ink : Color, size : PillSize }),
		Borderless,
		BorderlessInk(Color),
		BorderlessIcon({ ink : Color, symbol : Str }),
		BorderlessHeadline,
		CapsuleIcon({ fill : Color, ink : Color, symbol : Str }),
	]

	## Added: a pill's size: `Large`, with an icon before its title or none, or `Regular`.
	PillSize : [Large(Icon), Regular]

	## An SF Symbol beside a control's title, by name (`"trash"`).
	Icon : [NoIcon, Symbol(Str)]

	## What a button means: `Default`, an ordinary action, which sends no attribute; or SwiftUI's
	## role for one that destroys something (generated: Values.roc).
	ButtonRole : Values.ButtonRole

	## The line around a box: none, solid or dashed, its width above none (the host draws no
	## line of no width), in half points. Added: `Line` and `Dashed` lie inside the box's edge
	## (a dash is 5 points); `Outline` is a line centred on the edge.
	Border : [NoBorder, Line({ color : Color, width : Ui.HalfPoints }), Dashed({ color : Color, width : Ui.HalfPoints }), Outline({ color : Color, width : Ui.HalfPoints })]

	## Added: a width in half points, above none (a border's). Only `HalfPoints.from_halves`
	## makes one.
	HalfPoints :: { halves : U32 }.{
		is_eq : _

		## `halves` half points, if above none: `from_halves(5)` is 2.5 points.
		from_halves : U32 -> Try(Ui.HalfPoints, [NoWidth])
		from_halves = |halves|
			if halves >= 1 {
				Ok({ halves: halves })
			} else {
				Err(NoWidth)
			}

		## The number of half points.
		to_halves : Ui.HalfPoints -> U32
		to_halves = |held| held.halves
	}

	## Added: the name a UI test finds an element by (`data-testid`), or none.
	TestId : [Untested, TestId(Str)]

	## Added: what VoiceOver reads for an element read as one: what it shows, or its own words.
	Spoken : [AsShown, Spoken(Str)]

	# --- Containers ---

	## Added: the room a stack, a row or a scroll leaves between its children: `Default`, the
	## phone's own, which depends on what stands next to what (SwiftUI's `HStack(spacing: nil)`:
	## none beside a spacer) and sends no attribute; or points (generated: Values.roc).
	Spacing : Values.Spacing

	## A surface around one child: a fill, a border and rounded corners, with `padding` between
	## them and the child.
	BoxProps := {
		fill : Color ?? Clear,
		border : Border ?? NoBorder,
		radius : Radius ?? Points(8),
		padding : Insets ?? All(12),
		width : Length ?? Auto,
		height : Length ?? Auto,

		## Added: where the child sits across the box's width.
		alignment : BoxAlign ?? Leading,

		## Added: what VoiceOver reads for the box, read as one element.
		spoken : Spoken ?? AsShown,

		## Added: the name UI tests know the box by.
		test_id : TestId ?? Untested,

		## Added: how much of the box shows over what is behind it.
		opacity : Opacity ?? Default,

		## Added: what is behind the box, seen through it: as it is, or blurred, as through frosted glass (the
		## system's material, which follows light and dark mode), under the fill.
		backdrop : Backdrop ?? AsItIs,
	}

	## Added: how what is behind a box is seen through it. `AsItIs` sends no attribute.
	Backdrop : [AsItIs, Frosted]

	## Added: how much of an element shows over what is behind it: `Default`, all of it, which
	## sends no attribute; or a percent of it (generated: Values.roc).
	Opacity : Values.Opacity

	# --- Text ---

	## How a piece of text looks.
	TextProps := {
		font : FontSize ?? Style(Body),
		weight : Weight ?? Default,
		design : Design ?? Proportional,
		color : Color ?? Label,
		overflow : TextOverflow ?? TruncateTail,
		width : Length ?? Auto,
		height : Length ?? Auto,

		## Added: the name UI tests know the text by (a text's, a day's or a clock's).
		test_id : TestId ?? Untested,
	}

	## Added: a clock the host keeps going, second by second: the time since `Since`
	## (Unix seconds), or the time left until `Until`, rounded up and never below none.
	Clock : [Since(I64), Until(I64)]

	## Added: one point of a chart: a day (Unix seconds) and its value.
	ChartPoint : { at : I64, value : Dec }

	## Added: how far a chart's values reach: down to zero (Swift Charts' own scale for a
	## line), or only across the values plotted.
	ChartScale : [FromZero, Fitted]

	## Added: a chart's looks: what its days and its values are called (VoiceOver reads both),
	## how far its values reach, its height in points, and the name UI tests know it by.
	ChartProps := {
		x_label : Str,
		y_label : Str,
		scale : ChartScale ?? FromZero,
		height : U32,
		test_id : TestId ?? Untested,
	}

	## Added: how a chart's line runs from point to point: straight; level until the next
	## point, then up or down to it (a value held until it changes); or a smooth curve through
	## every point that never overshoots one (an average).
	LineShape : [Straight, Steps, Smooth]

	## Added: the series a line belongs to: none of its own, or one with a name VoiceOver reads.
	ChartSeries : [Unnamed, Named(Str)]

	## Added: a chart line's looks.
	ChartLineProps := { color : Color, shape : LineShape ?? Straight, series : ChartSeries ?? Unnamed }

	## Added: how big a chart's dots are: Swift Charts' own size, or an area in square points.
	DotSize : [Standard, Area(Ui.SquarePoints)]

	## Added: an area in square points, above none. Only `SquarePoints.from_points` makes one.
	SquarePoints :: { points : U32 }.{
		is_eq : _

		## `points` square points, if above none.
		from_points : U32 -> Try(Ui.SquarePoints, [NoArea])
		from_points = |points|
			if points >= 1 {
				Ok({ points: points })
			} else {
				Err(NoArea)
			}

		## The square points.
		to_points : Ui.SquarePoints -> U32
		to_points = |held| held.points
	}

	## Added: chart dots' looks.
	ChartDotsProps := { color : Color, size : DotSize ?? Standard }

	# --- Controls ---

	## Added: what a text area shows while it is empty.
	Placeholder : [NoPlaceholder, Placeholder(Str)]

	## Added: how many lines a text area shows: `Default`, as many as its frame allows, which
	## sends no attribute; or a range it grows within as its text does (generated: Values.roc).
	LineLimit : Values.LineLimit

	## Added: from `min` to `max` lines. Only `LineBounds.from_bounds` makes one, so none has its
	## min above its max (a range the host refuses) (generated: Values.roc).
	LineBounds : Values.LineBounds

	## Added: the numbers a decimal field takes, in `unit` (the app's own tag, which only names
	## it: a range of metres cannot check kilograms): from `min` to `max`, to `places` decimal
	## places. Only `FieldRange.from_bounds` makes one, so none has its min above its max, and
	## none is finer than a `Dec` (18 places).
	FieldRange(unit) :: { min : Dec, max : Dec, places : U8 }.{
		is_eq : _

		## The range from `min` to `max`, to `places` decimal places, if `min` is not above `max`
		## and `places` is at most 18.
		from_bounds : { min : Dec, max : Dec, places : U8 } -> Try(Ui.FieldRange(unit), [MinAboveMax, TooFine])
		from_bounds = |{ min, max, places }|
			if min > max {
				Err(MinAboveMax)
			} else if places > 18 {
				Err(TooFine)
			} else {
				Ok({ min: min, max: max, places: places })
			}

		## Whether `number` is in `range`, to its places. Only the fraction is scaled (below 1,
		## times at most 10^18), so no number overflows.
		holds : Ui.FieldRange(unit), Dec -> Bool
		holds = |range, number|
			if number < range.min or number > range.max {
				Bool.False
			} else {
				fraction = number - number.trunc()
				scaled = List.repeat(10.Dec, range.places.to_u64()).fold(fraction, |so_far, ten| so_far * ten)
				scaled.trunc() == scaled
			}
	}

	## Added: a number in `unit` that a decimal field of that unit's range holds. Only
	## `Bounded.from_dec` makes one, so a field is never given a number outside its range, nor
	## one of another unit.
	Bounded(unit) :: { number : Dec }.{
		is_eq : _

		## `number`, if `range` holds it.
		from_dec : Ui.FieldRange(unit), Dec -> Try(Ui.Bounded(unit), [OutOfRange])
		from_dec = |range, number|
			if Ui.FieldRange.holds(range, number) {
				Ok({ number: number })
			} else {
				Err(OutOfRange)
			}

		## The number, as a `Dec`.
		to_dec : Ui.Bounded(unit) -> Dec
		to_dec = |held| held.number
	}

	## Added: a decimal number in `unit` as a field holds it: nothing usable typed, or a number
	## in its range.
	Decimal(unit) : [Empty, Number(Ui.Bounded(unit))]

	## Added: `number` in a field of `range`, if the range holds it, else an empty field (a
	## number stored before the field was bounded is not shown).
	decimal_from_dec : Ui.FieldRange(unit), Dec -> Ui.Decimal(unit)
	decimal_from_dec = |range, number|
		match Ui.Bounded.from_dec(range, number) {
			Ok(held) => Number(held)
			Err(OutOfRange) => Empty
		}

	## Added: the number a decimal field of `range` sent (`Draw.decimal_field` reads it): no text
	## is no number. The field sends its range, and the host sends only a number that range
	## holds, written as Roc writes a `Dec`; anything else is a broken contract.
	decimal_from_sent : Ui.FieldRange(unit), Str -> Ui.Decimal(unit)
	decimal_from_sent = |range, text|
		if text == "" {
			Empty
		} else {
			match Dec.from_str(text) {
				Ok(number) =>
					match Ui.Bounded.from_dec(range, number) {
						Ok(held) => Number(held)
						Err(OutOfRange) => crash "contract: the host sent ${text} for a decimal field, which it cannot hold"
					}
				Err(_) => crash "contract: the host sent ${text} for a decimal field, which is not a number"
			}
		}

	## Added: how a segmented control is drawn. `Native` is the system's segmented picker, its
	## choices read by their titles, with its name (VoiceOver may read it; the phone does not show
	## it) or none: the default, so Luke's screens compile. `Colored` is capsules, the chosen one
	## in `chosen_fill` and `chosen_ink`, the others in `fill` and `ink`, VoiceOver reading
	## `spoken` for each. Each carries only what the host draws with it: no colours or spoken
	## names on a picker, no name on capsules.
	ChoiceStyle : [Native(ChoiceName), Colored({ chosen_fill : Color, chosen_ink : Color, fill : Color, ink : Color, spoken : Ui.SpokenChoices })]

	## Added: a choice control's name, or none.
	ChoiceName : [Unnamed, Named(Str)]

	## Added: how tall a sheet stands (generated: Values.roc).
	Detent : Values.Detent

	## Added: a tab's title, and the SF Symbol above it on the tab bar.
	TabProps : { title : Str, symbol : Str }

	# --- Added: a screen as plain data ---

	## Added: a `chart`'s attributes.
	chart_attrs : ChartProps -> List(Ui.Attr)
	chart_attrs = |p| [(XLabel, p.x_label), (YLabel, p.y_label), (Scale, chart_scale_word(p.scale)), (Height, p.height.to_str())].concat(Ui.test_attrs(p.test_id))

	## Added: a `chart_line`'s attributes, through `points`.
	chart_line_attrs : List(Ui.ChartPoint), ChartLineProps -> List(Ui.Attr)
	chart_line_attrs = |points, p| {
		series =
			match p.series {
				Unnamed => []
				Named(name) => [(Series, name)]
			}
		[(Points, points_word(points)), (Color, Ui.color_word(p.color)), (Shape, line_shape_word(p.shape))].concat(series)
	}

	## Added: a `chart_dots`'s attributes, at `points`.
	chart_dots_attrs : List(Ui.ChartPoint), ChartDotsProps -> List(Ui.Attr)
	chart_dots_attrs = |points, p| [(Points, points_word(points)), (Color, Ui.color_word(p.color)), (Size, dot_size_word(p.size))]

	## Added: a chart's plot: a line or dots through its points.
	ChartPlot : [Line(List(Ui.ChartPoint), ChartLineProps), Dots(List(Ui.ChartPoint), ChartDotsProps)]

	## Added: a view of the app's own: its name, as the app's Swift knows it; what it is told, in a
	## form the two agree on; and its frame.
	NativeProps := {
		name : Str,
		words : Str ?? "",
		width : Length ?? Fill,
		height : Length ?? Auto,
		test_id : TestId ?? Untested,
	}

	## Added: a `native`'s attributes.
	native_attrs : NativeProps -> List(Ui.Attr)
	native_attrs = |p| [(Name, p.name), (Words, p.words)].concat(Ui.frame_attrs({ width: p.width, height: p.height })).concat(Ui.test_attrs(p.test_id))

	## Added: a place on a drawing's plan, in its units: right of its left edge and below its top.
	Spot : { x : I64, y : I64 }

	## Added: a drawing's plan, how many units it is across and down; what VoiceOver reads for it
	## (`AsShown`: each of its words); and the name UI tests know it by.
	DrawingProps := {
		across : Ui.Units,
		down : Ui.Units,
		spoken : Spoken ?? AsShown,
		test_id : TestId ?? Untested,
	}

	## Added: a length on a drawing's plan, above none. Only `Units.from_u32` makes one.
	Units :: { units : U32 }.{
		is_eq : _

		## `units`, if above none.
		from_u32 : U32 -> Try(Ui.Units, [NoLength])
		from_u32 = |units|
			if units >= 1 {
				Ok({ units: units })
			} else {
				Err(NoLength)
			}

		## The number of units.
		to_u32 : Ui.Units -> U32
		to_u32 = |held| held.units
	}

	## Added: what a drawing is made of. Places are on the plan and squares are measured in its units,
	## so they grow with the drawing; a line's width and a dot's radius are in points on the screen,
	## so they do not.
	Shape : [
		## The room inside `corners`, in order, its last joined to its first.
		Area({ corners : List(Ui.Spot), fill : Color }),

		## Lines from each place to the next; `Closed`, the last to the first too.
		Path({ through : List(Ui.Spot), ends : [Open, Closed], color : Color, width : Ui.HalfPoints, look : [Solid, Dashed] }),

		## A square, `side` units wide, about each of `centres`.
		Squares({ centres : List(Ui.Spot), side : Ui.Units, fill : Color }),

		## A dot about each of `centres`, its `radius` in points.
		Dots({ centres : List(Ui.Spot), radius : Ui.HalfPoints, fill : Color }),

		## Words centred on a place.
		Words(Str, { at : Ui.Spot, style : TextStyle, weight : Weight, color : Color }),
	]

	## Added: a `drawing`'s attributes.
	drawing_attrs : DrawingProps -> List(Ui.Attr)
	drawing_attrs = |p| [(Across, p.across.to_u32().to_str()), (Down, p.down.to_u32().to_str())].concat(spoken_attrs(p.spoken)).concat(Ui.test_attrs(p.test_id))

	## Added: a shape's attributes. For `Draw`.
	shape_attrs : Ui.Shape -> List(Ui.Attr)
	shape_attrs = |shape|
		match shape {
			Area({ corners, fill }) => [(Points, spots_word(corners)), (Fill, Ui.color_word(fill))]
			Path({ through, ends, color, width, look }) => [
				(Points, spots_word(through)),
				(Shape, if (ends == Closed) "closed" else "open"),
				(Color, Ui.color_word(color)),
				(Size, half_points_word(width)),
				(Border, if (look == Dashed) "dashed" else "solid"),
			]
			Squares({ centres, side, fill }) => [(Points, spots_word(centres)), (Size, side.to_u32().to_str()), (Fill, Ui.color_word(fill))]
			Dots({ centres, radius, fill }) => [(Points, spots_word(centres)), (Radius, half_points_word(radius)), (Fill, Ui.color_word(fill))]
			Words(_, { at, style, weight, color }) => [(Points, spots_word([at])), (TextStyle, Values.text_style_word(style)), (Color, Ui.color_word(color))].concat(Ui.sent(Weight, Values.weight_word(weight)))
		}

	## Added: where on a drawing a tap fell, as the host writes it: `x,y`.
	spot_from_sent : Str -> Ui.Spot
	spot_from_sent = |words|
		match words.split_on(",").map(I64.from_str) {
			[Ok(x), Ok(y)] => { x, y }
			_ => crash "contract: the host sent the spot ${words}"
		}

	## Added: a `day`'s attributes: the day `seconds` falls on.
	day_attrs : I64, TextProps -> List(Ui.Attr)
	day_attrs = |seconds, p| [(Seconds, seconds.to_str())].concat(Ui.text_attrs(p))

	## Added: a `day_after`'s attributes: `lead`, then the day `seconds` falls on.
	day_after_attrs : Str, I64, TextProps -> List(Ui.Attr)
	day_after_attrs = |lead, seconds, p| [(Seconds, seconds.to_str()), (Lead, lead)].concat(Ui.text_attrs(p))

	## Added: a tab bar's props: the app's tint, and the colour behind every tab's page (its tabs
	## and what stands above them are `Draw.tab_bar`'s arguments). Its tabs' titles are in the
	## app's rounded face, the only one the host draws there.
	TabBarProps : { tint : Color, background : Color }

	## Added: a `tab_bar`'s attributes, the tab titled `selected` showing.
	tab_bar_attrs : Str, TabBarProps -> List(Ui.Attr)
	tab_bar_attrs = |selected, bar| [(Value, selected), (Tint, Ui.color_word(bar.tint)), (Background, Ui.color_word(bar.background)), (Design, "rounded")]

	## Added: a `tab`'s attributes.
	tab_attrs : TabProps -> List(Ui.Attr)
	tab_attrs = |props| [(Title, props.title), (Symbol, props.symbol)]

	## Added: a `tracked_text`'s attributes: its text's, then how far apart its letters stand.
	tracked_attrs : Kerning, TextProps -> List(Ui.Attr)
	tracked_attrs = |kerning, p| Ui.text_attrs(p).append((Kerning, Values.kerning_word(kerning)))

	## Added: an attribute as a page writes it: its name, one of the host's, and its value.
	## `Ui.view_attrs` spells each name as the host reads it.
	Attr : (Ui.AttrName, Str)

	## Added: every attribute name the host reads. Closed, so a misspelt name fails `roc check`;
	## `to_str` is the one place each is spelled as the host reads it.
	AttrName := [
		Across,
		Action,
		Alignment,
		Background,
		Bezel,
		Border,
		Cancel,
		Choices,
		ChosenFill,
		ChosenInk,
		Color,
		Count,
		Counts,
		TestId,
		Design,
		Detent,
		Distribution,
		Down,
		Enabled,
		Fill,
		FontSize,
		From,
		Height,
		Icon,
		Ink,
		IsOn,
		Kerning,
		Label,
		Labels,
		Lead,
		Left,
		Lines,
		Message,
		Name,
		Number,
		Opacity,
		Backdrop,
		OpeningHeight,
		Overflow,
		Padding,
		Placeholder,
		Points,
		Radius,
		Range,
		Right,
		Role,
		Scale,
		Seconds,
		Series,
		Shape,
		Size,
		Slot,
		Spacing,
		Squeeze,
		Symbol,
		SystemName,
		Text,
		TextAlign,
		TextStyle,
		Tint,
		Title,
		TitleDisplay,
		Value,
		Weight,
		Width,
		Words,
		XLabel,
		YLabel,
	].{
		is_eq : _

		to_str : Ui.AttrName -> Str
		to_str = |name|
			match name {
				Across => "across"
				Action => "action"
				Alignment => "alignment"
				Background => "background"
				Bezel => "bezel"
				Border => "border"
				Cancel => "cancel"
				Choices => "choices"
				ChosenFill => "chosen-fill"
				ChosenInk => "chosen-ink"
				Color => "color"
				Count => "count"
				Counts => "counts"
				TestId => "data-testid"
				Design => "design"
				Detent => "detent"
				Distribution => "distribution"
				Down => "down"
				Enabled => "enabled"
				Fill => "fill"
				FontSize => "font-size"
				From => "from"
				Height => "height"
				Icon => "icon"
				Ink => "ink"
				IsOn => "is-on"
				Kerning => "kerning"
				Label => "label"
				Labels => "labels"
				Lead => "lead"
				Left => "left"
				Lines => "lines"
				Message => "message"
				Name => "name"
				Number => "number"
				Opacity => "opacity"
				Backdrop => "backdrop"
				OpeningHeight => "opening-height"
				Overflow => "overflow"
				Padding => "padding"
				Placeholder => "placeholder"
				Points => "points"
				Radius => "radius"
				Range => "range"
				Right => "right"
				Role => "role"
				Scale => "scale"
				Seconds => "seconds"
				Series => "series"
				Shape => "shape"
				Size => "size"
				Slot => "slot"
				Spacing => "spacing"
				Squeeze => "squeeze"
				Symbol => "symbol"
				SystemName => "system-name"
				Text => "text"
				TextAlign => "text-align"
				TextStyle => "text-style"
				Tint => "tint"
				Title => "title"
				TitleDisplay => "title-display"
				Value => "value"
				Weight => "weight"
				Width => "width"
				Words => "words"
				XLabel => "x-label"
				YLabel => "y-label"
			}
	}

	## What a generated word sends, if anything (generated: Values.roc).
	Sent : Values.Sent

	## Added: a word sent as the attribute `name`, or no attribute for `NotSent` (a `Default`,
	## which the host reads as not set). Public for Elements.roc, which is generated (Roc has no
	## package-private; scripts/ui-helpers.sh keeps apps from calling it).
	sent : Ui.AttrName, Ui.Sent -> List(Ui.Attr)
	sent = |name, word|
		match word {
			Sent(text) => [(name, text)]
			NotSent => []
		}

	## Top, leading, bottom and trailing, in points. Public for Elements.roc, which is generated
	## (Roc has no package-private; scripts/ui-helpers.sh keeps apps from calling it).
	insets_word : Ui.Insets -> Str
	insets_word = |insets| {
		edges : Values.Edges
		edges = match insets {
			Zero => {}
			All(points) => { top: points, leading: points, bottom: points, trailing: points }
			Axes({ horizontal, vertical }) => { top: vertical, leading: horizontal, bottom: vertical, trailing: horizontal }
			Each(each) => each
		}
		Values.edges_word(edges)
	}

	## A stack's distribution as the host reads it. Public for Elements.roc, which is generated
	## (Roc has no package-private; scripts/ui-helpers.sh keeps apps from calling it).
	distribution_word : Ui.Distribution -> Str
	distribution_word = |distribution|
		match distribution {
			Gravity => "gravity"
			FillEqually => "fill-equally"
		}

	## An element's frame: its width, its height, and upstream's `squeeze`, always `standard`,
	## the only one the host draws. Public for Elements.roc, which is generated (Roc has no
	## package-private; scripts/ui-helpers.sh keeps apps from calling it).
	frame_attrs : { width : Ui.Length, height : Ui.Length } -> List(Ui.Attr)
	frame_attrs = |f| [(Width, length_word(f.width)), (Height, length_word(f.height)), (Squeeze, "standard")]

	## A flag as the host reads it: `true` or `false`. Public for Elements.roc, which is generated
	## (Roc has no package-private; scripts/ui-helpers.sh keeps apps from calling it).
	bool_word : Bool -> Str
	bool_word = |on| if (on) "true" else "false"

	## A flag as the host sends it back: `true` or `false`, and any other word stops, as the host
	## broke the contract. Public for Elements.roc, which is generated (Roc has no
	## package-private; scripts/ui-helpers.sh keeps apps from calling it).
	bool_of_word : Str -> Bool
	bool_of_word = |word|
		if (word == "true") Bool.True
		else if (word == "false") Bool.False
		else crash "contract: the host sent ${word} for a flag, which is neither true nor false"

	## A vertical stack's alignment as the host reads it. For Elements.roc (generated); linted out
	## of apps (Roc has no package-private; scripts/ui-helpers.sh keeps apps from calling it).
	horizontal_align_word : Ui.HorizontalAlign -> Str
	horizontal_align_word = |align|
		match align {
			Leading => "leading"
			Center => "center"
			Fill => "fill"
		}

	## A colour as the host reads it: `label`, `clear`, or a light and a dark one (and an
	## opacity). For Elements.roc (generated); linted out of apps (Roc has no package-private;
	## scripts/ui-helpers.sh keeps apps from calling it).
	color_word : Ui.Color -> Str
	color_word = |color|
		match color {
			Label => "label"
			Clear => "clear"
			Adaptive({ light, dark }) => "adaptive:${hex6(light)}:${hex6(dark)}"
			Translucent({ light, dark, opacity }) => "translucent:${hex6(light)}:${hex6(dark)}:${opacity.to_u8().to_str()}"
		}

	## A placeholder as the host reads it, if there is one. For Elements.roc (generated); linted
	## out of apps (Roc has no package-private; scripts/ui-helpers.sh keeps apps from calling it).
	placeholder_attrs : Ui.Placeholder -> List(Ui.Attr)
	placeholder_attrs = |placeholder|
		match placeholder {
			NoPlaceholder => []
			Placeholder(text) => [(Placeholder, text)]
		}

	## The name UI tests find an element by, if it has one. Public for Elements.roc, which is
	## generated (Roc has no package-private; scripts/ui-helpers.sh keeps apps from calling it).
	test_attrs : Ui.TestId -> List(Ui.Attr)
	test_attrs = |id| test_ids(id).map(|name| (TestId, name))

	## A button's bezel as the host reads it: its size, icon and title display, then the bezel's
	## own words. Public for Elements.roc, which is generated (Roc has no package-private;
	## scripts/ui-helpers.sh keeps apps from calling it).
	bezel_attrs_all : Ui.Bezel -> List(Ui.Attr)
	bezel_attrs_all = |bezel| {
		shown = bezel_shown(bezel)
		[(Size, shown.size), (Icon, shown.icon), (TitleDisplay, shown.title)].concat(bezel_attrs(bezel))
	}

	## Added: `attrs` as the host reads them, each name spelled.
	view_attrs : List(Ui.Attr) -> List(View.Attr)
	view_attrs = |attrs| attrs.map(|(name, value)| (name.to_str(), value))

	## Added: a `box`'s attributes.
	box_attrs : BoxProps -> List(Ui.Attr)
	box_attrs = |p|
		[(Fill, Ui.color_word(p.fill)), (Border, border_word(p.border)), (Radius, radius_word(p.radius)), (Padding, Ui.insets_word(p.padding)), (Alignment, Values.box_align_word(p.alignment))]
			.concat(Ui.frame_attrs({ width: p.width, height: p.height }))
			.concat(spoken_attrs(p.spoken))
			.concat(Ui.test_attrs(p.test_id))
			.concat(Ui.sent(Opacity, Values.opacity_word(p.opacity)))
			.concat(backdrop_attrs(p.backdrop))

	## Added: a `text`'s attributes (a `clock`'s after its `counts`).
	text_attrs : TextProps -> List(Ui.Attr)
	text_attrs = |p|
		font_attrs(p.font)
			.concat(Ui.sent(Weight, Values.weight_word(p.weight)))
			.concat([(Design, design_word(p.design)), (Color, Ui.color_word(p.color)), (Overflow, overflow_word(p.overflow)), (TextAlign, "natural")])
			.concat(Ui.frame_attrs({ width: p.width, height: p.height }))
			.concat(Ui.test_attrs(p.test_id))

	## Added: a `clock`'s attributes.
	clock_attrs : Ui.Clock, TextProps -> List(Ui.Attr)
	clock_attrs = |counting, props| [(Counts, clock_word(counting))].concat(Ui.text_attrs(props))

	## Added: an `until`'s attributes.
	until_attrs : I64 -> List(Ui.Attr)
	until_attrs = |seconds| [(Seconds, seconds.to_str())]

	## Added: the rows of a long list the app has built, `from` until before `to`, counted from 0.
	Rows := { from : U64, to : U64 }.{
		is_eq : _
	}

	## Added: the rows a long list begins with: more than a screen shows.
	first_rows : Ui.Rows
	first_rows = { from: 0, to: 40 }

	## Added: the rows of `built` that a list of `count` has.
	rows_in : Ui.Rows, U64 -> Ui.Rows
	rows_in = |built, count| {
		to = U64.min(built.to, count)
		{ from: U64.min(built.from, to), to }
	}

	## Added: a long list's attributes.
	long_list_attrs : { count : U64, built : Ui.Rows } -> List(Ui.Attr)
	long_list_attrs = |{ count, built }| [(Count, count.to_str()), (From, Ui.rows_in(built, count).from.to_str())]

	## Added: the rows the host asks for, as it writes them: `from,to`.
	rows_from_sent : Str -> Ui.Rows
	rows_from_sent = |words|
		match words.split_on(",").map(U64.from_str) {
			[Ok(from), Ok(to)] => { from, to }
			_ => crash "the host asked for the rows ${words}"
		}

	## Added: a decimal field's props, less its handler (`Draw.decimal_field`'s argument).
	DecimalFieldProps := {
		placeholder : Placeholder ?? NoPlaceholder,
		font : FontSize ?? Style(Body),
		weight : Weight ?? Default,
		design : Design ?? Proportional,
		width : Length ?? Auto,
		height : Length ?? Auto,
		test_id : TestId ?? Untested,
	}

	## Added: a `decimal_field`'s attributes: the numbers it takes (`range`, which the host parses
	## once and checks what is typed against), then `value` (no `number` while it holds none).
	decimal_field_attrs : Ui.FieldRange(unit), Ui.Decimal(unit), DecimalFieldProps -> List(Ui.Attr)
	decimal_field_attrs = |range, value, p| {
		number =
			match decimal_presence(value) {
				Absent => []
				Present(digits) => [(Number, digits)]
			}
		[(Range, range_word(range))]
			.concat(number)
			.concat(Ui.placeholder_attrs(p.placeholder))
			.concat(font_attrs(p.font))
			.concat(Ui.sent(Weight, Values.weight_word(p.weight)))
			.append((Design, design_word(p.design)))
			.concat(Ui.test_attrs(p.test_id))
			.concat(Ui.frame_attrs({ width: p.width, height: p.height }))
	}

	## Added: what VoiceOver reads for each choice of a capsule control: `say(subject, title)`
	## (a capsule's title alone says too little: "Easy" of what?). Not `Spoken`: a box's and a
	## row's `Spoken` is one sentence.
	SpokenChoices : { subject : Str, say : (Str, Str -> Str) }

	## Added: a segmented control's props, as upstream's `ChoiceProps` less its handler
	## (`Draw.segmented`'s argument).
	SegmentedProps := {
		choices : List(Str),
		width : Length ?? Auto,
		style : ChoiceStyle ?? Native(Unnamed),
		test_id : TestId ?? Untested,
	}

	## Added: a `segmented`'s attributes, `selected` chosen.
	segmented_attrs : Str, SegmentedProps -> List(Ui.Attr)
	segmented_attrs = |selected, p|
		[(Value, selected), (Enabled, "true"), (Size, "regular"), (Choices, newline_joined(p.choices))]
			.concat(choice_style_attrs(p.style, p.choices))
			.concat(Ui.frame_attrs({ width: p.width, height: Auto }))
			.concat(Ui.test_attrs(p.test_id))

	## Added: a row's props, as upstream's less its handler (`Draw.row`'s argument), its words a
	## value.
	RowProps := {
		spacing : Spacing ?? Points(8),
		padding : Insets ?? Zero,
		alignment : VerticalAlign ?? Center,
		width : Length ?? Fill,
		spoken : Spoken ?? AsShown,
		test_id : TestId ?? Untested,
	}

	## Added: a `row`'s attributes.
	row_attrs : RowProps -> List(Ui.Attr)
	row_attrs = |p|
		Ui.sent(Spacing, Values.spacing_word(p.spacing))
			.concat([(Padding, Ui.insets_word(p.padding)), (Alignment, Values.vertical_align_word(p.alignment)), (Distribution, "gravity")])
			.concat(Ui.frame_attrs({ width: p.width, height: Auto }))
			.concat(spoken_attrs(p.spoken))
			.concat(Ui.test_attrs(p.test_id))

	## Added: a sheet's props, less its handler (`Draw.sheet`'s argument).
	SheetProps := {
		detent : Detent ?? Large,

		## The page's fill, drawn behind its content; by default none, so the system's own sheet
		## background shows through.
		fill : Color ?? Clear,
		padding : Insets ?? Zero,
	}

	## Added: a `sheet`'s attributes.
	sheet_attrs : SheetProps -> List(Ui.Attr)
	sheet_attrs = |p| [(Detent, Values.detent_word(p.detent)), (Fill, Ui.color_word(p.fill)), (Padding, Ui.insets_word(p.padding))]

	## Added: what VoiceOver calls each side a card is swiped to (say "Skip" and "Keep"), less its
	## handlers (`Draw.swipe`'s argument).
	SwipeProps := {
		left : Str,
		right : Str,
		test_id : TestId ?? Untested,
	}

	## Added: a `swipe`'s attributes.
	swipe_attrs : SwipeProps -> List(Ui.Attr)
	swipe_attrs = |p| [(Left, p.left), (Right, p.right)].concat(Ui.test_attrs(p.test_id))

	## Added: a question's words, less its handlers (`Draw.alert`'s argument).
	AlertProps := {
		title : Str,
		message : Str,
		action : Str,
		cancel : Str,
		test_id : TestId ?? Untested,
	}

	## Added: an `alert`'s attributes.
	alert_attrs : AlertProps -> List(Ui.Attr)
	alert_attrs = |p| [(Title, p.title), (Message, p.message), (Action, p.action), (Cancel, p.cancel)].concat(Ui.test_attrs(p.test_id))
}

# --- Plain attributes (private) ---
# The attributes the elements above send, as plain text; each value is its look's word function's.

spoken_attrs : Ui.Spoken -> List(Ui.Attr)
spoken_attrs = |spoken|
	match spoken {
		AsShown => []
		Spoken(words) => [(Label, words)]
	}

backdrop_attrs : Ui.Backdrop -> List(Ui.Attr)
backdrop_attrs = |backdrop|
	match backdrop {
		AsItIs => []
		Frosted => [(Backdrop, "frosted")]
	}

bezel_attrs : Ui.Bezel -> List(Ui.Attr)
bezel_attrs = |bezel|
	match bezel {
		Pill({ fill, ink, .. }) => [(Bezel, "pill"), (Fill, Ui.color_word(fill)), (Ink, Ui.color_word(ink))]
		Borderless => [(Bezel, "borderless")]
		BorderlessInk(ink) => [(Bezel, "borderless"), (Ink, Ui.color_word(ink))]
		BorderlessIcon({ ink, .. }) => [(Bezel, "borderless"), (Ink, Ui.color_word(ink))]
		BorderlessHeadline => [(Bezel, "borderless-headline")]
		CapsuleIcon({ fill, ink, .. }) => [(Bezel, "capsule-icon"), (Fill, Ui.color_word(fill)), (Ink, Ui.color_word(ink))]
	}

## A button's size, icon and title display as the host reads them, each its bezel's: a large
## pill's own size and icon; an icon-only button's symbol, its title hidden; any other, regular,
## no icon, its title shown.
bezel_shown : Ui.Bezel -> { size : Str, icon : Str, title : Str }
bezel_shown = |bezel|
	match bezel {
		Pill({ size: Large(icon), .. }) => { size: "large", icon: icon_word(icon), title: "visible" }
		Pill({ size: Regular, .. }) | Borderless | BorderlessInk(_) | BorderlessHeadline => { size: "regular", icon: "none", title: "visible" }
		BorderlessIcon({ symbol, .. }) | CapsuleIcon({ symbol, .. }) => { size: "regular", icon: icon_word(Symbol(symbol)), title: "hidden" }
	}

## A segmented control's style, its choices titled `titles`: a picker's name, sent only when it
## has one; or capsules' spoken names and colours.
choice_style_attrs : Ui.ChoiceStyle, List(Str) -> List(Ui.Attr)
choice_style_attrs = |style, titles|
	match style {
		Native(name) => choice_name_attrs(name)
		Colored({ chosen_fill, chosen_ink, fill, ink, spoken }) => [
			(Labels, spoken_labels(spoken.subject, spoken.say, titles)),
			(ChosenFill, Ui.color_word(chosen_fill)),
			(ChosenInk, Ui.color_word(chosen_ink)),
			(Fill, Ui.color_word(fill)),
			(Ink, Ui.color_word(ink)),
		]
	}

choice_name_attrs : Ui.ChoiceName -> List(Ui.Attr)
choice_name_attrs = |name|
	match name {
		Unnamed => []
		Named(text) => [(Name, text)]
	}

expect Ui.decimal_field_attrs(tenths, Number(in_tenths(12.5)), {}).take_first(2) == [(Range, "0.5:50.0:1"), (Number, "12.5")]

# --- Attribute encoding (private) ---

## Added: the test id (a `data-testid` attribute), sent only for a
## named element.
test_ids : Ui.TestId -> List(Str)
test_ids = |id|
	match id {
		Untested => []
		TestId(name) => [name]
	}

icon_word : Ui.Icon -> Str
icon_word = |icon|
	match icon {
		NoIcon => "none"
		Symbol(name) => "symbol:${name}"
	}

## The names `say` makes of `subject` and each title, in order, each written as its length in
## UTF-8 bytes, a colon, then the name itself: `13:Tea felt easy13:Tea felt good`. The subject
## is data (a name a person wrote), so no character in it can end a name early.
spoken_labels : Str, (Str, Str -> Str), List(Str) -> Str
spoken_labels = |subject, say, titles| Str.join_with(titles.map(|title| counted(say(subject, title))), "")

## `text` after its length in UTF-8 bytes and a colon.
counted : Str -> Str
counted = |text| "${text.to_utf8().len().to_str()}:${text}"

newline_joined : List(Str) -> Str
newline_joined = |texts| Str.join_with(texts, "\n")

## Added: a box's radius: `square`, in points, or `capsule`.
radius_word : Ui.Radius -> Str
radius_word = |radius|
	match radius {
		Square => "square"
		Points(points) => points.to_str()
		Capsule => "capsule"
	}

length_word : Ui.Length -> Str
length_word = |length|
	match length {
		Auto => "auto"
		Fill => "fill"
		Fixed(points) => "fixed:${points.to_str()}"
		AtLeast(points) => "at-least:${points.to_str()}"
	}

## A font as the host reads it: its text style, then its size (`standard`, the style's own, or
## points, in the body style).
font_attrs : Ui.FontSize -> List(Ui.Attr)
font_attrs = |font|
	match font {
		Style(style) => [(TextStyle, Values.text_style_word(style)), (FontSize, "standard")]
		Fixed(points) => [(TextStyle, "body"), (FontSize, points.to_str())]
	}

design_word : Ui.Design -> Str
design_word = |design|
	match design {
		Proportional => "proportional"
		Monospaced => "monospaced"
		Rounded => "rounded"
		RoundedMonospacedDigits => "rounded-monospaced-digits"
	}

overflow_word : Ui.TextOverflow -> Str
overflow_word = |overflow|
	match overflow {
		TruncateTail => "truncate-tail"
		Wrap => "wrap"
		Shrink(scale) => "shrink:${scale.to_u8().to_str()}"
		Whole => "whole"
	}

## Six lowercase hexadecimal digits; a value above 0xffffff keeps its low 24 bits.
hex6 : U32 -> Str
hex6 = |value| {
	digits = "0123456789abcdef".to_utf8()
	nibbles = [0x100000.U32, 0x10000, 0x1000, 0x100, 0x10, 1].map(|place| ((value // place) % 16).to_u64())
	Str.from_utf8(nibbles.map(|n| digits.get(n) ?? '0')) ?? crash "Ui.hex6: hex digits are UTF-8"
}

border_word : Ui.Border -> Str
border_word = |border|
	match border {
		NoBorder => "none"
		Line({ color, width }) => "line:${half_points_word(width)}:${Ui.color_word(color)}"
		Dashed({ color, width }) => "dashed:${half_points_word(width)}:${Ui.color_word(color)}"
		Outline({ color, width }) => "outline:${half_points_word(width)}:${Ui.color_word(color)}"
	}

## Added: a border's width as the host reads it, in points: whole, or a half after them.
half_points_word : Ui.HalfPoints -> Str
half_points_word = |width| {
	halves = width.to_halves()
	whole = (halves // 2).to_str()
	if (halves % 2 == 0) whole else "${whole}.5"
}

## Added: a clock as the host reads it: `since:` or `until:`, then Unix seconds.
clock_word : Ui.Clock -> Str
clock_word = |counting|
	match counting {
		Since(seconds) => "since:${seconds.to_str()}"
		Until(seconds) => "until:${seconds.to_str()}"
	}

## Added: a decimal field's range as the host reads it: its min, its max (each as Roc writes a
## `Dec`) and its places, a colon between each (`0.01:99999.99:2`).
range_word : Ui.FieldRange(unit) -> Str
range_word = |range| "${range.min.to_str()}:${range.max.to_str()}:${range.places.to_str()}"

## Added: a decimal field's number, sent only when it holds one, as Roc writes a `Dec`.
decimal_presence : Ui.Decimal(unit) -> [Absent, Present(Str)]
decimal_presence = |value|
	match value {
		Empty => Absent
		Number(held) => Present(held.to_dec().to_str())
	}

## Added: a chart's scale as the host reads it.
chart_scale_word : Ui.ChartScale -> Str
chart_scale_word = |scale|
	match scale {
		FromZero => "from-zero"
		Fitted => "fitted"
	}

## Added: a chart line's shape as the host reads it.
line_shape_word : Ui.LineShape -> Str
line_shape_word = |shape|
	match shape {
		Straight => "straight"
		Steps => "steps"
		Smooth => "smooth"
	}

## Added: a chart's dot size as the host reads it.
dot_size_word : Ui.DotSize -> Str
dot_size_word = |size|
	match size {
		Standard => "standard"
		Area(area) => area.to_points().to_str()
	}

## Added: places on a drawing as the host reads them: each `x,y`, one space apart.
spots_word : List(Ui.Spot) -> Str
spots_word = |spots| Str.join_with(spots.map(|{ x, y }| "${x.to_str()},${y.to_str()}"), " ")

expect Ui.shape_attrs(Path({ through: [{ x: 0, y: -5 }, { x: 12, y: 3 }], ends: Closed, color: Label, width: test_halves(3), look: Dashed })) == [(Points, "0,-5 12,3"), (Shape, "closed"), (Color, "label"), (Size, "1.5"), (Border, "dashed")]
expect Ui.shape_attrs(Dots({ centres: [], radius: test_halves(8), fill: Clear })) == [(Points, ""), (Radius, "4"), (Fill, "clear")]
expect Ui.spot_from_sent("120,-4") == { x: 120, y: -4 }
expect Ui.Units.from_u32(0) == Err(NoLength)
expect Ui.native_attrs({ name: "camera", height: Fixed(200) }) == [(Name, "camera"), (Words, "")].concat(Ui.frame_attrs({ width: Fill, height: Fixed(200) }))

## Added: a chart's points as the host reads them: each `at:value` (Unix seconds, then the
## value as Roc writes a `Dec`), one space apart, oldest first.
points_word : List(Ui.ChartPoint) -> Str
points_word = |points| Str.join_with(points.map(|{ at, value }| "${at.to_str()}:${value.to_str()}"), " ")

# ── Tests ─────────────────────────────────────────────────────────────────────────────────────

expect [Auto, Fill, Fixed(56), AtLeast(44)].map(length_word) == ["auto", "fill", "fixed:56", "at-least:44"]

expect [Default, Points(0), Points(12)].map(Values.spacing_word) == [NotSent, Sent("0"), Sent("12")]

expect [Zero, All(16), Axes({ horizontal: 16, vertical: 14 })].map(Ui.insets_word) == ["0 0 0 0", "16 16 16 16", "14 16 14 16"]

expect Ui.insets_word(Each({ top: 8 })) == "8 0 0 0"

expect [Label, Clear, Adaptive({ light: 0x336699, dark: 0x0a0a0a })].map(Ui.color_word) == ["label", "clear", "adaptive:336699:0a0a0a"]

expect [Proportional, Rounded].map(design_word) == ["proportional", "rounded"]

expect [Square, Points(22), Points(0), Capsule].map(radius_word) == ["square", "22", "0", "capsule"]
expect [Leading, Center, Trailing].map(Values.box_align_word) == ["leading", "center", "trailing"]

expect bezel_attrs(Borderless) == [(Bezel, "borderless")]

expect bezel_attrs(Pill({ fill: Label, ink: Clear, size: Regular })) == [(Bezel, "pill"), (Fill, "label"), (Ink, "clear")]

expect bezel_attrs(BorderlessIcon({ ink: Label, symbol: "xmark" })) == [(Bezel, "borderless"), (Ink, "label")]

expect bezel_attrs(BorderlessInk(Label)) == [(Bezel, "borderless"), (Ink, "label")]
expect bezel_attrs(BorderlessHeadline) == [(Bezel, "borderless-headline")]

expect test_ids(Untested) == []

expect test_ids(TestId("finish")) == ["finish"]

expect Ui.placeholder_attrs(NoPlaceholder) == []

expect Ui.placeholder_attrs(Placeholder("Notes")) == [(Placeholder, "Notes")]

expect Ui.bool_of_word("true") == Bool.True

expect Ui.bool_of_word("false") == Bool.False

expect [Bool.True, Bool.False].map(|on| Ui.bool_of_word(Ui.bool_word(on))) == [Bool.True, Bool.False]

expect Ui.sent(Lines, Values.line_limit_word(Default)) == []

expect Ui.sent(Lines, Values.line_limit_word(Between(Ui.LineBounds.from_bounds({ min: 3, max: 6 }) ?? crash "test: 3 is not above 6"))) == [(Lines, "between:3:6")]

# A line range's min is not above its max; one line is a range.
expect [Ui.LineBounds.from_bounds({ min: 4, max: 3 }).is_ok(), Ui.LineBounds.from_bounds({ min: 1, max: 1 }).is_ok()] == [Bool.False, Bool.True]

expect spoken_labels("Tea", |subject, title| "${subject} felt ${title}", ["easy", "good", "hard"]) == "13:Tea felt easy13:Tea felt good13:Tea felt hard"

expect spoken_labels("Tea", |subject, title| "${subject} felt ${title}", []) == ""

# A name a person wrote can hold any text: a line break, a carriage return, a
# colon, digits, a tab, a NUL or a letter of more than one byte each crosses as itself.
expect spoken_labels("Sq\nu\r\n4:t\t\u(0)é", |subject, title| "${subject} ${title}", ["easy", "hard"]) == "18:Sq\nu\r\n4:t\t\u(0)é easy18:Sq\nu\r\n4:t\t\u(0)é hard"

expect [choice_style_attrs(Native(Unnamed), ["a"]), choice_style_attrs(Native(Named("Range")), ["a"])] == [[], [(Name, "Range")]]

expect choice_style_attrs(Colored({ chosen_fill: Label, chosen_ink: Clear, fill: Adaptive({ light: 0x808080, dark: 0x808080 }), ink: Label, spoken: { subject: "Tea", say: |subject, title| "${subject} ${title}" } }), ["hot"]) == [(Labels, "7:Tea hot"), (ChosenFill, "label"), (ChosenInk, "clear"), (Fill, "adaptive:808080:808080"), (Ink, "label")]

expect border_word(Line({ color: Label, width: test_halves(2) })) == "line:1:label"

expect bezel_attrs(CapsuleIcon({ fill: Label, ink: Clear, symbol: "minus" })) == [(Bezel, "capsule-icon"), (Fill, "label"), (Ink, "clear")]

expect [NoIcon, Symbol("minus")].map(icon_word) == ["none", "symbol:minus"]

expect [Default, Semibold, Bold, Heavy].map(|weight| Ui.sent(Weight, Values.weight_word(weight))) == [[], [(Weight, "semibold")], [(Weight, "bold")], [(Weight, "heavy")]]

expect design_word(RoundedMonospacedDigits) == "rounded-monospaced-digits"

expect Ui.sheet_attrs({ detent: Medium, fill: Clear, padding: All(16) }) == [(Detent, "medium"), (Fill, "clear"), (Padding, "16 16 16 16")]

expect [Medium, Large].map(Values.detent_word) == ["medium", "large"]

expect overflow_word(Shrink(test_percent(70))) == "shrink:70"

expect overflow_word(Whole) == "whole"

expect Values.kerning_word(Ui.Kerning.from_points(4) ?? crash "test: 4 points kern") == "4"

# A percent is from 1 to 99; kerning, half points and square points are above none.
expect [0, 1, 99, 100, 255].map(|n| Ui.Percent.from_u8(n).is_ok()) == [Bool.False, Bool.True, Bool.True, Bool.False, Bool.False]
expect [Ui.Kerning.from_points(0).is_ok(), Ui.HalfPoints.from_halves(0).is_ok(), Ui.SquarePoints.from_points(0).is_ok()] == [Bool.False, Bool.False, Bool.False]

expect [1, 4, 5].map(|n| half_points_word(Ui.HalfPoints.from_halves(n) ?? crash "test: half points")) == ["0.5", "2", "2.5"]

expect border_word(Outline({ color: Adaptive({ light: 0x00AA55, dark: 0x00AA55 }), width: Ui.HalfPoints.from_halves(5) ?? crash "test: 2.5 points" })) == "outline:2.5:adaptive:00aa55:00aa55"

expect border_word(Dashed({ color: Clear, width: test_halves(4) })) == "dashed:2:clear"

expect Ui.color_word(Translucent({ light: 0x00AA55, dark: 0x0a0a0a, opacity: test_percent(40) })) == "translucent:00aa55:0a0a0a:40"

expect [Since(1764525000), Until(-5)].map(clock_word) == ["since:1764525000", "until:-5"]

## Test support: `halves` half points, which must be above none.
test_halves : U32 -> Ui.HalfPoints
test_halves = |halves| Ui.HalfPoints.from_halves(halves) ?? crash "test: ${halves.to_str()} half points are none"

## Test support: `percent`, which must be one.
test_percent : U8 -> Ui.Percent
test_percent = |percent| Ui.Percent.from_u8(percent) ?? crash "test: ${percent.to_str()} is not a percent"

## Test support: a field from 0.5 to 50, to the tenth.
tenths : Ui.FieldRange([Tenths])
tenths = Ui.FieldRange.from_bounds({ min: 0.5, max: 50, places: 1 }) ?? crash "test: 0.5 is not above 50"

## Test support: `number`, which `tenths` must hold.
in_tenths : Dec -> Ui.Bounded([Tenths])
in_tenths = |number|
	match Ui.Bounded.from_dec(tenths, number) {
		Ok(fits) => fits
		Err(OutOfRange) => crash "test: ${number.to_str()} does not fit the field"
	}

expect [Ui.decimal_from_sent(tenths, ""), Ui.decimal_from_sent(tenths, "12.5")] == [Empty, Number(in_tenths(12.5))]

expect [Empty, Number(in_tenths(12.5))].map(decimal_presence) == [Absent, Present("12.5")]

# A field holds numbers from its min to its max, to its places: none else.
expect {
	fits = |number| Ui.Bounded.from_dec(tenths, number).is_ok()
	[0.5, 1, 12.3, 50].all(fits) and ![0, 0.4, 12.34, 50.1, -1].any(fits)
}

# A range's min is not above its max; a range of one number holds only it.
expect {
	one : Ui.FieldRange([Whole])
	one = Ui.FieldRange.from_bounds({ min: 2, max: 2, places: 0 }) ?? crash "test: 2 is not above 2"
	Ui.FieldRange.from_bounds({ min: 3, max: 2, places: 0 }).is_err() and Ui.Bounded.from_dec(one, 2).is_ok() and Ui.Bounded.from_dec(one, 3).is_err()
}

# A range is sent as its min, max and places, each bound as Roc writes a `Dec`, a minus included.
expect {
	signed : Ui.FieldRange([Signed])
	signed = Ui.FieldRange.from_bounds({ min: -10, max: 10.25, places: 2 }) ?? crash "test: -10 is not above 10.25"
	(range_word(signed), range_word(tenths)) == ("-10.0:10.25:2", "0.5:50.0:1")
}

# More than 18 places is finer than a `Dec`; 18 places hold a number of any size in range.
expect {
	fine : Ui.FieldRange([Fine])
	fine = Ui.FieldRange.from_bounds({ min: 0, max: 100000, places: 18 }) ?? crash "test: 18 places are a Dec's"
	Ui.FieldRange.from_bounds({ min: 0, max: 1, places: 30 }) == Err(TooFine) and Ui.Bounded.from_dec(fine, 99999.123456789012345678).is_ok()
}

# A number far beyond the range (10^19) leaves the field empty, without overflowing.
expect Ui.decimal_from_dec(tenths, 10000000000000000000) == Empty

# A number the field cannot hold (stored before it was bounded) leaves it empty.
expect [Ui.decimal_from_dec(tenths, 12.34), Ui.decimal_from_dec(tenths, 12.3)] == [Empty, Number(in_tenths(12.3))]

expect Ui.decimal_field_attrs(tenths, Empty, {}) == [(Range, "0.5:50.0:1"), (TextStyle, "body"), (FontSize, "standard"), (Design, "proportional")].concat(Ui.frame_attrs({ width: Auto, height: Auto }))

expect Ui.decimal_field_attrs(tenths, Number(in_tenths(12.5)), { placeholder: Placeholder("0"), font: Fixed(30), weight: Heavy, design: RoundedMonospacedDigits }) == [(Range, "0.5:50.0:1"), (Number, "12.5"), (Placeholder, "0"), (TextStyle, "body"), (FontSize, "30"), (Weight, "heavy"), (Design, "rounded-monospaced-digits")].concat(Ui.frame_attrs({ width: Auto, height: Auto }))

expect points_word([{ at: 1764528000, value: 82.4 }, { at: 1764614400, value: 82.36666666666667 }]) == "1764528000:82.4 1764614400:82.36666666666667"

expect points_word([]) == ""

expect Ui.chart_attrs({ x_label: "Day", y_label: "m", scale: Fitted, height: 140 }) == [(XLabel, "Day"), (YLabel, "m"), (Scale, "fitted"), (Height, "140")]

expect Ui.chart_line_attrs([], { color: Clear, shape: Smooth, series: Named("7-day") }) == [(Points, ""), (Color, "clear"), (Shape, "smooth"), (Series, "7-day")]

expect Ui.chart_line_attrs([], { color: Clear, shape: Steps }) == [(Points, ""), (Color, "clear"), (Shape, "steps")]

expect [Standard, Area(Ui.SquarePoints.from_points(24) ?? crash "test: 24 square points")].map(dot_size_word) == ["standard", "24"]

expect [Unnamed, Named("Time range")].map(choice_name_attrs) == [[], [(Name, "Time range")]]

expect Ui.color_word(Translucent({ light: 0x00AA55, dark: 0x00AA55, opacity: test_percent(50) })) == "translucent:00aa55:00aa55:50"

expect Ui.tab_attrs({ title: "Notes", symbol: "note.text" }) == [(Title, "Notes"), (Symbol, "note.text")]

expect Ui.tab_bar_attrs("Notes", { tint: Adaptive({ light: 0x336699, dark: 0x336699 }), background: Adaptive({ light: 0xFAFAFA, dark: 0x121212 }) }) == [(Value, "Notes"), (Tint, "adaptive:336699:336699"), (Background, "adaptive:fafafa:121212"), (Design, "rounded")]

expect Ui.alert_attrs({ title: "Discard this draft?", message: "Nothing in it will be kept.", action: "Discard", cancel: "Cancel" }) == [(Title, "Discard this draft?"), (Message, "Nothing in it will be kept."), (Action, "Discard"), (Cancel, "Cancel")]

# A box's opacity: none sent for `Default`, all of it; a percent as `translucent:`.
expect Ui.sent(Opacity, Values.opacity_word(Default)) == []
expect Ui.sent(Opacity, Values.opacity_word(Translucent(test_percent(40)))) == [(Opacity, "translucent:40")]
expect Ui.box_attrs({ opacity: Translucent(test_percent(50)) }).last() == Ok((Opacity, "translucent:50"))
expect Ui.box_attrs({}).any(|(name, _)| name == Opacity or name == Backdrop) == Bool.False
expect Ui.box_attrs({ backdrop: Frosted }).last() == Ok((Backdrop, "frosted"))
