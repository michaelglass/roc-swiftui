## The Swift side of the resolved value types: each an enum the host parses Roc's words into
## (RocGenerated.swift, Foundation only), and its SwiftUI value (RocGeneratedSwiftUI.swift).
## Each case is SwiftUI's member's name.
##
## Part of the generator of packages/ui's vocabulary, which is cut down from Luke Boswell's
## roc-native-macos, platform/Ui.roc at 1b4142f
## (https://github.com/lukewilliamboswell/roc-native-macos; Copyright © 2026 Luke Boswell;
## Universal Permissive License v1.0, UPL-1.0, LICENSES/UPL-1.0.txt).
import Case
import Doc
import Resolve
import Spec

EmitSwift := [].{

	## Each union's enum, its raw values the wire words; then each modifier's types, and an
	## `Attributes` extension parsing each modifier's attribute (RocElement.swift's
	## `Attributes`); a blank line between blocks. An enum's cases are in the spec's order: a
	## run of cases whose words are their names shares one `case` line, and any other gets its
	## raw value on a line of its own. A case is declared as SwiftUI declares it, a Swift
	## keyword in backticks. Then each points union the elements use (`points`, as
	## `Resolve.points` gives them), each element's props (a struct, and its `init(reading:)`
	## reading each field from its attribute), and each titled element's reading: its props, its
	## title and its route. Doc lines are wrapped at 96 columns.
	values : List(Resolve.Union), List(Resolve.Modifier), List(Resolve.Points), List(Resolve.Element) -> Str
	values = |unions, modifiers, points, elements| {
		parsed = modifier_parses(modifiers).concat(points.join_map(parse_points))
		parses = if (parsed.is_empty()) [] else ["/// Each attribute a generated type is sent as, read as Values.roc writes it.\nextension Attributes {\n${Str.join_with(parsed, "\n")}}\n"]
		flag = if (elements.any(binds_flag)) [roc_flag] else []
		Str.join_with(unions.map(enum).concat(modifiers.join_map(host_types)).concat(points.map(points_enum)).concat(flag).concat(elements.map(props_struct)).concat(parses).concat(elements.map(props_reading)).concat(elements.join_map(element_reading)), "\n")
	}

	## Each enum's `swiftUI`, SwiftUI's value for each case; each always-sent modifier's struct's
	## `swiftUI`; an extension of each modifier's owner (`View`, `Text`), in the order the
	## modifiers first name them, applying each set-only modifier and each of whole points, `nil`
	## when not set; each
	## points union's `swiftUI`; and each element's calls of SwiftUI's view (methods on its props:
	## one for a view with children, one for each initializer of a titled one); a blank line
	## between blocks.
	swiftui : List(Resolve.Union), List(Resolve.Modifier), List(Resolve.Points), List(Resolve.Element) -> Str
	swiftui = |unions, modifiers, points, elements| {
		structs = modifiers.join_map(
			|m|
				match m.sending {
					Always(f) => [struct_swiftui(f)]
					WhenSent(_) | WhenSet(_) => []
				},
		)
		applied = modifiers.join_map(
			|m|
				match m.sending {
					Always(_) => []
					WhenSent(w) => [(m.owner, apply_points(m, w))]
					WhenSet(set) => [(m.owner, apply(m, set))]
				},
		)
		owners = applied.fold([], |seen, (owner, _)| if (seen.contains(owner)) seen else seen.append(owner))
		views = owners.map(|owner| "extension ${owner} {\n${Str.join_with(applied.keep_if(|(of, _)| of == owner).map(|(_, method)| method), "\n")}}\n")
		bound = elements.join_map(bound_view)
		shared = if (bound.is_empty()) [] else [shown_once]
		Str.join_with(unions.map(extension).concat(structs).concat(views).concat(points.map(points_swiftui)).concat(elements.join_map(element_calls)).concat(shared).concat(bound), "\n")
	}
}

## Whether an element binds a flag.
binds_flag : Resolve.Element -> Bool
binds_flag = |e|
	match e.tells {
		Binds({ value: Flag, .. }) => Bool.True
		Binds({ value: Text, .. }) | Silent | Sends(_) => Bool.False
	}

## A flag on the wire (rule 14): `true` or `false`, any other word refused as every word is.
roc_flag : Str
roc_flag =
	\\/// A bound flag as Roc sends it.
	\\enum RocFlag: String, Sendable {
	\\    /// On.
	\\    case on = "true"
	\\    /// Off.
	\\    case off = "false"
	\\}
	\\

## Rule 14 on the host, once when any element binds: what a bound control shows, and a binding
## that sends each change once.
shown_once : Str
shown_once =
	\\/// What a bound control shows: Roc's value, or what the person set since (sent; Roc's not back yet).
	\\/// Roc must accept or change each value it is sent, or the control stays wrong (`Binding.roc`).
	\\enum RocShown<Value: Equatable & Sendable>: Equatable, Sendable {
	\\    /// Roc's value.
	\\    case rocs
	\\    /// What the person set.
	\\    case set(Value)
	\\}
	\\
	\\extension Binding where Value: Equatable & Sendable {
	\\    /// Roc's `value`, or what the person set since. SwiftUI writes a binding to say what the
	\\    /// control holds, not that it changed (as editing begins and ends, and twice a write), so a
	\\    /// write of what already shows is not sent; any other goes to `send` once.
	\\    ///
	\\    /// That relies on a rule of Roc's screens: after a change is sent, Roc's value either changes
	\\    /// or becomes exactly what was set. Roc must accept or change the value it is sent, or the
	\\    /// control stays wrong: a screen that refuses or filters a change never changes `value`, so
	\\    /// what the person set keeps showing.
	\\    @MainActor
	\\    static func roc(
	\\        _ value: Value, shown: Binding<RocShown<Value>>, send: @escaping @MainActor (Value) -> Void
	\\    ) -> Binding<Value> {
	\\        func showing() -> Value {
	\\            switch shown.wrappedValue {
	\\            case .rocs: value
	\\            case .set(let set): set
	\\            }
	\\        }
	\\        return Binding(
	\\            get: { showing() },
	\\            set: { new in
	\\                guard new != showing() else { return }
	\\                shown.wrappedValue = .set(new)
	\\                send(new)
	\\            })
	\\    }
	\\}
	\\

## A binding element's view (rule 14), holding what the person set until Roc's next value. A
## view with children that binds is refused in Resolve, so no bound view holds children.
bound_view : Resolve.Element -> List(Str)
bound_view = |e|
	match e.tells {
		Silent | Sends(_) => []
		Binds(b) => {
			t = bound_swift(b.value)
			(title_field, title_arg) =
				match e.shows {
					Titled(_) => ("    let title: String\n", "title, ")
					Holds | Bare => ("", "")
				}
			[
				Str.join_with(
					[
						"/// A `${e.tag}` bound to Roc's value: what the person set shows until Roc's next value.\n",
						"/// Roc must accept or change each value it is sent, or the control stays wrong.\n",
						"struct ${Resolve.bound_name(e)}: View {\n",
						"    let props: ${e.props}\n",
						title_field,
						"    let value: ${t}\n",
						"    let send: @MainActor (${t}) -> Void\n",
						"    @State private var shown: RocShown<${t}> = .rocs\n\n",
						"    var body: some View {\n",
						"        props.${e.method}(${title_arg}${b.label}: .roc(value, shown: $shown, send: send))\n",
						"            // Roc's value wins once it arrives.\n",
						"            .onChange(of: value) { shown = .rocs }\n",
						"    }\n",
						"}\n",
					],
					"",
				),
			]
		}
	}

## A modifier's types: an always-sent one's struct, or its whole points; a set-only one's
## payload structs and its enum, `nil` standing for not set.
host_types : Resolve.Modifier -> List(Str)
host_types = |m|
	match m.sending {
		WhenSent(w) => [points_struct(m, w)]
		Always(f) => {
			doc = Doc.lines("", "///", "${m.doc} (SwiftUI's `${f.swift}`, as Values.roc's `${f.roc}` sends it: each field whole points, so none is negative.)")
			stored = Str.join_with(f.fields.map(|name| "    private let ${name}Points: UInt32\n"), "")
			params = Str.join_with(f.fields.map(|name| "${name}: UInt32"), ", ")
			sets = Str.join_with(f.fields.map(|name| "        ${name}Points = ${name}\n"), "")
			reads = Str.join_with(f.fields.map(|name| "\n    /// Its `${name}`, in points.\n    var ${name}: Double { Double(${name}Points) }\n"), "")
			["${doc}struct ${f.host}: Equatable, Sendable {\n${stored}\n    /// Each field in whole points.\n    init(${params}) {\n${sets}    }\n${reads}}\n"]
		}
		WhenSet(set) => {
			payload_structs = set.payloads.join_map(
				|p|
					match p.shape {
						Fraction(names) => [percent_struct(names)]
						WholeRange(_) => []
					},
			)
			doc = Doc.lines("", "///", "${m.doc} Not set is `nil`. (SwiftUI's `${modifier_name(m)}`, as Values.roc's `${set.roc}` sends it.)")
			cases = Str.join_with(set.payloads.map(|p| "    /// `${tag_word(p.tag)}:`, then its ${payload_words(p.shape)}.\n    case ${Case.swift_case(p.tag)}(${payload_host(p.shape)})\n"), "")
			payload_structs.append("${doc}enum ${set.host}: Equatable, Sendable {\n${cases}}\n")
		}
	}

## Rule 15 on the host: whole points at least `least`, made only by `init?(points:)`.
points_struct : Resolve.Modifier, Resolve.WholePoints -> Str
points_struct = |m, w| {
	least = w.least.to_str()
	doc = Doc.lines("", "///", "${m.doc} (SwiftUI's `${m.swift}`, as Values.roc's `${w.roc}` sends it: whole points, at least ${least}.)")
	Str.join_with(
		[
			"${doc}struct ${w.host}: Equatable, Sendable {\n",
			"    /// At least ${least}.\n",
			"    let points: UInt32\n\n",
			"    /// `points`, at least ${least}; nil for any other.\n",
			"    init?(points: UInt32) {\n",
			"        guard points >= ${least} else { return nil }\n",
			"        self.points = points\n",
			"    }\n",
			"}\n",
		],
		"",
	)
}

## Rule 2's percent on the host.
percent_struct : { roc : Str, host : Str } -> Str
percent_struct = |{ roc, host }| {
	doc = Doc.lines("", "///", "A share above none and below all, as a whole percentage from 1 to 99. (SwiftUI's `Double` from 0 to 1, exclusive, as Values.roc's `${roc}` sends it.)")
	Str.join_with(
		[
			"${doc}struct ${host}: Equatable, Sendable {\n",
			"    /// From 1 to 99.\n",
			"    let percent: UInt32\n\n",
			"    /// `percent`, from 1 to 99; nil for any other.\n",
			"    init?(percent: UInt32) {\n",
			"        guard (1...99).contains(percent) else { return nil }\n",
			"        self.percent = percent\n",
			"    }\n\n",
			"    /// The share as a fraction, above 0 and below 1.\n",
			"    var fraction: Double { Double(percent) / 100 }\n",
			"}\n",
		],
		"",
	)
}

## Each modifier's parse.
modifier_parses : List(Resolve.Modifier) -> List(Str)
modifier_parses = |modifiers|
	modifiers.join_map(
		|m|
			match m.sending {
				Always(f) => [parse_fields(f)]
				WhenSent(w) => [parse_whole_points(m, w)]
				WhenSet(set) =>
					set.payloads
						.join_map(
							|p|
								match p.shape {
									Fraction(names) => [parse_percent(names)]
									WholeRange(_) => []
								},
						)
						.append(parse_when_set(m, set))
			},
	)

## Rule 6 on the host: a `CGFloat?` as an enum of whole points, not set being `nil`.
points_enum : Resolve.Points -> Str
points_enum = |p| {
	doc = Doc.lines("", "///", "Whole points; not set is `nil`. (SwiftUI's `CGFloat?`, as Values.roc's `${p.roc}` sends it, bare, so none is negative or a fraction.)")
	"${doc}enum ${p.host}: Equatable, Sendable {\n    /// A whole number: this many points.\n    case ${Case.swift_case(p.tag)}(UInt32)\n}\n"
}

## Rule 6's parse: no attribute is `nil`; otherwise a whole number, or a fatal error.
parse_points : Resolve.Points -> List(Str)
parse_points = |p| {
	attr = attr_word(p.attr)
	method = Case.swift_case(p.host)
	[
		"    /// `${attr}`'s word: a whole number of points; nil for any other.\n    static func ${method}(_ word: String) -> ${p.host}? {\n        whole(word[...]).map(${p.host}.${Case.swift_case(p.tag)})\n    }\n",
		"${Doc.lines("    ", "///", "`${attr}`, sent only when set: a whole number of points; `nil` without it, and a fatal error for any other word.")}    mutating func ${method}() -> ${p.host}? {\n        guard let value = optional(\"${attr}\") else { return nil }\n        guard let parsed = Self.${method}(value) else { wrong(\"${attr}\", value) }\n        return parsed\n    }\n",
	]
}

## Rule 6's SwiftUI value: the points, as a `CGFloat`.
points_swiftui : Resolve.Points -> Str
points_swiftui = |p|
	"extension ${p.host} {\n    /// SwiftUI's `CGFloat`, in points (`nil`, not set, is the `${p.host}?` itself).\n    var swiftUI: CGFloat {\n        switch self {\n        case .${Case.swift_case(p.tag)}(let points): CGFloat(points)\n        }\n    }\n}\n"

## An element's props on the host: each field, with its doc.
props_struct : Resolve.Element -> Str
props_struct = |e| {
	doc = Doc.lines("", "///", "${e.doc} (SwiftUI's `${e.swift}`, as Elements.roc's `${e.props}` sends it, on `${e.tag}`.)")
	given = Str.join_with(e.arguments.map(|a| "    /// Its `${a.label}`, which its builder is given (rule 16).\n    let ${a.label}: String\n"), "")
	fields = Str.join_with(e.host_fields.map(|h| "${Doc.lines("    ", "///", host_doc(h))}    let ${host_name(h)}: ${host_type(h)}\n"), "")
	"${doc}struct ${e.props}: Equatable, Sendable {\n${given}${fields}}\n"
}

## An element's props read from its attributes, each field by its parse.
props_reading : Resolve.Element -> Str
props_reading = |e| {
	args = Str.join_with(e.arguments.map(|a| "${a.label}: read.string(\"${attr_word(a.attr)}\")").concat(e.host_fields.map(|h| "${host_name(h)}: ${host_parse(h)}")), ", ")
	"extension ${e.props} {\n    /// Each field read from its attribute, as Elements.roc writes it.\n    init(reading read: inout Attributes) {\n        self.init(${args})\n    }\n}\n"
}

## An element's reading when it sends a message (rules 10 and 11): its props, its title when
## titled or its children when it holds them (as the hand-written row's `.row(props, children,
## select:)`), and its route, read from its event (its closure's label's word), as the host's
## element case holds them. A bare view that sends is not exercised by any element yet.
element_reading : Resolve.Element -> List(Str)
element_reading = |e|
	match e.tells {
		Silent => []
		Sends(sends) => {
			(what, shown_param, shown_arg) =
				match e.shows {
					Titled(_) => ("its props, its title,", ", title: String", ", title: title")
					Holds => ("its props, its children,", ", children: [RocChild]", ", children")
					Bare => ("its props", "", "")
				}
			doc = Doc.lines("    ", "///", "A `${e.tag}`: ${what} and where its `${sends.label}` goes.")
			["extension RocElement {\n${doc}    static func ${Case.camel(e.builder)}(_ read: inout Attributes${shown_param}) -> RocElement {\n        .${Case.camel(e.builder)}(${e.props}(reading: &read)${shown_arg}, ${sends.route}: read.event(\"${Case.word(sends.label)}\"))\n    }\n}\n"]
		}
		Binds(b) => {
			(shown_param, shown_arg) = shown_by(e)
			word = Case.word(b.label)
			read_value = match b.value {
				Text => "read.string(\"${word}\")"
				Flag => "(read.word(\"${word}\") as RocFlag) == .on"
			}
			doc = Doc.lines("    ", "///", "A `${e.tag}`: its props, Roc's `${b.label}`, and where a change to it goes.")
			["extension RocElement {\n${doc}    static func ${Case.camel(e.builder)}(_ read: inout Attributes${shown_param}) -> RocElement {\n        .${Case.camel(e.builder)}(${e.props}(reading: &read)${shown_arg}, ${b.label}: ${read_value}, change: read.event(\"${word}\"))\n    }\n}\n"]
		}
	}

## What an element shows, as its reader takes it and passes it on: its title, its children, or
## nothing.
shown_by : Resolve.Element -> (Str, Str)
shown_by = |e|
	match e.shows {
		Titled(_) => (", title: String", ", title: title")
		Holds => (", children: [RocChild]", ", children")
		Bare => ("", "")
	}

## A bound value's type on the host.
bound_swift : Spec.Bound -> Str
bound_swift = |bound|
	match bound {
		Text => "String"
		Flag => "Bool"
	}

## An element's calls of SwiftUI's view, each a method on its props (rules 9 and 12): its
## chosen initializer's (holding `content`, for a view with children), then, for a titled
## one, each other initializer's, overloaded.
element_calls : Resolve.Element -> List(Str)
element_calls = |e| {
	(main_doc, also) =
		match e.shows {
			Holds => ("SwiftUI's `${e.main.swift}`, holding `content`.", [])
			Titled(t) => ("SwiftUI's `${e.main.swift}`.", t.also)
			Bare => ("SwiftUI's `${e.main.swift}`.", [])
		}
	methods = [props_method(main_doc, e.method, e.main.view, e.main.params)].concat(also.map(|c| props_method("SwiftUI's `${c.swift}`.", e.method, c.view, c.params)))
	["extension ${e.props} {\n${Str.join_with(methods, "\n")}}\n"]
}

## A props method calling SwiftUI's view: a props field read from `self` (its `swiftUI`), the
## title a `String`, the closure `@escaping`, a view builder a `@ViewBuilder` closure, the
## binding a `Binding<T>`, and a fed parameter its Swift expression as written (rule 13).
props_method : Str, Str, Str, List(Resolve.CallParam) -> Str
props_method = |doc, method, view, params| {
	generics = params.keep_oks(
		|p|
			match p {
				Builder(b) => Ok(b)
				Field(_) | Title(_) | Action(_) | Bound(_) | Fed(_) | Given(_) => Err(NotABuilder)
			},
	)
	taken = params.keep_oks(
		|p|
			match p {
				Field(_) | Fed(_) | Given(_) => Err(ReadFromSelf)
				Title(name) => Ok("_ ${name}: String")
				Action({ label, type }) => Ok("${label}: @escaping ${type}")
				Builder(b) => Ok(builder_param(b))
				Bound(b) => Ok("${b.label}: Binding<${bound_swift(b.value)}>")
			},
	)
	args = params.map(
		|p|
			match p {
				Field(a) => "${a.label}: ${swiftui_of(a.field, a.value)}"
				Title(name) => name
				Action({ label, .. }) => "${label}: ${label}"
				Builder(b) => "${b.label}: ${b.label}"
				Bound(b) => "${b.label}: ${b.label}"
				Fed({ label: Labelled(label), swift }) => "${label}: ${swift}"
				Fed({ label: Unlabelled, swift }) => swift
				Given({ label }) => "${label}: ${label}"
			},
	)
	"    /// ${doc}\n    func ${method}${generic_list(generics)}(${Str.join_with(taken, ", ")}) -> some View {\n        ${view}(${Str.join_with(args, ", ")})\n    }\n"
}

## `<Label: View>` for each view builder's view, or nothing.
generic_list : List(Resolve.Builder) -> Str
generic_list = |builders| if (builders.is_empty()) "" else "<${Str.join_with(builders.map(|b| "${b.generic}: View"), ", ")}>"

## A view builder as a parameter.
builder_param : Resolve.Builder -> Str
builder_param = |b| "@ViewBuilder ${b.label}: () -> ${b.generic}"

## The value named `name` as SwiftUI's call takes it: its `swiftUI`, through `?` where it may be
## `nil`.
swiftui_of : Str, Resolve.ParamValue -> Str
swiftui_of = |name, value|
	match value {
		Value({ absent: AlwaysSent, .. }) => "${name}.swiftUI"
		Value({ absent: DefaultSendsNothing, .. }) | Points(_) => "${name}?.swiftUI"
	}

## A parameter's value's Swift type: its enum (optional when it may be not set), or a points
## enum (optional).
value_host : Resolve.ParamValue -> Str
value_host = |value|
	match value {
		Value(u) =>
			match u.absent {
				AlwaysSent => u.host
				DefaultSendsNothing => "${u.host}?"
			}
		Points(p) => "${p.host}?"
	}

host_name : Resolve.HostField -> Str
host_name = |h|
	match h {
		FromParam({ field, .. }) | OursHost({ field, .. }) => field
	}

host_doc : Resolve.HostField -> Str
host_doc = |h|
	match h {
		FromParam({ doc, .. }) | OursHost({ doc, .. }) => doc
	}

## A field's Swift type: a value's enum (optional when it may be not set), a points enum
## (optional), or ours.
host_type : Resolve.HostField -> Str
host_type = |h|
	match h {
		FromParam({ value, .. }) => value_host(value)
		OursHost({ swift, .. }) => swift
	}

## A field's parse over `read`: a value's word (optional when it may be not set), its points,
## or ours.
host_parse : Resolve.HostField -> Str
host_parse = |h|
	match h {
		FromParam({ attr, value: Value(u), .. }) =>
			match u.absent {
				AlwaysSent => "read.word(\"${attr_word(attr)}\")"
				DefaultSendsNothing => "read.optionalWord(\"${attr_word(attr)}\")"
			}
		FromParam({ value: Points(p), .. }) => "read.${Case.swift_case(p.host)}()"
		OursHost({ parse, .. }) => parse
	}

## An `AttrName` tag as the host reads it: `Alignment` is `alignment`.
attr_word : Str -> Str
attr_word = |attr| Case.word(Case.swift_case(attr))

## Rule 1's parse: the fields, each a whole number, one space apart.
parse_fields : Resolve.Fields -> Str
parse_fields = |f| {
	count = f.fields.len().to_str()
	args = Str.join_with(f.fields.map_with_index(|name, i| "${name}: fields[${i.to_str()}]"), ", ")
	doc = Doc.lines("    ", "///", "The attribute `name`: its ${Str.join_with(f.fields.map(|name| "`${name}`"), ", ")}, each a whole number of points, one space apart.")
	Str.join_with(
		[
			"${doc}    mutating func ${Case.swift_case(f.host)}(_ name: String) -> ${f.host} {\n",
			"        let value = string(name)\n",
			"        let parts = value.split(separator: \" \", omittingEmptySubsequences: false)\n",
			"        let fields = parts.compactMap(Self.whole)\n",
			"        guard parts.count == ${count}, fields.count == ${count} else { wrong(name, value) }\n",
			"        return ${f.host}(${args})\n",
			"    }\n",
		],
		"",
	)
}

## Rule 15's parse: no attribute is `nil`; otherwise whole points at least the least, or a fatal
## error.
parse_whole_points : Resolve.Modifier, Resolve.WholePoints -> Str
parse_whole_points = |m, w| {
	doc = Doc.lines("    ", "///", "`${m.attr}`, sent only when set: a whole number of points, at least ${w.least.to_str()}; `nil` without it, and a fatal error for any other word.")
	Str.join_with(
		[
			"${doc}    mutating func ${m.method}() -> ${w.host}? {\n",
			"        guard let value = optional(\"${m.attr}\") else { return nil }\n",
			"        guard let points = Self.whole(value[...]), let parsed = ${w.host}(points: points) else {\n",
			"            wrong(\"${m.attr}\", value)\n",
			"        }\n",
			"        return parsed\n",
			"    }\n",
		],
		"",
	)
}

## Rule 2's parse: a whole percent.
parse_percent : { roc : Str, host : Str } -> Str
parse_percent = |{ roc, host }|
	"    /// A whole percentage from 1 to 99, as Values.roc's `${roc}` writes it; nil for any other.\n    static func ${Case.swift_case(host)}(_ text: Substring) -> ${host}? {\n        whole(text).flatMap(${host}.init(percent:))\n    }\n"

## Rule 3's parse: no attribute is `nil`; otherwise a tag's word and its payload's words, `:`
## between them, or a fatal error.
parse_when_set : Resolve.Modifier, Resolve.WhenSet -> Str
parse_when_set = |m, set| {
	words = listed(set.payloads.map(|p| "`${tag_word(p.tag)}:…`"))
	word_doc = Doc.lines("    ", "///", "`${m.attr}`'s word: ${words}; nil for any other.")
	doc = Doc.lines("    ", "///", "`${m.attr}`, sent only when set: ${words}; `nil` without it, and a fatal error for any other word.")
	tries = Str.join_with(
		set.payloads.map(
			|p| {
				word = tag_word(p.tag)
				case_name = Case.swift_case(p.tag)
				(conditions, made) =
					match p.shape {
						Fraction({ host, .. }) => ("parts.count == 2, parts[0] == \"${word}\", let share = Self.${Case.swift_case(host)}(parts[1])", ".${case_name}(share)")
						WholeRange(_) => ("parts.count == 3, parts[0] == \"${word}\", let low = Self.whole(parts[1]), let high = Self.whole(parts[2]), low <= high", ".${case_name}(low...high)")
					}
				"        if ${conditions} {\n            return ${made}\n        }\n"
			},
		),
		"",
	)
	Str.join_with(
		[
			"${word_doc}    static func ${m.method}(_ word: String) -> ${set.host}? {\n",
			"        let parts = word.split(separator: \":\", omittingEmptySubsequences: false)\n",
			tries,
			"        return nil\n",
			"    }\n\n",
			"${doc}    mutating func ${m.method}() -> ${set.host}? {\n",
			"        guard let value = optional(\"${m.attr}\") else { return nil }\n",
			"        guard let parsed = Self.${m.method}(value) else { wrong(\"${m.attr}\", value) }\n",
			"        return parsed\n",
			"    }\n",
		],
		"",
	)
}

## An always-sent struct's SwiftUI value.
struct_swiftui : Resolve.Fields -> Str
struct_swiftui = |f| {
	args = Str.join_with(f.fields.map(|name| "${name}: ${name}"), ", ")
	"extension ${f.host} {\n    /// SwiftUI's `${f.swift}`.\n    var swiftUI: ${f.swift} { ${f.swift}(${args}) }\n}\n"
}

## A set-only modifier as a `View` method taking its enum, `nil` when not set.
apply : Resolve.Modifier, Resolve.WhenSet -> Str
apply = |m, set| {
	call = if (set.param == m.method) "self.${m.method}" else m.method
	(doc, nil_arm) =
		match set.on_nil {
			NilOverload(inner) => ("`nil` when not set, or the case's own.", "${call}(${inner}?.none)")
			NotApplied => ("none applied when not set.", "self")
		}
	arms = Str.join_with(
		set.payloads.map(
			|p|
				match p.shape {
					Fraction(_) => "        case .${Case.swift_case(p.tag)}(let share): ${call}(share.fraction)\n"
					WholeRange(_) => "        case .${Case.swift_case(p.tag)}(let lines): ${call}(Int(lines.lowerBound)...Int(lines.upperBound))\n"
				},
		),
		"",
	)
	Str.join_with(
		[
			"    /// SwiftUI's `${modifier_name(m)}`: ${doc}\n",
			"    @ViewBuilder\n",
			"    func ${m.method}(_ ${set.param}: ${set.host}?) -> some View {\n",
			"        switch ${set.param} {\n",
			"        case nil: ${nil_arm}\n",
			arms,
			"        }\n",
			"    }\n",
		],
		"",
	)
}

## Rule 15 applied: a method of the modifier's owner (whose SwiftUI method returns the owner
## itself, as `Text.kerning(_:)` does) taking its points, none applied when not set.
apply_points : Resolve.Modifier, Resolve.WholePoints -> Str
apply_points = |m, w|
	Str.join_with(
		[
			"    /// SwiftUI's `${modifier_name(m)}`: none applied when not set.\n",
			"    func ${m.method}(_ ${w.param}: ${w.host}?) -> ${m.owner} {\n",
			"        guard let ${w.param} else { return self }\n",
			"        return self.${m.method}(CGFloat(${w.param}.points))\n",
			"    }\n",
		],
		"",
	)

## A modifier's name without its owner: `lineLimit(_:)`.
modifier_name : Resolve.Modifier -> Str
modifier_name = |m| m.swift.drop_prefix("${m.owner}.")

## A tag's wire word: `Between` is `between`.
tag_word : Str -> Str
tag_word = |tag| Case.word(Case.swift_case(tag))

## A payload's type on the host: a whole range's bounds are `UInt32`, so neither is negative.
payload_host : [Fraction({ roc : Str, host : Str }), WholeRange({ roc : Str })] -> Str
payload_host = |shape|
	match shape {
		Fraction({ host, .. }) => host
		WholeRange(_) => "ClosedRange<UInt32>"
	}

## What a payload's words are.
payload_words : [Fraction({ roc : Str, host : Str }), WholeRange({ roc : Str })] -> Str
payload_words = |shape|
	match shape {
		Fraction(_) => "whole percent"
		WholeRange(_) => "least and greatest, `:` between them"
	}

enum : Resolve.Union -> Str
enum = |u| {
	doc = Doc.lines("", "///", "${u.doc} (SwiftUI's `${u.swift}`, as Values.roc's `${u.roc}` sends it.)")
	words = Doc.lines("    ", "///", "${listed(u.tags.map(|t| "`${t.word}`"))}.")
	"${doc}enum ${u.host}: String, Sendable {\n${words}${case_lines(u.tags)}}\n"
}

## The cases in order: a run whose words are their names on one line, any other on its own.
case_lines : List(Resolve.Tag) -> Str
case_lines = |tags| {
	var $lines = []
	var $run = []
	for t in tags {
		if t.word == t.swift {
			$run = $run.append(declared(t))
		} else {
			$lines = $lines.concat(shared_line($run)).append("    case ${declared(t)} = \"${t.word}\"\n")
			$run = []
		}
	}
	Str.join_with($lines.concat(shared_line($run)), "")
}

## A run of cases as one `case` line, or none for no run.
shared_line : List(Str) -> List(Str)
shared_line = |run| if (run.is_empty()) [] else ["    case ${Str.join_with(run, ", ")}\n"]

extension : Resolve.Union -> Str
extension = |u| {
	arms = Str.join_with(u.tags.map(|t| "        case .${t.swift}: .${t.swift}\n"), "")
	"extension ${u.host} {\n    /// SwiftUI's `${u.swift}`.\n    var swiftUI: ${u.swift} {\n        switch self {\n${arms}        }\n    }\n}\n"
}

## A case's name as its declaration spells it.
declared : Resolve.Tag -> Str
declared = |t|
	match t.spelling {
		Bare => t.swift
		Backticked => "`${t.swift}`"
	}

## `a`, `a or b`, `a, b or c`.
listed : List(Str) -> Str
listed = |items|
	match items {
		[.. as init, last] if !init.is_empty() => "${Str.join_with(init, ", ")} or ${last}"
		_ => Str.join_with(items, "")
	}

weight_union : Resolve.Union
weight_union = { roc: "Weight", host: "Weight", swift: "Font.Weight", doc: "A weight.", tags: [{ tag: "Semibold", word: "semibold", swift: "semibold", spelling: Bare }, { tag: "Bold", word: "bold", swift: "bold", spelling: Bare }, { tag: "Heavy", word: "heavy", swift: "heavy", spelling: Bare }], absent: AlwaysSent }

align_union : Resolve.Union
align_union = { roc: "VerticalAlign", host: "VerticalAlign", swift: "VerticalAlignment", doc: "A row's alignment.", tags: [{ tag: "Top", word: "top", swift: "top", spelling: Bare }, { tag: "FirstTextBaseline", word: "first-text-baseline", swift: "firstTextBaseline", spelling: Bare }, { tag: "Center", word: "center", swift: "center", spelling: Bare }], absent: AlwaysSent }

detent_union : Resolve.Union
detent_union = { roc: "Detent", host: "Detent", swift: "PresentationDetent", doc: "A sheet's height.", tags: [{ tag: "Large", word: "large", swift: "large", spelling: Bare }], absent: AlwaysSent }

expect
	EmitSwift.values([weight_union], [], [], [])
		==
		\\/// A weight. (SwiftUI's `Font.Weight`, as Values.roc's `Weight` sends it.)
		\\enum Weight: String, Sendable {
		\\    /// `semibold`, `bold` or `heavy`.
		\\    case semibold, bold, heavy
		\\}
		\\

expect
	EmitSwift.values([align_union, detent_union], [], [], [])
		==
		\\/// A row's alignment. (SwiftUI's `VerticalAlignment`, as Values.roc's `VerticalAlign` sends
		\\/// it.)
		\\enum VerticalAlign: String, Sendable {
		\\    /// `top`, `first-text-baseline` or `center`.
		\\    case top
		\\    case firstTextBaseline = "first-text-baseline"
		\\    case center
		\\}
		\\
		\\/// A sheet's height. (SwiftUI's `PresentationDetent`, as Values.roc's `Detent` sends it.)
		\\enum Detent: String, Sendable {
		\\    /// `large`.
		\\    case large
		\\}
		\\

expect
	EmitSwift.swiftui([weight_union, detent_union], [], [], [])
		==
		\\extension Weight {
		\\    /// SwiftUI's `Font.Weight`.
		\\    var swiftUI: Font.Weight {
		\\        switch self {
		\\        case .semibold: .semibold
		\\        case .bold: .bold
		\\        case .heavy: .heavy
		\\        }
		\\    }
		\\}
		\\
		\\extension Detent {
		\\    /// SwiftUI's `PresentationDetent`.
		\\    var swiftUI: PresentationDetent {
		\\        switch self {
		\\        case .large: .large
		\\        }
		\\    }
		\\}
		\\

design_union : Resolve.Union
design_union = { roc: "Design", host: "Design", swift: "Font.Design", doc: "A design.", tags: [{ tag: "Default", word: "default", swift: "default", spelling: Backticked }, { tag: "Monospaced", word: "monospaced", swift: "monospaced", spelling: Bare }], absent: AlwaysSent }

expect
	EmitSwift.values([design_union], [], [], [])
		==
		\\/// A design. (SwiftUI's `Font.Design`, as Values.roc's `Design` sends it.)
		\\enum Design: String, Sendable {
		\\    /// `default` or `monospaced`.
		\\    case `default`, monospaced
		\\}
		\\

expect
	EmitSwift.swiftui([design_union], [], [], [])
		==
		\\extension Design {
		\\    /// SwiftUI's `Font.Design`.
		\\    var swiftUI: Font.Design {
		\\        switch self {
		\\        case .default: .default
		\\        case .monospaced: .monospaced
		\\        }
		\\    }
		\\}
		\\

style_union : Resolve.Union
style_union = { roc: "TextStyle", host: "TextStyle", swift: "Font.TextStyle", doc: "A text style.", tags: [{ tag: "LargeTitle", word: "large-title", swift: "largeTitle", spelling: Bare }, { tag: "Title2", word: "title2", swift: "title2", spelling: Bare }, { tag: "Body", word: "body", swift: "body", spelling: Bare }], absent: AlwaysSent }

expect
	EmitSwift.values([style_union], [], [], [])
		==
		\\/// A text style. (SwiftUI's `Font.TextStyle`, as Values.roc's `TextStyle` sends it.)
		\\enum TextStyle: String, Sendable {
		\\    /// `large-title`, `title2` or `body`.
		\\    case largeTitle = "large-title"
		\\    case title2, body
		\\}
		\\

kerning : Resolve.Modifier
kerning = { swift: "Text.kerning(_:)", owner: "Text", method: "kerning", attr: "kerning", doc: "How far apart.", sending: WhenSent({ roc: "Kerning", host: "Kerning", least: 1, param: "kerning" }) }

padding : Resolve.Modifier
padding = { swift: "View.padding(_:)", owner: "View", method: "padding", attr: "padding", doc: "Each edge of an inset, in points.", sending: Always({ roc: "Edges", host: "Insets", swift: "EdgeInsets", fields: ["top", "leading", "bottom", "trailing"] }) }

line_limit : Resolve.Modifier
line_limit = { swift: "View.lineLimit(_:)", owner: "View", method: "lineLimit", attr: "lines", doc: "How many lines a text area shows.", sending: WhenSet({ roc: "LineLimit", host: "LineLimit", on_nil: NilOverload("Int"), param: "limit", payloads: [{ tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }] }) }

opacity : Resolve.Modifier
opacity = { swift: "View.opacity(_:)", owner: "View", method: "opacity", attr: "opacity", doc: "How much of an element shows over what is behind it.", sending: WhenSet({ roc: "Opacity", host: "Opacity", on_nil: NotApplied, param: "opacity", payloads: [{ tag: "Translucent", shape: Fraction({ roc: "Percent", host: "Percent" }) }] }) }

expect
	EmitSwift.values([], [padding, line_limit, opacity], [], [])
		==
		\\/// Each edge of an inset, in points. (SwiftUI's `EdgeInsets`, as Values.roc's `Edges` sends it:
		\\/// each field whole points, so none is negative.)
		\\struct Insets: Equatable, Sendable {
		\\    private let topPoints: UInt32
		\\    private let leadingPoints: UInt32
		\\    private let bottomPoints: UInt32
		\\    private let trailingPoints: UInt32
		\\
		\\    /// Each field in whole points.
		\\    init(top: UInt32, leading: UInt32, bottom: UInt32, trailing: UInt32) {
		\\        topPoints = top
		\\        leadingPoints = leading
		\\        bottomPoints = bottom
		\\        trailingPoints = trailing
		\\    }
		\\
		\\    /// Its `top`, in points.
		\\    var top: Double { Double(topPoints) }
		\\
		\\    /// Its `leading`, in points.
		\\    var leading: Double { Double(leadingPoints) }
		\\
		\\    /// Its `bottom`, in points.
		\\    var bottom: Double { Double(bottomPoints) }
		\\
		\\    /// Its `trailing`, in points.
		\\    var trailing: Double { Double(trailingPoints) }
		\\}
		\\
		\\/// How many lines a text area shows. Not set is `nil`. (SwiftUI's `lineLimit(_:)`, as
		\\/// Values.roc's `LineLimit` sends it.)
		\\enum LineLimit: Equatable, Sendable {
		\\    /// `between:`, then its least and greatest, `:` between them.
		\\    case between(ClosedRange<UInt32>)
		\\}
		\\
		\\/// A share above none and below all, as a whole percentage from 1 to 99. (SwiftUI's `Double`
		\\/// from 0 to 1, exclusive, as Values.roc's `Percent` sends it.)
		\\struct Percent: Equatable, Sendable {
		\\    /// From 1 to 99.
		\\    let percent: UInt32
		\\
		\\    /// `percent`, from 1 to 99; nil for any other.
		\\    init?(percent: UInt32) {
		\\        guard (1...99).contains(percent) else { return nil }
		\\        self.percent = percent
		\\    }
		\\
		\\    /// The share as a fraction, above 0 and below 1.
		\\    var fraction: Double { Double(percent) / 100 }
		\\}
		\\
		\\/// How much of an element shows over what is behind it. Not set is `nil`. (SwiftUI's
		\\/// `opacity(_:)`, as Values.roc's `Opacity` sends it.)
		\\enum Opacity: Equatable, Sendable {
		\\    /// `translucent:`, then its whole percent.
		\\    case translucent(Percent)
		\\}
		\\
		\\/// Each attribute a generated type is sent as, read as Values.roc writes it.
		\\extension Attributes {
		\\    /// The attribute `name`: its `top`, `leading`, `bottom`, `trailing`, each a whole number of
		\\    /// points, one space apart.
		\\    mutating func insets(_ name: String) -> Insets {
		\\        let value = string(name)
		\\        let parts = value.split(separator: " ", omittingEmptySubsequences: false)
		\\        let fields = parts.compactMap(Self.whole)
		\\        guard parts.count == 4, fields.count == 4 else { wrong(name, value) }
		\\        return Insets(top: fields[0], leading: fields[1], bottom: fields[2], trailing: fields[3])
		\\    }
		\\
		\\    /// `lines`'s word: `between:…`; nil for any other.
		\\    static func lineLimit(_ word: String) -> LineLimit? {
		\\        let parts = word.split(separator: ":", omittingEmptySubsequences: false)
		\\        if parts.count == 3, parts[0] == "between", let low = Self.whole(parts[1]), let high = Self.whole(parts[2]), low <= high {
		\\            return .between(low...high)
		\\        }
		\\        return nil
		\\    }
		\\
		\\    /// `lines`, sent only when set: `between:…`; `nil` without it, and a fatal error for any
		\\    /// other word.
		\\    mutating func lineLimit() -> LineLimit? {
		\\        guard let value = optional("lines") else { return nil }
		\\        guard let parsed = Self.lineLimit(value) else { wrong("lines", value) }
		\\        return parsed
		\\    }
		\\
		\\    /// A whole percentage from 1 to 99, as Values.roc's `Percent` writes it; nil for any other.
		\\    static func percent(_ text: Substring) -> Percent? {
		\\        whole(text).flatMap(Percent.init(percent:))
		\\    }
		\\
		\\    /// `opacity`'s word: `translucent:…`; nil for any other.
		\\    static func opacity(_ word: String) -> Opacity? {
		\\        let parts = word.split(separator: ":", omittingEmptySubsequences: false)
		\\        if parts.count == 2, parts[0] == "translucent", let share = Self.percent(parts[1]) {
		\\            return .translucent(share)
		\\        }
		\\        return nil
		\\    }
		\\
		\\    /// `opacity`, sent only when set: `translucent:…`; `nil` without it, and a fatal error for
		\\    /// any other word.
		\\    mutating func opacity() -> Opacity? {
		\\        guard let value = optional("opacity") else { return nil }
		\\        guard let parsed = Self.opacity(value) else { wrong("opacity", value) }
		\\        return parsed
		\\    }
		\\}
		\\

expect
	EmitSwift.swiftui([], [padding, line_limit, opacity], [], [])
		==
		\\extension Insets {
		\\    /// SwiftUI's `EdgeInsets`.
		\\    var swiftUI: EdgeInsets { EdgeInsets(top: top, leading: leading, bottom: bottom, trailing: trailing) }
		\\}
		\\
		\\extension View {
		\\    /// SwiftUI's `lineLimit(_:)`: `nil` when not set, or the case's own.
		\\    @ViewBuilder
		\\    func lineLimit(_ limit: LineLimit?) -> some View {
		\\        switch limit {
		\\        case nil: lineLimit(Int?.none)
		\\        case .between(let lines): lineLimit(Int(lines.lowerBound)...Int(lines.upperBound))
		\\        }
		\\    }
		\\
		\\    /// SwiftUI's `opacity(_:)`: none applied when not set.
		\\    @ViewBuilder
		\\    func opacity(_ opacity: Opacity?) -> some View {
		\\        switch opacity {
		\\        case nil: self
		\\        case .translucent(let share): self.opacity(share.fraction)
		\\        }
		\\    }
		\\}
		\\

vertical_align_union : Resolve.Union
vertical_align_union = { roc: "VerticalAlign", host: "VerticalAlign", swift: "VerticalAlignment", doc: "Where a horizontal stack places its children across its height.", tags: [{ tag: "Top", word: "top", swift: "top", spelling: Bare }, { tag: "Center", word: "center", swift: "center", spelling: Bare }, { tag: "FirstTextBaseline", word: "first-text-baseline", swift: "firstTextBaseline", spelling: Bare }], absent: AlwaysSent }

spacing_points : Resolve.Points
spacing_points = { roc: "Spacing", host: "Spacing", tag: "Points", attr: "Spacing" }

hstack : Resolve.Element
hstack = {
	swift: "HStack(alignment:spacing:content:)",
	tag: "ui-hstack",
	builder: "hstack",
	props: "HStackProps",
	doc: "How a horizontal stack lays out its children.",
	builder_doc: "Children side by side, laid out by `props`.",
	fields: [
		Param({ field: "spacing", attr: "Spacing", value: Points(spacing_points), default: "Points(8)" }),
		Ours({ field: "padding", roc: "Ui.Insets", default: "Zero", attrs: "[(Padding, Ui.insets_word(p.padding))]" }),
		Param({ field: "alignment", attr: "Alignment", value: Value(vertical_align_union), default: "Center" }),
		Ours({ field: "distribution", roc: "Ui.Distribution", default: "Gravity", attrs: "[(Distribution, Ui.distribution_word(p.distribution))]" }),
		Ours({ field: "width", roc: "Ui.Length", default: "Auto", attrs: "[]" }),
		Ours({ field: "height", roc: "Ui.Length", default: "Auto", attrs: "Ui.frame_attrs({ width: p.width, height: p.height })" }),
	],
	host_fields: [
		FromParam({ field: "spacing", attr: "Spacing", value: Points(spacing_points), doc: "The room between its children; `nil`, the phone's own." }),
		OursHost({ field: "padding", swift: "Insets", parse: "read.insets(\"padding\")", doc: "The room inside its edges." }),
		FromParam({ field: "alignment", attr: "Alignment", value: Value(vertical_align_union), doc: "How its children line up across." }),
		OursHost({ field: "distribution", swift: "Distribution", parse: "read.word(\"distribution\")", doc: "How it shares its width among its children." }),
		OursHost({ field: "frame", swift: "Frame", parse: "read.frame()", doc: "Its width and height." }),
	],
	arguments: [],
	method: "stack",
	main: { swift: "HStack(alignment:spacing:content:)", view: "HStack", params: [Field({ label: "alignment", field: "alignment", value: Value(vertical_align_union) }), Field({ label: "spacing", field: "spacing", value: Points(spacing_points) }), Builder({ label: "content", generic: "Content" })] },
	shows: Holds,
	tells: Silent,
}

expect
	EmitSwift.values([vertical_align_union], [], [spacing_points], [hstack])
		==
		\\/// Where a horizontal stack places its children across its height. (SwiftUI's
		\\/// `VerticalAlignment`, as Values.roc's `VerticalAlign` sends it.)
		\\enum VerticalAlign: String, Sendable {
		\\    /// `top`, `center` or `first-text-baseline`.
		\\    case top, center
		\\    case firstTextBaseline = "first-text-baseline"
		\\}
		\\
		\\/// Whole points; not set is `nil`. (SwiftUI's `CGFloat?`, as Values.roc's `Spacing` sends it,
		\\/// bare, so none is negative or a fraction.)
		\\enum Spacing: Equatable, Sendable {
		\\    /// A whole number: this many points.
		\\    case points(UInt32)
		\\}
		\\
		\\/// How a horizontal stack lays out its children. (SwiftUI's
		\\/// `HStack(alignment:spacing:content:)`, as Elements.roc's `HStackProps` sends it, on
		\\/// `ui-hstack`.)
		\\struct HStackProps: Equatable, Sendable {
		\\    /// The room between its children; `nil`, the phone's own.
		\\    let spacing: Spacing?
		\\    /// The room inside its edges.
		\\    let padding: Insets
		\\    /// How its children line up across.
		\\    let alignment: VerticalAlign
		\\    /// How it shares its width among its children.
		\\    let distribution: Distribution
		\\    /// Its width and height.
		\\    let frame: Frame
		\\}
		\\
		\\/// Each attribute a generated type is sent as, read as Values.roc writes it.
		\\extension Attributes {
		\\    /// `spacing`'s word: a whole number of points; nil for any other.
		\\    static func spacing(_ word: String) -> Spacing? {
		\\        whole(word[...]).map(Spacing.points)
		\\    }
		\\
		\\    /// `spacing`, sent only when set: a whole number of points; `nil` without it, and a fatal
		\\    /// error for any other word.
		\\    mutating func spacing() -> Spacing? {
		\\        guard let value = optional("spacing") else { return nil }
		\\        guard let parsed = Self.spacing(value) else { wrong("spacing", value) }
		\\        return parsed
		\\    }
		\\}
		\\
		\\extension HStackProps {
		\\    /// Each field read from its attribute, as Elements.roc writes it.
		\\    init(reading read: inout Attributes) {
		\\        self.init(spacing: read.spacing(), padding: read.insets("padding"), alignment: read.word("alignment"), distribution: read.word("distribution"), frame: read.frame())
		\\    }
		\\}
		\\

expect
	EmitSwift.swiftui([], [], [spacing_points], [hstack])
		==
		\\extension Spacing {
		\\    /// SwiftUI's `CGFloat`, in points (`nil`, not set, is the `Spacing?` itself).
		\\    var swiftUI: CGFloat {
		\\        switch self {
		\\        case .points(let points): CGFloat(points)
		\\        }
		\\    }
		\\}
		\\
		\\extension HStackProps {
		\\    /// SwiftUI's `HStack(alignment:spacing:content:)`, holding `content`.
		\\    func stack<Content: View>(@ViewBuilder content: () -> Content) -> some View {
		\\        HStack(alignment: alignment.swiftUI, spacing: spacing?.swiftUI, content: content)
		\\    }
		\\}
		\\

role_union : Resolve.Union
role_union = { roc: "ButtonRole", host: "Role", swift: "ButtonRole", doc: "What a button means.", tags: [{ tag: "Destructive", word: "destructive", swift: "destructive", spelling: Bare }], absent: DefaultSendsNothing }

role_argument : Resolve.Argument
role_argument = { label: "role", field: "role", value: Value(role_union) }

button : Resolve.Element
button = {
	swift: "Button(_:role:action:)",
	tag: "ui-button",
	builder: "button",
	props: "ButtonProps",
	doc: "A button's looks and what it means.",
	builder_doc: "A button titled `title`: a tap sends `msg`.",
	fields: [
		Param({ field: "role", attr: "Role", value: Value(role_union), default: "Default" }),
		Ours({ field: "enabled", roc: "Bool", default: "Bool.True", attrs: "[(Enabled, Ui.bool_word(p.enabled))]" }),
	],
	host_fields: [
		OursHost({ field: "enabled", swift: "Enabled", parse: "read.word(\"enabled\")", doc: "Whether it can be tapped." }),
		FromParam({ field: "role", attr: "Role", value: Value(role_union), doc: "What it means." }),
	],
	arguments: [],
	method: "button",
	main: { swift: "Button(_:role:action:)", view: "Button", params: [Title("title"), Field(role_argument), Action({ label: "action", type: "@MainActor () -> Void" })] },
	shows: Titled({ also: [{ swift: "Button(role:action:label:)", view: "Button", params: [Field(role_argument), Action({ label: "action", type: "@MainActor () -> Void" }), Builder({ label: "label", generic: "Label" })] }] }),
	tells: Sends({ label: "action", type: "@MainActor () -> Void", route: "tap" }),
}

expect
	EmitSwift.values([], [], [], [button])
		==
		\\/// A button's looks and what it means. (SwiftUI's `Button(_:role:action:)`, as Elements.roc's
		\\/// `ButtonProps` sends it, on `ui-button`.)
		\\struct ButtonProps: Equatable, Sendable {
		\\    /// Whether it can be tapped.
		\\    let enabled: Enabled
		\\    /// What it means.
		\\    let role: Role?
		\\}
		\\
		\\extension ButtonProps {
		\\    /// Each field read from its attribute, as Elements.roc writes it.
		\\    init(reading read: inout Attributes) {
		\\        self.init(enabled: read.word("enabled"), role: read.optionalWord("role"))
		\\    }
		\\}
		\\
		\\extension RocElement {
		\\    /// A `ui-button`: its props, its title, and where its `action` goes.
		\\    static func button(_ read: inout Attributes, title: String) -> RocElement {
		\\        .button(ButtonProps(reading: &read), title: title, tap: read.event("action"))
		\\    }
		\\}
		\\

expect
	EmitSwift.swiftui([], [], [], [button])
		==
		\\extension ButtonProps {
		\\    /// SwiftUI's `Button(_:role:action:)`.
		\\    func button(_ title: String, action: @escaping @MainActor () -> Void) -> some View {
		\\        Button(title, role: role?.swiftUI, action: action)
		\\    }
		\\
		\\    /// SwiftUI's `Button(role:action:label:)`.
		\\    func button<Label: View>(action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> Label) -> some View {
		\\        Button(role: role?.swiftUI, action: action, label: label)
		\\    }
		\\}
		\\

# A view with children that sends: its reading takes its children, as the row's does.
expect
	element_reading({ ..hstack, tells: Sends({ label: "action", type: "@MainActor () -> Void", route: "select" }) })
		== ["extension RocElement {\n    /// A `ui-hstack`: its props, its children, and where its `action` goes.\n    static func hstack(_ read: inout Attributes, children: [RocChild]) -> RocElement {\n        .hstack(HStackProps(reading: &read), children, select: read.event(\"action\"))\n    }\n}\n"]

# Rule 15 on the host: a struct refusing below the least, read only when sent, and applied by a
# method of the modifier's owner, `Text`.
expect
	EmitSwift.values([], [kerning], [], [])
		==
		\\/// How far apart. (SwiftUI's `Text.kerning(_:)`, as Values.roc's `Kerning` sends it: whole
		\\/// points, at least 1.)
		\\struct Kerning: Equatable, Sendable {
		\\    /// At least 1.
		\\    let points: UInt32
		\\
		\\    /// `points`, at least 1; nil for any other.
		\\    init?(points: UInt32) {
		\\        guard points >= 1 else { return nil }
		\\        self.points = points
		\\    }
		\\}
		\\
		\\/// Each attribute a generated type is sent as, read as Values.roc writes it.
		\\extension Attributes {
		\\    /// `kerning`, sent only when set: a whole number of points, at least 1; `nil` without it,
		\\    /// and a fatal error for any other word.
		\\    mutating func kerning() -> Kerning? {
		\\        guard let value = optional("kerning") else { return nil }
		\\        guard let points = Self.whole(value[...]), let parsed = Kerning(points: points) else {
		\\            wrong("kerning", value)
		\\        }
		\\        return parsed
		\\    }
		\\}
		\\

expect
	EmitSwift.swiftui([], [kerning, line_limit], [], []).starts_with(
		\\extension Text {
		\\    /// SwiftUI's `kerning(_:)`: none applied when not set.
		\\    func kerning(_ kerning: Kerning?) -> Text {
		\\        guard let kerning else { return self }
		\\        return self.kerning(CGFloat(kerning.points))
		\\    }
		\\}
		\\
		\\extension View {
	)
