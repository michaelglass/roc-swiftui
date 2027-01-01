## SwiftUI's symbol graph (the list of names SwiftUI publishes, as `swift-symbolgraph-extract`
## writes it), parsed once into `Graph.Symbol`s: each symbol's path, kind, declaration,
## parameters, the iOS version it came in and whether it is deprecated.
##
## Part of the generator of packages/ui's vocabulary, which is cut down from Luke Boswell's
## roc-native-macos, platform/Ui.roc at 1b4142f
## (https://github.com/lukewilliamboswell/roc-native-macos; Copyright © 2026 Luke Boswell;
## Universal Permissive License v1.0, UPL-1.0, LICENSES/UPL-1.0.txt).
Graph := [].{

	## One symbol: a type, a member, a function or an initializer.
	Symbol : {
		## Its mangled name, stable because SwiftUI's binary interface is.
		usr : Str,

		## Where it sits: `["Font", "system(_:design:weight:)"]`.
		path : List(Str),

		## The last part of its path: a member's name, or a function's with its labels.
		title : Str,

		## Its name: a function's title up to its labels (`lineLimit` for `lineLimit(_:)`), any
		## other's whole title.
		name : Str,
		kind : Graph.Kind,

		## Its declaration as Swift source: `static let semibold: Font.Weight`.
		declaration : Str,

		introduced : Graph.Introduced,
		standing : Graph.Standing,

		## Whether macOS 15 has it too.
		mac : [OnMac, NotOnMac],

		## Which views have it: every one, or only one that is also this (`Equatable`).
		had_by : [EveryView, Only(Str)],
	}

	## What a symbol is. A method's or initializer's parameters, in order, live in its kind;
	## `Other` holds the graph's own name for any kind the generator does not read.
	Kind : [
		Struct,
		Enum,
		EnumCase,
		StaticProperty,
		Property,
		Method(List(Graph.Param)),
		StaticMethod(List(Graph.Param)),
		Init(List(Graph.Param)),
		Other(Str),
	]

	## A parameter: its external label, its internal name, its type, and the value SwiftUI gives
	## it when a call leaves it out, as the declaration spells it (`.center`, `nil`), if any.
	Param : { label : [Unlabelled, Labelled(Str)], name : Str, type : Graph.Type, default : [Required, DefaultsTo(Str)] }

	## A parameter's type as Swift spells it; `Optional` holds the type without its `?`, and
	## `Generic` is a generic parameter its declaration's `where` clause constrains to one
	## protocol (`_ title: S` with `where S : StringProtocol`).
	Type : [Plain(Str), Optional(Str), Generic({ name : Str, conforms : Str })]

	## The iOS version a symbol came in, when the graph gives one.
	Introduced : [Unstated, Since({ major : U32, minor : U32 })]

	## Whether a symbol may be used on iOS.
	Standing : [Current, Deprecated, Unavailable]

	## Every symbol of every graph text, in order; a text that is not a symbol graph is refused
	## with the JSON reader's words.
	parse : List(Str) -> Try(List(Graph.Symbol), [BadGraph(Str)])
	parse = |texts| {
		var $symbols = []
		for text in texts {
			$symbols = $symbols.concat(parse_one(text)?)
		}
		Ok($symbols)
	}

	## The names of SwiftUI's own views in every graph text, in order of name: its types that are a
	## `View` and may be used on iOS.
	views : List(Str), List(Graph.Symbol) -> Try(List(Str), [BadGraph(Str)])
	views = |texts, symbols| {
		var $usrs = []
		for text in texts {
			$usrs = $usrs.concat(view_usrs(text)?)
		}
		usrs = $usrs
		Ok(symbols.keep_if(|s| s.path.len() == 1 and s.standing == Current and usrs.contains(s.usr)).map(|s| s.name))
	}

	## Every symbol at exactly this path: a title's overloads.
	at : List(Graph.Symbol), List(Str) -> List(Graph.Symbol)
	at = |symbols, path| symbols.keep_if(|s| s.path == path)

	## The generic parameters a declaration constrains to one protocol each: `V` to
	## `BinaryFloatingPoint` in `init<V>(value: Binding<V>) where V : BinaryFloatingPoint`.
	constraints : Str -> List({ name : Str, conforms : Str })
	constraints = |declaration| constraints_of(declaration)

	## The direct children of a path.
	members : List(Graph.Symbol), List(Str) -> List(Graph.Symbol)
	members = |symbols, path|
		symbols.keep_if(|s| s.path.len() == path.len() + 1 and s.path.sublist({ start: 0, len: path.len() }) == path)
}

# The JSON as the builtin Json reads it (`Json.parser_camel()`: `pathComponents` is
# `path_components`; keys not named are skipped). Boundary exception: a key a symbol may lack
# needs a default, and a 0.0 version stands for "not given"; Graph.parse turns each into a
# union.
RawVersion := { major : U32, minor : U32 ?? 0 }.{
	is_eq : _
	parser_for : _
}

RawAvailability := {
	domain : Str,
	introduced : RawVersion ?? { major: 0, minor: 0 }, # absent: no version given
	deprecated : RawVersion ?? { major: 0, minor: 0 }, # absent: not deprecated
	is_unconditionally_deprecated : Bool ?? Bool.False, # absent: not deprecated everywhere
	is_unconditionally_unavailable : Bool ?? Bool.False, # absent: not unavailable everywhere
}.{
	is_eq : _
	parser_for : _
}

RawFragment := { kind : Str, spelling : Str }.{
	is_eq : _
	parser_for : _
}

RawParam := { name : Str, internal_name : Str ?? "", declaration_fragments : List(RawFragment) }.{
	is_eq : _
	parser_for : _
}

RawSignature := { parameters : List(RawParam) ?? [] }.{ # absent: a function of no parameters
	is_eq : _
	parser_for : _
}

RawConstraint := { lhs : Str, rhs : Str }.{
	is_eq : _
	parser_for : _
}

RawGenerics := { constraints : List(RawConstraint) ?? [] }.{ # absent: generic in anything
	is_eq : _
	parser_for : _
}

RawSymbol := {
	kind : { identifier : Str },
	identifier : { precise : Str },
	path_components : List(Str),
	names : { title : Str },
	declaration_fragments : List(RawFragment),
	function_signature : RawSignature ?? { parameters: [] }, # absent: not a function, read only for one
	availability : List(RawAvailability) ?? [], # absent: no availability given
	swift_generics : RawGenerics ?? { constraints: [] }, # absent: not generic
}.{
	is_eq : _
	parser_for : _
}

RawRelationship := { kind : Str, source : Str, target : Str }.{
	is_eq : _
	parser_for : _
}

RawGraph := { symbols : List(RawSymbol), relationships : List(RawRelationship) ?? [] }.{ # absent: the fixture's
	is_eq : _
	parser_for : _
}

view_usrs : Str -> Try(List(Str), [BadGraph(Str)])
view_usrs = |text| {
	parse = Json.parser_camel()
	raw : Try(RawGraph, _)
	raw = parse(text)
	match raw {
		Ok(graph) => Ok(graph.relationships.keep_if(|r| r.kind == "conformsTo" and r.target == "s:7SwiftUI4ViewP").map(|r| r.source))
		Err(InvalidJson(e)) => Err(BadGraph(e))
	}
}

parse_one : Str -> Try(List(Graph.Symbol), [BadGraph(Str)])
parse_one = |text| {
	parse = Json.parser_camel()
	raw : Try(RawGraph, _)
	raw = parse(text)
	match raw {
		Ok(graph) => {
			var $symbols = []
			for symbol in graph.symbols {
				$symbols = $symbols.append(from_raw(symbol)?)
			}
			Ok($symbols)
		}
		Err(InvalidJson(e)) => Err(BadGraph(e))
	}
}

from_raw : RawSymbol -> Try(Graph.Symbol, [BadGraph(Str)])
from_raw = |raw| {
	# The graph's title is the whole path for an enum's case (`Font.TextStyle.largeTitle`), and
	# the last part of it for everything else; the labels are read from the graph's.
	title = match raw.path_components.last() {
		Ok(last) => last
		Err(ListWasEmpty) => return Err(BadGraph("${raw.identifier.precise} has no path"))
	}
	name = match title.split_first("(") {
		Ok({ before, .. }) => before
		Err(NotFound) => title
	}
	Ok({
		usr: raw.identifier.precise,
		path: raw.path_components,
		title,
		name,
		kind: kind_of(raw)?,
		declaration: spelled(raw.declaration_fragments).trim(),
		introduced: introduced_of(raw.availability),
		standing: standing_of(raw.availability),
		mac: mac_of(raw.availability),
		had_by: match raw.swift_generics.constraints.find_first(|c| c.lhs == "Self" and c.rhs != "View") {
			Ok(only) => Only(only.rhs)
			Err(NotFound) => EveryView
		},
	})
}

## Its kind; a method's or initializer's with its parameters.
kind_of : RawSymbol -> Try(Graph.Kind, [BadGraph(Str)])
kind_of = |raw|
	match raw.kind.identifier {
		"swift.struct" => Ok(Struct)
		"swift.enum" => Ok(Enum)
		"swift.enum.case" => Ok(EnumCase)
		"swift.type.property" => Ok(StaticProperty)
		"swift.property" => Ok(Property)
		"swift.method" => Ok(Method(params_of(raw)?))
		"swift.type.method" => Ok(StaticMethod(params_of(raw)?))
		"swift.init" => Ok(Init(params_of(raw)?))
		identifier => Ok(Other(identifier))
	}

spelled : List(RawFragment) -> Str
spelled = |fragments| Str.join_with(fragments.map(|f| f.spelling), "")

## The external labels a title names: `init(alignment:spacing:content:)` has `alignment`,
## `spacing` and `content`; `_` is no label. A title without parentheses has none.
labels_of : Str -> List([Unlabelled, Labelled(Str)])
labels_of = |title|
	match title.split_on("(") {
		[_, inside] =>
			inside
				.drop_suffix(")")
				.split_on(":")
				.keep_if(|l| !l.is_empty())
				.map(|l| if (l == "_") Unlabelled else Labelled(l))
		_ => []
	}

## A function's parameters, each with its label and its default; a signature whose parameters
## the title does not label one for one, or whose declaration does not list them one for one,
## is refused.
params_of : RawSymbol -> Try(List(Graph.Param), [BadGraph(Str)])
params_of = |raw| {
	title = raw.names.title
	parameters = raw.function_signature.parameters
	labels = labels_of(title)
	if labels.len() != parameters.len() {
		return Err(BadGraph("${title} names ${labels.len().to_str()} labels for ${parameters.len().to_str()} parameters"))
	}
	# The declaration from its `init` or `func` on: what comes before (`@export(implementation)`)
	# may hold parentheses of its own.
	keyword = match raw.declaration_fragments.find_first_index(|f| f.kind == "keyword" and (f.spelling == "init" or f.spelling == "func")) {
		Ok(index) => index
		Err(NotFound) => return Err(BadGraph("${title}'s declaration has no init or func"))
	}
	declaration = spelled(raw.declaration_fragments.drop_first(keyword))
	texts = param_texts(declaration)
	constraints = constraints_of(declaration)
	if texts.len() != parameters.len() {
		return Err(BadGraph("${title}'s declaration lists ${texts.len().to_str()} parameters for ${parameters.len().to_str()}"))
	}
	var $params = []
	for (label, (p, text)) in List.map2(labels, List.map2(parameters, texts, |p, t| (p, t)), |l, pt| (l, pt)) {
		default = match text.split_first(" = ") {
			Ok({ after, .. }) => DefaultsTo(after.trim())
			Err(NotFound) => Required
		}
		$params = $params.append({ label, name: if (p.internal_name.is_empty()) p.name else p.internal_name, type: constrained(type_of(p.declaration_fragments)?, constraints), default })
	}
	Ok($params)
}

## The texts of a declaration's parameters (`alignment: VerticalAlignment = .center`), in order:
## what stands inside its first parentheses, split at the commas inside no other bracket (`->`'s
## `>` closes none).
param_texts : Str -> List(Str)
param_texts = |declaration| {
	var $parts = []
	var $part = []
	var $depth = 0.U64
	var $before = 0.U8
	for byte in declaration.to_utf8() {
		if $depth == 0 {
			if byte == '(' {
				$depth = 1
			}
		} else if byte == '(' or byte == '[' or byte == '{' or byte == '<' {
			$depth = $depth + 1
			$part = $part.append(byte)
		} else if byte == ')' or byte == ']' or byte == '}' or (byte == '>' and $before != '-') {
			$depth = $depth - 1
			if $depth == 0 {
				return trimmed($parts.append($part))
			}
			$part = $part.append(byte)
		} else if byte == ',' and $depth == 1 {
			$parts = $parts.append($part)
			$part = []
		} else {
			$part = $part.append(byte)
		}
		$before = byte
	}
	trimmed($parts.append($part))
}

## Each part as text, trimmed; one empty part (`init()`) is none.
trimmed : List(List(U8)) -> List(Str)
trimmed = |parts|
	match parts.map(|bytes| Str.from_utf8_lossy(bytes).trim()) {
		[""] => []
		texts => texts
	}

## A parameter's type: its fragments' spellings after the first `: ` (`design: Font.Design?`
## is `Optional("Font.Design")`).
type_of : List(RawFragment) -> Try(Graph.Type, [BadGraph(Str)])
type_of = |fragments| {
	whole = spelled(fragments)
	match whole.split_on(": ") {
		[_, first, .. as rest] => {
			spelling = Str.join_with(List.concat([first], rest), ": ").trim()
			Ok(if (spelling.ends_with("?")) Optional(spelling.drop_suffix("?")) else Plain(spelling))
		}
		_ => Err(BadGraph("the parameter `${whole}` has no type"))
	}
}

## The generic parameters a declaration's `where` clause constrains to one protocol, each
## as its name and the protocol: `where S : StringProtocol` is `S`, `StringProtocol`. A part
## that is not `name : protocol` (`Label == Text`) is none.
constraints_of : Str -> List({ name : Str, conforms : Str })
constraints_of = |declaration|
	match declaration.split_on(" where ") {
		[_, clause] =>
			clause
				.split_on(", ")
				.keep_oks(
					|part|
						match part.split_on(" : ") {
							[name, conforms] if !name.trim().contains(" ") and !conforms.trim().contains(" ") => Ok({ name: name.trim(), conforms: conforms.trim() })
							_ => Err(NotAConstraint)
						},
				)
		_ => []
	}

## A type as `Generic` when it is a generic parameter the constraints name.
constrained : Graph.Type, List({ name : Str, conforms : Str }) -> Graph.Type
constrained = |type, constraints|
	match type {
		Plain(name) =>
			match constraints.keep_if(|c| c.name == name) {
				[c] => Generic(c)
				_ => type
			}
		Optional(_) | Generic(_) => type
	}

## The iOS entry's version, when it gives one.
introduced_of : List(RawAvailability) -> Graph.Introduced
introduced_of = |availability|
	match availability.keep_if(|a| a.domain == "iOS") {
		[ios, ..] if ios.introduced != { major: 0, minor: 0 } => Since({ major: ios.introduced.major, minor: ios.introduced.minor })
		_ => Unstated
	}

## Whether macOS 15 has it, as its macOS entry says; one without an entry it has.
mac_of : List(RawAvailability) -> [OnMac, NotOnMac]
mac_of = |availability|
	if (availability.any(|a| a.domain == "macOS" and (a.is_unconditionally_unavailable or a.introduced.major > 15))) NotOnMac else OnMac

## Unavailable or deprecated on iOS or everywhere (`*`), else current.
standing_of : List(RawAvailability) -> Graph.Standing
standing_of = |availability| {
	ours = availability.keep_if(|a| a.domain == "iOS" or a.domain == "*")
	if ours.any(|a| a.is_unconditionally_unavailable) {
		Unavailable
	} else if ours.any(|a| a.is_unconditionally_deprecated or a.deprecated != { major: 0, minor: 0 }) {
		Deprecated
	} else {
		Current
	}
}

expect
	match Graph.parse(["{\"symbols\": 3}"]) {
		Ok(_) => Bool.False
		Err(BadGraph(_)) => Bool.True
	}

expect param_texts("init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ContentBuilder content: () -> Content)") == ["alignment: VerticalAlignment = .center", "spacing: CGFloat? = nil", "@ContentBuilder content: () -> Content"]
expect param_texts("init<S>(_ title: S, role: ButtonRole?, action: @escaping @MainActor () -> Void) where S : StringProtocol") == ["_ title: S", "role: ButtonRole?", "action: @escaping @MainActor () -> Void"]
expect param_texts("init()") == []
expect param_texts("func f(_ a: [Int: (Int, Int)] = [:], b: Set<Int>) -> some View") == ["_ a: [Int: (Int, Int)] = [:]", "b: Set<Int>"]
expect constraints_of("init<S>(_ title: S, role: ButtonRole?, action: @escaping @MainActor () -> Void) where S : StringProtocol") == [{ name: "S", conforms: "StringProtocol" }]
expect constraints_of("init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ContentBuilder content: () -> Content)") == []
expect constraints_of("init<S>(_ a: S, b: L) where S : StringProtocol, L == Text") == [{ name: "S", conforms: "StringProtocol" }]
