## The SwiftUI the host draws, named once. Each entry is a SwiftUI symbol and the names Roc and
## the host give it; Resolve refuses one the symbol graph lacks, has only after iOS 18, or has
## deprecated. SwiftUI's names win: a member's tag, wire word and Swift case all come from its
## Swift name, and "not set" is the one tag `Default`, which sends no attribute.
##
## Part of the generator of packages/ui's vocabulary, which is cut down from Luke Boswell's
## roc-native-macos, platform/Ui.roc at 1b4142f
## (https://github.com/lukewilliamboswell/roc-native-macos; Copyright © 2026 Luke Boswell;
## Universal Permissive License v1.0, UPL-1.0, LICENSES/UPL-1.0.txt).
Spec := [].{

	## A SwiftUI value type the host draws some members of.
	Value : {
		## Its path in the graph: `["Font", "Weight"]`.
		swift : List(Str),

		## Its union's name in Values.roc (Ui.roc aliases it).
		roc : Str,

		## Its enum's name in RocGenerated.swift.
		host : Str,

		## One line of doc, ours; Resolve refuses an empty one.
		doc : Str,

		## The members the host draws, in the union's order (after `Default`, when there is one).
		members : List(Spec.Member),

		## Whether it may be left not set.
		absent : Spec.Absent,
	}

	## Whether a value may be left not set: `AlwaysSent`; or `DefaultSendsNothing`, its union's
	## first tag is `Default` (the rulings: one name for not set), which sends no attribute.
	Absent : [AlwaysSent, DefaultSendsNothing]

	## A member under its Swift name: `semibold` is tag `Semibold`, word `semibold`, case
	## `semibold`.
	Member : Str

	Vocabulary : { values : List(Spec.Value), modifiers : List(Spec.Modifier), elements : List(Spec.Element) }

	## A SwiftUI modifier the host applies, sent as the one attribute `attr`.
	Modifier : {
		## Its path in the graph: `["View", "lineLimit(_:)"]`.
		swift : List(Str),

		## The attribute it is sent as: `lines`.
		attr : Str,

		## One line of doc, ours; Resolve refuses an empty one.
		doc : Str,

		## How it is sent.
		sending : Spec.Sending,
	}

	## How a modifier is sent:
	## - `Always` (rule 1): by the overload whose parameter is `takes`, always, as a struct of
	##   whole points;
	## - `WhenSent` (rule 15): by the overload whose parameter is `takes`, a `CGFloat`, only when
	##   an app sets it (Roc's `Draw` sends it), as whole points; without it nothing is applied;
	## - `WhenSet`: only when set. Its union (`roc`, `host`) starts with `Default`, which sends no
	##   attribute, and the host then applies nothing (`NotApplied`) or calls the overload taking
	##   `takes`, an optional, with `nil` (`NilOverload`); each other tag is an overload with a
	##   payload, in the union's order.
	Sending : [Always(Spec.Always), WhenSet(Spec.WhenSet), WhenSent(Spec.WhenSent)]

	## A modifier always sent, as `Sending` says: the type of the overload's one parameter as
	## Swift spells it (`takes`), a struct of whole points (`EdgeInsets`) made by the initializer
	## at `from`: `Edges` in Roc, `Insets` on the host. Each of the initializer's parameters is a
	## `CGFloat`, a field of whole points (a `U32` in Roc, a `Double` on the host, decimal digits
	## on the wire).
	Always : { takes : Str, roc : Str, host : Str, from : List(Str) }

	## A modifier sent only when an app sends it, as `Sending` says: the type of the overload's
	## one parameter as Swift spells it (`takes`, a `CGFloat`), whole points at least `least`,
	## its word the bare digits: `roc` in Roc, made only by its `from_points`; `host` on the
	## host, read only when sent (`nil` without it, and then not applied), and applied by a
	## method on the modifier's owner, the path's first part (`Text`), whose SwiftUI method
	## returns the owner.
	WhenSent : { takes : Str, roc : Str, host : Str, least : U32 }

	## A modifier sent only when set, as `Sending` says.
	WhenSet : { roc : Str, host : Str, on_default : [NotApplied, NilOverload({ takes : Str })], overloads : List(Spec.Overload) }

	## The one tag that means not set, first in each union that may be left not set; it sends no
	## attribute (the rulings: one name for not set).
	not_set : Str
	not_set = "Default"

	## An overload sent with a payload: the type of its one parameter as Swift spells it
	## (`ClosedRange<Int>`), its tag, and the rule that turns the type into Roc's and the host's:
	## - `Fraction`: a `Double` from 0 to 1, exclusive, as a whole percent from 1 to 99;
	## - `WholeRange`: a `ClosedRange<Int>`, as its least and greatest, the least not above the
	##   greatest, each whole (a `ClosedRange<UInt32>` on the host).
	Overload : { takes : Str, tag : Str, shape : [Fraction({ roc : Str, host : Str }), WholeRange({ roc : Str })] }

	## A SwiftUI view the host draws, built by one of its initializers: an element of the view,
	## its props in Roc (a record of fields, each with its default) and on the host (a struct
	## parsed from its attributes), its builder, and SwiftUI's call.
	Element : {
		## Its initializer: `["HStack", "init(alignment:spacing:content:)"]`, the one there.
		swift : Spec.Init,

		## The name of the host's call of SwiftUI's view, a method on its props (`stack`), one for
		## each initializer it calls, overloaded (`button`).
		method : Str,

		## Its tag in the view: `ui-hstack`.
		tag : Str,

		## Its builder's name in Roc: `hstack`.
		builder : Str,

		## Its props' name, in Elements.roc and RocGenerated.swift: `HStackProps`.
		props : Str,

		## One line of doc for its props, ours; Resolve refuses an empty one.
		doc : Str,

		## One line of doc for its builder, ours; Resolve refuses an empty one.
		builder_doc : Str,

		## Its props' fields in Roc, in order, each sent as its attributes.
		fields : List(Spec.Field),

		## Its props' fields on the host, in order.
		host_fields : List(Spec.HostField),

		## What it shows.
		shows : Spec.Shows,

		## What it tells Roc.
		tells : Spec.Tells,

		## The parameters our own fields fill, each by a Swift expression (rule 13).
		fed : List(Spec.Fed),

		## The `String` parameters with no default its builder is given (rule 16).
		arguments : List(Spec.Argument),
	}

	## A `String` parameter with no default (rule 16): given to the builder before its props, in
	## order, sent as the attribute `attr` (an `AttrName` tag), and held by the host's props under
	## the parameter's label (`systemName`).
	Argument : { label : Str, attr : Str }

	## An initializer by its path in the graph, and which of the overloads there it is.
	Init : { path : List(Str), takes : Spec.Takes }

	## Which overload: `Sole`, the path names one; or `First(type)`, the one there whose first
	## parameter's type is `type` as Swift spells it, a generic as its constraint
	## (`S: StringProtocol`). Resolve refuses a path that names none, or several.
	Takes : [Sole, First(Str)]

	## A field of an element's props in Roc:
	## - `Param`: one of its initializer's parameters, by its `label`, held in the field `field`
	##   and sent as the attribute `attr` (an `AttrName` tag), as the rule `value` says, its
	##   default SwiftUI's own or ours;
	## - `Ours`: a field of our own (`roc`, its type, with its `default`), whose attributes are
	##   the Roc expression `attrs` over the props `p`, spliced in as written: where generation
	##   stops, a composition of SwiftUI calls (`Distribution`'s frames, `Length`'s).
	Field : [
		Param({ label : Str, field : Str, attr : Str, value : Spec.ParamAs, default : Spec.Default }),
		Ours({ field : Str, roc : Str, default : Str, attrs : Str }),
	]

	## How a parameter's type is held:
	## - `ValueOf`: as the value type of the spec whose `roc` this names, which must be the
	##   parameter's type;
	## - `OptionalPoints`: a `CGFloat?` as a union (`roc` in Roc, `host` on the host) whose
	##   `Default` is `nil` and sends nothing, and whose `tag` holds whole points, sent bare.
	ParamAs : [ValueOf(Str), OptionalPoints({ roc : Str, host : Str, tag : Str })]

	## A field's default: `SwiftUIs`, the parameter's default in the graph (`= .center` is
	## `Center`, `= nil` `Default`), refused where the graph gives none; or `Ours`, a Roc
	## expression of the field's type.
	Default : [SwiftUIs, Ours(Str)]

	## A field of an element's props on the host, with one line of doc: `FromParam`, a `Param`
	## field, by its `field`; or `OursHost`, a field of our own, its Swift type `swift` and its
	## parse `parse`, an expression over `read`, an `inout Attributes`.
	HostField : [FromParam({ field : Str, doc : Str }), OursHost({ field : Str, swift : Str, parse : Str, doc : Str })]

	## What an element shows: `Holds`, children, its initializer's `content` view builder (a list
	## in Roc, a `@ViewBuilder` closure on the host); `Titled`, a text child, its initializer's
	## unlabelled `S: StringProtocol` title (a `String` on the host), and the other initializers
	## its host may call too (`also`, each taking the same props fields and closure:
	## `Button.init(role:action:label:)`); or `Bare`, neither.
	Shows : [Holds, Titled({ also : List(Spec.Init) }), Bare]

	## What it tells Roc: `Silent`, nothing; `Sends`, its closure `label` (of no arguments,
	## returning `Void`) as a message, on the event that is `label`'s word (SwiftUI's names win),
	## its route held under `route` in the host's element case (`tap`); or `Binds`, its
	## initializer's `label: Binding<T>` as the value shown and a message made of a new value
	## (rule 14). The attribute holding the value and the event carrying a change are both
	## `label`'s word (`text`, `is-on`). `T` is `value`'s. A binding's route is always `change` in
	## the host's element case (`.toggle(…, isOn: Bool, change: Route)`), where `Sends` names its
	## own.
	Tells : [Silent, Sends({ label : Str, route : Str }), Binds({ label : Str, value : Spec.Bound })]

	## A bound value's type: `Text`, a `String` (sent as is); `Flag`, a `Bool` (`true` or
	## `false`).
	Bound : [Text, Flag]

	## A parameter our own fields fill (rule 13): `param`, its label (an unlabelled one by its
	## internal name, `title`), and `swift`, a Swift expression over the props (`self`) the host
	## passes, which swiftc checks: where SwiftUI's parameter is a composition of ours
	## (`alignment.horizontal`: `Fill` is ours) or a constant (`.vertical`).
	Fed : { param : Str, swift : Str }

	## SwiftUI's views that none is generated for, and why.
	by_hand : List({ name : Str, why : Str })
	by_hand = [
		{ name: "Text", why: "drawn by hand: `Draw.text`" },
		{ name: "TabView", why: "drawn by hand: `Draw.tab_bar`" },
		{ name: "NavigationStack", why: "drawn by hand: `Draw.navigation`" },
		{ name: "NavigationSplitView", why: "its columns are more than one group of views" },
		{ name: "NavigationLink", why: "pages are Roc's to push: `Draw.navigation`" },
		{ name: "EmptyView", why: "an empty list draws nothing" },
		{ name: "DefaultDocumentGroupLaunchActions", why: "for a document app, which Roc cannot make" },
		{ name: "NewDocumentButton", why: "for a document app, which Roc cannot make" },
		{ name: "RenameButton", why: "it needs a rename action of SwiftUI's environment" },
		{ name: "EditButton", why: "it changes an edit mode Roc would not hear of" },
	]

	## SwiftUI's modifiers that none is generated for, and why.
	modifiers_by_hand : List({ name : Str, why : Str })
	modifiers_by_hand = [
		{ name: "equatable", why: "Roc already leaves as it is what did not change" },
		{ name: "onChange", why: "a change is Roc's to know: it is in `update`" },
		{ name: "modifier", why: "it takes a modifier written in Swift" },
		{ name: "body", why: "it is how a Swift modifier is written" },
		{ name: "onDisappear", why: "a view Roc takes away is gone before SwiftUI says so, and Roc knew it: it is in `update`" },
		{ name: "coordinateSpace", why: "only Swift code can read the space it names" },
		{ name: "navigationDocument", why: "for a document app, which Roc cannot make" },
	].concat(
		["fileDialogBrowserOptions", "fileDialogConfirmationLabel", "fileDialogCustomizationID", "fileDialogDefaultDirectory", "fileDialogImportsUnresolvedAliases", "fileDialogMessage", "fileExporterFilenameLabel"].map(
			|name| { name, why: "of SwiftUI's file dialogs, which a platform opens as an effect" },
		),
	)

	spec : Spec.Vocabulary
	spec = {
		values: [
			{ swift: ["Font", "Weight"], roc: "Weight", host: "Weight", doc: "A weight over the text style's.", members: ["semibold", "bold", "heavy"], absent: DefaultSendsNothing },
			{ swift: ["Font", "TextStyle"], roc: "TextStyle", host: "TextStyle", doc: "The system's text styles the host draws.", members: ["largeTitle", "title2", "headline", "body", "subheadline", "footnote"], absent: AlwaysSent },
			{ swift: ["HorizontalAlignment"], roc: "BoxAlign", host: "BoxAlign", doc: "Where a box places its child across its width.", members: ["leading", "center", "trailing"], absent: AlwaysSent },
			{ swift: ["ButtonRole"], roc: "ButtonRole", host: "Role", doc: "What a button means: an ordinary action, or one that destroys something.", members: ["destructive"], absent: DefaultSendsNothing },
			{ swift: ["PresentationDetent"], roc: "Detent", host: "Detent", doc: "How tall a sheet stands: about half the screen, or nearly all of it.", members: ["medium", "large"], absent: AlwaysSent },
			{ swift: ["VerticalAlignment"], roc: "VerticalAlign", host: "VerticalAlign", doc: "Where a horizontal stack places its children across its height.", members: ["top", "center", "firstTextBaseline"], absent: AlwaysSent },
		],
		modifiers: [
			{ swift: ["View", "padding(_:)"], attr: "padding", doc: "Each edge of an inset, in points.", sending: Always({ takes: "EdgeInsets", roc: "Edges", host: "Insets", from: ["EdgeInsets", "init(top:leading:bottom:trailing:)"] }) },
			{ swift: ["Text", "kerning(_:)"], attr: "kerning", doc: "How many points further apart than the font sets them a text's letters stand.", sending: WhenSent({ takes: "CGFloat", roc: "Kerning", host: "Kerning", least: 1 }) },
			{ swift: ["View", "lineLimit(_:)"], attr: "lines", doc: "How many lines a text area shows.", sending: WhenSet({ roc: "LineLimit", host: "LineLimit", on_default: NilOverload({ takes: "Int?" }), overloads: [{ takes: "ClosedRange<Int>", tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }] }) },
			{ swift: ["View", "opacity(_:)"], attr: "opacity", doc: "How much of an element shows over what is behind it.", sending: WhenSet({ roc: "Opacity", host: "Opacity", on_default: NotApplied, overloads: [{ takes: "Double", tag: "Translucent", shape: Fraction({ roc: "Percent", host: "Percent" }) }] }) },
		],
		elements: [
			{
				swift: { path: ["HStack", "init(alignment:spacing:content:)"], takes: Sole },
				method: "stack",
				tag: "ui-hstack",
				builder: "hstack",
				props: "HStackProps",
				doc: "How a horizontal stack lays out its children.",
				builder_doc: "Children side by side, laid out by `props`.",
				fields: [
					Param({ label: "spacing", field: "spacing", attr: "Spacing", value: OptionalPoints({ roc: "Spacing", host: "Spacing", tag: "Points" }), default: Ours("Points(8)") }),
					Ours({ field: "padding", roc: "Ui.Insets", default: "Zero", attrs: "[(Padding, Ui.insets_word(p.padding))]" }),
					Param({ label: "alignment", field: "alignment", attr: "Alignment", value: ValueOf("VerticalAlign"), default: SwiftUIs }),
					Ours({ field: "distribution", roc: "Ui.Distribution", default: "Gravity", attrs: "[(Distribution, Ui.distribution_word(p.distribution))]" }),
					# `width` sends nothing of its own: `height`'s `Ui.frame_attrs` sends both.
					Ours({ field: "width", roc: "Ui.Length", default: "Auto", attrs: "[]" }),
					Ours({ field: "height", roc: "Ui.Length", default: "Auto", attrs: "Ui.frame_attrs({ width: p.width, height: p.height })" }),
				],
				host_fields: [
					FromParam({ field: "spacing", doc: "The room between its children; `nil`, the phone's own." }),
					OursHost({ field: "padding", swift: "Insets", parse: "read.insets(\"padding\")", doc: "The room inside its edges." }),
					FromParam({ field: "alignment", doc: "How its children line up across." }),
					OursHost({ field: "distribution", swift: "Distribution", parse: "read.word(\"distribution\")", doc: "How it shares its width among its children." }),
					OursHost({ field: "frame", swift: "Frame", parse: "read.frame()", doc: "Its width and height." }),
				],
				shows: Holds,
				tells: Silent,
				fed: [],
				arguments: [],
			},
			{
				swift: { path: ["Button", "init(_:role:action:)"], takes: First("S: StringProtocol") },
				method: "button",
				tag: "ui-button",
				builder: "button",
				props: "ButtonProps",
				doc: "A button's looks and what it means.",
				builder_doc: "A button titled `title`: a tap sends `msg`.",
				fields: [
					# `role`'s `Default` sends no attribute, and the host's `role: Role?` is `nil` then.
					Param({ label: "role", field: "role", attr: "Role", value: ValueOf("ButtonRole"), default: Ours("Default") }),
					Ours({ field: "enabled", roc: "Bool", default: "Bool.True", attrs: "[(Enabled, Ui.bool_word(p.enabled))]" }),
					Ours({ field: "bezel", roc: "Ui.Bezel", default: "Borderless", attrs: "Ui.bezel_attrs_all(p.bezel)" }),
					Ours({ field: "test_id", roc: "Ui.TestId", default: "Untested", attrs: "Ui.test_attrs(p.test_id)" }),
					# `width` sends nothing of its own: `height`'s `Ui.frame_attrs` sends both.
					Ours({ field: "width", roc: "Ui.Length", default: "Auto", attrs: "[]" }),
					Ours({ field: "height", roc: "Ui.Length", default: "Auto", attrs: "Ui.frame_attrs({ width: p.width, height: p.height })" }),
				],
				host_fields: [
					OursHost({ field: "enabled", swift: "Enabled", parse: "read.word(\"enabled\")", doc: "Whether it can be tapped." }),
					OursHost({ field: "bezel", swift: "Bezel", parse: "read.bezel()", doc: "How it is drawn." }),
					FromParam({ field: "role", doc: "What it means: `nil`, an ordinary action, or one that destroys something." }),
					OursHost({ field: "testID", swift: "TestID", parse: "read.testID()", doc: "The name UI tests find it by." }),
					OursHost({ field: "frame", swift: "Frame", parse: "read.frame()", doc: "Its width and height." }),
				],
				shows: Titled({ also: [{ path: ["Button", "init(role:action:label:)"], takes: Sole }] }),
				tells: Sends({ label: "action", route: "tap" }),
				fed: [],
				arguments: [],
			},
			{
				swift: { path: ["TextField", "init(_:text:axis:)"], takes: First("S: StringProtocol") },
				method: "field",
				tag: "ui-text-area",
				builder: "text_area",
				props: "TextAreaProps",
				doc: "A text area's looks: its placeholder, lines and frame, in the plain face, the only one the host draws there.",
				builder_doc: "A text area showing `value`: each edit sends the message `made` makes of the text.",
				fields: [
					# The face is always the plain one: `design` is sent with the placeholder, and
					# the host checks it.
					Ours({ field: "placeholder", roc: "Ui.Placeholder", default: "NoPlaceholder", attrs: "[(Design, \"proportional\")].concat(Ui.placeholder_attrs(p.placeholder))" }),
					Ours({ field: "lines", roc: "Ui.LineLimit", default: "Default", attrs: "Ui.sent(Lines, Values.line_limit_word(p.lines))" }),
					Ours({ field: "test_id", roc: "Ui.TestId", default: "Untested", attrs: "Ui.test_attrs(p.test_id)" }),
					# `width` sends nothing of its own: `height`'s `Ui.frame_attrs` sends both.
					Ours({ field: "width", roc: "Ui.Length", default: "Fill", attrs: "[]" }),
					Ours({ field: "height", roc: "Ui.Length", default: "AtLeast(96)", attrs: "Ui.frame_attrs({ width: p.width, height: p.height })" }),
				],
				host_fields: [
					OursHost({ field: "placeholder", swift: "Placeholder", parse: "read.placeholderInProportional()", doc: "What it shows while it is empty." }),
					OursHost({ field: "lines", swift: "LineLimit?", parse: "read.lineLimit()", doc: "How many lines it shows; `nil`, as many as its frame allows." }),
					OursHost({ field: "testID", swift: "TestID", parse: "read.testID()", doc: "The name UI tests find it by." }),
					OursHost({ field: "frame", swift: "Frame", parse: "read.frame()", doc: "Its width and height." }),
				],
				fed: [{ param: "title", swift: "placeholder.text" }, { param: "axis", swift: ".vertical" }],
				arguments: [],
				shows: Bare,
				tells: Binds({ label: "text", value: Text }),
			},
			{
				swift: { path: ["VStack", "init(alignment:spacing:content:)"], takes: Sole },
				method: "stack",
				tag: "ui-vstack",
				builder: "vstack",
				props: "VStackProps",
				doc: "How a vertical stack lays out its children.",
				builder_doc: "Children one above the other, laid out by `props`.",
				fields: [
					Param({ label: "spacing", field: "spacing", attr: "Spacing", value: OptionalPoints({ roc: "Spacing", host: "Spacing", tag: "Points" }), default: Ours("Points(8)") }),
					Ours({ field: "padding", roc: "Ui.Insets", default: "Zero", attrs: "[(Padding, Ui.insets_word(p.padding))]" }),
					# Ours: SwiftUI's `HorizontalAlignment`, or `Fill` (leading, each child as wide as
					# the stack).
					Ours({ field: "alignment", roc: "Ui.HorizontalAlign", default: "Leading", attrs: "[(Alignment, Ui.horizontal_align_word(p.alignment))]" }),
					Ours({ field: "distribution", roc: "Ui.Distribution", default: "Gravity", attrs: "[(Distribution, Ui.distribution_word(p.distribution))]" }),
					# `width` sends nothing of its own: `height`'s `Ui.frame_attrs` sends both.
					Ours({ field: "width", roc: "Ui.Length", default: "Auto", attrs: "[]" }),
					Ours({ field: "height", roc: "Ui.Length", default: "Auto", attrs: "Ui.frame_attrs({ width: p.width, height: p.height })" }),
				],
				host_fields: [
					FromParam({ field: "spacing", doc: "The room between its children; `nil`, the phone's own." }),
					OursHost({ field: "padding", swift: "Insets", parse: "read.insets(\"padding\")", doc: "The room inside its edges." }),
					OursHost({ field: "alignment", swift: "HorizontalAlign", parse: "read.word(\"alignment\")", doc: "How its children line up across, or fill its width." }),
					OursHost({ field: "distribution", swift: "Distribution", parse: "read.word(\"distribution\")", doc: "How it shares its height among its children." }),
					OursHost({ field: "frame", swift: "Frame", parse: "read.frame()", doc: "Its width and height." }),
				],
				fed: [{ param: "alignment", swift: "alignment.horizontal" }],
				arguments: [],
				shows: Holds,
				tells: Silent,
			},
			{
				swift: { path: ["Spacer", "init(minLength:)"], takes: Sole },
				method: "spacer",
				tag: "ui-spacer",
				builder: "spacer",
				props: "SpacerProps",
				doc: "A spacer's looks: none of its own; it takes what its stack has left.",
				builder_doc: "Empty room, taking what its stack has left.",
				fields: [],
				host_fields: [],
				fed: [],
				arguments: [],
				shows: Bare,
				tells: Silent,
			},
			{
				swift: { path: ["Image", "init(systemName:)"], takes: Sole },
				method: "image",
				tag: "ui-symbol",
				builder: "symbol",
				props: "SymbolProps",
				doc: "How an SF Symbol looks: sized as a text style, its weight, its colour.",
				builder_doc: "The SF Symbol `system_name`, as a glyph in a text style's size. VoiceOver does not read it.",
				arguments: [{ label: "systemName", attr: "SystemName" }],
				fields: [
					Ours({ field: "style", roc: "Ui.TextStyle", default: "Body", attrs: "[(TextStyle, Values.text_style_word(p.style))]" }),
					Ours({ field: "weight", roc: "Ui.Weight", default: "Default", attrs: "Ui.sent(Weight, Values.weight_word(p.weight))" }),
					Ours({ field: "color", roc: "Ui.Color", default: "Label", attrs: "[(Color, Ui.color_word(p.color))]" }),
				],
				host_fields: [
					OursHost({ field: "style", swift: "TextStyle", parse: "read.word(\"text-style\")", doc: "The text style whose size it takes." }),
					OursHost({ field: "weight", swift: "Weight?", parse: "read.optionalWord(\"weight\")", doc: "Its weight; `nil`, the style's own." }),
					OursHost({ field: "color", swift: "RocColor", parse: "read.color(\"color\")", doc: "Its colour." }),
				],
				fed: [],
				shows: Bare,
				tells: Silent,
			},
			{
				swift: { path: ["ScrollView", "init(_:content:)"], takes: Sole },
				method: "scroll",
				tag: "ui-scroll",
				builder: "scroll",
				props: "ScrollProps",
				doc: "How a vertical scroll lays out what it scrolls: the room between its children, inside its edges, and its frame.",
				builder_doc: "Children one above the other in a vertical scroll, laid out by `props`.",
				fields: [
					# `opening-height` is the height a macOS window opens at (a phone's screen has
					# none): always 240, sent before the spacing.
					Ours({ field: "spacing", roc: "Ui.Spacing", default: "Points(8)", attrs: "[(OpeningHeight, \"240\")].concat(Ui.sent(Spacing, Values.spacing_word(p.spacing)))" }),
					Ours({ field: "padding", roc: "Ui.Insets", default: "Zero", attrs: "[(Padding, Ui.insets_word(p.padding))]" }),
					# `width` sends nothing of its own: `height`'s `Ui.frame_attrs` sends both.
					Ours({ field: "width", roc: "Ui.Length", default: "Fill", attrs: "[]" }),
					Ours({ field: "height", roc: "Ui.Length", default: "AtLeast(80)", attrs: "Ui.frame_attrs({ width: p.width, height: p.height })" }),
				],
				host_fields: [
					OursHost({ field: "spacing", swift: "Spacing?", parse: "read.spacing()", doc: "The room between its children; `nil`, the phone's own." }),
					OursHost({ field: "padding", swift: "Insets", parse: "read.insets(\"padding\")", doc: "The room inside its edges." }),
					OursHost({ field: "frame", swift: "Frame", parse: "read.frame()", doc: "Its width and height." }),
				],
				fed: [],
				arguments: [],
				shows: Holds,
				tells: Silent,
			},
			{
				swift: { path: ["Toggle", "init(_:isOn:)"], takes: First("S: StringProtocol") },
				method: "toggle",
				tag: "ui-toggle",
				builder: "toggle",
				props: "ToggleProps",
				doc: "A switch's looks.",
				builder_doc: "A switch titled `title`, on when `value`: a flip sends the message `made` makes of the new state.",
				arguments: [],
				fields: [Ours({ field: "test_id", roc: "Ui.TestId", default: "Untested", attrs: "Ui.test_attrs(p.test_id)" })],
				host_fields: [OursHost({ field: "testID", swift: "TestID", parse: "read.testID()", doc: "The name UI tests find it by." })],
				fed: [],
				shows: Titled({ also: [] }),
				tells: Binds({ label: "isOn", value: Flag }),
			},
		],
	}
}
