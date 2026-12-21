## The spec checked against the symbol graph: each entry resolved to the names every generated
## file gives it, or the first entry the graph refuses, named.
##
## Part of the generator of packages/ui's vocabulary, which is cut down from Luke Boswell's
## roc-native-macos, platform/Ui.roc at 1b4142f
## (https://github.com/lukewilliamboswell/roc-native-macos; Copyright © 2026 Luke Boswell;
## Universal Permissive License v1.0, UPL-1.0, LICENSES/UPL-1.0.txt).
import Case
import Graph
import Spec

Resolve := [].{

	## A value type as every generated file names it.
	Union : {
		## Its union's name in Values.roc.
		roc : Str,

		## Its enum's name in RocGenerated.swift.
		host : Str,

		## SwiftUI's name for it: `Font.Weight`.
		swift : Str,

		## One line of doc, ours.
		doc : Str,

		## Its members, in the union's order, after `absent`'s tag.
		tags : List(Resolve.Tag),

		## Whether it may be left not set, and the tag that says so.
		absent : Spec.Absent,
	}

	## A member: its Roc tag, its wire word, its Swift name, and how its declaration spells that
	## name (`Backticked` for a Swift keyword: ``case `default` ``).
	Tag : { tag : Str, word : Str, swift : Str, spelling : [Bare, Backticked] }

	## Each value entry resolved, in order; the first the graph refuses ends it.
	values : List(Graph.Symbol), List(Spec.Value) -> Try(List(Resolve.Union), [Refused(Str)])
	values = |symbols, entries| {
		var $unions = []
		for entry in entries {
			$unions = $unions.append(value(symbols, entry)?)
		}
		Ok($unions)
	}

	## A modifier as every generated file names it.
	Modifier : {
		## SwiftUI's name for it: `View.lineLimit(_:)`.
		swift : Str,

		## Its method's name: `lineLimit`.
		method : Str,

		## The attribute it is sent as.
		attr : Str,

		## One line of doc, ours.
		doc : Str,

		## Sent always, as one struct of whole points; or only when set.
		sending : [Always(Resolve.Fields), WhenSet(Resolve.WhenSet)],
	}

	## A struct of whole points (SwiftUI's `swift`, made by an initializer whose parameters are
	## the fields, each a `CGFloat`): `Edges` in Roc, `Insets` on the host.
	Fields : { roc : Str, host : Str, swift : Str, fields : List(Str) }

	## A modifier sent only when set: its union (`roc`, `host`), whose first tag, `default`, is
	## not set and sends no attribute; what the host does then (`NilOverload`: calls SwiftUI's
	## overload taking an optional of this type with `nil`; `NotApplied`: applies nothing); the
	## name of its parameter in SwiftUI; and its other tags, in order.
	WhenSet : {
		roc : Str,
		host : Str,
		default : Str,
		on_nil : [NilOverload(Str), NotApplied],
		param : Str,
		payloads : List(Resolve.Payload),
	}

	## A tag of a modifier's union and the type of its payload.
	Payload : { tag : Str, shape : [Fraction({ roc : Str, host : Str }), WholeRange({ roc : Str })] }

	## Each modifier entry resolved, in order; the first the graph refuses ends it.
	modifiers : List(Graph.Symbol), List(Spec.Modifier) -> Try(List(Resolve.Modifier), [Refused(Str)])
	modifiers = |symbols, entries| {
		var $resolved = []
		for entry in entries {
			$resolved = $resolved.append(modifier(symbols, entry)?)
		}
		Ok($resolved)
	}

	## An element as every generated file names it.
	Element : {
		## SwiftUI's name for its initializer's call: `HStack(alignment:spacing:content:)`.
		swift : Str,

		## Its tag in the tree.
		tag : Str,

		## Its builder's name in Roc.
		builder : Str,

		## Its props' name.
		props : Str,

		## One line of doc for its props, ours.
		doc : Str,

		## One line of doc for its builder, ours.
		builder_doc : Str,

		## Its props' fields in Roc, in order.
		fields : List(Resolve.Field),

		## Its props' fields on the host, in order.
		host_fields : List(Resolve.HostField),

		## What it holds, and how the host calls SwiftUI.
		body : [Holds(Resolve.Holds), Titled(Resolve.Titled)],
	}

	## A view with children: the props' method `method` calling SwiftUI's `swift` (on `view`)
	## with its parameters in order, each a props field the method reads, or the children.
	Holds : { method : Str, swift : Str, view : Str, params : List([Field(Resolve.Argument), Builder(Resolve.Builder)]) }

	## A titled view that sends one event: the props' method `method`, overloaded, one for each of
	## `calls`, its chosen initializer (`main`, which takes the title) and the spec's `also`.
	Titled : { method : Str, sends : Resolve.Sends, calls : { main : Resolve.Call, also : List(Resolve.Call) } }

	## The event a titled view sends: its closure's label, the wire's event, and the label of the
	## route in the host's element case.
	Sends : { label : Str, event : Str, route : Str }

	## A SwiftUI initializer a titled view's props method calls: its name, its view, and its
	## parameters in order (one it leaves out keeps SwiftUI's default).
	Call : { swift : Str, view : Str, params : List(Resolve.CallParam) }

	## A parameter of a titled view's call: a props field; the title (its internal name), a
	## `String`; the closure the event sends, of its type in SwiftUI; or a view builder.
	CallParam : [Field(Resolve.Argument), Title(Str), Action({ label : Str, type : Str }), Builder(Resolve.Builder)]

	## A closure building a view, `label: () -> Label`: its label, and the view's generic name.
	Builder : { label : Str, generic : Str }

	## A field in Roc: a parameter's (its tag the default), or one of ours, as the spec gives it.
	Field : [
		Param({ field : Str, attr : Str, value : Resolve.ParamValue, default : Str }),
		Ours({ field : Str, roc : Str, default : Str, attrs : Str }),
	]

	## A parameter's type in Roc and on the host: one of the spec's values, or whole points.
	ParamValue : [Value(Resolve.Union), Points(Resolve.Points)]

	## A `CGFloat?` held as a union, sent as the attribute `attr` (an `AttrName` tag): `nil_tag` is
	## `nil`, sending no attribute; `tag` holds whole points, sent bare.
	Points : { roc : Str, host : Str, nil_tag : Str, tag : Str, attr : Str }

	## A field on the host: a parameter's (read from its attribute `attr` as its value says), or
	## one of ours.
	HostField : [
		FromParam({ field : Str, attr : Str, value : Resolve.ParamValue, doc : Str }),
		OursHost({ field : Str, swift : Str, parse : Str, doc : Str }),
	]

	## An argument of SwiftUI's call: a parameter's label and the field holding it.
	Argument : { label : Str, field : Str, value : Resolve.ParamValue }

	## Each element entry resolved, in order, against the values resolved; the first the graph
	## refuses ends it.
	elements : List(Graph.Symbol), List(Resolve.Union), List(Spec.Element) -> Try(List(Resolve.Element), [Refused(Str)])
	elements = |symbols, unions, entries| {
		var $resolved = []
		for entry in entries {
			$resolved = $resolved.append(element(symbols, unions, entry)?)
		}
		points_distinct(unions, $resolved)?
		Ok($resolved)
	}

	## Each points union the elements use, once.
	points : List(Resolve.Element) -> List(Resolve.Points)
	points = |resolved| {
		var $all = []
		for e in resolved {
			for f in e.fields {
				match f {
					Param({ value: Points(p), .. }) if !$all.contains(p) => {
						$all = $all.append(p)
					}
					_ => {}
				}
			}
		}
		$all
	}

	## Every path the spec looks up, whether or not the graph has it: each value's owner and
	## each member under it, each modifier and the initializer of each `Fields`, and each
	## element's initializer. The snapshot keeps the symbols at these paths and no others.
	paths : Spec.Spec -> List(List(Str))
	paths = |spec| {
		of_values = spec.values.join_map(|entry| [entry.swift].concat(entry.members.map(|name| entry.swift.append(name))))
		of_modifiers = spec.modifiers.join_map(
			|entry|
				[entry.swift].concat(
					entry.overloads.join_map(
						|o|
							match o.shape {
								Fields({ from, .. }) => [from]
								NilOnly | Fraction(_) | WholeRange(_) => []
							},
					),
				),
		)
		of_values.concat(of_modifiers).concat(spec.elements.join_map(|entry| [entry.swift.path].concat(entry.also.map(|i| i.path))))
	}
}

## The iOS version nothing generated may come after.
floor : { major : U32, minor : U32 }
floor = { major: 18, minor: 0 }

value : List(Graph.Symbol), Spec.Value -> Try(Resolve.Union, [Refused(Str)])
value = |symbols, entry| {
	swift = Str.join_with(entry.swift, ".")
	owner = match Graph.at(symbols, entry.swift) {
		[one] => one
		[] => return Err(Refused("SwiftUI has no ${swift}"))
		_ => return Err(Refused("${swift} names more than one symbol"))
	}
	match owner.kind {
		Struct | Enum => {}
		_ => return Err(Refused("${swift} is not a struct or an enum"))
	}
	usable(swift, owner)?
	if entry.doc.is_empty() {
		return Err(Refused("${swift} has no doc"))
	}
	if entry.members.is_empty() {
		return Err(Refused("${swift} names no members"))
	}
	children = Graph.members(symbols, entry.swift)
	var $tags = []
	var $seen = []
	for name in entry.members {
		if $seen.contains(name) {
			return Err(Refused("${swift} names ${name} twice"))
		}
		$seen = $seen.append(name)
		member = match children.keep_if(|c| c.title == name and is_member(c, swift)) {
			[one] => one
			[] => return Err(Refused("${swift} has no member ${name}"))
			_ => return Err(Refused("${swift}.${name} names more than one member"))
		}
		usable("${swift}.${name}", member)?
		spelling = if (member.declaration.contains("`${name}`")) Backticked else Bare
		$tags = $tags.append({ tag: Case.tag(name), word: Case.word(name), swift: name, spelling })
	}
	match entry.absent {
		NotApplied({ tag }) if $tags.any(|t| t.tag == tag) => return Err(Refused("${swift} has a member ${tag}, its not-set tag"))
		_ => {}
	}
	Ok({ roc: entry.roc, host: entry.host, swift, doc: entry.doc, tags: $tags, absent: entry.absent })
}

## An enum's case, or a struct's static property of its own type (`static let semibold:
## Font.Weight`, `static var automatic: ContentMarginPlacement { get }`).
is_member : Graph.Symbol, Str -> Bool
is_member = |symbol, owner|
	match symbol.kind {
		EnumCase => Bool.True
		StaticProperty => symbol.declaration.drop_suffix(" { get }").ends_with(": ${owner}")
		_ => Bool.False
	}

## Refused when deprecated, unavailable, or introduced after the floor.
usable : Str, Graph.Symbol -> Try({}, [Refused(Str)])
usable = |name, symbol|
	match (symbol.standing, symbol.introduced) {
		(Deprecated, _) => Err(Refused("${name} is deprecated"))
		(Unavailable, _) => Err(Refused("${name} is unavailable"))
		(Current, Since(v)) if v.major > floor.major or (v.major == floor.major and v.minor > floor.minor) =>
			Err(Refused("${name} is iOS ${version(v)}, after the floor, iOS ${version(floor)}"))
		(Current, _) => Ok({})
	}

version : { major : U32, minor : U32 } -> Str
version = |v| "${v.major.to_str()}.${v.minor.to_str()}"

modifier : List(Graph.Symbol), Spec.Modifier -> Try(Resolve.Modifier, [Refused(Str)])
modifier = |symbols, entry| {
	swift = Str.join_with(entry.swift, ".")
	if entry.doc.is_empty() {
		return Err(Refused("${swift} has no doc"))
	}
	# The overloads the host may call: current, by the floor, of one parameter; the method's
	# name is theirs (`lineLimit` for `lineLimit(_:)`).
	var $callable = []
	for s in Graph.at(symbols, entry.swift) {
		match (usable(swift, s), s.kind) {
			(Ok(_), Method([param])) => {
				$callable = $callable.append((s.name, param))
			}
			_ => {}
		}
	}
	method = match $callable {
		[(name, _), ..] => name
		[] => return Err(Refused("SwiftUI has no ${swift} the host may call"))
	}
	callable = $callable.map(|(_, param)| param)
	tags_distinct(swift, entry)?
	var $chosen = []
	for o in entry.overloads {
		param = match callable.keep_if(|p| spelled(p.type) == o.takes) {
			[one, ..] => one
			[] => return Err(Refused("${swift} has no overload taking ${o.takes}; it takes ${Str.join_with(callable.map(|p| spelled(p.type)), ", ")}"))
		}
		$chosen = $chosen.append((o, param, shape(symbols, "${swift} taking ${o.takes}", o, param.type)?))
	}
	sending = match entry.absent {
		AlwaysSent =>
			match $chosen {
				[(_, _, Fields(fields))] if fields.roc == entry.roc and fields.host == entry.host => Always(fields)
				_ => return Err(Refused("${swift} is always sent, so it takes one Fields overload, named ${entry.roc} and ${entry.host}"))
			}
		NotApplied({ tag }) => {
			var $nils = []
			var $payloads = []
			for (o, p, sh) in $chosen {
				match sh {
					Nil(inner) => {
						$nils = $nils.append((o.tag, inner))
					}
					Fields(_) => return Err(Refused("${swift}: Fields is only for a modifier always sent"))
					Fraction(names) => {
						$payloads = $payloads.append(({ tag: o.tag, shape: Fraction(names) }, p.name))
					}
					WholeRange(names) => {
						$payloads = $payloads.append(({ tag: o.tag, shape: WholeRange(names) }, p.name))
					}
				}
			}
			on_nil = match $nils {
				[] => NotApplied
				[(nil_tag, inner)] if nil_tag == tag => NilOverload(inner)
				_ => return Err(Refused("${swift}: its one NilOnly overload is its not-set tag, ${tag}"))
			}
			# SwiftUI's name for the parameter, from the first overload with a payload.
			param = match $payloads {
				[(_, name), ..] => name
				[] => return Err(Refused("${swift} has no overload but its not-set one"))
			}
			WhenSet({ roc: entry.roc, host: entry.host, default: tag, on_nil, param, payloads: $payloads.map(|(payload, _)| payload) })
		}
	}
	Ok({ swift, method, attr: entry.attr, doc: entry.doc, sending })
}

## Refused when two overloads share a tag or a type, or when one that is not `NilOnly` has the
## not-set tag (each would emit a union with one tag twice).
tags_distinct : Str, Spec.Modifier -> Try({}, [Refused(Str)])
tags_distinct = |swift, entry| {
	var $tags = []
	var $takes = []
	for o in entry.overloads {
		if $tags.contains(o.tag) {
			return Err(Refused("${swift} names the tag ${o.tag} twice"))
		}
		if $takes.contains(o.takes) {
			return Err(Refused("${swift} names the overload taking ${o.takes} twice"))
		}
		match (entry.absent, o.shape) {
			(_, NilOnly) | (AlwaysSent, _) => {}
			(NotApplied({ tag }), _) if o.tag == tag => return Err(Refused("${swift} has an overload ${tag}, its not-set tag"))
			(NotApplied(_), _) => {}
		}
		$tags = $tags.append(o.tag)
		$takes = $takes.append(o.takes)
	}
	Ok({})
}

## An overload's shape checked against the type its parameter takes.
shape : List(Graph.Symbol), Str, Spec.Overload, Graph.Type -> Try([Nil(Str), Fields(Resolve.Fields), Fraction({ roc : Str, host : Str }), WholeRange({ roc : Str })], [Refused(Str)])
shape = |symbols, name, o, type|
	match (o.shape, type) {
		(NilOnly, Optional(inner)) => Ok(Nil(inner))
		(NilOnly, _) => Err(Refused("${name}: NilOnly needs an optional"))
		(Fraction(names), Plain("Double")) => Ok(Fraction(names))
		(Fraction(_), _) => Err(Refused("${name}: Fraction needs Double"))
		(WholeRange(names), Plain("ClosedRange<Int>")) => Ok(WholeRange(names))
		(WholeRange(_), _) => Err(Refused("${name}: WholeRange needs ClosedRange<Int>"))
		(Fields({ roc, host, from }), _) => {
			owner = Str.join_with(from.drop_last(1), ".")
			if type != Plain(owner) {
				return Err(Refused("${name}: Fields needs ${owner}"))
			}
			init_name = Str.join_with(from, ".")
			params = match Graph.at(symbols, from) {
				[one] =>
					match (usable(init_name, one)?, one.kind) {
						(_, Init(ps)) => ps
						_ => return Err(Refused("${init_name} is not an initializer"))
					}
				[] => return Err(Refused("SwiftUI has no ${init_name}"))
				_ => return Err(Refused("${init_name} names more than one symbol"))
			}
			var $fields = []
			for p in params {
				match (p.label, p.type) {
					(Labelled(label), Plain("CGFloat")) => {
						$fields = $fields.append(label)
					}
					_ => return Err(Refused("${init_name}: each parameter is a labelled CGFloat"))
				}
			}
			Ok(Fields({ roc, host, swift: owner, fields: $fields }))
		}
	}

element : List(Graph.Symbol), List(Resolve.Union), Spec.Element -> Try(Resolve.Element, [Refused(Str)])
element = |symbols, unions, entry| {
	main = chosen(symbols, entry.swift)?
	init_name = main.name
	if entry.doc.is_empty() or entry.builder_doc.is_empty() {
		return Err(Refused("${init_name} has no doc"))
	}
	if entry.call.is_empty() {
		return Err(Refused("${init_name} names no call"))
	}
	var $fields = []
	var $by_label = []
	for f in entry.fields {
		match f {
			Param({ label, field, attr, value: held, default }) => {
				param = match main.params.keep_if(|p| p.label == Labelled(label)) {
					[one] => one
					_ => return Err(Refused("${init_name} has no parameter labelled ${label}"))
				}
				resolved = param_value(init_name, unions, label, attr, param.type, held)?
				tag = default_tag(init_name, label, param.default, resolved, default)?
				$fields = $fields.append(Param({ field, attr, value: resolved, default: tag }))
				$by_label = $by_label.append({ label, field, value: resolved })
			}
			Ours(ours) => {
				$fields = $fields.append(Ours(ours))
			}
		}
	}
	fields = $fields
	by_label = $by_label
	var $host_fields = []
	for h in entry.host_fields {
		if host_doc(h).is_empty() {
			return Err(Refused("${init_name}'s host field ${host_name(h)} has no doc"))
		}
		match h {
			FromParam({ field, doc }) => {
				found = fields.keep_oks(
					|f|
						match f {
							Param(p) if p.field == field => Ok(p)
							_ => Err(NotThis)
						},
				)
				match found {
					[p] => {
						$host_fields = $host_fields.append(FromParam({ field, attr: p.attr, value: p.value, doc }))
					}
					_ => return Err(Refused("${init_name}'s host field ${field} is no Param field"))
				}
			}
			OursHost(ours) => {
				$host_fields = $host_fields.append(OursHost(ours))
			}
		}
	}
	fields_complete(init_name, entry)?
	body = match (entry.body, entry.events, entry.also) {
		(Children, [], []) => Holds(holds(main, entry.call, by_label)?)
		(Children, [_, ..], _) => return Err(Refused("${init_name}: a view with children sends no events yet"))
		(Children, [], [_, ..]) => return Err(Refused("${init_name}: a view with children has one initializer; only a titled view's host calls others"))
		(Title, [Sends(sends)], also) => Titled(titled(symbols, main, entry.call, by_label, sends, also)?)
		(Title, _, _) => return Err(Refused("${init_name}: a titled view sends one event"))
	}
	Ok({
		swift: main.swift,
		tag: entry.tag,
		builder: entry.builder,
		props: entry.props,
		doc: entry.doc,
		builder_doc: entry.builder_doc,
		fields,
		host_fields: $host_fields,
		body,
	})
}

## An initializer the spec chose: its mangled name (one per overload), its name in the graph
## (`Button.init(_:role:action:)`), SwiftUI's name for its call (`Button(_:role:action:)`), its
## view, and its parameters.
Chosen : { usr : Str, name : Str, swift : Str, view : Str, params : List(Graph.Param) }

## The initializer an `Init` names: the one at its path, or the one there whose first parameter
## takes `First`'s type; refused when the path names none, or several and `takes` does not pick
## one, or what it picks is not an initializer the floor has.
chosen : List(Graph.Symbol), Spec.Init -> Try(Chosen, [Refused(Str)])
chosen = |symbols, at_init| {
	name = Str.join_with(at_init.path, ".")
	at = Graph.at(symbols, at_init.path)
	picked = match (at_init.takes, at) {
		(_, []) => return Err(Refused("SwiftUI has no ${name}"))
		(Sole, [only]) => only
		(Sole, many) => return Err(Refused("${name} names ${many.len().to_str()} overloads; the spec takes one by its first parameter's type"))
		(First(type), _) =>
			match at.keep_if(|s| first_type(s) == Ok(type)) {
				[only] => only
				[] => return Err(Refused("${name} has no overload whose first parameter takes ${type}; theirs take ${Str.join_with(at.keep_oks(first_type), ", ")}"))
				many => return Err(Refused("${name} has ${many.len().to_str()} overloads whose first parameter takes ${type}"))
			}
	}
	match (usable(name, picked)?, picked.kind) {
		(_, Init(params)) => {
			view = Str.join_with(at_init.path.drop_last(1), ".")
			Ok({ usr: picked.usr, name, swift: "${view}${picked.title.drop_prefix("init")}", view, params })
		}
		_ => Err(Refused("${name} is not an initializer"))
	}
}

## An initializer's first parameter's type, as Swift spells it.
first_type : Graph.Symbol -> Try(Str, [NoFirst])
first_type = |symbol|
	match symbol.kind {
		Init([first, ..]) => Ok(spelled(first.type))
		_ => Err(NoFirst)
	}

## A view with children: the props' method `method` calling the initializer, each parameter a
## props field, a view builder (the children are its `content`), or left to SwiftUI's default.
holds : Chosen, Str, List(Resolve.Argument) -> Try(Resolve.Holds, [Refused(Str)])
holds = |main, method, by_label| {
	if !main.params.any(|p| p.label == Labelled("content") and builder_of(p).is_ok()) {
		return Err(Refused("${main.name} has no content closure for its children"))
	}
	var $params = []
	for p in main.params {
		match common(main.name, by_label, p)? {
			Field(a) => {
				$params = $params.append(Field(a))
			}
			Builder(b) => {
				$params = $params.append(Builder(b))
			}
			Left => {}
		}
	}
	Ok({ method, swift: main.swift, view: main.view, params: $params })
}

## A titled view's calls, a props method `method` each (overloaded): its chosen initializer,
## which takes the title, then each of `also`, each taking every props field and the closure
## `sends` names, of one type; refused when one initializer is named twice (each would be one more props method
## of the same signature).
titled : List(Graph.Symbol), Chosen, Str, List(Resolve.Argument), Resolve.Sends, List(Spec.Init) -> Try(Resolve.Titled, [Refused(Str)])
titled = |symbols, main, method, by_label, sends, also| {
	first = called(main, by_label, sends.label)?
	if !first.call.params.any(is_title) {
		return Err(Refused(not_a_title(main.name)))
	}
	var $also = []
	var $seen = [main.usr]
	for other_init in also {
		other = chosen(symbols, other_init)?
		if $seen.contains(other.usr) {
			return Err(Refused("${main.name} calls ${other.name} twice; each also names an initializer of its own"))
		}
		$seen = $seen.append(other.usr)
		next = called(other, by_label, sends.label)?
		if next.action != first.action {
			return Err(Refused("${other.name}'s ${sends.label} is ${next.action}, not ${first.action} as ${main.name}'s is"))
		}
		$also = $also.append(next.call)
	}
	Ok({ method, sends, calls: { main: first.call, also: $also } })
}

## An initializer of a titled view as its host calls it, and the type of its closure `label`:
## each parameter the closure, the title (unlabelled, `S: StringProtocol`), a props field, a view
## builder, or left to SwiftUI's default. Refused when it lacks the closure or a props field's
## parameter, takes words that are not `S: StringProtocol`, or takes two titles (the element
## holds one text child).
called : Chosen, List(Resolve.Argument), Str -> Try({ call : Resolve.Call, action : Str }, [Refused(Str)])
called = |c, by_label, label| {
	action = match c.params.keep_if(|p| p.label == Labelled(label)) {
		[p] =>
			match p.type {
				Plain(type) if is_action(type) => type
				_ => return Err(Refused("${c.name}'s ${label} is ${spelled(p.type)}, not a closure of no arguments"))
			}
		_ => return Err(Refused("${c.name} has no parameter labelled ${label}"))
	}
	for a in by_label {
		if !c.params.any(|p| p.label == Labelled(a.label)) {
			return Err(Refused("${c.name} takes no ${a.label}, which the props hold"))
		}
	}
	var $params = []
	for p in c.params {
		match (p.label, p.type) {
			(Labelled(l), _) if l == label => {
				$params = $params.append(Action({ label, type: action }))
			}
			(Unlabelled, Generic(g)) if g.conforms == "StringProtocol" => {
				if $params.any(is_title) {
					return Err(Refused("${c.name} takes two titles; a titled view holds one text child"))
				}
				$params = $params.append(Title(p.name))
			}
			(Unlabelled, _) => return Err(Refused(not_a_title(c.name)))
			_ =>
				match common(c.name, by_label, p)? {
					Field(a) => {
						$params = $params.append(Field(a))
					}
					Builder(b) => {
						$params = $params.append(Builder(b))
					}
					Left => {}
				}
		}
	}
	Ok({ call: { swift: c.swift, view: c.view, params: $params }, action })
}

## A closure of no arguments returning `Void`, after any of the attributes `@MainActor` and
## `@Sendable`: `@MainActor () -> Void`, not `(Int) -> () -> Void`.
is_action : Str -> Bool
is_action = |type|
	match ["@MainActor ", "@Sendable "].keep_if(|attribute| type.starts_with(attribute)) {
		[attribute, ..] => is_action(type.drop_prefix(attribute))
		[] => type == "() -> Void"
	}

is_title : Resolve.CallParam -> Bool
is_title = |p|
	match p {
		Title(_) => Bool.True
		Field(_) | Action(_) | Builder(_) => Bool.False
	}

## Rule 11's refusal.
not_a_title : Str -> Str
not_a_title = |name| "${name} for a title takes S: StringProtocol; Roc's strings are not localization keys"

## A parameter as a props field (by its label, of the type the field holds), a view builder
## (`label: () -> Label`), or left to SwiftUI's default; refused when the spec leaves out one with
## no default, or when a props field's parameter takes another type.
common : Str, List(Resolve.Argument), Graph.Param -> Try([Field(Resolve.Argument), Builder(Resolve.Builder), Left], [Refused(Str)])
common = |name, by_label, p|
	match (p.label, by_label.keep_if(|a| Labelled(a.label) == p.label), builder_of(p)) {
		(_, [named], _) if p.type != type_of_value(named.value) => Err(Refused("${name}'s ${named.label} is ${spelled(p.type)}, not ${spelled(type_of_value(named.value))}"))
		(_, [named], _) => Ok(Field(named))
		(Labelled(label), _, Ok(generic)) => Ok(Builder({ label, generic }))
		(_, _, _) if p.default == Required => Err(Refused("${name}'s ${p.name} has no default in SwiftUI, so the spec names it"))
		(_, _, _) => Ok(Left)
	}

## A view builder's view: `() -> Label` is `Label`.
builder_of : Graph.Param -> Try(Str, [NotABuilder])
builder_of = |p|
	match p.type {
		Plain(text) =>
			match text.split_first("() -> ") {
				Ok({ before, after }) if before.is_empty() and after != "Void" and is_name(after) => Ok(after)
				_ => Err(NotABuilder)
			}
		Optional(_) | Generic(_) => Err(NotABuilder)
	}

## A Swift name: letters and digits, at least one.
is_name : Str -> Bool
is_name = |text| !text.is_empty() and text.to_utf8().all(|b| (b >= 'A' and b <= 'Z') or (b >= 'a' and b <= 'z') or (b >= '0' and b <= '9'))

## Refused when an element's fields are named twice or are not all on the host: a field (a
## `Param`'s or one of ours) twice, a parameter twice or as an event too, a host field twice, or
## a `Param` field the host does not read (Roc would send an attribute the host stops on).
fields_complete : Str, Spec.Element -> Try({}, [Refused(Str)])
fields_complete = |init_name, entry| {
	var $names = []
	var $labels = []
	for f in entry.fields {
		name = match f {
			Param({ field, label, .. }) => {
				if $labels.contains(label) {
					return Err(Refused("${init_name} names the parameter ${label} twice"))
				}
				$labels = $labels.append(label)
				field
			}
			Ours({ field, .. }) => field
		}
		if $names.contains(name) {
			return Err(Refused("${init_name} names the field ${name} twice"))
		}
		$names = $names.append(name)
	}
	for e in entry.events {
		match e {
			Sends({ label, .. }) if $labels.contains(label) => return Err(Refused("${init_name}'s ${label} is both a field and an event"))
			Sends(_) => {}
		}
	}
	var $host_names = []
	for h in entry.host_fields {
		name = host_name(h)
		if $host_names.contains(name) {
			return Err(Refused("${init_name} names the host field ${name} twice"))
		}
		$host_names = $host_names.append(name)
	}
	read = entry.host_fields.keep_oks(
		|h|
			match h {
				FromParam({ field, .. }) => Ok(field)
				OursHost(_) => Err(NotAParam)
			},
	)
	for f in entry.fields {
		match f {
			Param({ field, .. }) if !read.contains(field) => return Err(Refused("${init_name}'s field ${field} has no FromParam host field"))
			_ => {}
		}
	}
	Ok({})
}

host_name : Spec.HostField -> Str
host_name = |h|
	match h {
		FromParam({ field, .. }) | OursHost({ field, .. }) => field
	}

host_doc : Spec.HostField -> Str
host_doc = |h|
	match h {
		FromParam({ doc, .. }) | OursHost({ doc, .. }) => doc
	}

## A parameter's type checked against the rule the spec holds it by.
param_value : Str, List(Resolve.Union), Str, Str, Graph.Type, Spec.ParamAs -> Try(Resolve.ParamValue, [Refused(Str)])
param_value = |init_name, unions, label, attr, type, held|
	match held {
		ValueOf(name) => {
			u = match unions.keep_if(|one| one.roc == name) {
				[one] => one
				_ => return Err(Refused("${init_name}'s ${label} is a ${name}, which the spec has no value of"))
			}
			wanted = type_of_value(Value(u))
			if type == wanted {
				Ok(Value(u))
			} else {
				Err(Refused("${init_name}'s ${label} is ${spelled(type)}, not ${spelled(wanted)}"))
			}
		}
		OptionalPoints({ roc, host, nil_tag, tag }) =>
			if type != Optional("CGFloat") {
				Err(Refused("${init_name}'s ${label} is ${spelled(type)}, not CGFloat?"))
			} else if nil_tag == tag {
				Err(Refused("${init_name}'s ${label}: its not-set tag and its points' are both ${tag}"))
			} else {
				Ok(Points({ roc, host, nil_tag, tag, attr }))
			}
	}

## The type SwiftUI's parameter takes for a field held as `value`: its value's type (optional
## when it may be not set), or `CGFloat?`.
type_of_value : Resolve.ParamValue -> Graph.Type
type_of_value = |held|
	match held {
		Value({ swift, absent: AlwaysSent, .. }) => Plain(swift)
		Value({ swift, absent: NotApplied(_), .. }) => Optional(swift)
		Points(_) => Optional("CGFloat")
	}

## A field's default as its union's tag: ours as written, or SwiftUI's, the member its default
## names (`.center` is `Center`; `nil` is the not-set tag).
default_tag : Str, Str, [Required, DefaultsTo(Str)], Resolve.ParamValue, Spec.Default -> Try(Str, [Refused(Str)])
default_tag = |init_name, label, swiftui, held, default|
	match (default, swiftui) {
		(Ours(text), _) => Ok(text)
		(SwiftUIs, Required) => Err(Refused("${init_name}'s ${label} has no default in SwiftUI"))
		(SwiftUIs, DefaultsTo(text)) =>
			match (held, text) {
				(Points(p), "nil") => Ok(p.nil_tag)
				(Value({ absent: NotApplied({ tag }), .. }), "nil") => Ok(tag)
				(Value(u), _) =>
					match u.tags.keep_if(|t| ".${t.swift}" == text) {
						[t] => Ok(t.tag)
						_ => Err(Refused("${init_name}'s ${label} defaults to ${text}, which ${u.roc} does not draw"))
					}
				(Points(_), _) => Err(Refused("${init_name}'s ${label} defaults to ${text}, not nil"))
			}
	}

## Refused when a points union's name is a value's, or names two different unions.
points_distinct : List(Resolve.Union), List(Resolve.Element) -> Try({}, [Refused(Str)])
points_distinct = |unions, resolved| {
	all = Resolve.points(resolved)
	for p in all {
		if unions.any(|u| u.roc == p.roc) or all.keep_if(|q| q.roc == p.roc).len() > 1 {
			return Err(Refused("${p.roc} names two types"))
		}
	}
	Ok({})
}

## A parameter's type as Swift spells it: `Int?`.
spelled : Graph.Type -> Str
spelled = |type|
	match type {
		Plain(text) => text
		Optional(text) => "${text}?"
		Generic({ name, conforms }) => "${name}: ${conforms}"
	}
