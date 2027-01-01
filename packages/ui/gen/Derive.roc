## Which of SwiftUI's views are generated with no entry of their own in Spec.roc, and how: each
## initializer of a view is read by the rules below, and the fullest one they can express is the
## view's builder. What they cannot is skipped, and says why.
import Graph

Derive := [].{

	## How a parameter goes between Roc and the host.
	Kind : [
		## A `String`, or a title (`S: StringProtocol`).
		Words,

		## A `Text`, which Roc gives as its words.
		Caption,

		## A `Bool`.
		Flag,

		## A number of any of SwiftUI's types, an `F64` in Roc.
		Number,

		## A `CGFloat`, a length in points.
		Points,

		## A `ClosedRange` of numbers.
		Range,

		## A `URL`.
		Address,

		## A closure of nothing: a message.
		Message,

		## A view builder: views in Roc.
		Children,

		## A `Binding`: the value shown, and a message made of a new one.
		Bound([BoundWords, BoundFlag, BoundNumber]),
	]

	## Whether an app always gives it, or may leave it out: then it is SwiftUI's `nil`, or the
	## default SwiftUI writes for it (`1.0`, `true`, `0...1`).
	Given : [Always, OrNil, Or(Str)]

	## A parameter a builder takes: SwiftUI's label (none for a title), the name Roc calls it, and
	## whether an app gives it.
	Param : { label : [Unlabelled, Labelled(Str)], name : Str, kind : Derive.Kind, given : Derive.Given }

	## A view as it is generated: SwiftUI's name, its initializer's title, and its parameters. A
	## parameter with a default that no rule reads is left to SwiftUI, and is not among them.
	Control : { view : Str, init : Str, params : List(Derive.Param) }

	## An initializer no rule can express, and the type of the parameter that stops it.
	Skipped : { view : Str, init : Str, why : Str }

	## Whether the person changes it, so Roc hears of it.
	is_heard : Derive.Param -> Bool
	is_heard = |param|
		match param.kind {
			Message | Bound(_) => Bool.True
			_ => Bool.False
		}

	## The view `view` by the fullest of its initializers the rules express, and those they do not.
	control : List(Graph.Symbol), Str -> { made : [Made(Derive.Control), NoneFits], skipped : List(Derive.Skipped) }
	control = |symbols, view| {
		var $best = NoneFits
		var $skipped = []
		for symbol in symbols {
			if symbol.path.first() == Ok(view) and symbol.path.len() == 2 and symbol.standing == Current and early(symbol.introduced) {
				match symbol.kind {
					Init(params) =>
						match read_all(params, Graph.constraints(symbol.declaration)) {
							Ok(read) => {
								made = { view, init: symbol.title, params: read }
								$best = match $best {
									Made(other) => if (score(made) > score(other)) Made(made) else Made(other)
									NoneFits => Made(made)
								}
							}
							Err(Unread(why)) => {
								$skipped = $skipped.append({ view, init: symbol.title, why })
							}
						}
					_ => {}
				}
			}
		}
		{ made: $best, skipped: $skipped }
	}
}

## Whether iOS 18 has it.
early : Graph.Introduced -> Bool
early = |introduced|
	match introduced {
		Unstated => Bool.True
		Since({ major, .. }) => major <= 18
	}

## The fullest: the one that takes the most, and of two that take as many, the one with the
## fewest parts that are views (a title is words, not a view), then the one that takes an SF
## Symbol, which every app has, and not an image of the app's own.
score : Derive.Control -> U64
score = |made| made.params.len() * 20 + (if (made.params.any(|p| p.label == Labelled("systemImage"))) 1 else 0) + 18 - 2 * U64.min(9, made.params.count_if(|p| p.kind == Children))

read_all : List(Graph.Param), List({ name : Str, conforms : Str }) -> Try(List(Derive.Param), [Unread(Str)])
read_all = |params, constraints| {
	var $read = []
	for param in params {
		spelled = match param.type {
			Plain(type) | Optional(type) => type
			Generic({ conforms, .. }) => conforms
		}
		given = match param.default {
			DefaultsTo("nil") => OrNil
			DefaultsTo(text) => Or(text)
			Required => if (is_optional(param.type)) OrNil else Always
		}
		match kind(spelled, constraints) {
			Ok(known) =>
				match (given, known) {
					# SwiftUI fills in a default that is no number, range or flag.
					(Or(_), Words) | (Or(_), Caption) | (Or(_), Address) | (Or(_), Message) | (Or(_), Children) | (Or(_), Bound(_)) => {}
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
	if $read.count_if(|p| p.kind == Children) > 1 {
		return Err(Unread("more than one group of views"))
	}
	if $read.count_if(Derive.is_heard) > 1 {
		return Err(Unread("more than one thing to hear"))
	}
	Ok($read)
}

is_optional : Graph.Type -> Bool
is_optional = |type|
	match type {
		Optional(_) => Bool.True
		_ => Bool.False
	}

## The rule for a type as Swift spells it.
kind : Str, List({ name : Str, conforms : Str }) -> Try(Derive.Kind, [NoRule])
kind = |spelled, constraints| {
	type = spelled.drop_prefix("@escaping ").drop_prefix("@MainActor ")
	number = |name| name == "Double" or name == "CGFloat" or name == "BinaryFloatingPoint" or constraints.any(|c| c.name == name and (c.conforms == "BinaryFloatingPoint" or c.conforms == "Strideable"))
	inside = |outer| type.drop_prefix("${outer}<").drop_suffix(">")
	if type == "String" or type == "StringProtocol" {
		Ok(Words)
	} else if type == "Text" {
		Ok(Caption)
	} else if type == "Bool" {
		Ok(Flag)
	} else if type == "URL" {
		Ok(Address)
	} else if type == "CGFloat" {
		Ok(Points)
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
	} else if type.starts_with("Binding<") and number(inside("Binding")) {
		Ok(Bound(BoundNumber))
	} else if type.starts_with("() -> ") and constraints.all(|c| c.name != type.drop_prefix("() -> ") or c.conforms == "View") {
		Ok(Children)
	} else {
		Err(NoRule)
	}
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
fixture = |title, declaration, params| { usr: title, path: ["Slider", title], title, name: "init", kind: Init(params), declaration, introduced: Unstated, standing: Current }

value : Graph.Param
value = { label: Labelled("value"), name: "value", type: Plain("Binding<V>"), default: Required }

expect {
	floating = "init<V>(value: Binding<V>) where V : BinaryFloatingPoint"
	bounds = { label: Labelled("in"), name: "bounds", type: Plain("ClosedRange<V>"), default: DefaultsTo("0...1") }
	edited = { label: Labelled("onEditingChanged"), name: "onEditingChanged", type: Plain("@escaping (Bool) -> Void"), default: DefaultsTo("{ _ in }") }
	found = Derive.control([fixture("init(value:)", floating, [value]), fixture("init(value:in:onEditingChanged:)", floating, [value, bounds, edited])], "Slider")
	found == {
		made: Made({
			view: "Slider",
			init: "init(value:in:onEditingChanged:)",
			params: [
				{ label: Labelled("value"), name: "value", kind: Bound(BoundNumber), given: Always },
				{ label: Labelled("in"), name: "bounds", kind: Range, given: Or("0...1") },
			],
		}),
		skipped: [],
	}
}

# A binding to a type nothing says is a number is skipped, and says so.
expect Derive.control([fixture("init(value:)", "init<V>(value: Binding<V>)", [value])], "Slider") == { made: NoneFits, skipped: [{ view: "Slider", init: "init(value:)", why: "Binding<V>" }] }
