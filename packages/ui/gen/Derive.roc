## Which of SwiftUI's views and modifiers are generated with no entry of their own in Spec.roc, and
## how: each way SwiftUI has to make one is read by the rules below, and the fullest the rules can
## express is its builder. Every other way is skipped, and says why.
import Case
import Graph

Derive := [].{

	## How a parameter goes between Roc and the host.
	Kind : [
		## A title (`S: StringProtocol`): words the person sees, or hears VoiceOver say.
		Title,

		## A `String`: the name of something, such as an SF Symbol.
		Words,

		## A `Text`, which Roc gives as its words.
		Caption,

		## A `Bool`.
		Flag,

		## A number of any of SwiftUI's types, an `F64` in Roc.
		Number,

		## An `Int`, a whole number.
		Whole,

		## A `CGFloat`, a length in points.
		Points,

		## An `Angle`, in degrees.
		Degrees,

		## A `ClosedRange` of numbers.
		Range,

		## A `URL`.
		Address,

		## A `Color`, or any `ShapeStyle`, which Roc gives as a colour.
		Colour,

		## A list of colours.
		Colours,

		## A `Date`, in Unix seconds.
		Time,

		## A `ClosedRange` of dates.
		Times,

		## A grid's columns or rows (`[GridItem]`).
		Tracks,

		## One of a type's own named values: `.hidden`.
		Named(Derive.Values),

		## What a picker chooses from: a name for each, in its `content`.
		Choices,

		## A closure of nothing: a message.
		Message,

		## A view builder: views in Roc.
		Children,

		## A `Binding`: the value shown, and a message made of a new one.
		Bound([BoundWords, BoundFlag, BoundNumber, BoundTime, BoundColour, BoundDays, BoundChoice]),
	]

	## A type of named values: SwiftUI's name for it, Roc's, and its members' Swift names.
	Values : { swift : Str, roc : Str, members : List(Str) }

	## Whether an app always gives it, or may leave it out: then it is SwiftUI's `nil`, or the
	## default SwiftUI writes for it (`1.0`, `true`, `0...1`, `.center`), or the view is made the way
	## SwiftUI has that is the same but for it (a slider with no `step`).
	Given : [Always, OrNil, Or(Str), OrWithout]

	## A parameter a builder takes: SwiftUI's label (none for a title), the name Roc calls it, and
	## whether an app gives it.
	Param : { label : [Unlabelled, Labelled(Str)], name : Str, kind : Derive.Kind, given : Derive.Given }

	## A view, or a modifier of one (`blur`), as it is generated: SwiftUI's name, the title of the
	## way it is made, its parameters, and whether a Mac has it. A parameter with a default that no
	## rule reads is left to SwiftUI, and is not among them.
	Control : { of : [View, Modifier], view : Str, init : Str, params : List(Derive.Param), mac : [OnMac, NotOnMac] }

	## A way that is not made, and why.
	Skipped : { view : Str, init : Str, why : Str }

	Made : { made : [Made(Derive.Control), NoneFits], skipped : List(Derive.Skipped) }

	## Whether the person changes it, so Roc hears of it.
	is_heard : Derive.Param -> Bool
	is_heard = |param|
		match param.kind {
			Message | Bound(_) => Bool.True
			_ => Bool.False
		}

	## The symbols that are one of a type's named values, which `control` looks a type up in.
	named : List(Graph.Symbol) -> List(Graph.Symbol)
	named = |symbols|
		symbols.keep_if(
			|s|
				s.standing == Current and early(s.introduced) and s.mac == OnMac and !s.title.contains("(") and !s.title.starts_with("_") and match s.kind {
					EnumCase => Bool.True
					StaticProperty => is_of_its_type(s)
					_ => Bool.False
				},
		)

	## The view `view` by the fullest of its initializers the rules express.
	control : List(Graph.Symbol), List(Graph.Symbol), Str -> Derive.Made
	control = |symbols, values, view|
		fullest(
			View,
			view,
			symbols.keep_if(|s| s.path.first() == Ok(view) and s.path.len() == 2).keep_oks(
				|s|
					match s.kind {
						Init(params) => Ok((s, params))
						_ => Err(NotOne)
					},
			),
			values,
		)

	## The types of named values that any way to make a view, or to modify one, takes: also those of
	## the ways that are skipped, whose reasons depend on them.
	values_taken : List(Graph.Symbol), List(Graph.Symbol), List(Str) -> List(Derive.Values)
	values_taken = |symbols, values, views| {
		var $types = []
		for symbol in symbols {
			(of, params) = match symbol.kind {
				Init(taken) if views.contains(symbol.path.first() ?? "") => (View, taken)
				Method(taken) if symbol.path.first() == Ok("View") => (Modifier, taken)
				_ => (View, [])
			}
			for param in params {
				match kind(of, spelled_of(param.type), Graph.constraints(symbol.declaration), values) {
					Ok(Named(type)) =>
						if !$types.contains(type) {
							$types = $types.append(type)
						}
					_ => {}
				}
			}
		}
		$types
	}

	## SwiftUI's modifiers of any view, by name, each by the fullest of its ways.
	modifiers : List(Graph.Symbol), List(Graph.Symbol), List(Str) -> List(Derive.Made)
	modifiers = |symbols, values, by_hand| {
		methods = symbols.keep_if(|s| s.path.first() == Ok("View") and s.path.len() == 2).keep_oks(
			|s|
				match s.kind {
					Method(params) => Ok((s, params))
					_ => Err(NotOne)
				},
		)
		var $names = []
		for (symbol, _) in methods {
			if !$names.contains(symbol.name) and !by_hand.contains(symbol.name) {
				$names = $names.append(symbol.name)
			}
		}
		$names.map(|name| fullest(Modifier, name, methods.keep_if(|(s, _)| s.name == name), values))
	}
}

## Of the ways there are to make `view`, the fullest the rules express, and why not each other.
fullest : [View, Modifier], Str, List((Graph.Symbol, List(Graph.Param))), List(Graph.Symbol) -> Derive.Made
fullest = |of, view, ways, values| {
	var $best = NoneFits
	var $skipped = []
	var $others = []
	for (symbol, params) in ways {
		if symbol.standing == Current and early(symbol.introduced) {
			read_of = match symbol.had_by {
				EveryView => read_all(of, params, Graph.constraints(symbol.declaration), values)
				Only(what) => Err(Unread("only a view that is ${what} has it"))
			}
			match read_of {
				Ok(read) => {
					way = { of, view, init: symbol.title, params: read, mac: symbol.mac }
					$others = $others.append(read)
					$best = match $best {
						Made(other) => {
							(kept, left) = if (score(way) > score(other)) (way, other) else (other, way)
							$skipped = $skipped.append({ view, init: left.init, why: "made as ${kept.init}" })
							Made(kept)
						}
						NoneFits => Made(way)
					}
				}
				Err(Unread(why)) => {
					$skipped = $skipped.append({ view, init: symbol.title, why })
				}
			}
		}
	}
	made = match $best {
		Made(best) => Made({ ..best, params: leaving_out(best.params, $others) })
		NoneFits => NoneFits
	}
	{ made, skipped: $skipped }
}

## `params`, of which an app may leave out the first that one of the `others` does without.
leaving_out : List(Derive.Param), List(List(Derive.Param)) -> List(Derive.Param)
leaving_out = |params, others| {
	# A way takes what this one is given, unless that may be nothing and it needs something.
	takes = |theirs, ours| theirs.len() == ours.len() and theirs.map_with_index(|p, at| (p, at)).all(
		|(p, at)|
			match ours.get(at) {
				Ok(q) => p.label == q.label and p.kind == q.kind and (q.given != OrNil or p.given == OrNil)
				Err(_) => Bool.False
			},
	)
	spare = params.keep_if(
		|p| !Derive.is_heard(p) and p.kind != Children and p.given != OrNil and others.any(|other| takes(other, params.keep_if(|q| q != p))),
	)
	# Of parameters told apart only by their order (the colours of `foregroundStyle`), the last is the one left out.
	first = match spare {
		[{ label: Unlabelled, kind: of_kind, .. }, ..] => spare.keep_if(|p| p.label == Unlabelled and p.kind == of_kind).last()
		_ => spare.first()
	}
	match first {
		Ok(found) => params.map(|p| if (p == found) { ..p, given: OrWithout } else p)
		Err(_) => params
	}
}

## Whether a static property is of the type it is in: `static let hidden: Visibility`.
is_of_its_type : Graph.Symbol -> Bool
is_of_its_type = |symbol| {
	type = symbol.declaration.split_on(": ").last() ?? ""
	bare = type.split_on(" {").first() ?? type
	own = symbol.path.drop_last(1)
	bare == "Self" or bare == Str.join_with(own, ".") or Ok(bare) == own.last()
}

## Whether iOS 18 has it.
early : Graph.Introduced -> Bool
early = |introduced|
	match introduced {
		Unstated => Bool.True
		Since({ major, minor }) => major < 18 or (major == 18 and minor == 0)
	}

## The fullest: one a Mac has too, before any it has not; then the one that takes the most, and of
## two that take as many, the one with the fewest parts that are views (a title is words, not a
## view), then the one that takes an SF Symbol, which every app has, and not an image of the app's.
score : Derive.Control -> U64
score = |made|
	(if (made.mac == OnMac) 1000 else 0) + made.params.len() * 20 + (if (made.params.any(|p| p.label == Labelled("systemImage"))) 1 else 0) + 18 - 2 * U64.min(9, made.params.count_if(|p| p.kind == Children))

read_all : [View, Modifier], List(Graph.Param), List({ name : Str, conforms : Str }), List(Graph.Symbol) -> Try(List(Derive.Param), [Unread(Str)])
read_all = |of, params, constraints, values| {
	if constraints.any(|c| c.name == "Self") {
		return Err(Unread("only for some views"))
	}
	var $read = []
	for param in params {
		spelled = spelled_of(param.type)
		given = match param.default {
			DefaultsTo("nil") => OrNil
			DefaultsTo(text) => Or(text)
			Required => if (is_optional(param.type)) OrNil else Always
		}
		match kind(of, spelled, constraints, values) {
			Ok(known) =>
				match (given, known) {
					(Or(text), _) if !has_default(known, text) => {}
					(OrNil, Message) => {
						$read = $read.append({ label: param.label, name: roc_name(param), kind: known, given: Always })
					}
					_ => {
						$read = $read.append({ label: param.label, name: roc_name(param), kind: known, given })
					}
				}
			Err(NoRule) =>
				if param.default == Required {
					return Err(Unread(spelled))
				}
		}
	}
	read = $read
	if read.count_if(|p| p.kind == Children) > 1 {
		return Err(Unread("more than one group of views"))
	}
	if read.count_if(Derive.is_heard) > 1 {
		return Err(Unread("more than one thing to hear"))
	}
	if of == Modifier and read.any(|p| p.kind == Bound(BoundChoice)) {
		return Err(Unread("Binding<Hashable>"))
	}
	# A picker's content is a name for each choice, so Roc gives the choices and no views.
	if read.any(|p| p.kind == Bound(BoundChoice)) {
		if !read.any(|p| p.kind == Children and p.label == Labelled("content")) {
			return Err(Unread("a choice with no content"))
		}
		return Ok(read.map(|p| if (p.kind == Children) { ..p, kind: Choices, name: "choices" } else p))
	}
	Ok(read)
}

## Whether the rules can write SwiftUI's default `text` in Roc: if not, it is left to SwiftUI.
has_default : Derive.Kind, Str -> Bool
has_default = |known, text|
	match known {
		Number | Points => F64.from_str(text).is_ok()
		Whole => I64.from_str(text).is_ok()
		Flag => text == "true" or text == "false"
		Range => text.split_on("...").all(|end| F64.from_str(end).is_ok()) and text.contains("...")
		Named(values) => values.members.contains(last_part(text))
		_ => Bool.False
	}

last_part : Str -> Str
last_part = |text| text.split_on(".").last() ?? text

spelled_of : Graph.Type -> Str
spelled_of = |type|
	match type {
		Plain(name) | Optional(name) => name
		Generic({ conforms, .. }) => conforms
	}

is_optional : Graph.Type -> Bool
is_optional = |type|
	match type {
		Optional(_) => Bool.True
		_ => Bool.False
	}

## The rule for a type as Swift spells it.
kind : [View, Modifier], Str, List({ name : Str, conforms : Str }), List(Graph.Symbol) -> Try(Derive.Kind, [NoRule])
kind = |of, spelled, constraints, values| {
	bare = spelled.drop_prefix("@escaping ").drop_prefix("@MainActor ").drop_prefix("some ")
	type = if (bare == "(() -> Void)") "() -> Void" else bare
	conforms = |name, to| constraints.any(|c| c.name == name and c.conforms == to)
	number = |name| name == "Double" or name == "CGFloat" or name == "BinaryFloatingPoint" or conforms(name, "BinaryFloatingPoint") or conforms(name, "Strideable")
	inside = |outer| type.drop_prefix("${outer}<").drop_suffix(">")
	if type == "String" or type == "StringProtocol" {
		Ok(if (type == "String") Words else Title)
	} else if type == "Text" {
		Ok(Caption)
	} else if type == "Bool" {
		Ok(Flag)
	} else if type == "URL" {
		Ok(Address)
	} else if type == "Int" {
		Ok(Whole)
	} else if type == "CGFloat" {
		Ok(Points)
	} else if type == "Angle" {
		Ok(Degrees)
	} else if type == "Color" or type == "ShapeStyle" or conforms(type, "ShapeStyle") {
		Ok(Colour)
	} else if type == "[Color]" {
		Ok(Colours)
	} else if type == "[GridItem]" {
		Ok(Tracks)
	} else if type == "Date" {
		Ok(Time)
	} else if type == "ClosedRange<Date>" {
		Ok(Times)
	} else if number(type) or (type.ends_with(".Stride") and number(type.drop_suffix(".Stride"))) {
		Ok(Number)
	} else if type == "() -> Void" {
		Ok(Message)
	} else if type.starts_with("ClosedRange<") and number(inside("ClosedRange")) {
		Ok(Range)
	} else if type == "Binding<String>" {
		Ok(Bound(BoundWords))
	} else if type == "Binding<Bool>" {
		Ok(Bound(BoundFlag))
	} else if type == "Binding<Date>" {
		Ok(Bound(BoundTime))
	} else if type == "Binding<Color>" {
		Ok(Bound(BoundColour))
	} else if type == "Binding<Set<DateComponents>>" {
		Ok(Bound(BoundDays))
	} else if type == "Binding<SelectionValue>" {
		Ok(Bound(BoundChoice))
	} else if type.starts_with("Binding<") and number(inside("Binding")) {
		Ok(Bound(BoundNumber))
	} else if type.starts_with("() -> ") and makes_views(of, type.drop_prefix("() -> "), constraints) {
		Ok(Children)
	} else {
		path = type.split_on(".")
		members = values.keep_if(|s| s.path.drop_last(1) == path).map(|s| s.title)
		if (members.is_empty()) Err(NoRule) else Ok(Named({ swift: type, roc: Str.join_with(path.map(Case.tag), ""), members: once(members) }))
	}
}

## Whether a closure that returns `name` makes views. A method says so of its own type parameter; an initializer
## may return one of its view's, of which its declaration says nothing.
makes_views : [View, Modifier], Str, List({ name : Str, conforms : Str }) -> Bool
makes_views = |of, name, constraints|
	match constraints.keep_if(|c| c.name == name) {
		[] => of == View and !name.contains(".")
		said => said.any(|c| c.conforms == "View")
	}

expect makes_views(View, "Content", []) and !makes_views(Modifier, "KeyPress.Result", [])
expect makes_views(Modifier, "V", [{ name: "V", conforms: "View" }])

## Each of them once, in order.
once : List(Str) -> List(Str)
once = |names| {
	var $kept = []
	for name in names {
		if !$kept.contains(name) {
			$kept = $kept.append(name)
		}
	}
	$kept
}

## SwiftUI's label, or its own name inside for a parameter with none, or whose label is a word
## Roc keeps for itself (`in bounds` is `bounds`).
roc_name : Graph.Param -> Str
roc_name = |param|
	match param.label {
		Labelled(label) if !reserved.contains(label) => label
		_ => param.name
	}

reserved : List(Str)
reserved = ["and", "app", "as", "break", "crash", "dbg", "else", "expect", "exposes", "for", "if", "import", "in", "match", "module", "or", "package", "platform", "provides", "requires", "return", "var", "where", "while"]

fixture : Str, Str, List(Graph.Param) -> Graph.Symbol
fixture = |title, declaration, params| { usr: title, path: ["Slider", title], title, name: "init", kind: Init(params), declaration, introduced: Unstated, standing: Current, mac: OnMac, had_by: EveryView }

value : Graph.Param
value = { label: Labelled("value"), name: "value", type: Plain("Binding<V>"), default: Required }

expect {
	floating = "init<V>(value: Binding<V>) where V : BinaryFloatingPoint"
	bounds = { label: Labelled("in"), name: "bounds", type: Plain("ClosedRange<V>"), default: DefaultsTo("0...1") }
	edited = { label: Labelled("onEditingChanged"), name: "onEditingChanged", type: Plain("@escaping (Bool) -> Void"), default: DefaultsTo("{ _ in }") }
	found = Derive.control([fixture("init(value:)", floating, [value]), fixture("init(value:in:onEditingChanged:)", floating, [value, bounds, edited])], [], "Slider")
	found == {
		made: Made({
			of: View,
			view: "Slider",
			init: "init(value:in:onEditingChanged:)",
			params: [
				{ label: Labelled("value"), name: "value", kind: Bound(BoundNumber), given: Always },
				{ label: Labelled("in"), name: "bounds", kind: Range, given: OrWithout },
			],
			mac: OnMac,
		}),
		skipped: [{ view: "Slider", init: "init(value:)", why: "made as init(value:in:onEditingChanged:)" }],
	}
}

# A binding to a type nothing says is a number is skipped, and says so.
expect Derive.control([fixture("init(value:)", "init<V>(value: Binding<V>)", [value])], [], "Slider") == { made: NoneFits, skipped: [{ view: "Slider", init: "init(value:)", why: "Binding<V>" }] }

hidden : Graph.Symbol
hidden = { usr: "hidden", path: ["Visibility", "hidden"], title: "hidden", name: "hidden", kind: EnumCase, declaration: "case hidden", introduced: Unstated, standing: Current, mac: OnMac, had_by: EveryView }

# A type's named values are its members, and a type with none has no rule.
# A way that only some views have is none.
expect Derive.control([{ ..fixture("init()", "init()", []), had_by: Only("Equatable") }], [], "Slider") == { made: NoneFits, skipped: [{ view: "Slider", init: "init()", why: "only a view that is Equatable has it" }] }
expect kind(View, "Visibility", [], [hidden]) == Ok(Named({ swift: "Visibility", roc: "Visibility", members: ["hidden"] }))
expect kind(View, "Transaction", [], [hidden]) == Err(NoRule)
expect kind(View, "S", [{ name: "S", conforms: "ShapeStyle" }], []) == Ok(Colour)

# A default no rule can write is left to SwiftUI.
expect has_default(Number, "1.0") and !has_default(Number, ".infinity")
expect has_default(Named({ swift: "Visibility", roc: "Visibility", members: ["hidden"] }), "Visibility.hidden")

# A slider's `step` has a default, and SwiftUI has the same slider without one, which slides smoothly.
expect {
	step = { label: Labelled("step"), name: "step", type: Plain("V.Stride"), default: DefaultsTo("1") }
	floating = "init<V>(value: Binding<V>) where V : BinaryFloatingPoint"
	ways = [fixture("init(value:)", floating, [value]), fixture("init(value:step:)", floating, [value, step])]
	match Derive.control(ways, [], "Slider").made {
		Made({ params, .. }) => params.map(|p| p.given) == [Always, OrWithout]
		NoneFits => Bool.False
	}
}

# The same where the plainer way has a default for the range, and the stepped one has none; but a way that needs a
# number does not take one that may be left out.
expect {
	part = |name, given| { label: Labelled(name), name, kind: Number, given }
	leaving_out([part("in", Always), part("step", Or("1"))], [[part("in", Or("0"))]]).map(|p| p.given) == [Always, OrWithout]
		and leaving_out([part("edges", Or("1")), part("length", OrNil)], [[part("length", Always)]]).map(|p| p.given) == [Or("1"), OrNil]
}

# Of two colours with no label, the one left out is the second.
expect {
	part = |name| { label: Unlabelled, name, kind: Colour, given: Always }
	leaving_out([part("primary"), part("secondary")], [[part("primary")]]).map(|p| p.given) == [Always, OrWithout]
}
