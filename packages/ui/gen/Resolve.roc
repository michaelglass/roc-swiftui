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

		## Its members, in the union's order, after `Default` when it may be left not set.
		tags : List(Resolve.Tag),

		## Whether it may be left not set.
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

		## The type it is a method of, the path's first part: `View`, or `Text`.
		owner : Str,

		## Its method's name: `lineLimit`.
		method : Str,

		## The attribute it is sent as.
		attr : Str,

		## One line of doc, ours.
		doc : Str,

		## Sent always, as a struct of whole points (rule 1); only when set, as a union; or only
		## when an app sends it, as whole points at least some (rule 15).
		sending : [Always(Resolve.Fields), WhenSet(Resolve.WhenSet), WhenSent(Resolve.WholePoints)],
	}

	## Whole points, at least `least` (SwiftUI's `CGFloat`), sent only when an app sends them and
	## otherwise not applied: `roc` in Roc, `host` on the host; `param`, SwiftUI's name for the
	## parameter.
	WholePoints : { roc : Str, host : Str, least : U32, param : Str }

	## A struct of whole points (SwiftUI's `swift`, made by an initializer whose parameters are
	## the fields, each a `CGFloat`): `Edges` in Roc, `Insets` on the host.
	Fields : { roc : Str, host : Str, swift : Str, fields : List(Str) }

	## A modifier sent only when set: its union (`roc`, `host`), whose first tag, `Default`, is
	## not set and sends no attribute; what the host does then (`NilOverload`: calls SwiftUI's
	## overload taking an optional of this type with `nil`; `NotApplied`: applies nothing); the
	## name of its parameter in SwiftUI; and its other tags, in order.
	WhenSet : {
		roc : Str,
		host : Str,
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

		## Its tag in the view.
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

		## The `String` parameters its builder is given, in order (rule 16).
		arguments : List(Resolve.Given),

		## The props' method calling SwiftUI's view, overloaded where a titled view calls several
		## initializers.
		method : Str,

		## Its chosen initializer as the host calls it.
		main : Resolve.Call,

		## What it shows: children (`main`'s `content` builder), a title (`main`'s `Title`) and the
		## other initializers its host calls too, or neither.
		shows : [Holds, Titled({ also : List(Resolve.Call) }), Bare],

		## What it tells Roc: nothing, a message from its closure, or a binding's value and its change.
		tells : Resolve.Tells,
	}

	## What an element tells Roc, resolved against its chosen initializer: nothing, a message
	## from its closure, or a binding's value and its change.
	Tells : [Silent, Sends(Resolve.Sends), Binds(Resolve.Binds)]

	## A binding (rule 14): its label (the wire word is `Case.word(label)`, the AttrName tag
	## `Case.tag(label)`) and its value's type.
	Binds : { label : Str, value : Spec.Bound }

	## The closure an element sends Roc a message from: its label (the event is the label's
	## word), its type in SwiftUI, and the label of the route in the host's element case.
	Sends : { label : Str, type : Str, route : Str }

	## A SwiftUI initializer a props method calls: its name, its view, and its parameters in
	## order (one it leaves out keeps SwiftUI's default).
	Call : { swift : Str, view : Str, params : List(Resolve.CallParam) }

	## A parameter of a call: a props field; the title (its internal name), a `String`; the
	## closure the event sends, of its type in SwiftUI; a view builder; the binding; a parameter
	## our fields fill, by its Swift expression (rule 13); or a `String` the builder is given, read
	## from the props (rule 16).
	CallParam : [Field(Resolve.Argument), Title(Str), Action({ label : Str, type : Str }), Builder(Resolve.Builder), Bound(Resolve.Binds), Fed({ label : [Unlabelled, Labelled(Str)], swift : Str }), Given({ label : Str })]

	## A `String` parameter with no default the builder is given (rule 16): its label, which the
	## host's props hold it under, and the attribute it is sent as (an `AttrName` tag).
	Given : { label : Str, attr : Str }

	## A closure building a view, `label: () -> Label`: its label, and the view's generic name.
	Builder : { label : Str, generic : Str }

	## A field in Roc: a parameter's (its tag the default), or one of ours, as the spec gives it.
	Field : [
		Param({ field : Str, attr : Str, value : Resolve.ParamValue, default : Str }),
		Ours({ field : Str, roc : Str, default : Str, attrs : Str }),
	]

	## A parameter's type in Roc and on the host: one of the spec's values, or whole points.
	ParamValue : [Value(Resolve.Union), Points(Resolve.Points)]

	## A `CGFloat?` held as a union, sent as the attribute `attr` (an `AttrName` tag): `Default` is
	## `nil`, sending no attribute; `tag` holds whole points, sent bare.
	Points : { roc : Str, host : Str, tag : Str, attr : Str }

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

	## Refused when two generated things would share a name: in Roc, each union's, modifier's,
	## payload's (`Percent`, `LineBounds`), points union's and props' type name, and each builder
	## (a titled element's `_inert` one too); on the host, each enum's, struct's and props' name,
	## and each `Attributes` reader a modifier, payload or points union adds (`percent`,
	## `lineLimit`, `spacing`); on the wire, each element's tag and each modifier's attribute. A
	## points union two elements hold alike is one name.
	names_distinct : List(Resolve.Union), List(Resolve.Modifier), List(Resolve.Element) -> Try({}, [Refused(Str)])
	names_distinct = |unions, resolved_modifiers, resolved_elements| {
		roc_names =
			unions.map(|u| own(u.roc, "value of ${u.swift}"))
				.concat(resolved_modifiers.join_map(roc_made))
				.concat(resolved_elements.join_map(|e| held_points(e).map(|(p, maker)| { name: p.roc, maker, made: Points(p) })))
				.concat(resolved_elements.join_map(builders))
		host_names =
			unions.map(|u| own(u.host, "value of ${u.swift}"))
				.concat(resolved_modifiers.join_map(host_made))
				.concat(
					resolved_elements.join_map(
						|e|
							held_points(e).join_map(
								|(p, maker)| [
									{ name: p.host, maker, made: Points(p) },
									{ name: Case.swift_case(p.host), maker: "reader of ${maker}", made: Points(p) },
								],
							),
					),
				)
				.concat(resolved_elements.map(|e| own(e.props, "props of ${e.swift}")))
				.concat(resolved_elements.join_map(bound_view))
		wire_words =
			resolved_elements.map(|e| own(e.tag, "element of ${e.swift}"))
				.concat(resolved_modifiers.map(|m| own(m.attr, "modifier of ${m.swift}")))
		once(roc_names)?
		once(host_names)?
		once(wire_words)
	}

	## A binding element's view on the host: its props' name less `Props`, then `Bound`.
	bound_name : Resolve.Element -> Str
	bound_name = |e| "${e.props.drop_suffix("Props")}Bound"

	## Every path the spec looks up, whether or not the graph has it: each value's owner and
	## each member under it, each modifier and the initializer of each `Always`, and each
	## element's initializer. The snapshot keeps the symbols at these paths and no others.
	paths : Spec.Vocabulary -> List(List(Str))
	paths = |spec| {
		of_values = spec.values.join_map(|entry| [entry.swift].concat(entry.members.map(|name| entry.swift.append(name))))
		of_modifiers = spec.modifiers.join_map(
			|entry|
				match entry.sending {
					Always({ from, .. }) => [entry.swift, from]
					WhenSent(_) | WhenSet(_) => [entry.swift]
				},
		)
		of_values.concat(of_modifiers).concat(spec.elements.join_map(|entry| [entry.swift.path].concat(also_paths(entry.shows))))
	}
}

## The paths of a titled element's other initializers.
also_paths : Spec.Shows -> List(List(Str))
also_paths = |shows|
	match shows {
		Titled({ also }) => also.map(|i| i.path)
		Holds | Bare => []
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
		DefaultSendsNothing if $tags.any(|t| t.tag == Spec.not_set) => return Err(Refused("${swift} has a member ${Spec.not_set}, its not-set tag"))
		DefaultSendsNothing | AlwaysSent => {}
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
	# The type it is a method of: the path's first part.
	owner = match entry.swift {
		[first, ..] => first
		[] => return Err(Refused("a modifier has no path"))
	}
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
				$callable = $callable.append((s.name, param, s.declaration))
			}
			_ => {}
		}
	}
	method = match $callable {
		[(name, _, _), ..] => name
		[] => return Err(Refused("SwiftUI has no ${swift} the host may call"))
	}
	callable = $callable.map(|(_, param, _)| param)
	sending = match entry.sending {
		Always(a) => {
			param = taking(swift, callable, a.takes)?
			Always(fields(symbols, "${swift} taking ${a.takes}", { roc: a.roc, host: a.host, from: a.from }, param.type)?)
		}
		WhenSent(w) => {
			param = taking(swift, callable, w.takes)?
			name = "${swift} taking ${w.takes}"
			if param.type != Plain("CGFloat") {
				return Err(Refused("${name}: WhenSent needs CGFloat"))
			}
			# The host applies it as a method of the owner returning the owner, as `Text.kerning(_:)`
			# returns `Text`; a `View` modifier returns `some View`, which that method cannot.
			returns = match $callable.keep_if(|(_, p, _)| spelled(p.type) == w.takes) {
				[(_, _, declaration), ..] => declaration.ends_with("-> ${owner}")
				[] => Bool.False
			}
			if !returns {
				return Err(Refused("${name}: WhenSent needs a method returning ${owner}"))
			}
			WhenSent({ roc: w.roc, host: w.host, least: w.least, param: param.name })
		}
		WhenSet(w) => {
			tags_distinct(swift, w)?
			on_nil = match w.on_default {
				NotApplied => NotApplied
				NilOverload({ takes }) =>
					match taking(swift, callable, takes)?.type {
						Optional(inner) => NilOverload(inner)
						Plain(_) | Generic(_) => return Err(Refused("${swift} taking ${takes}: NilOverload needs an optional"))
					}
			}
			var $payloads = []
			for o in w.overloads {
				param = taking(swift, callable, o.takes)?
				payload_shape(swift, o, param.type)?
				$payloads = $payloads.append(({ tag: o.tag, shape: o.shape }, param.name))
			}
			# SwiftUI's name for the parameter, from the first overload with a payload.
			param = match $payloads {
				[(_, name), ..] => name
				[] => return Err(Refused("${swift} has no overload but its not-set one"))
			}
			WhenSet({ roc: w.roc, host: w.host, on_nil, param, payloads: $payloads.map(|(payload, _)| payload) })
		}
	}
	Ok({ swift, owner, method, attr: entry.attr, doc: entry.doc, sending })
}

## The parameter of the overload taking `takes`, as Swift spells it.
taking : Str, List(Graph.Param), Str -> Try(Graph.Param, [Refused(Str)])
taking = |swift, callable, takes|
	match callable.keep_if(|p| spelled(p.type) == takes) {
		[one, ..] => Ok(one)
		[] => Err(Refused("${swift} has no overload taking ${takes}; it takes ${Str.join_with(callable.map(|p| spelled(p.type)), ", ")}"))
	}

## Refused when two overloads share a tag or a type (`on_default`'s among them), or when one
## with a payload is tagged `Default` (each would emit a union with one tag twice).
tags_distinct : Str, Spec.WhenSet -> Try({}, [Refused(Str)])
tags_distinct = |swift, w| {
	var $tags = []
	var $takes = match w.on_default {
		NilOverload({ takes }) => [takes]
		NotApplied => []
	}
	for o in w.overloads {
		if o.tag == Spec.not_set {
			return Err(Refused("${swift} has an overload ${Spec.not_set}, its not-set tag"))
		}
		if $tags.contains(o.tag) {
			return Err(Refused("${swift} names the tag ${o.tag} twice"))
		}
		if $takes.contains(o.takes) {
			return Err(Refused("${swift} names the overload taking ${o.takes} twice"))
		}
		$tags = $tags.append(o.tag)
		$takes = $takes.append(o.takes)
	}
	Ok({})
}

## A payload overload's shape checked against the type its parameter takes.
payload_shape : Str, Spec.Overload, Graph.Type -> Try({}, [Refused(Str)])
payload_shape = |swift, o, type| {
	name = "${swift} taking ${o.takes}"
	match (o.shape, type) {
		(Fraction(_), Plain("Double")) => Ok({})
		(Fraction(_), _) => Err(Refused("${name}: Fraction needs Double"))
		(WholeRange(_), Plain("ClosedRange<Int>")) => Ok({})
		(WholeRange(_), _) => Err(Refused("${name}: WholeRange needs ClosedRange<Int>"))
	}
}

## An always-sent modifier's struct, checked against the type its parameter takes: made by the
## initializer at `from`, whose parameters are each a labelled `CGFloat`.
fields : List(Graph.Symbol), Str, { roc : Str, host : Str, from : List(Str) }, Graph.Type -> Try(Resolve.Fields, [Refused(Str)])
fields = |symbols, name, a, type| {
	owner = Str.join_with(a.from.drop_last(1), ".")
	if type != Plain(owner) {
		return Err(Refused("${name}: Always needs ${owner}"))
	}
	init_name = Str.join_with(a.from, ".")
	params = match Graph.at(symbols, a.from) {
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
	Ok({ roc: a.roc, host: a.host, swift: owner, fields: $fields })
}

element : List(Graph.Symbol), List(Resolve.Union), Spec.Element -> Try(Resolve.Element, [Refused(Str)])
element = |symbols, unions, entry| {
	main = chosen(symbols, entry.swift)?
	init_name = main.name
	if entry.doc.is_empty() or entry.builder_doc.is_empty() {
		return Err(Refused("${init_name} has no doc"))
	}
	if entry.method.is_empty() {
		return Err(Refused("${init_name} names no method"))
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
	resolved_fields = $fields
	by_label = $by_label
	var $host_fields = []
	for h in entry.host_fields {
		if host_doc(h).is_empty() {
			return Err(Refused("${init_name}'s host field ${host_name(h)} has no doc"))
		}
		match h {
			FromParam({ field, doc }) => {
				found = resolved_fields.keep_oks(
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
	for a in entry.arguments {
		match main.params.keep_if(|p| p.label == Labelled(a.label)) {
			[p] if p.type != Plain("String") => return Err(Refused("${init_name}'s ${a.label} is ${spelled(p.type)}, not String"))
			[p] if p.default != Required => return Err(Refused("${init_name}'s ${a.label} has a default in SwiftUI, so it is a props field, not an argument"))
			[_] => {}
			_ => return Err(Refused("${init_name} has no parameter labelled ${a.label}"))
		}
	}
	given = entry.arguments.map(|a| a.label)
	match entry.shows {
		Holds if !main.params.any(|p| p.label == Labelled("content") and builder_of(p).is_ok()) =>
			return Err(Refused("${init_name} has no content closure for its children"))
		Holds | Titled(_) | Bare => {}
	}
	told = resolve_tells(main, entry.tells)?
	(first, shows) =
		match entry.shows {
			Holds =>
				match told {
					Binds(_) => return Err(Refused("${init_name}: a view with children binds nothing yet; no element needs one"))
					Silent | Sends(_) => (call_params(main, by_label, entry.fed, given, InHolds, told, main.name)?, Holds)
				}
			Titled({ also }) => {
				call = call_params(main, by_label, entry.fed, given, TitledMain, told, main.name)?
				if !call.params.any(is_title) {
					return Err(Refused(not_a_title(init_name)))
				}
				(call, Titled({ also: titled_also(symbols, main, by_label, entry.fed, given, told, also)? }))
			}
			Bare => (call_params(main, by_label, entry.fed, given, InBare, told, main.name)?, Bare)
		}
	Ok({
		swift: main.swift,
		tag: entry.tag,
		builder: entry.builder,
		props: entry.props,
		doc: entry.doc,
		builder_doc: entry.builder_doc,
		fields: resolved_fields,
		host_fields: $host_fields,
		arguments: entry.arguments,
		method: entry.method,
		main: first,
		shows,
		tells: told,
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

## A titled view's other initializers, each as its host calls it: each taking every props field
## and the closure `told` resolved on `main`, of the same type; refused when one initializer is
## named twice (each would be one more props method of the same signature).
titled_also : List(Graph.Symbol), Chosen, List(Resolve.Argument), List(Spec.Fed), List(Str), Resolve.Tells, List(Spec.Init) -> Try(List(Resolve.Call), [Refused(Str)])
titled_also = |symbols, main, by_label, fed, given, told, also| {
	var $also = []
	var $seen = [main.usr]
	for other_init in also {
		other = chosen(symbols, other_init)?
		if $seen.contains(other.usr) {
			return Err(Refused("${main.name} calls ${other.name} twice; each also names an initializer of its own"))
		}
		$seen = $seen.append(other.usr)
		$also = $also.append(call_params(other, by_label, fed, given, TitledAlso, told, main.name)?)
	}
	Ok($also)
}

## What an element tells, resolved against its chosen initializer: `Sends`'s label must name a
## closure of no arguments there, whose type it keeps.
resolve_tells : Chosen, Spec.Tells -> Try(Resolve.Tells, [Refused(Str)])
resolve_tells = |c, tells|
	match tells {
		Silent => Ok(Silent)
		Sends({ label, route }) =>
			match c.params.keep_if(|p| p.label == Labelled(label)) {
				[p] =>
					match p.type {
						Plain(type) if is_action(type) => Ok(Sends({ label, type, route }))
						_ => Err(Refused("${c.name}'s ${label} is ${spelled(p.type)}, not a closure of no arguments"))
					}
				_ => Err(Refused("${c.name} has no parameter labelled ${label}"))
			}
		Binds(b) => binding_param(c, b).map_ok(|_| Binds(b))
	}

## Refused unless the initializer has one parameter labelled `b.label`, a `Binding<T>` of `b`'s
## value's type.
binding_param : Chosen, Resolve.Binds -> Try({}, [Refused(Str)])
binding_param = |c, b|
	match c.params.keep_if(|p| p.label == Labelled(b.label)) {
		[p] if p.type == Plain(binding_of(b.value)) => Ok({})
		[p] => Err(Refused("${c.name}'s ${b.label} is ${spelled(p.type)}, not ${binding_of(b.value)}"))
		_ => Err(Refused("${c.name} has no parameter labelled ${b.label}"))
	}

## A bound value's type in SwiftUI.
binding_of : Spec.Bound -> Str
binding_of = |bound|
	match bound {
		Text => "Binding<String>"
		Flag => "Binding<Bool>"
	}

## Where an initializer's call stands: a view with children's (`InHolds`), a titled view's
## chosen initializer (`TitledMain`, whose title is its one child, so it takes no view builder)
## or one of its others (`TitledAlso`, which may build its label instead), or a bare view's
## (`InBare`).
Place : [InHolds, TitledMain, TitledAlso, InBare]

## Each parameter of an initializer as its host call passes it: the closure `told` names is its
## `Action`, of the type `told` holds (resolved on `against`), and the binding it names its
## `Bound`; an unlabelled `S: StringProtocol` is a titled view's `Title`; a props field is its
## `Field`; a parameter our fields fill is `Fed`; a `String` the builder is given (`given`,
## rule 16) is `Given`; a view builder is a `Builder`; any other is left to SwiftUI's default.
## Refused when it lacks `told`'s closure or takes it of another type, takes no `String` the
## builder is given, the props hold a field it takes no parameter for, a titled view's takes two
## titles or words that are not `S: StringProtocol`, a view not titled takes a title, a titled
## view's chosen initializer or a bare view's takes a builder, or a parameter the spec leaves
## out has no default.
call_params : Chosen, List(Resolve.Argument), List(Spec.Fed), List(Str), Place, Resolve.Tells, Str -> Try(Resolve.Call, [Refused(Str)])
call_params = |c, by_label, fed, given, place, told, against| {
	match told {
		Silent => {}
		Sends(s) =>
			match c.params.keep_if(|p| p.label == Labelled(s.label)) {
				[p] if p.type == Plain(s.type) => {}
				[p] => return Err(Refused("${c.name}'s ${s.label} is ${spelled(p.type)}, not ${s.type} as ${against}'s is"))
				_ => return Err(Refused("${c.name} has no parameter labelled ${s.label}"))
			}
		Binds(b) => binding_param(c, b)?
	}
	for a in by_label {
		if !c.params.any(|p| p.label == Labelled(a.label)) {
			return Err(Refused("${c.name} takes no ${a.label}, which the props hold"))
		}
	}
	for label in given {
		if !c.params.any(|p| p.label == Labelled(label) and p.type == Plain("String")) {
			return Err(Refused("${c.name} takes no String ${label}, which the builder is given"))
		}
	}
	titled = match place {
		TitledMain | TitledAlso => Bool.True
		InHolds | InBare => Bool.False
	}
	fed_params = fed_checked(c, by_label, fed, given, titled, told)?
	var $params = []
	for p in c.params {
		match (told_of(told, p), fed_params.keep_if(|f| f.param == p).first(), p.label, p.type) {
			(Ok(param), _, _, _) => {
				$params = $params.append(param)
			}
			(Err(_), Err(_), Labelled(label), _) if given.contains(label) => {
				$params = $params.append(Given({ label: label }))
			}
			(Err(_), Ok(f), _, _) => {
				$params = $params.append(Fed({ label: p.label, swift: f.swift }))
			}
			(Err(_), Err(_), Unlabelled, Generic(g)) if g.conforms == "StringProtocol" => {
				if !titled {
					return Err(Refused("${c.name}: a view not titled takes no title; its ${p.name} is fed or refused"))
				}
				if $params.any(is_title) {
					return Err(Refused("${c.name} takes two titles; a titled view holds one text child"))
				}
				$params = $params.append(Title(p.name))
			}
			(Err(_), Err(_), Unlabelled, _) if titled => return Err(Refused(not_a_title(c.name)))
			_ =>
				match common(c.name, by_label, p)? {
					Field(a) => {
						$params = $params.append(Field(a))
					}
					Builder(b) =>
						match place {
							InHolds | TitledAlso => {
								$params = $params.append(Builder(b))
							}
							TitledMain => return Err(Refused("${c.name}: a titled view's title is its one child, so it takes no ${b.label} builder"))
							InBare => return Err(Refused("${c.name}: a bare view takes no ${b.label} builder"))
						}
					Left => {}
				}
		}
	}
	Ok({ swift: c.swift, view: c.view, params: $params })
}

## The closure or binding `told` names, as its call's parameter, when `p` is it.
told_of : Resolve.Tells, Graph.Param -> Try(Resolve.CallParam, [NotTold])
told_of = |told, p|
	match told {
		Sends(s) if p.label == Labelled(s.label) => Ok(Action({ label: s.label, type: s.type }))
		Binds(b) if p.label == Labelled(b.label) => Ok(Bound(b))
		Sends(_) | Binds(_) | Silent => Err(NotTold)
	}

## Whether `f` fills `p`: a labelled parameter by its label, an unlabelled one by its internal
## name.
feeds : Spec.Fed, Graph.Param -> Bool
feeds = |f, p|
	match p.label {
		Labelled(label) => label == f.param
		Unlabelled => p.name == f.param
	}

## Each fed parameter, as the one parameter of the initializer it fills, with its expression.
## Refused when one is named twice, is none of the initializer's or names two of them (a label
## and another's internal name), or is filled otherwise: a props field, the closure or binding
## `told` names, a titled view's title, or a view builder.
fed_checked : Chosen, List(Resolve.Argument), List(Spec.Fed), List(Str), Bool, Resolve.Tells -> Try(List({ param : Graph.Param, swift : Str }), [Refused(Str)])
fed_checked = |c, by_label, fed, given, titled, told| {
	var $seen = []
	var $found = []
	for f in fed {
		if $seen.contains(f.param) {
			return Err(Refused("${c.name} feeds ${f.param} twice"))
		}
		$seen = $seen.append(f.param)
		p = match c.params.keep_if(|one| feeds(f, one)) {
			[one] => one
			[] => return Err(Refused("${c.name} has no parameter ${f.param} to feed"))
			[_, _, ..] => return Err(Refused("${c.name}'s ${f.param} names two parameters; feed one"))
		}
		if builder_of(p).is_ok() {
			return Err(Refused("${c.name}'s ${f.param} is a view builder, not fed"))
		}
		if by_label.any(|a| Labelled(a.label) == p.label) {
			return Err(Refused("${c.name}'s ${f.param} is a props field, not fed"))
		}
		if given.any(|label| Labelled(label) == p.label) {
			return Err(Refused("${c.name}'s ${f.param} is an argument, not fed"))
		}
		if told_of(told, p).is_ok() {
			return Err(Refused("${c.name}'s ${f.param} is what it tells Roc, not fed"))
		}
		match (p.label, p.type) {
			(Unlabelled, Generic(g)) if titled and g.conforms == "StringProtocol" => return Err(Refused("${c.name}'s ${f.param} is its title, not fed"))
			_ => {}
		}
		$found = $found.append({ param: p, swift: f.swift })
	}
	Ok($found)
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
		Field(_) | Action(_) | Builder(_) | Bound(_) | Fed(_) | Given(_) => Bool.False
	}

## Rule 11's refusal.
not_a_title : Str -> Str
not_a_title = |name| "${name} for a title takes S: StringProtocol; Roc's strings are not localization keys"

## A parameter as a props field (by its label, of the type the field holds), a view builder
## (`label: () -> Label`), or left to SwiftUI's default; refused when the spec leaves out one
## with no default, or when a props field's parameter takes another type.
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

## The names an element's builder gives its own parameters (EmitRoc's `builder`): its title,
## its bound value, its props, its message (`msg`, or `made` of a new value) and its children.
builder_names : List(Str)
builder_names = ["title", "value", "props", "msg", "made", "kids"]

## Refused when an element's fields are named twice or are not all on the host: a field (a
## `Param`'s or one of ours) twice, a parameter twice or as an event too, a host field twice, an
## argument (rule 16) twice, as a field, as a host field, under an attribute already sent, or
## under a name its builder already uses, or a `Param` field the host does not read (Roc would
## send an attribute the host stops on).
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
	match entry.tells {
		Sends({ label, .. }) if $labels.contains(label) => return Err(Refused("${init_name}'s ${label} is both a field and an event"))
		Binds({ label, .. }) if $labels.contains(label) => return Err(Refused("${init_name}'s ${label} is both a field and a binding"))
		Sends(_) | Binds(_) | Silent => {}
	}
	var $host_names = []
	for h in entry.host_fields {
		name = host_name(h)
		if $host_names.contains(name) {
			return Err(Refused("${init_name} names the host field ${name} twice"))
		}
		$host_names = $host_names.append(name)
	}
	# Rule 16: each argument is a builder parameter, a host field and an attribute of its own.
	# (An `Ours` field's attributes are spliced Roc, so only a `Param`'s attribute is known.)
	var $given = []
	var $attrs = entry.fields.keep_oks(
		|f|
			match f {
				Param({ attr, .. }) => Ok(attr)
				Ours(_) => Err(Spliced)
			},
	)
	for a in entry.arguments {
		if $labels.contains(a.label) {
			return Err(Refused("${init_name}'s ${a.label} is both a field and an argument"))
		}
		if $given.contains(a.label) {
			return Err(Refused("${init_name} names the argument ${a.label} twice"))
		}
		if $host_names.contains(a.label) {
			return Err(Refused("${init_name}'s ${a.label} is both a host field and an argument"))
		}
		if $attrs.contains(a.attr) {
			return Err(Refused("${init_name} sends the attribute ${a.attr} twice"))
		}
		builder_name = Case.snake(a.label)
		if builder_names.contains(builder_name) {
			return Err(Refused("${init_name}'s argument ${a.label} is the builder's ${builder_name}, a name it already uses"))
		}
		$given = $given.append(a.label)
		$attrs = $attrs.append(a.attr)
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
		OptionalPoints({ roc, host, tag }) =>
			if type != Optional("CGFloat") {
				Err(Refused("${init_name}'s ${label} is ${spelled(type)}, not CGFloat?"))
			} else if tag == Spec.not_set {
				Err(Refused("${init_name}'s ${label}: its points' tag is ${Spec.not_set}, its not-set tag"))
			} else {
				Ok(Points({ roc, host, tag, attr }))
			}
	}

## The type SwiftUI's parameter takes for a field held as `value`: its value's type (optional
## when it may be not set), or `CGFloat?`.
type_of_value : Resolve.ParamValue -> Graph.Type
type_of_value = |held|
	match held {
		Value({ swift, absent: AlwaysSent, .. }) => Plain(swift)
		Value({ swift, absent: DefaultSendsNothing, .. }) => Optional(swift)
		Points(_) => Optional("CGFloat")
	}

## A field's default as its union's tag: ours as written, or SwiftUI's, the member its default
## names (`.center` is `Center`; `nil` is `Default`).
default_tag : Str, Str, [Required, DefaultsTo(Str)], Resolve.ParamValue, Spec.Default -> Try(Str, [Refused(Str)])
default_tag = |init_name, label, swiftui, held, default|
	match (default, swiftui) {
		(Ours(text), _) => Ok(text)
		(SwiftUIs, Required) => Err(Refused("${init_name}'s ${label} has no default in SwiftUI"))
		(SwiftUIs, DefaultsTo(text)) =>
			match (held, text) {
				(Points(_), "nil") | (Value({ absent: DefaultSendsNothing, .. }), "nil") => Ok(Spec.not_set)
				(Value(u), _) =>
					match u.tags.keep_if(|t| ".${t.swift}" == text) {
						[t] => Ok(t.tag)
						_ => Err(Refused("${init_name}'s ${label} defaults to ${text}, which ${u.roc} does not draw"))
					}
				(Points(_), _) => Err(Refused("${init_name}'s ${label} defaults to ${text}, not nil"))
			}
	}

## A generated name, what made it, and whether another entry may make it too: `Points`, a
## points union, which two elements holding it alike make once; or `Own`, made by one only.
Named : { name : Str, maker : Str, made : [Points(Resolve.Points), Own] }

own : Str, Str -> Named
own = |name, maker| { name, maker, made: Own }

## The points unions an element's fields hold, each with its maker: `points of
## HStack(alignment:spacing:content:)'s spacing`.
held_points : Resolve.Element -> List((Resolve.Points, Str))
held_points = |e|
	e.fields.keep_oks(
		|f|
			match f {
				Param({ field, value: Points(p), .. }) => Ok((p, "points of ${e.swift}'s ${field}"))
				Param({ value: Value(_), .. }) | Ours(_) => Err(NotPoints)
			},
	)

## A binding element's view on the host, holding what the person set: `FieldBound` for
## `FieldProps`.
bound_view : Resolve.Element -> List(Named)
bound_view = |e|
	match e.tells {
		Binds(_) => [own(Resolve.bound_name(e), "bound view of ${e.swift}")]
		Silent | Sends(_) => []
	}

## An element's builders in Roc: its own, and, when it sends a message, its `_inert` twin.
builders : Resolve.Element -> List(Named)
builders = |e| {
	maker = "builder of ${e.swift}"
	match e.tells {
		Silent | Binds(_) => [own(e.builder, maker)]
		Sends(_) => [own(e.builder, maker), own("${e.builder}_inert", maker)]
	}
}

## The names a modifier makes in Roc, each with its maker: its type, and each payload's.
roc_made : Resolve.Modifier -> List(Named)
roc_made = |m|
	match m.sending {
		Always(f) => [own(f.roc, "modifier of ${m.swift}")]
		WhenSent(w) => [own(w.roc, "modifier of ${m.swift}")]
		WhenSet(set) =>
			[own(set.roc, "modifier of ${m.swift}")].concat(
				set.payloads.map(
					|p|
						match p.shape {
							Fraction({ roc, .. }) | WholeRange({ roc }) => own(roc, "payload of ${m.swift}")
						},
				),
			)
	}

## The names a modifier makes on the host, each with its maker: its type and its `Attributes`
## reader, and each payload's struct and reader (a whole range is SwiftUI's own, read inline).
host_made : Resolve.Modifier -> List(Named)
host_made = |m|
	match m.sending {
		Always(f) => [own(f.host, "modifier of ${m.swift}"), own(Case.swift_case(f.host), "reader of ${m.swift}")]
		WhenSent(w) => [own(w.host, "modifier of ${m.swift}"), own(m.method, "reader of ${m.swift}")]
		WhenSet(set) =>
			[own(set.host, "modifier of ${m.swift}"), own(m.method, "reader of ${m.swift}")].concat(
				set.payloads.join_map(
					|p|
						match p.shape {
							Fraction({ host, .. }) => [own(host, "payload of ${m.swift}"), own(Case.swift_case(host), "payload reader of ${m.swift}")]
							WholeRange(_) => []
						},
				),
			)
	}

## Refused at the first name made twice, naming both makers; a points union held alike by two
## elements is made once.
once : List(Named) -> Try({}, [Refused(Str)])
once = |named| {
	var $seen = []
	for n in named {
		match $seen.keep_if(|earlier| earlier.name == n.name) {
			[first, ..] =>
				match (first.made, n.made) {
					(Points(a), Points(b)) if a == b => {}
					_ => return Err(Refused("${n.name} is generated twice: ${first.maker}, ${n.maker}"))
				}
			[] => {
				$seen = $seen.append(n)
			}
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
