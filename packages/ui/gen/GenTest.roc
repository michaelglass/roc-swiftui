## The generator's tests on the fixture (Fixture.roc) and on a made-up graph, kept apart so no
## module the glue spec runs imports the fixture. `roc test` on this file runs them and every
## module's own expects.
import EmitRoc
import EmitSwift
import Fixture
import Gen
import Graph
import Resolve
import Spec

## A graph SwiftUI's never shows (the extraction keeps only symbols available on iOS): a struct
## with a member unavailable on iOS, one with no availability at all, an initializer of no
## parameters, one of a parameter with no default beside its content, two of a closure (one
## with no role, one whose closure is not the main actor's), one of a title alone, and one of a
## closure beside its content, one of a binding beside its content, and one whose label `title`
## is also another parameter's internal name.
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
	\\{"kind":{"identifier":"swift.init"},"identifier":{"precise":"s:made.init.title"},"pathComponents":["Made","init(_:)"],"names":{"title":"init(_:)"},"declarationFragments":[{"kind":"keyword","spelling":"init"},{"kind":"text","spelling":"<S>(_ title: S) where S : StringProtocol"}],"functionSignature":{"parameters":[{"name":"title","declarationFragments":[{"kind":"text","spelling":"title: S"}]}]}},
	\\{"kind":{"identifier":"swift.init"},"identifier":{"precise":"s:made.init.action.content"},"pathComponents":["Made","init(action:content:)"],"names":{"title":"init(action:content:)"},"declarationFragments":[{"kind":"keyword","spelling":"init"},{"kind":"text","spelling":"(action: @escaping @MainActor () -> Void, content: () -> Content)"}],"functionSignature":{"parameters":[{"name":"action","declarationFragments":[{"kind":"text","spelling":"action: @MainActor () -> Void"}]},{"name":"content","declarationFragments":[{"kind":"text","spelling":"content: () -> Content"}]}]}},
	\\{"kind":{"identifier":"swift.init"},"identifier":{"precise":"s:made.init.text.content"},"pathComponents":["Made","init(text:content:)"],"names":{"title":"init(text:content:)"},"declarationFragments":[{"kind":"keyword","spelling":"init"},{"kind":"text","spelling":"(text: Binding<String>, content: () -> Content)"}],"functionSignature":{"parameters":[{"name":"text","declarationFragments":[{"kind":"text","spelling":"text: Binding<String>"}]},{"name":"content","declarationFragments":[{"kind":"text","spelling":"content: () -> Content"}]}]}},
	\\{"kind":{"identifier":"swift.init"},"identifier":{"precise":"s:made.init.title.title"},"pathComponents":["Made","init(_:title:)"],"names":{"title":"init(_:title:)"},"declarationFragments":[{"kind":"keyword","spelling":"init"},{"kind":"text","spelling":"(_ title: Int, title other: Int)"}],"functionSignature":{"parameters":[{"name":"title","declarationFragments":[{"kind":"text","spelling":"title: Int"}]},{"name":"other","declarationFragments":[{"kind":"text","spelling":"other: Int"}]}]}},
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
expect Resolve.values(fixture, [{ ..weight, absent: DefaultSendsNothing }]).map_ok(|us| us.map(|u| u.absent)) == Ok([DefaultSendsNothing])
expect words(fixture, { ..entry(["Font", "Design"], ["default"]), absent: DefaultSendsNothing }) == Err(Refused("Font.Design has a member Default, its not-set tag"))
expect words(fixture, { ..weight, swift: ["Font", "Wait"] }) == Err(Refused("SwiftUI has no Font.Wait"))
expect words(fixture, { ..weight, swift: ["Font", "system(_:design:weight:)"] }) == Err(Refused("Font.system(_:design:weight:) is not a struct or an enum"))
expect words(fixture.concat(Graph.at(fixture, ["Font", "Weight", "bold"])), weight) == Err(Refused("Font.Weight.bold names more than one member"))

# Resolve: modifiers.
padding : Spec.Modifier
padding = { swift: ["View", "padding(_:)"], attr: "padding", doc: "Each edge of an inset, in points.", sending: Always({ takes: "EdgeInsets", roc: "Edges", host: "Insets", from: ["EdgeInsets", "init(top:leading:bottom:trailing:)"] }) }

line_limit : Spec.Modifier
line_limit = { swift: ["View", "lineLimit(_:)"], attr: "lines", doc: "How many lines a text area shows.", sending: line_limit_sent([{ takes: "ClosedRange<Int>", tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }]) }

## `lineLimit`'s sending, with these overloads.
line_limit_sent : List(Spec.Overload) -> Spec.Sending
line_limit_sent = |overloads| WhenSet({ roc: "LineLimit", host: "LineLimit", on_default: NilOverload({ takes: "Int?" }), overloads })

opacity : Spec.Modifier
opacity = { swift: ["View", "opacity(_:)"], attr: "opacity", doc: "How much of an element shows over what is behind it.", sending: opacity_sent([{ takes: "Double", tag: "Translucent", shape: Fraction({ roc: "Percent", host: "Percent" }) }]) }

## `opacity`'s sending, with these overloads.
opacity_sent : List(Spec.Overload) -> Spec.Sending
opacity_sent = |overloads| WhenSet({ roc: "Opacity", host: "Opacity", on_default: NotApplied, overloads })

expect Resolve.modifiers(fixture, [padding]).is_ok()
expect Resolve.modifiers(fixture, [{ ..line_limit, sending: line_limit_sent([{ takes: "Range<Int>", tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }]) }]) == Err(Refused("View.lineLimit(_:) has no overload taking Range<Int>; it takes Int?, PartialRangeFrom<Int>, PartialRangeThrough<Int>, ClosedRange<Int>"))
expect Resolve.modifiers(fixture, [{ ..padding, sending: Always({ takes: "CGFloat", roc: "Edges", host: "Insets", from: ["EdgeInsets", "init(top:leading:bottom:trailing:)"] }) }]) == Err(Refused("View.padding(_:) taking CGFloat: Always needs EdgeInsets"))

# Rule 15: whole points at least one, always sent bare, on a modifier of `Text`.
kerning : Spec.Modifier
kerning = { swift: ["Text", "kerning(_:)"], attr: "kerning", doc: "d", sending: WhenSent({ takes: "CGFloat", roc: "Kerning", host: "Kerning", least: 1 }) }

expect
	match Resolve.modifiers(fixture, [kerning]) {
		Ok(ms) => EmitRoc.values([], ms, []).contains("from_points : U32 -> Try(Values.Kerning, [BelowLeast])") and EmitSwift.swiftui([], ms, [], []).contains("extension Text")
		Err(_) => Bool.False
	}

# A modifier names its path.
expect Resolve.modifiers(fixture, [{ ..kerning, swift: [] }]) == Err(Refused("a modifier has no path"))

# WhenSent needs a CGFloat.
expect Resolve.modifiers(fixture, [{ ..kerning, swift: ["View", "opacity(_:)"], sending: WhenSent({ takes: "Double", roc: "Kerning", host: "Kerning", least: 1 }) }]) == Err(Refused("View.opacity(_:) taking Double: WhenSent needs CGFloat"))

# WhenSent needs a method returning its owner: a `View` modifier, returning `some View`, is refused.
expect {
	as_view = |s| if (s.path == ["Text", "kerning(_:)"]) { ..s, path: ["View", "kerning(_:)"], declaration: "nonisolated func kerning(_ kerning: CGFloat) -> some View" } else s
	Resolve.modifiers(fixture.map(as_view), [{ ..kerning, swift: ["View", "kerning(_:)"] }]) == Err(Refused("View.kerning(_:) taking CGFloat: WhenSent needs a method returning View"))
}

expect Resolve.modifiers(fixture, [padding, line_limit, opacity]) == Ok([
	{ swift: "View.padding(_:)", owner: "View", method: "padding", attr: "padding", doc: "Each edge of an inset, in points.", sending: Always({ roc: "Edges", host: "Insets", swift: "EdgeInsets", fields: ["top", "leading", "bottom", "trailing"] }) },
	{ swift: "View.lineLimit(_:)", owner: "View", method: "lineLimit", attr: "lines", doc: "How many lines a text area shows.", sending: WhenSet({ roc: "LineLimit", host: "LineLimit", on_nil: NilOverload("Int"), param: "limit", payloads: [{ tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }] }) },
	{ swift: "View.opacity(_:)", owner: "View", method: "opacity", attr: "opacity", doc: "How much of an element shows over what is behind it.", sending: WhenSet({ roc: "Opacity", host: "Opacity", on_nil: NotApplied, param: "opacity", payloads: [{ tag: "Translucent", shape: Fraction({ roc: "Percent", host: "Percent" }) }] }) },
])

# A modifier sent only when set has `Default` first, whatever it calls then.
expect {
	when_set = { swift: ["View", "opacity(_:)"], attr: "opacity", doc: "d", sending: WhenSet({ roc: "Opacity", host: "Opacity", on_default: NotApplied, overloads: [{ takes: "Double", tag: "Translucent", shape: Fraction({ roc: "Percent", host: "Percent" }) }] }) }
	match Resolve.modifiers(fixture, [when_set]) {
		Ok([{ sending: WhenSet(w), .. }]) => w.on_nil == NotApplied and w.payloads.map(|p| p.tag) == ["Translucent"]
		_ => Bool.False
	}
}

# `lineLimit`'s `Default` calls the overload taking `Int?` with nil.
expect {
	lines = { swift: ["View", "lineLimit(_:)"], attr: "lines", doc: "d", sending: WhenSet({ roc: "LineLimit", host: "LineLimit", on_default: NilOverload({ takes: "Int?" }), overloads: [{ takes: "ClosedRange<Int>", tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }] }) }
	match Resolve.modifiers(fixture, [lines]) {
		Ok([{ sending: WhenSet(w), .. }]) => w.on_nil == NilOverload("Int")
		_ => Bool.False
	}
}

# A NilOverload must take an optional.
expect {
	odd = { swift: ["View", "opacity(_:)"], attr: "opacity", doc: "d", sending: WhenSet({ roc: "Opacity", host: "Opacity", on_default: NilOverload({ takes: "Double" }), overloads: [] }) }
	Resolve.modifiers(fixture, [odd]) == Err(Refused("View.opacity(_:) taking Double: NilOverload needs an optional"))
}

# Resolve: what a modifier entry gets wrong.
expect Resolve.modifiers(fixture, [{ ..opacity, sending: opacity_sent([{ takes: "Double", tag: "Translucent", shape: WholeRange({ roc: "R" }) }]) }]) == Err(Refused("View.opacity(_:) taking Double: WholeRange needs ClosedRange<Int>"))
expect Resolve.modifiers(fixture, [{ ..line_limit, sending: line_limit_sent([{ takes: "ClosedRange<Int>", tag: "Between", shape: Fraction({ roc: "P", host: "P" }) }]) }]) == Err(Refused("View.lineLimit(_:) taking ClosedRange<Int>: Fraction needs Double"))
expect Resolve.modifiers(fixture, [{ ..line_limit, sending: line_limit_sent([]) }]) == Err(Refused("View.lineLimit(_:) has no overload but its not-set one"))
expect Resolve.modifiers(fixture, [{ ..padding, sending: Always({ takes: "EdgeInsets", roc: "Edges", host: "Insets", from: ["EdgeInsets", "init(all:)"] }) }]) == Err(Refused("SwiftUI has no EdgeInsets.init(all:)"))
expect Resolve.modifiers(fixture, [{ ..padding, swift: ["View", "padded(_:)"] }]) == Err(Refused("SwiftUI has no View.padded(_:) the host may call"))
expect Resolve.modifiers(fixture, [{ ..padding, doc: "" }]) == Err(Refused("View.padding(_:) has no doc"))
expect Resolve.modifiers(fixture, [{ ..opacity, sending: opacity_sent([{ takes: "Double", tag: "Default", shape: Fraction({ roc: "Percent", host: "Percent" }) }]) }]) == Err(Refused("View.opacity(_:) has an overload Default, its not-set tag"))
expect Resolve.modifiers(fixture, [{ ..line_limit, sending: line_limit_sent([{ takes: "ClosedRange<Int>", tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }, { takes: "PartialRangeFrom<Int>", tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }]) }]) == Err(Refused("View.lineLimit(_:) names the tag Between twice"))
expect Resolve.modifiers(fixture, [{ ..line_limit, sending: line_limit_sent([{ takes: "ClosedRange<Int>", tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }, { takes: "ClosedRange<Int>", tag: "Within", shape: WholeRange({ roc: "LineBounds" }) }]) }]) == Err(Refused("View.lineLimit(_:) names the overload taking ClosedRange<Int> twice"))
expect Resolve.modifiers(fixture, [{ ..line_limit, sending: line_limit_sent([{ takes: "Int?", tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }]) }]) == Err(Refused("View.lineLimit(_:) names the overload taking Int? twice"))

# Two Fraction modifiers both naming their payload Percent would each emit `struct Percent`.
expect {
	opacity_a = { swift: ["View", "opacity(_:)"], attr: "opacity", doc: "d", sending: WhenSet({ roc: "Opacity", host: "Opacity", on_default: NotApplied, overloads: [{ takes: "Double", tag: "Translucent", shape: Fraction({ roc: "Percent", host: "Percent" }) }] }) }
	again = { ..opacity_a, attr: "again", sending: WhenSet({ roc: "Again", host: "Again", on_default: NotApplied, overloads: [{ takes: "Double", tag: "Translucent", shape: Fraction({ roc: "Percent", host: "Percent" }) }] }) }
	match Resolve.modifiers(fixture, [opacity_a, again]) {
		Ok(ms) => Resolve.names_distinct([], ms, []) == Err(Refused("Percent is generated twice: payload of View.opacity(_:), payload of View.opacity(_:)"))
		Err(_) => Bool.False
	}
}

# A value and a modifier sharing a Roc name.
expect {
	weight_named = { swift: ["Font", "Weight"], roc: "Opacity", host: "Weight", doc: "d", members: ["bold"], absent: DefaultSendsNothing }
	opacity_a = { swift: ["View", "opacity(_:)"], attr: "opacity", doc: "d", sending: WhenSet({ roc: "Opacity", host: "Opacity", on_default: NotApplied, overloads: [{ takes: "Double", tag: "Translucent", shape: Fraction({ roc: "Percent", host: "Percent" }) }] }) }
	match (Resolve.values(fixture, [weight_named]), Resolve.modifiers(fixture, [opacity_a])) {
		(Ok(us), Ok(ms)) => Resolve.names_distinct(us, ms, []) == Err(Refused("Opacity is generated twice: value of Font.Weight, modifier of View.opacity(_:)"))
		_ => Bool.False
	}
}

# The real spec's names are distinct, as far as the fixture resolves them (it lacks
# `PresentationDetent`, three of the text styles, `VStack` and `Spacer`; `ui-gen.sh --check`
# runs the whole spec against the snapshot).
expect {
	us = Spec.spec.values.keep_oks(|v| Resolve.values(fixture, [v])).join_map(|one| one)
	es = Spec.spec.elements.keep_oks(|e| Resolve.elements(fixture, us, [e])).join_map(|one| one)
	match Resolve.modifiers(fixture, Spec.spec.modifiers) {
		Ok(ms) => us.len() == 4 and es.map(|e| e.tag) == ["ui-hstack", "ui-button", "ui-text-area", "ui-symbol", "ui-toggle"] and Resolve.names_distinct(us, ms, es) == Ok({})
		Err(_) => Bool.False
	}
}

# Host names collide too: two modifiers whose host enums share a name.
expect
	match Resolve.modifiers(fixture, [opacity, { ..line_limit, sending: WhenSet({ roc: "LineLimit", host: "Opacity", on_default: NilOverload({ takes: "Int?" }), overloads: [{ takes: "ClosedRange<Int>", tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }] }) }]) {
		Ok(ms) => Resolve.names_distinct([], ms, []) == Err(Refused("Opacity is generated twice: modifier of View.opacity(_:), modifier of View.lineLimit(_:)"))
		Err(_) => Bool.False
	}

# Resolve: elements.
vertical_align : Spec.Value
vertical_align = { swift: ["VerticalAlignment"], roc: "VerticalAlign", host: "VerticalAlign", doc: "Where a horizontal stack places its children across its height.", members: ["top", "center", "firstTextBaseline"], absent: AlwaysSent }

box_align : Spec.Value
box_align = { swift: ["HorizontalAlignment"], roc: "BoxAlign", host: "BoxAlign", doc: "Where a box places its child across its width.", members: ["leading", "center", "trailing"], absent: AlwaysSent }

spacing : Spec.Field
spacing = Param({ label: "spacing", field: "spacing", attr: "Spacing", value: OptionalPoints({ roc: "Spacing", host: "Spacing", tag: "Points" }), default: Ours("Points(8)") })

alignment : Spec.Field
alignment = Param({ label: "alignment", field: "alignment", attr: "Alignment", value: ValueOf("VerticalAlign"), default: SwiftUIs })

hstack : Spec.Element
hstack = {
	swift: { path: ["HStack", "init(alignment:spacing:content:)"], takes: Sole },
	method: "stack",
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
	shows: Holds,
	tells: Silent,
	fed: [],
	arguments: [],
}

## The values the elements' tests hold their parameters by.
aligns : List(Resolve.Union)
aligns = Resolve.values(fixture, [vertical_align, box_align]) ?? []

## How an element's host calls SwiftUI: for each call, the host's name for it, SwiftUI's, and
## its parameters.
calls_shown : Resolve.Element -> List(Str)
calls_shown = |r| {
	also = match r.shows {
		Titled(t) => t.also
		Holds | Bare => []
	}
	[r.main].concat(also).map(
		|c|
			"${r.method} ${c.swift}: ${
				Str.join_with(
					c.params.map(
						|p|
							match p {
								Field(a) => a.label
								Title(name) => "_ ${name}"
								Action({ label, type }) => "${label}: ${type}"
								Builder(b) => "${b.label}: () -> ${b.generic}"
								Bound(b) => "${b.label}: bound"
								Fed({ label: Labelled(label), swift }) => "${label}: ${swift}"
								Fed({ label: Unlabelled, swift }) => "_ ${swift}"
								Given({ label }) => "${label}: given"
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
expect shown({ ..hstack, fields: [Param({ label: "spacing", field: "spacing", attr: "Spacing", value: OptionalPoints({ roc: "Spacing", host: "Spacing", tag: "Points" }), default: SwiftUIs })], host_fields: [FromParam({ field: "spacing", doc: "Its spacing." })] }).map_ok(|es| es.join_map(|(_, _, defaults)| defaults)) == Ok(["Default"])
expect shown({ ..hstack, fields: [Param({ label: "spacin", field: "spacing", attr: "Spacing", value: OptionalPoints({ roc: "Spacing", host: "Spacing", tag: "Points" }), default: SwiftUIs })], host_fields: [] }) == Err(Refused("HStack.init(alignment:spacing:content:) has no parameter labelled spacin"))
expect shown({ ..hstack, swift: { path: ["EdgeInsets", "init(top:leading:bottom:trailing:)"], takes: Sole }, fields: [], host_fields: [] }) == Err(Refused("EdgeInsets.init(top:leading:bottom:trailing:) has no content closure for its children"))

# Resolve: what an element entry gets wrong.
expect shown({ ..hstack, fields: [Param({ label: "alignment", field: "alignment", attr: "Alignment", value: OptionalPoints({ roc: "Spacing", host: "Spacing", tag: "Points" }), default: SwiftUIs })], host_fields: [] }) == Err(Refused("HStack.init(alignment:spacing:content:)'s alignment is VerticalAlignment, not CGFloat?"))
expect shown({ ..hstack, fields: [Param({ label: "spacing", field: "spacing", attr: "Spacing", value: ValueOf("VerticalAlign"), default: SwiftUIs })], host_fields: [] }) == Err(Refused("HStack.init(alignment:spacing:content:)'s spacing is CGFloat?, not VerticalAlignment"))
expect shown({ ..hstack, fields: [Param({ label: "alignment", field: "alignment", attr: "Alignment", value: ValueOf("Weight"), default: SwiftUIs })], host_fields: [] }) == Err(Refused("HStack.init(alignment:spacing:content:)'s alignment is a Weight, which the spec has no value of"))
expect shown({ ..hstack, fields: [Param({ label: "spacing", field: "spacing", attr: "Spacing", value: OptionalPoints({ roc: "Spacing", host: "Spacing", tag: "Default" }), default: SwiftUIs })], host_fields: [] }) == Err(Refused("HStack.init(alignment:spacing:content:)'s spacing: its points' tag is Default, its not-set tag"))
expect Resolve.elements(fixture, Resolve.values(fixture, [{ ..vertical_align, members: ["top", "firstTextBaseline"] }]) ?? [], [{ ..hstack, fields: [alignment], host_fields: [] }]) == Err(Refused("HStack.init(alignment:spacing:content:)'s alignment defaults to .center, which VerticalAlign does not draw"))
expect shown({ ..hstack, host_fields: [FromParam({ field: "padding", doc: "Its padding." })] }) == Err(Refused("HStack.init(alignment:spacing:content:)'s host field padding is no Param field"))
expect shown({ ..hstack, swift: { path: ["HStack", "init(alignment:content:)"], takes: Sole } }) == Err(Refused("SwiftUI has no HStack.init(alignment:content:)"))
expect shown({ ..hstack, doc: "" }) == Err(Refused("HStack.init(alignment:spacing:content:) has no doc"))
expect shown({ ..hstack, shows: Titled({ also: [] }) }) == Err(Refused("HStack.init(alignment:spacing:content:): a titled view's title is its one child, so it takes no content builder"))
# A points union named as a value is generated twice; one two elements share is one.
expect
	match Resolve.values(fixture, [vertical_align, { ..box_align, roc: "Spacing" }]) {
		Ok(us) =>
			match Resolve.elements(fixture, us, [hstack]) {
				Ok(es) => Resolve.names_distinct(us, [], es) == Err(Refused("Spacing is generated twice: value of HorizontalAlignment, points of HStack(alignment:spacing:content:)'s spacing"))
				Err(_) => Bool.False
			}
		Err(_) => Bool.False
	}
expect
	match Resolve.elements(fixture, aligns, [hstack, { ..hstack, tag: "ui-other", builder: "other", props: "OtherProps" }]) {
		Ok(es) => Resolve.names_distinct(aligns, [], es) == Ok({})
		Err(_) => Bool.False
	}
expect
	match Resolve.elements(fixture, aligns, [hstack, { ..hstack, tag: "ui-other", builder: "other", props: "OtherProps", fields: [Param({ label: "spacing", field: "gap", attr: "Spacing", value: OptionalPoints({ roc: "Spacing", host: "Spacing", tag: "Whole" }), default: Ours("Whole(8)") })], host_fields: [FromParam({ field: "gap", doc: "Its gap." })] }]) {
		Ok(es) => Resolve.names_distinct(aligns, [], es) == Err(Refused("Spacing is generated twice: points of HStack(alignment:spacing:content:)'s spacing, points of HStack(alignment:spacing:content:)'s gap"))
		Err(_) => Bool.False
	}
expect
	match Resolve.elements(fixture, aligns, [hstack, { ..hstack, tag: "ui-other", props: "OtherProps" }]) {
		Ok(es) => Resolve.names_distinct(aligns, [], es) == Err(Refused("hstack is generated twice: builder of HStack(alignment:spacing:content:), builder of HStack(alignment:spacing:content:)"))
		Err(_) => Bool.False
	}

# A titled element's `_inert` builder is a name too.
expect
	match Resolve.elements(fixture, aligns.concat(roles), [{ ..hstack, builder: "button_inert" }, button]) {
		Ok(es) => Resolve.names_distinct(aligns.concat(roles), [], es) == Err(Refused("button_inert is generated twice: builder of HStack(alignment:spacing:content:), builder of Button(_:role:action:)"))
		Err(_) => Bool.False
	}

# Two elements on one wire tag, or two modifiers on one attribute, are refused.
expect
	match Resolve.elements(fixture, aligns, [hstack, { ..hstack, builder: "other", props: "OtherProps" }]) {
		Ok(es) => Resolve.names_distinct(aligns, [], es) == Err(Refused("ui-hstack is generated twice: element of HStack(alignment:spacing:content:), element of HStack(alignment:spacing:content:)"))
		Err(_) => Bool.False
	}
expect
	match Resolve.modifiers(fixture, [padding, { ..opacity, attr: "padding" }]) {
		Ok(ms) => Resolve.names_distinct([], ms, []) == Err(Refused("padding is generated twice: modifier of View.padding(_:), modifier of View.opacity(_:)"))
		Err(_) => Bool.False
	}

# Resolve: more of an element's refusals.
expect shown({ ..hstack, swift: { path: ["Font", "Weight"], takes: Sole } }) == Err(Refused("Font.Weight is not an initializer"))
expect shown({ ..hstack, swift: { path: ["View", "lineLimit(_:)"], takes: Sole } }) == Err(Refused("View.lineLimit(_:) names 4 overloads; the spec takes one by its first parameter's type"))
# Bare and silent: an initializer of no parameters resolves, its call taking nothing.
expect
	match Resolve.elements(made, [], [{ ..hstack, swift: { path: ["Made", "init()"], takes: Sole }, shows: Bare, fields: [], host_fields: [] }]) {
		Ok([e]) => calls_shown(e) == ["stack Made(): "] and e.shows == Bare and e.tells == Silent
		_ => Bool.False
	}
# Titled and silent: a title alone resolves, its call taking the title.
expect
	match Resolve.elements(made, [], [{ ..hstack, swift: { path: ["Made", "init(_:)"], takes: Sole }, shows: Titled({ also: [] }), fields: [], host_fields: [] }]) {
		Ok([e]) => calls_shown(e) == ["stack Made(_:): _ title"] and e.tells == Silent
		_ => Bool.False
	}
# Children and a message: a closure beside the content resolves, its call taking both.
expect
	match Resolve.elements(made, [], [{ ..hstack, swift: { path: ["Made", "init(action:content:)"], takes: Sole }, tells: Sends({ label: "action", route: "select" }), fields: [], host_fields: [] }]) {
		Ok([e]) => calls_shown(e) == ["stack Made(action:content:): action: @MainActor () -> Void, content: () -> Content"] and e.tells == Sends({ label: "action", type: "@MainActor () -> Void", route: "select" })
		_ => Bool.False
	}
# A view not titled takes no title.
expect pressed({ ..button, shows: Bare }) == Err(Refused("Button.init(_:role:action:): a view not titled takes no title; its title is fed or refused"))
expect shown({ ..hstack, method: "" }) == Err(Refused("HStack.init(alignment:spacing:content:) names no method"))
expect Resolve.elements(made, [], [{ ..hstack, swift: { path: ["Made", "init(width:content:)"], takes: Sole }, fields: [], host_fields: [] }]) == Err(Refused("Made.init(width:content:)'s width has no default in SwiftUI, so the spec names it"))

# Resolve: an element's fields named twice, or not all on the host.
expect shown({ ..hstack, fields: hstack.fields.append(Ours({ field: "padding", roc: "Ui.Insets", default: "Zero", attrs: "[]" })) }) == Err(Refused("HStack.init(alignment:spacing:content:) names the field padding twice"))
expect shown({ ..hstack, fields: hstack.fields.append(Param({ label: "spacing", field: "gap", attr: "Spacing", value: OptionalPoints({ roc: "Spacing", host: "Spacing", tag: "Points" }), default: Ours("Points(8)") })) }) == Err(Refused("HStack.init(alignment:spacing:content:) names the parameter spacing twice"))
expect shown({ ..hstack, host_fields: hstack.host_fields.append(OursHost({ field: "frame", swift: "Frame", parse: "read.frame()", doc: "Its frame again." })) }) == Err(Refused("HStack.init(alignment:spacing:content:) names the host field frame twice"))
expect shown({ ..hstack, host_fields: hstack.host_fields.drop_first(1) }) == Err(Refused("HStack.init(alignment:spacing:content:)'s field spacing has no FromParam host field"))
expect shown({ ..hstack, host_fields: [OursHost({ field: "spacing", swift: "Spacing?", parse: "read.spacing()", doc: "Its spacing." })].concat(hstack.host_fields.drop_first(1)) }) == Err(Refused("HStack.init(alignment:spacing:content:)'s field spacing has no FromParam host field"))
expect shown({ ..hstack, host_fields: [FromParam({ field: "spacing", doc: "" })] }) == Err(Refused("HStack.init(alignment:spacing:content:)'s host field spacing has no doc"))

# Resolve: a titled element that sends one event (rules 10 to 12).
role : Spec.Value
role = { swift: ["ButtonRole"], roc: "ButtonRole", host: "Role", doc: "What a button means.", members: ["destructive"], absent: DefaultSendsNothing }

role_field : Spec.Field
role_field = Param({ label: "role", field: "role", attr: "Role", value: ValueOf("ButtonRole"), default: Ours("Default") })

enabled_field : Spec.Field
enabled_field = Ours({ field: "enabled", roc: "Bool", default: "Bool.True", attrs: "[(Enabled, Ui.bool_word(p.enabled))]" })

enabled_host : Spec.HostField
enabled_host = OursHost({ field: "enabled", swift: "Enabled", parse: "read.word(\"enabled\")", doc: "Whether it can be tapped." })

button : Spec.Element
button = {
	swift: { path: ["Button", "init(_:role:action:)"], takes: First("S: StringProtocol") },
	method: "button",
	tag: "ui-button",
	builder: "button",
	props: "ButtonProps",
	doc: "A button's looks and what it means.",
	builder_doc: "A button titled `title`: a tap sends `msg`.",
	fields: [role_field, enabled_field],
	host_fields: [enabled_host, FromParam({ field: "role", doc: "What it means." })],
	shows: Titled({ also: button_also }),
	tells: Sends({ label: "action", route: "tap" }),
	fed: [],
	arguments: [],
}

button_also : List(Spec.Init)
button_also = [{ path: ["Button", "init(role:action:label:)"], takes: Sole }]

## The values a button's tests hold their parameters by.
roles : List(Resolve.Union)
roles = Resolve.values(fixture, [role]) ?? []

pressed : Spec.Element -> Try(List((Str, List(Str), List(Str))), [Refused(Str)])
pressed = |e| shown_in(roles, e)

expect pressed(button) == Ok([("Button(_:role:action:)", ["button Button(_:role:action:): _ title, role, action: @MainActor () -> Void", "button Button(role:action:label:): role, action: @MainActor () -> Void, label: () -> Label"], ["Default", "Bool.True"])])
expect
	match Resolve.elements(fixture, roles, [button]) {
		Ok([{ tells: Sends(sends), .. }]) => sends == { label: "action", type: "@MainActor () -> Void", route: "tap" }
		_ => Bool.False
	}
expect pressed({ ..button, swift: { path: ["Button", "init(_:role:action:)"], takes: Sole } }) == Err(Refused("Button.init(_:role:action:) names 3 overloads; the spec takes one by its first parameter's type"))
expect pressed({ ..button, swift: { path: ["Button", "init(_:role:action:)"], takes: First("String") } }) == Err(Refused("Button.init(_:role:action:) has no overload whose first parameter takes String; theirs take LocalizedStringKey, LocalizedStringResource, S: StringProtocol"))
expect pressed({ ..button, swift: { path: ["Button", "init(_:role:action:)"], takes: First("LocalizedStringKey") } }) == Err(Refused("Button.init(_:role:action:) for a title takes S: StringProtocol; Roc's strings are not localization keys"))
# A titled view's chosen initializer takes no view builder: its title is its one child.
expect pressed({ ..button, swift: { path: ["Button", "init(role:action:label:)"], takes: Sole }, shows: Titled({ also: [] }) }) == Err(Refused("Button.init(role:action:label:): a titled view's title is its one child, so it takes no label builder"))
expect pressed({ ..button, tells: Sends({ label: "tapped", route: "tap" }) }) == Err(Refused("Button.init(_:role:action:) has no parameter labelled tapped"))
expect pressed({ ..button, fields: [enabled_field], host_fields: [enabled_host], tells: Sends({ label: "role", route: "tap" }) }) == Err(Refused("Button.init(_:role:action:)'s role is ButtonRole?, not a closure of no arguments"))
expect pressed({ ..button, tells: Sends({ label: "role", route: "tap" }) }) == Err(Refused("Button.init(_:role:action:)'s role is both a field and an event"))
expect pressed({ ..button, fields: [Param({ label: "role", field: "role", attr: "Role", value: ValueOf("ButtonRole"), default: SwiftUIs }), enabled_field] }) == Err(Refused("Button.init(_:role:action:)'s role has no default in SwiftUI"))
expect pressed({ ..button, shows: Titled({ also: [hstack.swift] }) }) == Err(Refused("HStack.init(alignment:spacing:content:) has no parameter labelled action"))
expect Resolve.elements(fixture.concat(made), roles, [{ ..button, shows: Titled({ also: [{ path: ["Made", "init(action:)"], takes: Sole }] }) }]) == Err(Refused("Made.init(action:) takes no role, which the props hold"))
expect Resolve.elements(fixture.concat(made), roles, [{ ..button, shows: Titled({ also: [{ path: ["Made", "init(role:action:)"], takes: Sole }] }) }]) == Err(Refused("Made.init(role:action:)'s action is () -> Void, not @MainActor () -> Void as Button.init(_:role:action:)'s is"))
expect Resolve.elements(fixture.concat(made), roles, [{ ..button, shows: Titled({ also: [{ path: ["Odd", "init(role:action:)"], takes: Sole }] }) }]) == Err(Refused("Odd.init(role:action:)'s role is Int, not ButtonRole?"))
expect pressed({ ..button, shows: Titled({ also: [button.swift] }) }) == Err(Refused("Button.init(_:role:action:) calls Button.init(_:role:action:) twice; each also names an initializer of its own"))
expect pressed({ ..button, shows: Titled({ also: button_also.concat(button_also) }) }) == Err(Refused("Button.init(_:role:action:) calls Button.init(role:action:label:) twice; each also names an initializer of its own"))
expect Resolve.elements(fixture.concat(made), roles, [{ ..button, swift: { path: ["Odd", "init(_:_:role:action:)"], takes: First("S: StringProtocol") }, shows: Titled({ also: [] }) }]) == Err(Refused("Odd.init(_:_:role:action:) takes two titles; a titled view holds one text child"))
expect Resolve.elements(fixture.concat(made), roles, [{ ..button, swift: { path: ["Odd", "init(_:role:action:)"], takes: First("S: StringProtocol") }, shows: Titled({ also: [] }) }]) == Err(Refused("Odd.init(_:role:action:)'s action is (Int) -> () -> Void, not a closure of no arguments"))
# A titled view may be silent, but its closure then has no default to leave it to.
expect pressed({ ..button, tells: Silent }) == Err(Refused("Button.init(_:role:action:)'s action has no default in SwiftUI, so the spec names it"))

# The two axes on the real spec's entries.
real_unions : List(Resolve.Union)
real_unions = Spec.spec.values.keep_oks(|v| Resolve.values(fixture, [v])).join_map(|one| one)

# Children and a closure (a row's shape): `HStack` has no closure, so this is refused by name,
# not by the old "a view with children sends no events yet".
expect
	match Spec.spec.elements {
		[hstack_entry, ..] => {
			row = { ..hstack_entry, tells: Sends({ label: "action", route: "select" }) }
			Resolve.elements(fixture, real_unions, [row]) == Err(Refused("HStack.init(alignment:spacing:content:) has no parameter labelled action"))
		}
		_ => Bool.False
	}

# Bare and silent on HStack: its content builder is refused.
expect
	match Spec.spec.elements {
		[hstack_entry, ..] => {
			bare = { ..hstack_entry, shows: Bare, fields: [], host_fields: [] }
			Resolve.elements(fixture, real_unions, [bare]) == Err(Refused("HStack.init(alignment:spacing:content:): a bare view takes no content builder"))
		}
		_ => Bool.False
	}

# A titled view's event word is its closure's label.
expect
	match Spec.spec.elements {
		[_, button_entry, ..] =>
			match Resolve.elements(fixture, real_unions, [button_entry]) {
				Ok([{ tells: Sends(s), .. }]) => s.label == "action" and s.route == "tap"
				_ => Bool.False
			}
		_ => Bool.False
	}

# A titled element keeps each initializer it calls.
expect kept({ values: [role], modifiers: [], elements: [button] }) == Ok("Button\tinit(_:role:action:)\nButton\tinit(role:action:label:)\nButtonRole\nButtonRole\tdestructive\n")

# Gen.
weight_spec : Spec.Vocabulary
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
		Ok(files) => files.map(|f| f.name) == ["Values.roc", "Elements.roc", "RocGenerated.swift", "RocGeneratedSwiftUI.swift", "ui-gen-keep.txt", "Controls.roc", "Modifiers.roc", "Options.roc", "Every.roc", "control-UsedControls.swift", "skipped.txt", "control-LineLimitModifier.swift", "control-OpacityModifier.swift", "control-PaddingModifier.swift"]
		Err(_) => Bool.False
	}

expect
	match Gen.files([Fixture.core, Fixture.ui], weight_spec) {
		Ok([roc, _, swift, swiftui, ..]) =>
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
kept : Spec.Vocabulary -> Try(Str, [Refused(Str)])
kept = |spec|
	match Gen.files([Fixture.core, Fixture.ui], spec) {
		Ok(files) => Ok(files.keep_if(|f| f.name == "ui-gen-keep.txt").map(|f| f.content).first() ?? "")
		Err(Refused(why)) => Err(Refused(why))
	}

expect kept(weight_spec) == Ok("Font\tWeight\nFont\tWeight\tbold\nFont\tWeight\theavy\nFont\tWeight\tsemibold\n")

# Two entries under one owner keep it once; owners and members sort by bytes.
expect
	kept({ ..weight_spec, values: [entry(["HorizontalAlignment"], ["leading"]), { ..weight, members: ["heavy"] }, { ..entry(["HorizontalAlignment"], ["center"]), roc: "R2", host: "H2" }] })
		== Ok("Font\tWeight\nFont\tWeight\theavy\nHorizontalAlignment\nHorizontalAlignment\tcenter\nHorizontalAlignment\tleading\n")

# A modifier keeps its path, and one sent Always its initializer's.
expect kept({ ..weight_spec, values: [], modifiers: [padding, opacity] }) == Ok("EdgeInsets\tinit(top:leading:bottom:trailing:)\nView\topacity(_:)\nView\tpadding(_:)\n")

# Bindings and fed parameters (rules 13 and 14), on the fixture's TextField and Toggle.
field_entry : Spec.Element
field_entry = {
	swift: { path: ["TextField", "init(_:text:axis:)"], takes: First("S: StringProtocol") },
	method: "field",
	tag: "ui-field",
	builder: "field",
	props: "FieldProps",
	doc: "d",
	builder_doc: "d",
	fields: [],
	host_fields: [],
	fed: [{ param: "title", swift: "\"\"" }, { param: "axis", swift: ".vertical" }],
	shows: Bare,
	tells: Binds({ label: "text", value: Text }),
	arguments: [],
}

toggle_entry : Spec.Element
toggle_entry = { ..field_entry, swift: { path: ["Toggle", "init(_:isOn:)"], takes: First("S: StringProtocol") }, method: "toggle", tag: "ui-toggle", builder: "toggle", props: "ToggleProps", fed: [], shows: Titled({ also: [] }), tells: Binds({ label: "isOn", value: Flag }) }

# A text binding resolves: its call is fed its title and axis, and binds `text`.
expect
	match Resolve.elements(fixture, [], [field_entry]) {
		Ok([e]) => e.tells == Binds({ label: "text", value: Text }) and e.main.params == [Fed({ label: Unlabelled, swift: "\"\"" }), Bound({ label: "text", value: Text }), Fed({ label: Labelled("axis"), swift: ".vertical" })]
		_ => Bool.False
	}

# A Flag on a Binding<String> is refused.
expect Resolve.elements(fixture, [], [{ ..field_entry, tells: Binds({ label: "text", value: Flag }) }]) == Err(Refused("TextField.init(_:text:axis:)'s text is Binding<String>, not Binding<Bool>"))

# A title left unfed on a bare view is refused (rule 11: Roc's strings are not localization
# keys).
expect Resolve.elements(fixture, [], [{ ..field_entry, fed: [{ param: "axis", swift: ".vertical" }] }]) == Err(Refused("TextField.init(_:text:axis:): a view not titled takes no title; its title is fed or refused"))

# A parameter fed twice is refused.
expect Resolve.elements(fixture, [], [{ ..field_entry, fed: [{ param: "axis", swift: ".vertical" }, { param: "axis", swift: ".horizontal" }, { param: "title", swift: "\"\"" }] }]) == Err(Refused("TextField.init(_:text:axis:) feeds axis twice"))

# A fed parameter must be the initializer's, and filled by nothing else.
expect Resolve.elements(fixture, [], [{ ..field_entry, fed: field_entry.fed.append({ param: "prompt", swift: "nil" }) }]) == Err(Refused("TextField.init(_:text:axis:) has no parameter prompt to feed"))
expect Resolve.elements(fixture, [], [{ ..field_entry, fed: field_entry.fed.append({ param: "text", swift: "\"\"" }) }]) == Err(Refused("TextField.init(_:text:axis:)'s text is what it tells Roc, not fed"))
expect Resolve.elements(fixture, [], [{ ..toggle_entry, fed: [{ param: "title", swift: "\"\"" }] }]) == Err(Refused("Toggle.init(_:isOn:)'s title is its title, not fed"))

# A binding's label is SwiftUI's: one it lacks is refused.
expect Resolve.elements(fixture, [], [{ ..toggle_entry, tells: Binds({ label: "on", value: Flag }) }]) == Err(Refused("Toggle.init(_:isOn:) has no parameter labelled on"))

# A titled flag: Toggle's builder is title, value, props, made.
expect
	match Resolve.elements(fixture, [], [toggle_entry]) {
		Ok(es) => EmitRoc.elements(es).contains("toggle : Str, Bool, Elements.ToggleProps, (Bool -> msg) -> View(msg)") and EmitRoc.elements(es).contains("View.typed(\"is-on\"")
		Err(_) => Bool.False
	}

# The whole builders: a flag's word is parsed once, at the wire's edge.
expect
	match Resolve.elements(fixture, [], [toggle_entry, field_entry]) {
		Ok(es) =>
			EmitRoc.elements(es).contains("\ttoggle = |title, value, props, made| View.hearing(\"ui-toggle\", Ui.view_attrs([(IsOn, Ui.bool_word(value))].concat(Elements.toggle_attrs(props))), [View.typed(\"is-on\", |sent| made(Ui.bool_of_word(sent)))], [Text(title)])\n")
				and EmitRoc.elements(es).contains("\tfield = |value, props, made| View.hearing(\"ui-field\", Ui.view_attrs([(Text, value)].concat(Elements.field_attrs(props))), [View.typed(\"text\", made)], [])\n")
		Err(_) => Bool.False
	}

# The host's shared binding is written once, and only when an element binds.
expect
	match Resolve.elements(fixture, [], [field_entry]) {
		Ok(es) => EmitSwift.swiftui([], [], [], es).contains("enum RocShown") and EmitSwift.swiftui([], [], [], es).contains("struct FieldBound: View")
		Err(_) => Bool.False
	}
expect !(EmitSwift.swiftui([], [], [], []).contains("RocShown"))

# The host: the props method takes the binding and passes the fed parameters as written; the
# bound view holds what the person set; the reader reads the value and its change.
expect
	match Resolve.elements(fixture, [], [field_entry, toggle_entry]) {
		Ok(es) => {
			swiftui = EmitSwift.swiftui([], [], [], es)
			values = EmitSwift.values([], [], [], es)
			swiftui.contains("    func field(text: Binding<String>) -> some View {\n        TextField(\"\", text: text, axis: .vertical)\n    }\n")
				and swiftui.contains("        props.toggle(title, isOn: .roc(value, shown: $shown, send: send))\n")
				and swiftui.split_on("enum RocShown").len() == 2
				and values.contains(".field(FieldProps(reading: &read), text: read.string(\"text\"), change: read.event(\"text\"))")
				and values.contains(".toggle(ToggleProps(reading: &read), title: title, isOn: (read.word(\"is-on\") as RocFlag) == .on, change: read.event(\"is-on\"))")
				and values.contains("enum RocFlag: String, Sendable")
		}
		Err(_) => Bool.False
	}

# A bound view is a host name too.
expect
	match Resolve.elements(fixture, [], [field_entry, { ..toggle_entry, props: "FieldBound" }]) {
		Ok(es) => Resolve.names_distinct([], [], es) == Err(Refused("FieldBound is generated twice: props of Toggle(_:isOn:), bound view of TextField(_:text:axis:)"))
		Err(_) => Bool.False
	}

# A view with children binds nothing yet.
expect Resolve.elements(made, [], [{ ..hstack, swift: { path: ["Made", "init(text:content:)"], takes: Sole }, tells: Binds({ label: "text", value: Text }), fields: [], host_fields: [] }]) == Err(Refused("Made.init(text:content:): a view with children binds nothing yet; no element needs one"))

# A view builder is not fed.
expect shown({ ..hstack, fed: [{ param: "content", swift: "EmptyView()" }] }) == Err(Refused("HStack.init(alignment:spacing:content:)'s content is a view builder, not fed"))

# A fed name matching two parameters (a label, and another's internal name) is refused.
expect Resolve.elements(made, [], [{ ..hstack, swift: { path: ["Made", "init(_:title:)"], takes: Sole }, shows: Bare, fields: [], host_fields: [], fed: [{ param: "title", swift: "0" }] }]) == Err(Refused("Made.init(_:title:)'s title names two parameters; feed one"))

# Rule 16: a `String` parameter with no default is the builder's argument.
symbol_entry : Spec.Element
symbol_entry = {
	swift: { path: ["Image", "init(systemName:)"], takes: Sole },
	method: "image",
	tag: "ui-symbol",
	builder: "symbol",
	props: "SymbolProps",
	doc: "d",
	builder_doc: "d",
	arguments: [{ label: "systemName", attr: "SystemName" }],
	fields: [],
	host_fields: [],
	fed: [],
	shows: Bare,
	tells: Silent,
}

expect
	match Resolve.elements(fixture, [], [symbol_entry]) {
		Ok(es) => EmitRoc.elements(es).contains("symbol : Str, Elements.SymbolProps -> View(msg)") and EmitRoc.elements(es).contains("[(SystemName, system_name)]")
		Err(_) => Bool.False
	}

# An argument whose parameter has a default is refused: it is a props field.
expect Resolve.elements(fixture, [], [{ ..symbol_entry, swift: { path: ["HStack", "init(alignment:spacing:content:)"], takes: Sole }, shows: Holds, arguments: [{ label: "spacing", attr: "Spacing" }] }]) == Err(Refused("HStack.init(alignment:spacing:content:)'s spacing is CGFloat?, not String"))

# The call reads the argument from the props, and the host's props hold it under its label.
expect
	match Resolve.elements(fixture, [], [symbol_entry]) {
		Ok([e]) =>
			calls_shown(e) == ["image Image(systemName:): systemName: given"]
				and EmitSwift.values([], [], [], [e]).contains("    let systemName: String\n")
				and EmitSwift.values([], [], [], [e]).contains("self.init(systemName: read.string(\"system-name\"))")
				and EmitSwift.swiftui([], [], [], [e]).contains("        Image(systemName: systemName)\n")
		_ => Bool.False
	}

# An argument the initializer lacks, or that is also a field, is refused.
expect Resolve.elements(fixture, [], [{ ..symbol_entry, arguments: [{ label: "name", attr: "Name" }] }]) == Err(Refused("Image.init(systemName:) has no parameter labelled name"))
expect Resolve.elements(fixture, [], [{ ..symbol_entry, fed: [{ param: "systemName", swift: "\"x\"" }] }]) == Err(Refused("Image.init(systemName:)'s systemName is an argument, not fed"))

# An argument is its own: named once, no host field's name, no attribute already sent, and no
# name the builder already gives a parameter of its own.
expect Resolve.elements(fixture, [], [{ ..symbol_entry, arguments: symbol_entry.arguments.concat(symbol_entry.arguments) }]) == Err(Refused("Image.init(systemName:) names the argument systemName twice"))
expect Resolve.elements(fixture, [], [{ ..symbol_entry, host_fields: [OursHost({ field: "systemName", swift: "String", parse: "read.string(\"name\")", doc: "d" })] }]) == Err(Refused("Image.init(systemName:)'s systemName is both a host field and an argument"))
expect Resolve.elements(fixture, [], [{ ..symbol_entry, arguments: symbol_entry.arguments.append({ label: "other", attr: "SystemName" }) }]) == Err(Refused("Image.init(systemName:) sends the attribute SystemName twice"))
expect Resolve.elements(fixture, [], [{ ..symbol_entry, arguments: [{ label: "props", attr: "Name" }] }]) == Err(Refused("Image.init(systemName:)'s argument props is the builder's props, a name it already uses"))
expect Resolve.elements(fixture, [], [{ ..symbol_entry, arguments: [{ label: "value", attr: "Name" }] }]) == Err(Refused("Image.init(systemName:)'s argument value is the builder's value, a name it already uses"))
