## The generated controls' files: Controls.roc, and one Swift file for each control, so an app's
## build compiles only those its Roc uses (scripts/controls.sh).
import Case
import Derive

EmitControls := [].{

	## Every builder, each with its props.
	roc : List(Derive.Control) -> Str
	roc = |controls|
		"import view.View\n\n## SwiftUI's controls, each by its own name. An app's build has the Swift of those it uses, and of no other.\nControls := [].{\n\n${Str.join_with(controls.map(builder), "\n")}}\n\n${helpers}"

	## A control's Swift file, after its header.
	swift : Derive.Control -> Str
	swift = |control| {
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
			[] => { body: call(control, ""), nested: "" }
		}
		"import SwiftUI\n\n/// SwiftUI's `${signature(control)}`.\nstruct ${control.view}Control: RocControl {\n    static let tag = \"${tag(control)}\"\n${fields}${heard}\n    init(reading read: inout Attributes) {\n${reads}${route}    }\n\n    func shown(_ children: RocChildren, send: @escaping @MainActor (Route, String) -> Void) -> some View {\n        ${body}\n    }\n${nested}}\n"
	}

	## The list of every control, for a build that keeps them all.
	all : List(Derive.Control) -> Str
	all = |controls| "/// Every control there is. An app's build writes its own list in place of this (scripts/controls.sh).\nenum UsedControls {\n    static let all: [any RocControl.Type] = [${Str.join_with(controls.map(|c| "${c.view}Control.self"), ", ")}]\n}\n"

	## Each form of a view that is not generated, and why: one a line.
	skipped : List(Derive.Skipped) -> Str
	skipped = |forms| Str.join_with(forms.map(|s| "${s.view}${s.init.drop_prefix("init")}: ${s.why}\n"), "")
}

helpers : Str
helpers =
	\\## An option's attribute; none when the app leaves it to SwiftUI.
	\\given : Str, [Default, Given(a)], (a -> Str) -> List(View.Attr)
	\\given = |name, option, word|
	\\	match option {
	\\		Default => []
	\\		Given(value) => [(name, word(value))]
	\\	}
	\\
	\\flag : Bool -> Str
	\\flag = |on| if (on) "true" else "false"
	\\
	\\range : { from : F64, to : F64 } -> Str
	\\range = |{ from, to }| Str.join_with([from.to_str(), to.to_str()], " ")
	\\
	\\## The number the host sent, which it writes as Swift does.
	\\number : Str -> F64
	\\number = |sent|
	\\	match F64.from_str(sent) {
	\\		Ok(value) => value
	\\		Err(_) => {
	\\			crash Str.concat("the host sent what is no number: ", sent)
	\\		}
	\\	}
	\\

lines : List(Derive.Param), (Derive.Param -> Str) -> Str
lines = |params, line| Str.join_with(params.map(line), "")

signature : Derive.Control -> Str
signature = |control| "${control.view}${control.init.drop_prefix("init")}"

tag : Derive.Control -> Str
tag = |control| "roc-swiftui-control(${Case.word(control.view)})"

is_bound : Derive.Param -> Bool
is_bound = |p|
	match p.kind {
		Bound(_) => Bool.True
		_ => Bool.False
	}

# --- Swift ---

swift_type : Derive.Param -> Str
swift_type = |p| {
	type = match p.kind {
		Words | Caption | Bound(BoundWords) => "String"
		Flag | Bound(BoundFlag) => "Bool"
		Number | Points | Bound(BoundNumber) => "Double"
		Range => "ClosedRange<Double>"
		Address => "URL"
		Message | Children => "Never"
	}
	if (p.given == OrNil) "${type}?" else type
}

swift_read : Derive.Param -> Str
swift_read = |p| {
	reader = match p.kind {
		Words | Caption | Bound(BoundWords) => "string"
		Flag | Bound(BoundFlag) => "flag"
		Number | Points | Bound(BoundNumber) => "double"
		Range => "range"
		Address => "address"
		Message | Children => "nothing"
	}
	name = "\"${Case.word(p.name)}\""
	if (p.given == OrNil) "read.option(${name}) { $0.${reader}(${name}) }" else "read.${reader}(${name})"
}

## SwiftUI's view by its full name (an app's Roc may have a `Group` or a `Link` of its own), its
## values read from `from` (`control.`, or nothing for the control's own).
call : Derive.Control, Str -> Str
call = |control, from| {
	arguments = control.params.map(
		|p| {
			label = match p.label {
				Labelled(name) => "${name}: "
				Unlabelled => ""
			}
			held = "${from}${p.name}"
			value = match p.kind {
				Children => "{ children }"
				Message => "{ send(heard, \"\") }"
				Points => if (p.given == OrNil) "${held}.map { CGFloat($0) }" else held
				Caption => if (p.given == OrNil) "${held}.map { Text($0) }" else "Text(${held})"
				Bound(_) => ".roc(${held}, shown: $shown, send: send)"
				_ => held
			}
			"${label}${value}"
		},
	)
	"SwiftUI.${control.view}(${Str.join_with(arguments, ", ")})"
}

bound_view : Derive.Control, Derive.Param -> Str
bound_view = |control, p| {
	type = swift_type(p)
	"\n    /// Bound to Roc's value: what the person set shows until Roc's next value.\n    struct Bound: View {\n        let control: ${control.view}Control\n        let children: RocChildren\n        let send: @MainActor (${type}) -> Void\n        @State private var shown: RocShown<${type}> = .rocs\n\n        var body: some View {\n            ${call(control, "control.")}\n                .onChange(of: control.${p.name}) { shown = .rocs }\n        }\n    }\n"
}

sent_word : Derive.Param -> Str
sent_word = |p|
	match p.kind {
		Bound(BoundWords) => "$0"
		_ => "String($0)"
	}

# --- Roc ---

## A control's props, when it has any, and its builder: what it always takes without a label or
## as its value first, then its props, its message and the views it holds.
builder : Derive.Control -> Str
builder = |control| {
	# `LazyVStack` is `lazy_vstack`, as `Draw.vstack` is.
	name = Case.snake(control.view.replace_each("HStack", "Hstack").replace_each("VStack", "Vstack").replace_each("ZStack", "Zstack"))
	first = control.params.keep_if(is_first)
	props = control.params.keep_if(|p| !is_first(p) and p.kind != Children and p.kind != Message)
	heard = control.params.keep_if(Derive.is_heard)
	holds = control.params.any(|p| p.kind == Children)
	props_type = "${control.view}Props"
	props_text = if (props.is_empty()) "" else "	${props_type} := {\n${lines(props, |p| "		${Case.snake(p.name)} : ${roc_field(p)},\n")}}\n\n"
	types = first.map(roc_type)
		.concat(if (props.is_empty()) [] else ["Controls.${props_type}"])
		.concat(heard.map(|p| if (p.kind == Message) "msg" else "(${roc_type(p)} -> msg)"))
		.concat(if (holds) ["List(View(msg))"] else [])
	names = first.map(first_name)
		.concat(if (props.is_empty()) [] else ["props"])
		.concat(heard.map(|p| if (p.kind == Message) "msg" else "made"))
		.concat(if (holds) ["kids"] else [])
	sent = first.map(|p| roc_sent(p, first_name(p))).concat(props.map(|p| roc_sent(p, "props.${Case.snake(p.name)}")))
	attrs = if (sent.is_empty()) "[]" else "List.join([${Str.join_with(sent, ", ")}])"
	hears = Str.join_with(heard.map(roc_heard), ", ")
	type = if (types.is_empty()) "() -> View(msg)" else "${Str.join_with(types, ", ")} -> View(msg)"
	arguments = if (names.is_empty()) "||" else "|${Str.join_with(names, ", ")}|"
	"${props_text}	## SwiftUI's `${signature(control)}`.\n	${name} : ${type}\n	${name} = ${arguments} View.hearing(\"${tag(control)}\", ${attrs}, [${hears}], ${if (holds) "kids" else "[]"})\n"
}

## What a builder calls what it is given before its props: never a control's own name (`label`).
first_name : Derive.Param -> Str
first_name = |p| if (is_bound(p)) "value" else "title"

## Given before the props: a title, or the value a binding shows.
is_first : Derive.Param -> Bool
is_first = |p|
	match p.kind {
		Bound(_) => Bool.True
		Words => p.given == Always and p.label == Unlabelled
		_ => Bool.False
	}

roc_type : Derive.Param -> Str
roc_type = |p|
	match p.kind {
		Words | Caption | Address | Bound(BoundWords) => "Str"
		Flag | Bound(BoundFlag) => "Bool"
		Number | Points | Bound(BoundNumber) => "F64"
		Range => "{ from : F64, to : F64 }"
		Message | Children => "{}"
	}

## A prop's type, with its default where an app may leave it out.
roc_field : Derive.Param -> Str
roc_field = |p|
	match p.given {
		Always => roc_type(p)
		OrNil => "[Default, Given(${roc_type(p)})] ?? Default"
		Or(text) => "${roc_type(p)} ?? ${roc_default(p, text)}"
	}

roc_default : Derive.Param, Str -> Str
roc_default = |p, text|
	match p.kind {
		Flag => if (text == "true") "Bool.True" else "Bool.False"
		Range =>
			match text.split_on("...") {
				[from, to] => "{ from: ${from}, to: ${to} }"
				_ => text
			}
		_ => text
	}

## The attributes a value is sent as: one, or none for an option left out.
roc_sent : Derive.Param, Str -> Str
roc_sent = |p, held| {
	word = |value|
		match p.kind {
			Flag | Bound(BoundFlag) => "flag(${value})"
			Number | Points | Bound(BoundNumber) => "${value}.to_str()"
			Range => "range(${value})"
			_ => value
		}
	name = Case.word(p.name)
	if (p.given == OrNil) "given(\"${name}\", ${held}, |chosen| ${word("chosen")})" else "[(\"${name}\", ${word(held)})]"
}

roc_heard : Derive.Param -> Str
roc_heard = |p| {
	name = Case.word(p.name)
	match p.kind {
		Bound(BoundNumber) => "View.typed(\"${name}\", |sent| made(number(sent)))"
		Bound(BoundFlag) => "View.typed(\"${name}\", |sent| made(sent == \"true\"))"
		Bound(_) => "View.typed(\"${name}\", made)"
		_ => "View.tap(\"${name}\", msg)"
	}
}

stepper : Derive.Control
stepper = {
	view: "Stepper",
	init: "init(_:value:in:)",
	params: [
		{ label: Unlabelled, name: "title", kind: Words, given: Always },
		{ label: Labelled("value"), name: "value", kind: Bound(BoundNumber), given: Always },
		{ label: Labelled("in"), name: "bounds", kind: Range, given: Or("0...1") },
	],
}

# Its props have SwiftUI's default, and its title and value come first.
expect builder(stepper).contains("		bounds : { from : F64, to : F64 } ?? { from: 0, to: 1 },\n")
expect builder(stepper).contains("	stepper : Str, F64, Controls.StepperProps, (F64 -> msg) -> View(msg)\n")

# The host calls SwiftUI's view by its full name, under SwiftUI's labels.
expect EmitControls.swift(stepper).contains("SwiftUI.Stepper(control.title, value: .roc(control.value, shown: $shown, send: send), in: control.bounds)")
expect EmitControls.swift(stepper).contains("static let tag = \"roc-swiftui-control(stepper)\"")

# An option left to SwiftUI is not sent.
expect roc_sent({ label: Labelled("spacing"), name: "spacing", kind: Points, given: OrNil }, "props.spacing") == "given(\"spacing\", props.spacing, |chosen| chosen.to_str())"
