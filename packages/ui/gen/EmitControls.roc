## The generated controls' files: Controls.roc, and one Swift file for each control, so an app's
## build compiles only those its Roc uses (scripts/controls.sh).
import Case
import Derive

EmitControls := [].{

	## Controls.roc or Modifiers.roc: every builder, each with its props.
	roc : Str, Str, List(Derive.Control) -> Str
	roc = |module, doc, controls|
		"import view.View\nimport ControlWords\nimport Options\nimport Ui\n\n## ${doc}\n${module} := [].{\n\n${Str.join_with(controls.map(|c| builder(module, c)), "\n")}}\n"

	## Options.roc: each type of named values the builders take, and how one is sent.
	options : List(Derive.Control) -> Str
	options = |controls| {
		types = Str.join_with(
			EmitControls.named(controls).map(
				|values| {
					name = Case.snake(values.roc)
					tags = Str.join_with(values.members.map(Case.tag), ", ")
					arms = Str.join_with(values.members.map(|m| "			${Case.tag(m)} => \"${Case.word(m)}\"\n"), "")
					"	## SwiftUI's `${values.swift}`.\n	${values.roc} : [${tags}]\n\n	${name}_word : Options.${values.roc} -> Str\n	${name}_word = |value|\n		match value {\n${arms}		}\n"
				},
			),
			"\n",
		)
		"## SwiftUI's named values, as its controls and modifiers take them.\nOptions := [].{\n\n${types}}\n"
	}

	## The types of named values those take, each once, by name.
	named : List(Derive.Control) -> List(Derive.Values)
	named = |controls| {
		var $types = []
		for control in controls {
			for param in control.params {
				match param.kind {
					Named(values) =>
						if !$types.contains(values) {
							$types = $types.append(values)
						}
					_ => {}
				}
			}
		}
		$types
	}

	## A control's Swift file's name, and its type's.
	swift_name : Derive.Control -> Str
	swift_name = |control| {
		of = match control.of {
			View => "Control"
			Modifier => "Modifier"
		}
		"${Case.tag(control.view)}${of}"
	}

	## A control's Swift file, after its header.
	swift : Derive.Control -> Str
	swift = |control| {
		name = EmitControls.swift_name(control)
		sent = control.params.keep_if(|p| p.kind != Children and p.kind != Message)
		fields = lines(sent, |p| "    let ${p.name}: ${swift_type(p)}\n")
		reads = lines(sent, |p| "        ${p.name} = ${swift_read(p)}\n")
		heard = lines(control.params.keep_if(Derive.is_heard), |_| "    let heard: Route\n")
		route = lines(control.params.keep_if(Derive.is_heard), |p| "        heard = read.event(\"${Case.word(p.name)}\")\n")
		{ body, nested } = match control.params.keep_if(is_bound) {
			[p, ..] => {
				body: "Bound(control: self, children: children) { send(heard, ${sent_word(p)}) }",
				nested: bound_view(control, p),
			}
			[] => { body: call(control, "self."), nested: "" }
		}
		values = Str.join_with(sent.keep_oks(|p| named_value(control, p)), "")
		without = if (control.of == Modifier) "children.first" else "EmptyView()"
		shown = if (control.mac == OnMac) "        ${body}\n" else "        #if os(iOS)\n            ${body}\n        #else\n            ${without}\n        #endif\n"
		inner = "${nested}${values}"
		rest = if (control.mac == OnMac or inner.is_empty()) inner else "\n    #if os(iOS)${inner}    #endif\n"
		"import SwiftUI\n\n/// SwiftUI's `${signature(control)}`.\nstruct ${name}: RocControl {\n    static let tag = \"${tag(control)}\"\n${fields}${heard}\n    init(reading read: inout Attributes) {\n${reads}${route}    }\n\n    func shown(_ children: RocChildren, send: @escaping @MainActor (Route, String) -> Void) -> some View {\n${shown}    }\n${rest}}\n"
	}

	## The list of every control, for a build that keeps them all.
	all : List(Derive.Control) -> Str
	all = |controls| "/// Every control and modifier there is. An app's build writes its own list in place of this\n/// (scripts/controls.sh).\nenum UsedControls {\n    static let all: [any RocControl.Type] = [\n${Str.join_with(controls.map(|c| "        ${EmitControls.swift_name(c)}.self,\n"), "")}    ]\n}\n"

	## Every.roc: each control and modifier drawn twice, with only what it must be given and with
	## everything, for the test that draws them all.
	every : List(Derive.Control), List(Derive.Control) -> Str
	every = |controls, modifiers| {
		drawn = controls.join_map(|c| samples("Controls", c)).concat(modifiers.join_map(|c| samples("Modifiers", c)))
		"import view.View\nimport ui.ControlWords\nimport ui.Controls\nimport ui.Draw\nimport ui.Modifiers\n\nEvery := [].{\n\n	## Each by its name, and whether a Mac has it. Each tells the app `msg`.\n	all : msg, ControlWords.Address -> List({ name : Str, mac : Bool, drawn : View(msg) })\n	all = |msg, address| [\n${Str.join_with(drawn, "")}	]\n}\n"
	}

	## Each way that is not generated, and why: one a line.
	skipped : List(Derive.Skipped) -> Str
	skipped = |forms| "${skipped_says}${Str.join_with(forms.map(|s| "${shortly(s.view, s.init)}: ${s.why}\n"), "")}"
}

skipped_says : Str
skipped_says =
	\\What of SwiftUI is not generated, and why, one way to make a view or modify one a line.
	\\  made as …     the same view or modifier is made by that fuller way
	\\  a type        no rule (Derive.roc) says how a value of that type goes between Roc and SwiftUI
	\\  other words   what stops it
	\\What SwiftUI calls deprecated, or iOS 18.0 does not have, is not listed.
	\\
	\\

lines : List(Derive.Param), (Derive.Param -> Str) -> Str
lines = |params, line| Str.join_with(params.map(line), "")

## `Slider(value:in:)`, of `Slider` and `init(value:in:)`; `blur(radius:)` as it is.
shortly : Str, Str -> Str
shortly = |view, init| if (init.starts_with("init")) "${view}${init.drop_prefix("init")}" else init

signature : Derive.Control -> Str
signature = |control| shortly(control.view, control.init)

tag : Derive.Control -> Str
tag = |control| {
	of = match control.of {
		View => "control"
		Modifier => "modifier"
	}
	"roc-swiftui-${of}(${Case.word(control.view)})"
}

is_bound : Derive.Param -> Bool
is_bound = |p|
	match p.kind {
		Bound(_) => Bool.True
		_ => Bool.False
	}

# --- Swift ---

## What the host holds it as, and the reader of its word.
held_as : Derive.Kind -> { type : Str, reader : Str }
held_as = |kind|
	match kind {
		Title | Words | Caption | Named(_) | Bound(BoundWords) | Bound(BoundChoice) => { type: "String", reader: "string" }
		Flag | Bound(BoundFlag) => { type: "Bool", reader: "flag" }
		Number | Points | Degrees | Bound(BoundNumber) => { type: "Double", reader: "double" }
		Whole => { type: "Int", reader: "whole" }
		Range => { type: "ClosedRange<Double>", reader: "range" }
		Address => { type: "URL", reader: "address" }
		Colour | Bound(BoundColour) => { type: "RocColor", reader: "color" }
		Colours => { type: "[RocColor]", reader: "colors" }
		Time | Bound(BoundTime) => { type: "Double", reader: "double" }
		Times => { type: "ClosedRange<Double>", reader: "range" }
		Tracks => { type: "[RocTrack]", reader: "tracks" }
		Choices => { type: "[String]", reader: "choices" }
		Bound(BoundDays) => { type: "[RocDay]", reader: "days" }
		Message | Children => { type: "Never", reader: "never" }
	}

## Whether Roc may send nothing for it.
may_be_out : Derive.Param -> Bool
may_be_out = |p| p.given == OrNil or p.given == OrWithout

## The name of the attribute it is sent as. Words on the screen say so, for tests of what is there (UiTest.roc).
sent_name : Derive.Param -> Str
sent_name = |p|
	match p.kind {
		# A share's subject and message go with what is shared, and a hint is only spoken.
		Caption if ["subject", "message", "hint"].contains(p.name) => Case.word(p.name)
		Title | Caption => "says-${Case.word(p.name)}"
		_ => Case.word(p.name)
	}

swift_type : Derive.Param -> Str
swift_type = |p| {
	{ type, .. } = held_as(p.kind)
	if (may_be_out(p)) "${type}?" else type
}

swift_read : Derive.Param -> Str
swift_read = |p| {
	{ reader, .. } = held_as(p.kind)
	name = "\"${sent_name(p)}\""
	if (may_be_out(p)) "read.option(${name}) { $0.${reader}(${name}) }" else "read.${reader}(${name})"
}

## SwiftUI's value of `held`, which the host holds as `held_as` says; `Same` when it is that.
swiftui_value : Derive.Control, Derive.Param -> [Same, Made(Str -> Str)]
swiftui_value = |control, p|
	match p.kind {
		Caption => Made(|held| "Text(${held})")
		Points => if (may_be_out(p)) Made(|held| "CGFloat(${held})") else Same
		Degrees => Made(|held| "Angle.degrees(${held})")
		Colour => Made(|held| "${held}.color")
		Colours => Made(|held| "${held}.map { $0.color }")
		Time => Made(|held| "Date(timeIntervalSince1970: ${held})")
		Times => Made(|held| "${held}.dates")
		Tracks => Made(|held| "${held}.map { $0.item }")
		Named(_) => Made(|held| "${EmitControls.swift_name(control)}.${p.name}Value(${held})")
		_ => Same
	}

## SwiftUI's own view or modifier, by its full name (an app's Roc may have a `Group` or a `Link` of
## its own), its values read from `from` (`control.`, or nothing for the control's own).
call : Derive.Control, Str -> Str
call = |control, from|
	match control.params.keep_if(|p| p.given == OrWithout) {
		[] => call_with(control, from)
		[spare, ..] => {
			# A step that does not fit its range stops SwiftUI.
			fits = match (spare.kind, control.params.keep_if(|p| p.kind == Range)) {
				(Number, [range, ..]) => ".flatMap({ $0.step(in: ${from}${range.name}) })"
				_ => ""
			}
			with = { ..control, params: control.params.map(|p| if (p == spare) { ..p, given: Always } else p) }
			without = { ..control, params: control.params.keep_if(|p| p != spare) }
			"SwiftUI.Group {\n if let ${spare.name} = ${from}${spare.name}${fits} {\n ${call_given(with, from, spare.name)}\n } else {\n ${call_with(without, from)}\n }\n }"
		}
	}

call_with : Derive.Control, Str -> Str
call_with = |control, from| call_given(control, from, "")

## `call`, where the parameter `bare` is a constant at hand.
call_given : Derive.Control, Str, Str -> Str
call_given = |control, from, bare| {
	arguments = control.params.map(
		|p| {
			label = match p.label {
				Labelled(name) => "${name}: "
				Unlabelled => ""
			}
			held = if (p.name == bare) p.name else "${from}${p.name}"
			value = match p.kind {
				Children => if (control.of == Modifier) "{ children.rest }" else "{ children }"
				Choices => "{ ForEach(${held}, id: \\.self) { Text($0).tag($0) } }"
				Message => "{ send(heard, \"\") }"
				Bound(bound) => "${shown_binding(held)}${binding_of(bound)}"
				_ =>
					match swiftui_value(control, p) {
						Same => held
						Made(of) => if (p.given == OrNil) "${held}.map { one in ${of("one")} }" else of(held)
					}
			}
			"${label}${value}"
		},
	)
	given = Str.join_with(arguments, ", ")
	match control.of {
		View => "SwiftUI.${control.view}(${given})"
		Modifier => "children.first.${control.view}(${given})"
	}
}

shown_binding : Str -> Str
shown_binding = |held| "Binding.roc(${held}, shown: $shown, send: send)"

## From a binding of what the host holds to one of what SwiftUI binds.
binding_of : [BoundWords, BoundFlag, BoundNumber, BoundTime, BoundColour, BoundDays, BoundChoice] -> Str
binding_of = |bound|
	match bound {
		BoundTime => ".date"
		BoundColour => ".swiftUI"
		BoundDays => ".swiftUI"
		BoundWords | BoundFlag | BoundNumber | BoundChoice => ""
	}

bound_view : Derive.Control, Derive.Param -> Str
bound_view = |control, p| {
	type = swift_type(p)
	"\n    /// Bound to Roc's value: what the person set shows until Roc's next value.\n    struct Bound: View {\n        let control: ${EmitControls.swift_name(control)}\n        let children: RocChildren\n        let send: @MainActor (${type}) -> Void\n        @State private var shown: RocShown<${type}> = .rocs\n\n        var body: some View {\n            ${call(control, "control.")}\n                .onChange(of: control.${p.name}) { shown = .rocs }\n        }\n    }\n"
}

## One of a type's named values, by its word.
named_value : Derive.Control, Derive.Param -> Try(Str, [NotNamed])
named_value = |_control, p|
	match p.kind {
		Named(values) => {
			arms = Str.join_with(values.members.map(|m| "        case \"${Case.word(m)}\": .${m}\n"), "")
			Ok("\n    /// SwiftUI's `${values.swift}` of its word.\n    private static func ${p.name}Value(_ word: String) -> ${values.swift} {\n        switch word {\n${arms}        default: RocViews.fatal(\"no ${values.swift} is \\(word)\")\n        }\n    }\n")
		}
		_ => Err(NotNamed)
	}

sent_word : Derive.Param -> Str
sent_word = |p|
	match p.kind {
		Bound(BoundWords) | Bound(BoundChoice) => "$0"
		Bound(BoundTime) => "String(Int64($0.rounded(.down)))"
		Bound(BoundColour) => "$0.word"
		Bound(BoundDays) => "RocDay.words($0)"
		_ => "String($0)"
	}

# --- Roc ---

## A control's props, when it has any, and its builder: the view a modifier is of, then what is
## always given and has no label, or is the value shown, then its props, its message and the views it
## holds.
builder : Str, Derive.Control -> Str
builder = |module, control| {
	name = builder_name(control)
	first = control.params.keep_if(is_first)
	props = control.params.keep_if(|p| !is_first(p) and p.kind != Children and p.kind != Message)
	heard = control.params.keep_if(Derive.is_heard)
	holds = control.params.any(|p| p.kind == Children)
	modifies = control.of == Modifier
	props_type = "${Case.tag(control.view)}Props"
	props_text = if (props.is_empty()) "" else "	${props_type} := {\n${lines(props, |p| "		${Case.snake(p.name)} : ${roc_field(p)},\n")}}\n\n"
	types = (if (modifies) ["View(msg)"] else [])
		.concat(first.map(|p| roc_type(p.kind)))
		.concat(if (props.is_empty()) [] else ["${module}.${props_type}"])
		.concat(heard.map(|p| if (p.kind == Message) "msg" else "(${roc_type(p.kind)} -> msg)"))
		.concat(if (holds) ["List(View(msg))"] else [])
	names = (if (modifies) ["view"] else [])
		.concat(first.map(first_name))
		.concat(if (props.is_empty()) [] else ["props"])
		.concat(heard.map(|p| if (p.kind == Message) "msg" else "made"))
		.concat(if (holds) ["kids"] else [])
	sent = first.map(|p| roc_sent(p, first_name(p))).concat(props.map(|p| roc_sent(p, "props.${Case.snake(p.name)}")))
	attrs = if (sent.is_empty()) "[]" else "List.join([${Str.join_with(sent, ", ")}])"
	hears = Str.join_with(heard.map(roc_heard), ", ")
	type = if (types.is_empty()) "() -> View(msg)" else "${Str.join_with(types, ", ")} -> View(msg)"
	arguments = if (names.is_empty()) "||" else "|${Str.join_with(names, ", ")}|"
	kids = match (modifies, holds) {
		(True, True) => "[view].concat(kids)"
		(True, False) => "[view]"
		(False, True) => "kids"
		(False, False) => "[]"
	}
	only = if (control.mac == OnMac) "" else " Only a phone has it: on a Mac it does nothing."
	"${props_text}	## SwiftUI's `${signature(control)}`.${only}\n	${name} : ${type}\n	${name} = ${arguments} View.hearing(\"${tag(control)}\", ${attrs}, [${hears}], ${kids})\n"
}

## A control drawn with what it must be given, and with everything, when that is more.
samples : Str, Derive.Control -> List(Str)
samples = |module, control| {
	props = control.params.keep_if(|p| !is_first(p) and p.kind != Children and p.kind != Message)
	field = |p| {
		sampled = sample(p.kind)
		"${Case.snake(p.name)}: ${if (may_be_out(p)) "Given(${sampled})" else sampled}"
	}
	drawn = |given, which| {
		record = if (given.is_empty()) "{}" else "{ ${Str.join_with(given.map(field), ", ")} }"
		arguments = (if (control.of == Modifier) ["Draw.text(\"shown\", {})"] else [])
			.concat(control.params.keep_if(is_first).map(|p| sample(p.kind)))
			.concat(if (props.is_empty()) [] else [record])
			.concat(control.params.keep_if(Derive.is_heard).map(|p| if (p.kind == Message) "msg" else "|_| msg"))
			.concat(if (control.params.any(|p| p.kind == Children)) ["[Draw.text(\"held\", {})]"] else [])
		mac = if (control.mac == OnMac) "Bool.True" else "Bool.False"
		"		{ name: \"${control.view}${which}\", mac: ${mac}, drawn: ${module}.${builder_name(control)}(${Str.join_with(arguments, ", ")}) },\n"
	}
	must = props.keep_if(|p| p.given == Always)
	if (must.len() == props.len()) [drawn(props, "")] else [drawn(must, ""), drawn(props, ", with everything")]
}

## A value of a kind, in Roc.
sample : Derive.Kind -> Str
sample = |kind|
	match kind {
		Title | Caption | Bound(BoundWords) => "\"Words\""
		# The name of an SF Symbol, which most are.
		Words => "\"star\""
		Flag | Bound(BoundFlag) => "Bool.True"
		Number | Bound(BoundNumber) => "0.5"
		Points | Degrees => "10"
		Whole => "1"
		Time | Bound(BoundTime) => "1767225600"
		Range => "{ from: 0, to: 1 }"
		Times => "{ from: 1767000000, to: 1768000000 }"
		Address => "address"
		Colour | Bound(BoundColour) => "Adaptive({ light: 0x3366cc, dark: 0x99bbff })"
		Colours => "[Adaptive({ light: 0x3366cc, dark: 0x99bbff }), Clear]"
		Tracks => "[Flexible, Fixed(40), Adaptive(40)]"
		Choices => "[\"one\", \"two\"]"
		Named(values) => Case.tag(values.members.first() ?? "")
		Bound(BoundDays) => "[{ year: 2026, month: 1, day: 2 }]"
		Bound(BoundChoice) => "\"one\""
		Message | Children => "{}"
	}

builder_name : Derive.Control -> Str
builder_name = |control|
	# `LazyVStack` is `lazy_vstack`, as `Draw.vstack` is.
	Case.snake(control.view.replace_each("HStack", "Hstack").replace_each("VStack", "Vstack").replace_each("ZStack", "Zstack").replace_each("HGrid", "Hgrid").replace_each("VGrid", "Vgrid"))

## What a builder calls what it is given before its props: never a builder's own name (`label`).
first_name : Derive.Param -> Str
first_name = |p| if (is_bound(p)) "value" else "its_${Case.snake(p.name)}"

## Given before the props: a title, or the value a binding shows.
is_first : Derive.Param -> Bool
is_first = |p|
	match p.kind {
		Bound(_) => Bool.True
		Children | Message => Bool.False
		_ => p.given == Always and p.label == Unlabelled
	}

roc_type : Derive.Kind -> Str
roc_type = |kind|
	match kind {
		Title | Words | Caption | Bound(BoundWords) | Bound(BoundChoice) => "Str"
		Address => "ControlWords.Address"
		Flag | Bound(BoundFlag) => "Bool"
		Number | Points | Degrees | Bound(BoundNumber) => "F64"
		Whole | Time | Bound(BoundTime) => "I64"
		Range => "{ from : F64, to : F64 }"
		Times => "{ from : I64, to : I64 }"
		Colour | Bound(BoundColour) => "Ui.Color"
		Colours => "List(Ui.Color)"
		Tracks => "List(ControlWords.Track)"
		Choices => "List(Str)"
		Named(values) => "Options.${values.roc}"
		Bound(BoundDays) => "List(ControlWords.Day)"
		Message | Children => "{}"
	}

## A prop's type, with its default where an app may leave it out.
roc_field : Derive.Param -> Str
roc_field = |p|
	match p.given {
		Always => roc_type(p.kind)
		OrNil | OrWithout => "[Default, Given(${roc_type(p.kind)})] ?? Default"
		Or(text) => "${roc_type(p.kind)} ?? ${roc_default(p.kind, text)}"
	}

roc_default : Derive.Kind, Str -> Str
roc_default = |kind, text|
	match kind {
		Flag => if (text == "true") "Bool.True" else "Bool.False"
		Range =>
			match text.split_on("...") {
				[from, to] => "{ from: ${from}, to: ${to} }"
				_ => text
			}
		Named(_) => Case.tag(text.split_on(".").last() ?? text)
		_ => text
	}

## How a value of a kind is written for the host: by a function of its own, or as it is.
roc_word : Derive.Kind -> (Str -> Str)
roc_word = |kind| {
	by = |function| |value| "${function}(${value})"
	match kind {
		Flag | Bound(BoundFlag) => by("ControlWords.flag")
		Number | Points | Degrees | Whole | Time | Bound(BoundNumber) | Bound(BoundTime) => |value| "${value}.to_str()"
		Address => by("ControlWords.address")
		Range => by("ControlWords.range")
		Times => by("ControlWords.times")
		Colour | Bound(BoundColour) => by("Ui.color_word")
		Colours => by("ControlWords.colours")
		Tracks => by("ControlWords.tracks")
		Choices => by("ControlWords.choices")
		Named(values) => by("Options.${Case.snake(values.roc)}_word")
		Bound(BoundDays) => by("ControlWords.days")
		_ => |value| value
	}
}

## The attributes a value is sent as: one, or none for an option left out.
roc_sent : Derive.Param, Str -> Str
roc_sent = |p, held| {
	word = roc_word(p.kind)
	name = sent_name(p)
	if (may_be_out(p)) "ControlWords.given(\"${name}\", ${held}, |chosen| ${word("chosen")})" else "[(\"${name}\", ${word(held)})]"
}

roc_heard : Derive.Param -> Str
roc_heard = |p| {
	name = Case.word(p.name)
	by = |read| "View.typed(\"${name}\", |sent| made(${read}))"
	match p.kind {
		Bound(BoundNumber) => by("ControlWords.number_from(sent)")
		Bound(BoundFlag) => by("sent == \"true\"")
		Bound(BoundTime) => by("ControlWords.time_from(sent)")
		Bound(BoundColour) => by("ControlWords.colour_from(sent)")
		Bound(BoundDays) => by("ControlWords.days_from(sent)")
		Bound(_) => "View.typed(\"${name}\", made)"
		_ => "View.tap(\"${name}\", msg)"
	}
}

stepper : Derive.Control
stepper = {
	of: View,
	view: "Stepper",
	init: "init(_:value:in:)",
	params: [
		{ label: Unlabelled, name: "title", kind: Words, given: Always },
		{ label: Labelled("value"), name: "value", kind: Bound(BoundNumber), given: Always },
		{ label: Labelled("in"), name: "bounds", kind: Range, given: Or("0...1") },
	],
	mac: OnMac,
}

# Its props have SwiftUI's default, and its title and value come first.
expect builder("Controls", stepper).contains("		bounds : { from : F64, to : F64 } ?? { from: 0, to: 1 },\n")
expect builder("Controls", stepper).contains("	stepper : Str, F64, Controls.StepperProps, (F64 -> msg) -> View(msg)\n")

# The host calls SwiftUI's view by its full name, under SwiftUI's labels.
expect EmitControls.swift(stepper).contains("SwiftUI.Stepper(control.title, value: Binding.roc(control.value, shown: $shown, send: send), in: control.bounds)")
expect EmitControls.swift(stepper).contains("static let tag = \"roc-swiftui-control(stepper)\"")

# An option left to SwiftUI is not sent.
expect roc_sent({ label: Labelled("spacing"), name: "spacing", kind: Points, given: OrNil }, "props.spacing") == "ControlWords.given(\"spacing\", props.spacing, |chosen| chosen.to_str())"

blur : Derive.Control
blur = { of: Modifier, view: "blur", init: "blur(radius:opaque:)", params: [{ label: Labelled("radius"), name: "radius", kind: Points, given: Always }], mac: NotOnMac }

# A modifier is an element that holds the view it is of, and one a Mac lacks leaves that as it is.
expect builder("Modifiers", blur).contains("	blur : View(msg), Modifiers.BlurProps -> View(msg)\n")
expect EmitControls.swift(blur).contains("children.first.blur(radius: self.radius)\n        #else\n            children.first\n")
