## The shopping list's server, on basic-webserver, its items in SQLite: `DB_PATH` (by default
## shopping.db, where it is run) and `PORT` (8000).
app [Context, program] {
	http: "https://github.com/roc-lang/http/releases/download/1.0.0/6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS.tar.zst",
	pf: platform "https://github.com/roc-lang/basic-webserver/releases/download/0.22.0/BM2BUXA8mwbcoKPUfRV8cLtsUdnsSBPwjNLPRUJQAQ7Q.tar.zst",
	shared: "../shared/main.roc",
}

import http.Response
import pf.Env
import pf.Path
import pf.Server
import pf.Sqlite
import shared.Shopping

Context : Sqlite.Db

program = { init!, respond!, shutdown! }

init! : () => Try({ config : Server.Config, context : Context }, [Exit(I64), BadPort, BadDatabase(Str)])
init! = || {
	port = match Env.var_str!("PORT") {
		Ok(words) => U16.from_str(words) ? |_| BadPort
		Err(_) => 8000
	}
	path = match Env.var!("DB_PATH") {
		Ok(given) => Path.from_os_str(given)
		Err(_) => Path.utf8("shopping.db")
	}
	db = Sqlite.open!(Sqlite.default_config(path)) ? |err| BadDatabase(Str.inspect(err))
	Sqlite.execute!({ db, query: "CREATE TABLE IF NOT EXISTS items (id INTEGER PRIMARY KEY, name TEXT NOT NULL);", params: {} })
		? |err| BadDatabase(Str.inspect(err))
	Ok({ config: Server.default_config.with_listen({ host: "127.0.0.1", port }), context: db })
}

respond! : Server.Request, Context => Try(Server.Outcome, [ServerErr(Str)])
respond! = |request, db|
	match received!(request) {
		Ok(ShowItems) => listed!(db)
		Ok(AddItem(item)) => {
			Sqlite.execute!({ db, query: "INSERT INTO items (name) VALUES (:name);", params: { name: item.name() } })
				? |err| ServerErr(Str.inspect(err))
			listed!(db)
		}
		Err(NoSuchPage) => Ok(said(404, "No such page"))
		Err(BadItem) => Ok(said(400, "That is no item"))
	}

## The call a request makes.
received! : Server.Request => Try(Shopping.Call, [NoSuchPage, BadItem])
received! = |request|
	match (request.target(), request.method()) {
		(Resource({ raw_path, .. }), GET) => Shopping.receive({ path: raw_path, method: Get })
		(Resource({ raw_path, .. }), POST) =>
			match request.body().with_limit(16 * 1024).read_all!() {
				Ok(body) => Shopping.receive({ path: raw_path, method: Post(body) })
				Err(_) => Err(BadItem)
			}
		_ => Err(NoSuchPage)
	}

listed! : Sqlite.Db => Try(Server.Outcome, [ServerErr(Str)])
listed! = |db| {
	rows : List({ name : Str })
	rows = Sqlite.query_many!({ db, query: "SELECT name FROM items ORDER BY id;", params: {}, limits: Sqlite.default_query_limits })
		? |err| ServerErr(Str.inspect(err))
	items = rows.map_try(|row| Shopping.Item.parse(row.name)) ? |_| ServerErr("a blank item in the database")
	Ok(
		Server.respond(
			Response.from_status(200)
				.with_headers([{ name: "Content-Type", value: "application/json" }])
				.with_body(Shopping.items_to_json(items)),
		),
	)
}

said : U16, Str -> Server.Outcome
said = |status, words| Server.respond(Response.from_status(status).with_body(words.to_utf8()))

shutdown! : Server.ShutdownReason, Context => Try({}, [Exit(I64)])
shutdown! = |_reason, _context| Ok({})
