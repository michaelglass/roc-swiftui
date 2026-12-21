## The generator's tests on the fixture (Fixture.roc) and on a made-up graph, kept apart so no
## module the glue spec runs imports the fixture. `roc test` on this file runs them and every
## module's own expects.
import Fixture
import Gen
import Graph
import Resolve
import Spec

## A graph SwiftUI's never shows (the extraction keeps only symbols available on iOS): a struct
## with a member unavailable on iOS, one with no availability at all, an initializer of no
## parameters, one of a parameter with no default beside its content, and two of a closure:
## one with no role, one whose closure is not the main actor's.
made_up : Str
made_up =
	\\{"symbols": [
	\\{"kind":{"identifier":"swift.struct"},"identifier":{"precise":"s:made"},"pathComponents":["Made"],"names":{"title":"Made"},"declarationFragments":[{"kind":"keyword","spelling":"struct"},{"kind":"text","spelling":" "},{"kind":"identifier","spelling":"Made"}],"availability":[{"domain":"iOS","introduced":{"major":13,"minor":0}}]},
	\\{"kind":{"identifier":"swift.type.property"},"identifier":{"precise":"s:made.gone"},"pathComponents":["Made","gone"],"names":{"title":"gone"},"declarationFragments":[{"kind":"text","spelling":"static let gone: Made"}],"availability":[{"domain":"iOS","isUnconditionallyUnavailable":true}]},
	\\{"kind":{"identifier":"swift.type.property"},"identifier":{"precise":"s:made.kept"},"pathComponents":["Made","kept"],"names":{"title":"kept"},"declarationFragments":[{"kind":"text","spelling":"static let kept: Made"}]},
	\\{"kind":{"identifier":"swift.init"},"identifier":{"precise":"s:made.init"},"pathComponents":["Made","init()"],"names":{"title":"init()"},"declarationFragments":[{"kind":"keyword","spelling":"init"},{"kind":"text","spelling":"()"}],"functionSignature":{}},
	\\{"kind":{"identifier":"swift.init"},"identifier":{"precise":"s:made.init.width"},"pathComponents":["Made","init(width:content:)"],"names":{"title":"init(width:content:)"},"declarationFragments":[{"kind":"keyword","spelling":"init"},{"kind":"text","spelling":"(width: CGFloat, content: () -> Content)"}],"functionSignature":{"parameters":[{"name":"width","declarationFragments":[{"kind":"text","spelling":"width: CGFloat"}]},{"name":"content","declarationFragments":[{"kind":"text","spelling":"content: () -> Content"}]}]}},
	\\{"kind":{"identifier":"swift.init"},"identifier":{"precise":"s:made.init.action"},"pathComponents":["Made","init(action:)"],"names":{"title":"init(action:)"},"declarationFragments":[{"kind":"keyword","spelling":"init"},{"kind":"text","spelling":"(action: @escaping @MainActor () -> Void)"}],"functionSignature":{"parameters":[{"name":"action","declarationFragments":[{"kind":"text","spelling":"action: @MainActor () -> Void"}]}]}},
	\\{"kind":{"identifier":"swift.init"},"identifier":{"precise":"s:made.init.role.action"},"pathComponents":["Made","init(role:action:)"],"names":{"title":"init(role:action:)"},"declarationFragments":[{"kind":"keyword","spelling":"init"},{"kind":"text","spelling":"(role: ButtonRole?, action: @escaping () -> Void)"}],"functionSignature":{"parameters":[{"name":"role","declarationFragments":[{"kind":"text","spelling":"role: ButtonRole?"}]},{"name":"action","declarationFragments":[{"kind":"text","spelling":"action: () -> Void"}]}]}},
	\\{"kind":{"identifier":"swift.init"},"identifier":{"precise":"s:odd.init.role.action"},"pathComponents":["Odd","init(role:action:)"],"names":{"title":"init(role:action:)"},"declarationFragments":[{"kind":"keyword","spelling":"init"},{"kind":"text","spelling":"(role: Int, action: @escaping @MainActor () -> Void)"}],"functionSignature":{"parameters":[{"name":"role","declarationFragments":[{"kind":"text","spelling":"role: Int"}]},{"name":"action","declarationFragments":[{"kind":"text","spelling":"action: @MainActor () -> Void"}]}]}},
	\\{"kind":{"identifier":"swift.init"},"identifier":{"precise":"s:odd.init.title.sub"},"pathComponents":["Odd","init(_:_:role:action:)"],"names":{"title":"init(_:_:role:action:)"},"declarationFragments":[{"kind":"keyword","spelling":"init"},{"kind":"text","spelling":"<S>(_ title: S, _ sub: S, role: ButtonRole?, action: @escaping @MainActor () -> Void) where S : StringProtocol"}],"functionSignature":{"parameters":[{"name":"title","declarationFragments":[{"kind":"text","spelling":"title: S"}]},{"name":"sub","declarationFragments":[{"kind":"text","spelling":"sub: S"}]},{"name":"role","declarationFragments":[{"kind":"text","spelling":"role: ButtonRole?"}]},{"name":"action","declarationFragments":[{"kind":"text","spelling":"action: @MainActor () -> Void"}]}]}},
	\\{"kind":{"identifier":"swift.init"},"identifier":{"precise":"s:odd.init.title.curried"},"pathComponents":["Odd","init(_:role:action:)"],"names":{"title":"init(_:role:action:)"},"declarationFragments":[{"kind":"keyword","spelling":"init"},{"kind":"text","spelling":"<S>(_ title: S, role: ButtonRole?, action: @escaping (Int) -> () -> Void) where S : StringProtocol"}],"functionSignature":{"parameters":[{"name":"title","declarationFragments":[{"kind":"text","spelling":"title: S"}]},{"name":"role","declarationFragments":[{"kind":"text","spelling":"role: ButtonRole?"}]},{"name":"action","declarationFragments":[{"kind":"text","spelling":"action: (Int) -> () -> Void"}]}]}}
	\\]}

fixture : List(Graph.Symbol)
fixture = Graph.parse([Fixture.core, Fixture.ui]) ?? []

made : List(Graph.Symbol)
made = Graph.parse([made_up]) ?? []

## Each symbol at a path, as (kind, introduced, standing).
facts = |symbols, path| Graph.at(symbols, path).map(|s| (s.kind, s.introduced, s.standing))

since = |major, minor| Since({ major, minor })

# Graph: kinds and parameters.
expect Graph.members(fixture, ["Font", "Weight"]).map(|s| (s.title, s.kind)) == [("regular", StaticProperty), ("semibold", StaticProperty), ("bold", StaticProperty), ("heavy", StaticProperty), ("black", StaticProperty)]
expect Graph.at(fixture, ["Font", "system(_:design:weight:)"]).map(|s| s.kind) == [StaticMethod([{ label: Unlabelled, name: "style", type: Plain("Font.TextStyle"), default: Required }, { label: Labelled("design"), name: "design", type: Optional("Font.Design"), default: DefaultsTo("nil") }, { label: Labelled("weight"), name: "weight", type: Optional("Font.Weight"), default: DefaultsTo("nil") }])]
expect Graph.at(fixture, ["Button", "init(_:role:action:)"]).map(|s| s.kind).keep_if(|k| k != Init([])).len() == 3
expect
	Graph.at(fixture, ["Button", "init(_:role:action:)"]).map(
		|s|
			match s.kind {
				Init([first, ..]) => first.type
				_ => Plain("")
			},
	)
		== [Plain("LocalizedStringKey"), Plain("LocalizedStringResource"), Generic({ name: "S", conforms: "StringProtocol" })]
expect Graph.at(fixture, ["Button", "init(_:role:action:)"]).keep_if(|s| s.declaration.ends_with("where S : StringProtocol")).map(|s| s.kind) == [Init([{ label: Unlabelled, name: "title", type: Generic({ name: "S", conforms: "StringProtocol" }), default: Required }, { label: Labelled("role"), name: "role", type: Optional("ButtonRole"), default: Required }, { label: Labelled("action"), name: "action", type: Plain("@MainActor () -> Void"), default: Required }])]
expect Graph.at(fixture, ["Button", "init(role:action:label:)"]).map(|s| s.kind) == [Init([{ label: Labelled("role"), name: "role", type: Optional("ButtonRole"), default: Required }, { label: Labelled("action"), name: "action", type: Plain("@MainActor () -> Void"), default: Required }, { label: Labelled("label"), name: "label", type: Plain("() -> Label"), default: Required }])]
expect Graph.at(fixture, ["Font", "Weight"]).map(|s| s.kind) == [Struct]
expect Graph.at(fixture, ["Font", "TextStyle", "largeTitle"]).map(|s| (s.title, s.kind)) == [("largeTitle", EnumCase)]
expect Graph.at(made, ["Made", "init()"]).map(|s| s.kind) == [Init([])]
expect Graph.at(fixture, ["Font", "Design", "default"]).map(|s| s.declaration) == ["case `default`"]

# Graph: availability, from the iOS entry and the `*` entry.
expect facts(fixture, ["Font", "Weight", "bold"]) == [(StaticProperty, since(13, 0), Current)]
expect facts(fixture, ["ButtonRole", "confirm"]) == [(StaticProperty, since(26, 0), Current)]
expect facts(fixture, ["ScrollPhase", "idle"]) == [(EnumCase, since(18, 0), Current)]
expect facts(fixture, ["ContentToolbarPlacement", "tabViewSidebar"]) == [(StaticProperty, since(18, 4), Current)]
expect Graph.at(fixture, ["Font", "system(_:design:)"]).map(|s| s.standing) == [Deprecated]
expect facts(fixture, ["ContentSizeCategory", "small"]) == [(EnumCase, since(13, 0), Deprecated)]
expect facts(fixture, ["UnitCurve", "easeInEaseOut"]) == [(StaticProperty, since(17, 0), Deprecated)]
expect facts(fixture, ["UnitCurve", "easeInOut"]) == [(StaticProperty, since(17, 0), Current)]
expect facts(made, ["Made", "gone"]) == [(StaticProperty, Unstated, Unavailable)]
expect facts(made, ["Made", "kept"]) == [(StaticProperty, Unstated, Current)]

# Resolve.
weight : Spec.Value
weight = { swift: ["Font", "Weight"], roc: "Weight", host: "Weight", doc: "A weight.", members: ["semibold", "bold", "heavy"], absent: AlwaysSent }

## An entry for the value at `swift` with these members.
entry : List(Str), List(Str) -> Spec.Value
entry = |swift, members| { swift, roc: "R", host: "H", doc: "A value.", members, absent: AlwaysSent }

## The words of the one union an entry resolves to, or the refusal.
words : List(Graph.Symbol), Spec.Value -> Try(List(Str), [Refused(Str)])
words = |symbols, value|
	match Resolve.values(symbols, [value]) {
		Ok(unions) => Ok(unions.join_map(|u| u.tags.map(|t| t.word)))
		Err(Refused(why)) => Err(Refused(why))
	}

expect Resolve.values(fixture, [weight]) == Ok([{ roc: "Weight", host: "Weight", swift: "Font.Weight", doc: "A weight.", tags: [{ tag: "Semibold", word: "semibold", swift: "semibold", spelling: Bare }, { tag: "Bold", word: "bold", swift: "bold", spelling: Bare }, { tag: "Heavy", word: "heavy", swift: "heavy", spelling: Bare }], absent: AlwaysSent }])
expect Resolve.values(fixture, [entry(["Font", "TextStyle"], ["largeTitle", "title2"])]).map_ok(|us| us.join_map(|u| u.tags)) == Ok([{ tag: "LargeTitle", word: "large-title", swift: "largeTitle", spelling: Bare }, { tag: "Title2", word: "title2", swift: "title2", spelling: Bare }])
expect Resolve.values(fixture, [entry(["Font", "Design"], ["default", "monospaced"])]).map_ok(|us| us.join_map(|u| u.tags)) == Ok([{ tag: "Default", word: "default", swift: "default", spelling: Backticked }, { tag: "Monospaced", word: "monospaced", swift: "monospaced", spelling: Bare }])
expect words(fixture, entry(["HorizontalAlignment"], ["leading", "listRowSeparatorLeading"])) == Ok(["leading", "list-row-separator-leading"])
expect words(fixture, entry(["ContentMarginPlacement"], ["automatic"])) == Ok(["automatic"])
expect words(made, entry(["Made"], ["kept"])) == Ok(["kept"])

# Resolve: the floor, iOS 18.0, is allowed; 18.4 and 26.0 are after it.
expect words(fixture, entry(["ScrollPhase"], ["idle"])) == Ok(["idle"])
expect words(fixture, entry(["ContentToolbarPlacement"], ["tabViewSidebar"])) == Err(Refused("ContentToolbarPlacement is iOS 18.4, after the floor, iOS 18.0"))
expect words(fixture, entry(["ButtonRole"], ["confirm"])) == Err(Refused("ButtonRole.confirm is iOS 26.0, after the floor, iOS 18.0"))
expect words(fixture, entry(["ButtonRole"], ["destructive"])) == Ok(["destructive"])

# Resolve: deprecated (in the iOS entry or the `*` entry) and unavailable are refused.
expect words(fixture, entry(["UnitCurve"], ["easeInOut", "easeInEaseOut"])) == Err(Refused("UnitCurve.easeInEaseOut is deprecated"))
expect words(fixture, entry(["ContentSizeCategory"], ["small"])) == Err(Refused("ContentSizeCategory is deprecated"))
expect words(made, entry(["Made"], ["gone"])) == Err(Refused("Made.gone is unavailable"))

# Resolve: what the spec gets wrong.
expect words(fixture, { ..weight, members: ["semibld"] }) == Err(Refused("Font.Weight has no member semibld"))
expect words(fixture, { ..weight, members: [] }) == Err(Refused("Font.Weight names no members"))
expect words(fixture, { ..weight, members: ["bold", "heavy", "bold"] }) == Err(Refused("Font.Weight names bold twice"))
expect words(fixture, { ..weight, doc: "" }) == Err(Refused("Font.Weight has no doc"))
expect Resolve.values(fixture, [{ ..weight, absent: NotApplied({ tag: "Default" }) }]).map_ok(|us| us.map(|u| u.absent)) == Ok([NotApplied({ tag: "Default" })])
expect words(fixture, { ..weight, members: ["regular"], absent: NotApplied({ tag: "Regular" }) }) == Err(Refused("Font.Weight has a member Regular, its not-set tag"))
expect words(fixture, { ..weight, swift: ["Font", "Wait"] }) == Err(Refused("SwiftUI has no Font.Wait"))
expect words(fixture, { ..weight, swift: ["Font", "system(_:design:weight:)"] }) == Err(Refused("Font.system(_:design:weight:) is not a struct or an enum"))
expect words(fixture.concat(Graph.at(fixture, ["Font", "Weight", "bold"])), weight) == Err(Refused("Font.Weight.bold names more than one member"))

# Resolve: modifiers.
padding : Spec.Modifier
padding = { swift: ["View", "padding(_:)"], roc: "Edges", host: "Insets", attr: "padding", doc: "Each edge of an inset, in points.", overloads: [{ takes: "EdgeInsets", tag: "Edges", shape: Fields({ roc: "Edges", host: "Insets", from: ["EdgeInsets", "init(top:leading:bottom:trailing:)"] }) }], absent: AlwaysSent }

line_limit : Spec.Modifier
line_limit = { swift: ["View", "lineLimit(_:)"], roc: "LineLimit", host: "LineLimit", attr: "lines", doc: "How many lines a text area shows.", overloads: [{ takes: "Int?", tag: "Default", shape: NilOnly }, { takes: "ClosedRange<Int>", tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }], absent: NotApplied({ tag: "Default" }) }

opacity : Spec.Modifier
opacity = { swift: ["View", "opacity(_:)"], roc: "Opacity", host: "Opacity", attr: "opacity", doc: "How much of an element shows over what is behind it.", overloads: [{ takes: "Double", tag: "Translucent", shape: Fraction({ roc: "Percent", host: "Percent" }) }], absent: NotApplied({ tag: "Default" }) }

expect Resolve.modifiers(fixture, [padding]).is_ok()
expect Resolve.modifiers(fixture, [{ ..line_limit, overloads: [{ takes: "Range<Int>", tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }] }]) == Err(Refused("View.lineLimit(_:) has no overload taking Range<Int>; it takes Int?, PartialRangeFrom<Int>, PartialRangeThrough<Int>, ClosedRange<Int>"))
expect Resolve.modifiers(fixture, [{ ..padding, overloads: [{ takes: "CGFloat", tag: "Edges", shape: Fields({ roc: "Edges", host: "Insets", from: ["EdgeInsets", "init(top:leading:bottom:trailing:)"] }) }] }]) == Err(Refused("View.padding(_:) taking CGFloat: Fields needs EdgeInsets"))

expect Resolve.modifiers(fixture, [padding, line_limit, opacity]) == Ok([
	{ swift: "View.padding(_:)", method: "padding", attr: "padding", doc: "Each edge of an inset, in points.", sending: Always({ roc: "Edges", host: "Insets", swift: "EdgeInsets", fields: ["top", "leading", "bottom", "trailing"] }) },
	{ swift: "View.lineLimit(_:)", method: "lineLimit", attr: "lines", doc: "How many lines a text area shows.", sending: WhenSet({ roc: "LineLimit", host: "LineLimit", default: "Default", on_nil: NilOverload("Int"), param: "limit", payloads: [{ tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }] }) },
	{ swift: "View.opacity(_:)", method: "opacity", attr: "opacity", doc: "How much of an element shows over what is behind it.", sending: WhenSet({ roc: "Opacity", host: "Opacity", default: "Default", on_nil: NotApplied, param: "opacity", payloads: [{ tag: "Translucent", shape: Fraction({ roc: "Percent", host: "Percent" }) }] }) },
])

# Resolve: what a modifier entry gets wrong.
expect Resolve.modifiers(fixture, [{ ..opacity, overloads: [{ takes: "Double", tag: "Translucent", shape: WholeRange({ roc: "R" }) }] }]) == Err(Refused("View.opacity(_:) taking Double: WholeRange needs ClosedRange<Int>"))
expect Resolve.modifiers(fixture, [{ ..line_limit, overloads: [{ takes: "ClosedRange<Int>", tag: "Between", shape: Fraction({ roc: "P", host: "P" }) }] }]) == Err(Refused("View.lineLimit(_:) taking ClosedRange<Int>: Fraction needs Double"))
expect Resolve.modifiers(fixture, [{ ..opacity, overloads: [{ takes: "Double", tag: "Default", shape: NilOnly }] }]) == Err(Refused("View.opacity(_:) taking Double: NilOnly needs an optional"))
expect Resolve.modifiers(fixture, [{ ..line_limit, overloads: [{ takes: "Int?", tag: "Unlimited", shape: NilOnly }, { takes: "ClosedRange<Int>", tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }] }]) == Err(Refused("View.lineLimit(_:): its one NilOnly overload is its not-set tag, Default"))
expect Resolve.modifiers(fixture, [{ ..line_limit, overloads: [{ takes: "Int?", tag: "Default", shape: NilOnly }] }]) == Err(Refused("View.lineLimit(_:) has no overload but its not-set one"))
expect Resolve.modifiers(fixture, [{ ..padding, absent: NotApplied({ tag: "Default" }) }]) == Err(Refused("View.padding(_:): Fields is only for a modifier always sent"))
expect Resolve.modifiers(fixture, [{ ..opacity, absent: AlwaysSent }]) == Err(Refused("View.opacity(_:) is always sent, so it takes one Fields overload, named Opacity and Opacity"))
expect Resolve.modifiers(fixture, [{ ..padding, overloads: [{ takes: "EdgeInsets", tag: "Edges", shape: Fields({ roc: "Edges", host: "Insets", from: ["EdgeInsets", "init(all:)"] }) }] }]) == Err(Refused("SwiftUI has no EdgeInsets.init(all:)"))
expect Resolve.modifiers(fixture, [{ ..padding, swift: ["View", "padded(_:)"] }]) == Err(Refused("SwiftUI has no View.padded(_:) the host may call"))
expect Resolve.modifiers(fixture, [{ ..padding, doc: "" }]) == Err(Refused("View.padding(_:) has no doc"))
expect Resolve.modifiers(fixture, [{ ..opacity, overloads: [{ takes: "Double", tag: "Default", shape: Fraction({ roc: "Percent", host: "Percent" }) }] }]) == Err(Refused("View.opacity(_:) has an overload Default, its not-set tag"))
expect Resolve.modifiers(fixture, [{ ..line_limit, overloads: [{ takes: "Int?", tag: "Default", shape: NilOnly }, { takes: "ClosedRange<Int>", tag: "Default", shape: WholeRange({ roc: "LineBounds" }) }] }]) == Err(Refused("View.lineLimit(_:) names the tag Default twice"))
expect Resolve.modifiers(fixture, [{ ..line_limit, overloads: [{ takes: "ClosedRange<Int>", tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }, { takes: "ClosedRange<Int>", tag: "Within", shape: WholeRange({ roc: "LineBounds" }) }] }]) == Err(Refused("View.lineLimit(_:) names the overload taking ClosedRange<Int> twice"))

# Resolve: elements.
vertical_align : Spec.Value
vertical_align = { swift: ["VerticalAlignment"], roc: "VerticalAlign", host: "VerticalAlign", doc: "Where a horizontal stack places its children across its height.", members: ["top", "center", "firstTextBaseline"], absent: AlwaysSent }

box_align : Spec.Value
box_align = { swift: ["HorizontalAlignment"], roc: "BoxAlign", host: "BoxAlign", doc: "Where a box places its child across its width.", members: ["leading", "center", "trailing"], absent: AlwaysSent }

spacing : Spec.Field
spacing = Param({ label: "spacing", field: "spacing", attr: "Spacing", value: OptionalPoints({ roc: "Spacing", host: "Spacing", nil_tag: "Default", tag: "Points" }), default: Ours("Points(8)") })

alignment : Spec.Field
alignment = Param({ label: "alignment", field: "alignment", attr: "Alignment", value: ValueOf("VerticalAlign"), default: SwiftUIs })

hstack : Spec.Element
hstack = {
	swift: { path: ["HStack", "init(alignment:spacing:content:)"], takes: Sole },
	call: "stack",
	also: [],
	tag: "ui-hstack",
	builder: "hstack",
	props: "HStackProps",
	doc: "How a horizontal stack lays out its children.",
	builder_doc: "Children side by side, laid out by `props`.",
	fields: [
		spacing,
		Ours({ field: "padding", roc: "Ui.Insets", default: "Zero", attrs: "[(Padding, Ui.insets_word(p.padding))]" }),
		alignment,
		Ours({ field: "distribution", roc: "Ui.Distribution", default: "Gravity", attrs: "[(Distribution, Ui.distribution_word(p.distribution))]" }),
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
	body: Children,
	events: [],
}

## The values the elements' tests hold their parameters by.
aligns : List(Resolve.Union)
aligns = Resolve.values(fixture, [vertical_align, box_align]) ?? []

## How an element's host calls SwiftUI: for each call, the host's name for it, SwiftUI's, and
## its parameters.
calls_shown : Resolve.Element -> List(Str)
calls_shown = |r|
	match r.body {
		Holds(h) =>
			[
				"${h.method} ${h.swift}: ${
					Str.join_with(
						h.params.map(
							|p|
								match p {
									Field(a) => a.label
									Builder(b) => "${b.label}: () -> ${b.generic}"
								},
						),
						", ",
					)
				}",
			]
		Titled(titled) =>
			[titled.calls.main].concat(titled.calls.also).map(
				|c|
					"${titled.method} ${c.swift}: ${
						Str.join_with(
							c.params.map(
								|p|
									match p {
										Field(a) => a.label
										Title(name) => "_ ${name}"
										Action({ label, type }) => "${label}: ${type}"
										Builder(b) => "${b.label}: () -> ${b.generic}"
									},
							),
							", ",
						)
					}",
			)
	}

## An element entry resolved against `unions`, as (SwiftUI's call, how the host calls it, each
## field's default), or the refusal.
shown_in : List(Resolve.Union), Spec.Element -> Try(List((Str, List(Str), List(Str))), [Refused(Str)])
shown_in = |unions, e|
	Resolve.elements(fixture, unions, [e])
		.map_ok(
			|es|
				es.map(
					|r| (
						r.swift,
						calls_shown(r),
						r.fields.map(
							|f|
								match f {
									Param({ default, .. }) | Ours({ default, .. }) => default
								},
						),
					),
				),
		)

## An element entry resolved against the alignments.
shown : Spec.Element -> Try(List((Str, List(Str), List(Str))), [Refused(Str)])
shown = |e| shown_in(aligns, e)

expect shown(hstack) == Ok([("HStack(alignment:spacing:content:)", ["stack HStack(alignment:spacing:content:): alignment, spacing, content: () -> Content"], ["Points(8)", "Zero", "Center", "Gravity", "Auto", "Auto"])])
expect
	match Resolve.elements(fixture, aligns, [hstack]) {
		Ok([e]) =>
			e.host_fields.map(
				|h|
					match h {
						FromParam({ field, attr, .. }) => "${field} ${attr}"
						OursHost({ field, parse, .. }) => "${field} ${parse}"
					},
			)
				== ["spacing Spacing", "padding read.insets(\"padding\")", "alignment Alignment", "distribution read.word(\"distribution\")", "frame read.frame()"]
		_ => Bool.False
	}
expect shown({ ..hstack, fields: [Param({ label: "alignment", field: "alignment", attr: "Alignment", value: ValueOf("BoxAlign"), default: SwiftUIs })], host_fields: [] }) == Err(Refused("HStack.init(alignment:spacing:content:)'s alignment is VerticalAlignment, not HorizontalAlignment"))
expect shown({ ..hstack, fields: [Param({ label: "spacing", field: "spacing", attr: "Spacing", value: OptionalPoints({ roc: "Spacing", host: "Spacing", nil_tag: "Default", tag: "Points" }), default: SwiftUIs })], host_fields: [FromParam({ field: "spacing", doc: "Its spacing." })] }).map_ok(|es| es.join_map(|(_, _, defaults)| defaults)) == Ok(["Default"])
expect shown({ ..hstack, fields: [Param({ label: "spacin", field: "spacing", attr: "Spacing", value: OptionalPoints({ roc: "Spacing", host: "Spacing", nil_tag: "Default", tag: "Points" }), default: SwiftUIs })], host_fields: [] }) == Err(Refused("HStack.init(alignment:spacing:content:) has no parameter labelled spacin"))
expect shown({ ..hstack, swift: { path: ["EdgeInsets", "init(top:leading:bottom:trailing:)"], takes: Sole }, fields: [], host_fields: [] }) == Err(Refused("EdgeInsets.init(top:leading:bottom:trailing:) has no content closure for its children"))

# Resolve: what an element entry gets wrong.
expect shown({ ..hstack, fields: [Param({ label: "alignment", field: "alignment", attr: "Alignment", value: OptionalPoints({ roc: "Spacing", host: "Spacing", nil_tag: "Default", tag: "Points" }), default: SwiftUIs })], host_fields: [] }) == Err(Refused("HStack.init(alignment:spacing:content:)'s alignment is VerticalAlignment, not CGFloat?"))
expect shown({ ..hstack, fields: [Param({ label: "spacing", field: "spacing", attr: "Spacing", value: ValueOf("VerticalAlign"), default: SwiftUIs })], host_fields: [] }) == Err(Refused("HStack.init(alignment:spacing:content:)'s spacing is CGFloat?, not VerticalAlignment"))
expect shown({ ..hstack, fields: [Param({ label: "alignment", field: "alignment", attr: "Alignment", value: ValueOf("Weight"), default: SwiftUIs })], host_fields: [] }) == Err(Refused("HStack.init(alignment:spacing:content:)'s alignment is a Weight, which the spec has no value of"))
expect shown({ ..hstack, fields: [Param({ label: "spacing", field: "spacing", attr: "Spacing", value: OptionalPoints({ roc: "Spacing", host: "Spacing", nil_tag: "Points", tag: "Points" }), default: SwiftUIs })], host_fields: [] }) == Err(Refused("HStack.init(alignment:spacing:content:)'s spacing: its not-set tag and its points' are both Points"))
expect Resolve.elements(fixture, Resolve.values(fixture, [{ ..vertical_align, members: ["top", "firstTextBaseline"] }]) ?? [], [{ ..hstack, fields: [alignment], host_fields: [] }]) == Err(Refused("HStack.init(alignment:spacing:content:)'s alignment defaults to .center, which VerticalAlign does not draw"))
expect shown({ ..hstack, host_fields: [FromParam({ field: "padding", doc: "Its padding." })] }) == Err(Refused("HStack.init(alignment:spacing:content:)'s host field padding is no Param field"))
expect shown({ ..hstack, swift: { path: ["HStack", "init(alignment:content:)"], takes: Sole } }) == Err(Refused("SwiftUI has no HStack.init(alignment:content:)"))
expect shown({ ..hstack, doc: "" }) == Err(Refused("HStack.init(alignment:spacing:content:) has no doc"))
expect shown({ ..hstack, body: Title }) == Err(Refused("HStack.init(alignment:spacing:content:): a titled view sends one event"))
expect Resolve.elements(fixture, Resolve.values(fixture, [vertical_align, { ..box_align, roc: "Spacing" }]) ?? [], [hstack]) == Err(Refused("Spacing names two types"))

# Resolve: an element's refusals not pinned elsewhere.
expect shown({ ..hstack, swift: { path: ["Font", "Weight"], takes: Sole } }) == Err(Refused("Font.Weight is not an initializer"))
expect shown({ ..hstack, swift: { path: ["View", "lineLimit(_:)"], takes: Sole } }) == Err(Refused("View.lineLimit(_:) names 4 overloads; the spec takes one by its first parameter's type"))
expect shown({ ..hstack, events: [Sends({ label: "action", event: "click", route: "tap" })] }) == Err(Refused("HStack.init(alignment:spacing:content:): a view with children sends no events yet"))
expect shown({ ..hstack, also: [hstack.swift] }) == Err(Refused("HStack.init(alignment:spacing:content:): a view with children has one initializer; only a titled view's host calls others"))
expect shown({ ..hstack, call: "" }) == Err(Refused("HStack.init(alignment:spacing:content:) names no call"))
expect Resolve.elements(made, [], [{ ..hstack, swift: { path: ["Made", "init(width:content:)"], takes: Sole }, fields: [], host_fields: [] }]) == Err(Refused("Made.init(width:content:)'s width has no default in SwiftUI, so the spec names it"))

# Resolve: an element's fields named twice, or not all on the host.
expect shown({ ..hstack, fields: hstack.fields.append(Ours({ field: "padding", roc: "Ui.Insets", default: "Zero", attrs: "[]" })) }) == Err(Refused("HStack.init(alignment:spacing:content:) names the field padding twice"))
expect shown({ ..hstack, fields: hstack.fields.append(Param({ label: "spacing", field: "gap", attr: "Spacing", value: OptionalPoints({ roc: "Spacing", host: "Spacing", nil_tag: "Default", tag: "Points" }), default: Ours("Points(8)") })) }) == Err(Refused("HStack.init(alignment:spacing:content:) names the parameter spacing twice"))
expect shown({ ..hstack, host_fields: hstack.host_fields.append(OursHost({ field: "frame", swift: "Frame", parse: "read.frame()", doc: "Its frame again." })) }) == Err(Refused("HStack.init(alignment:spacing:content:) names the host field frame twice"))
expect shown({ ..hstack, host_fields: hstack.host_fields.drop_first(1) }) == Err(Refused("HStack.init(alignment:spacing:content:)'s field spacing has no FromParam host field"))
expect shown({ ..hstack, host_fields: [OursHost({ field: "spacing", swift: "Spacing?", parse: "read.spacing()", doc: "Its spacing." })].concat(hstack.host_fields.drop_first(1)) }) == Err(Refused("HStack.init(alignment:spacing:content:)'s field spacing has no FromParam host field"))
expect shown({ ..hstack, host_fields: [FromParam({ field: "spacing", doc: "" })] }) == Err(Refused("HStack.init(alignment:spacing:content:)'s host field spacing has no doc"))

# Resolve: a titled element that sends one event (rules 10 to 12).
role : Spec.Value
role = { swift: ["ButtonRole"], roc: "ButtonRole", host: "Role", doc: "What a button means.", members: ["destructive"], absent: NotApplied({ tag: "Default" }) }

role_field : Spec.Field
role_field = Param({ label: "role", field: "role", attr: "Role", value: ValueOf("ButtonRole"), default: Ours("Default") })

enabled_field : Spec.Field
enabled_field = Ours({ field: "enabled", roc: "Bool", default: "Bool.True", attrs: "[(Enabled, Ui.bool_word(p.enabled))]" })

enabled_host : Spec.HostField
enabled_host = OursHost({ field: "enabled", swift: "Enabled", parse: "read.word(\"enabled\")", doc: "Whether it can be tapped." })

button : Spec.Element
button = {
	swift: { path: ["Button", "init(_:role:action:)"], takes: First("S: StringProtocol") },
	call: "button",
	also: [{ path: ["Button", "init(role:action:label:)"], takes: Sole }],
	tag: "ui-button",
	builder: "button",
	props: "ButtonProps",
	doc: "A button's looks and what it means.",
	builder_doc: "A button titled `title`: a tap sends `msg`.",
	fields: [role_field, enabled_field],
	host_fields: [enabled_host, FromParam({ field: "role", doc: "What it means." })],
	body: Title,
	events: [Sends({ label: "action", event: "click", route: "tap" })],
}

## The values a button's tests hold their parameters by.
roles : List(Resolve.Union)
roles = Resolve.values(fixture, [role]) ?? []

pressed : Spec.Element -> Try(List((Str, List(Str), List(Str))), [Refused(Str)])
pressed = |e| shown_in(roles, e)

expect pressed(button) == Ok([("Button(_:role:action:)", ["button Button(_:role:action:): _ title, role, action: @MainActor () -> Void", "button Button(role:action:label:): role, action: @MainActor () -> Void, label: () -> Label"], ["Default", "Bool.True"])])
expect
	match Resolve.elements(fixture, roles, [button]) {
		Ok([{ body: Titled({ sends, .. }), .. }]) => sends == { label: "action", event: "click", route: "tap" }
		_ => Bool.False
	}
expect pressed({ ..button, swift: { path: ["Button", "init(_:role:action:)"], takes: Sole } }) == Err(Refused("Button.init(_:role:action:) names 3 overloads; the spec takes one by its first parameter's type"))
expect pressed({ ..button, swift: { path: ["Button", "init(_:role:action:)"], takes: First("String") } }) == Err(Refused("Button.init(_:role:action:) has no overload whose first parameter takes String; theirs take LocalizedStringKey, LocalizedStringResource, S: StringProtocol"))
expect pressed({ ..button, swift: { path: ["Button", "init(_:role:action:)"], takes: First("LocalizedStringKey") } }) == Err(Refused("Button.init(_:role:action:) for a title takes S: StringProtocol; Roc's strings are not localization keys"))
expect pressed({ ..button, swift: { path: ["Button", "init(role:action:label:)"], takes: Sole }, also: [] }) == Err(Refused("Button.init(role:action:label:) for a title takes S: StringProtocol; Roc's strings are not localization keys"))
expect pressed({ ..button, events: [Sends({ label: "tapped", event: "click", route: "tap" })] }) == Err(Refused("Button.init(_:role:action:) has no parameter labelled tapped"))
expect pressed({ ..button, fields: [enabled_field], host_fields: [enabled_host], events: [Sends({ label: "role", event: "click", route: "tap" })] }) == Err(Refused("Button.init(_:role:action:)'s role is ButtonRole?, not a closure of no arguments"))
expect pressed({ ..button, events: [Sends({ label: "role", event: "click", route: "tap" })] }) == Err(Refused("Button.init(_:role:action:)'s role is both a field and an event"))
expect pressed({ ..button, fields: [Param({ label: "role", field: "role", attr: "Role", value: ValueOf("ButtonRole"), default: SwiftUIs }), enabled_field] }) == Err(Refused("Button.init(_:role:action:)'s role has no default in SwiftUI"))
expect pressed({ ..button, also: [hstack.swift] }) == Err(Refused("HStack.init(alignment:spacing:content:) has no parameter labelled action"))
expect Resolve.elements(fixture.concat(made), roles, [{ ..button, also: [{ path: ["Made", "init(action:)"], takes: Sole }] }]) == Err(Refused("Made.init(action:) takes no role, which the props hold"))
expect Resolve.elements(fixture.concat(made), roles, [{ ..button, also: [{ path: ["Made", "init(role:action:)"], takes: Sole }] }]) == Err(Refused("Made.init(role:action:)'s action is () -> Void, not @MainActor () -> Void as Button.init(_:role:action:)'s is"))
expect Resolve.elements(fixture.concat(made), roles, [{ ..button, also: [{ path: ["Odd", "init(role:action:)"], takes: Sole }] }]) == Err(Refused("Odd.init(role:action:)'s role is Int, not ButtonRole?"))
expect pressed({ ..button, also: [button.swift] }) == Err(Refused("Button.init(_:role:action:) calls Button.init(_:role:action:) twice; each also names an initializer of its own"))
expect pressed({ ..button, also: button.also.concat(button.also) }) == Err(Refused("Button.init(_:role:action:) calls Button.init(role:action:label:) twice; each also names an initializer of its own"))
expect Resolve.elements(fixture.concat(made), roles, [{ ..button, swift: { path: ["Odd", "init(_:_:role:action:)"], takes: First("S: StringProtocol") }, also: [] }]) == Err(Refused("Odd.init(_:_:role:action:) takes two titles; a titled view holds one text child"))
expect Resolve.elements(fixture.concat(made), roles, [{ ..button, swift: { path: ["Odd", "init(_:role:action:)"], takes: First("S: StringProtocol") }, also: [] }]) == Err(Refused("Odd.init(_:role:action:)'s action is (Int) -> () -> Void, not a closure of no arguments"))
expect pressed({ ..button, events: [] }) == Err(Refused("Button.init(_:role:action:): a titled view sends one event"))
expect pressed({ ..button, events: [Sends({ label: "action", event: "click", route: "tap" }), Sends({ label: "action", event: "press", route: "press" })] }) == Err(Refused("Button.init(_:role:action:): a titled view sends one event"))

# A titled element keeps each initializer it calls.
expect kept({ values: [role], modifiers: [], elements: [button] }) == Ok("Button\tinit(_:role:action:)\nButton\tinit(role:action:label:)\nButtonRole\nButtonRole\tdestructive\n")

# Gen.
weight_spec : Spec.Spec
weight_spec = { values: [weight], modifiers: [], elements: [] }

roc_header : Str
roc_header =
	\\# Generated by packages/ui/gen/UiGen.roc from SwiftUI's symbol graph. Do not edit.
	\\# Derived from Luke Boswell's roc-native-macos: Copyright © 2026 Luke Boswell,
	\\# Universal Permissive License v1.0 (see LICENSES/UPL-1.0.txt).
	\\

swift_header : Str
swift_header =
	\\// Generated by packages/ui/gen/UiGen.roc from SwiftUI's symbol graph. Do not edit.
	\\// Derived from Luke Boswell's roc-native-macos: Copyright © 2026 Luke Boswell,
	\\// Universal Permissive License v1.0 (see LICENSES/UPL-1.0.txt).
	\\

expect
	match Gen.files([Fixture.core, Fixture.ui], weight_spec) {
		Ok(files) => files.map(|f| f.name) == ["Values.roc", "Elements.roc", "RocGenerated.swift", "RocGeneratedSwiftUI.swift", "ui-gen-keep.txt"]
		Err(_) => Bool.False
	}

expect
	match Gen.files([Fixture.core, Fixture.ui], weight_spec) {
		Ok([roc, _, swift, swiftui, _]) =>
			roc.content.starts_with("${roc_header}\nValues := [].{\n\n\t## A word to send, or none: ")
				and roc.content.contains("\n\t## A weight. (SwiftUI's `Font.Weight`.)\n\tWeight : [Semibold, Bold, Heavy]\n")
				and roc.content.ends_with("\t\t}\n}\n")
				and swift.content.starts_with("${swift_header}\nimport Foundation\n\n/// A weight.")
				and swiftui.content.starts_with("${swift_header}\nimport SwiftUI\n\nextension Weight {\n")
		_ => Bool.False
	}

expect
	match Gen.files(["{\"symbols\": 3}"], weight_spec) {
		Err(Refused(why)) => why.starts_with("symbol graph: ")
		Ok(_) => Bool.False
	}

expect Gen.files([Fixture.core], { ..weight_spec, values: [{ ..weight, members: ["semibld"] }] }) == Err(Refused("Font.Weight has no member semibld"))

## ui-gen-keep.txt's text for a spec, or the refusal.
kept : Spec.Spec -> Try(Str, [Refused(Str)])
kept = |spec|
	match Gen.files([Fixture.core, Fixture.ui], spec) {
		Ok(files) => Ok(files.keep_if(|f| f.name == "ui-gen-keep.txt").map(|f| f.content).first() ?? "")
		Err(Refused(why)) => Err(Refused(why))
	}

expect kept(weight_spec) == Ok("Font\tWeight\nFont\tWeight\tbold\nFont\tWeight\theavy\nFont\tWeight\tsemibold\n")

# Two entries under one owner keep it once; owners and members sort by bytes.
expect
	kept({ ..weight_spec, values: [entry(["HorizontalAlignment"], ["leading"]), { ..weight, members: ["heavy"] }, entry(["HorizontalAlignment"], ["center"])] })
		== Ok("Font\tWeight\nFont\tWeight\theavy\nHorizontalAlignment\nHorizontalAlignment\tcenter\nHorizontalAlignment\tleading\n")

# A modifier keeps its path, and a Fields overload its initializer's.
expect kept({ ..weight_spec, values: [], modifiers: [padding, opacity] }) == Ok("EdgeInsets\tinit(top:leading:bottom:trailing:)\nView\topacity(_:)\nView\tpadding(_:)\n")
