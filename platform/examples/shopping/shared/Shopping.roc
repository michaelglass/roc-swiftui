## The shopping list as both sides know it: an item, what the app may ask of the server (`Call`), and
## how each is sent and read. Add a call, and the server does not compile until it answers it.
Shopping := [].{

	## A thing to buy, its name trimmed and never blank.
	Item :: { name : Str }.{
		is_eq : _

		parse : Str -> Try(Shopping.Item, [Blank])
		parse = |typed| {
			trimmed = typed.trim()
			if (trimmed.is_empty()) Err(Blank) else Ok({ name: trimmed })
		}

		name : Shopping.Item -> Str
		name = |item| item.name
	}

	## What the app may ask. The server answers each with the whole list.
	Call := [ShowItems, AddItem(Shopping.Item)].{
		is_eq : _
	}

	## A call as it is sent, and as it arrives: `POST` carries a body, `GET` has none.
	Sent : { path : Str, method : [Get, Post(List(U8))] }

	send : Shopping.Call -> Shopping.Sent
	send = |call|
		match call {
			ShowItems => { path: "/items", method: Get }
			AddItem(item) => { path: "/items", method: Post(Json.to_str({ name: item.name() }).to_utf8()) }
		}

	receive : Shopping.Sent -> Try(Shopping.Call, [NoSuchPage, BadItem])
	receive = |{ path, method }|
		match (path, method) {
			("/items", Get) => Ok(ShowItems)
			("/items", Post(body)) =>
				match item_in(body) {
					Ok(item) => Ok(AddItem(item))
					Err(_) => Err(BadItem)
				}
			_ => Err(NoSuchPage)
		}

	## The server's answer.
	items_to_json : List(Shopping.Item) -> List(U8)
	items_to_json = |items| Json.to_str(items.map(|item| item.name())).to_utf8()

	items_from_json : List(U8) -> Try(List(Shopping.Item), [BadList])
	items_from_json = |body| {
		words = Str.from_utf8(body) ? |_| BadList
		names : Try(List(Str), [InvalidJson(Str)])
		names = Json.parse(words)
		match names {
			Ok(found) => found.map_try(Shopping.Item.parse).map_err(|_| BadList)
			Err(_) => Err(BadList)
		}
	}
}

item_in : List(U8) -> Try(Shopping.Item, [BadItem])
item_in = |body| {
	words = Str.from_utf8(body) ? |_| BadItem
	sent : Try({ name : Str }, [InvalidJson(Str)])
	sent = Json.parse(words)
	match sent {
		Ok({ name }) => Shopping.Item.parse(name).map_err(|_| BadItem)
		Err(_) => Err(BadItem)
	}
}

items_named : List(Str) -> List(Shopping.Item)
items_named = |names| names.keep_oks(Shopping.Item.parse)

# Every call arrives as it was sent, and so does a list.
expect [ShowItems].concat(items_named(["Oat \"milk\"", "Käse"]).map(|item| AddItem(item))).all(|call| Shopping.receive(Shopping.send(call)) == Ok(call))
expect Shopping.items_from_json(Shopping.items_to_json(items_named(["Tea", "Käse"]))) == Ok(items_named(["Tea", "Käse"]))
expect Shopping.items_from_json(Shopping.items_to_json([])) == Ok([])
expect Shopping.Item.parse("  ") == Err(Blank)
expect Shopping.receive({ path: "/items", method: Post("{\"name\":\" \"}".to_utf8()) }) == Err(BadItem)
expect Shopping.receive({ path: "/items", method: Post("tea".to_utf8()) }) == Err(BadItem)
expect Shopping.receive({ path: "/", method: Get }) == Err(NoSuchPage)
