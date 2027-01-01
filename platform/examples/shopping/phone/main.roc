## A shopping list kept by a server (../server). The example of an app and its server sharing Roc
## (../shared), and its test's fixture.
app [program] {
	pf: platform "../../../main.roc",
	shared: "../shared/main.roc",
	ui: "../../../../packages/ui/roc/main.roc",
	view: "../../../../packages/view/roc/main.roc",
}

import pf.Effect
import pf.FakeHost
import pf.Http
import pf.Job
import pf.Subscription
import shared.Shopping
import ui.Draw
import ui.UiTest
import view.View

## `items` is the list the server last sent.
Model : { typed : Str, items : List(Shopping.Item), server : Server }

Server : [Waiting, Answered, Unreachable(Str)]

Msg : [Typed(Str), Add(Shopping.Item), Refresh, Listed(Try(List(Shopping.Item), Str))]

program = { init, update, view, opening: Closed, subscriptions: |_| [Subscription.returning(Refresh)], websites: Only(["http://localhost:8000"]) }

init : () -> (Model, List(Effect(Msg)))
init = || ({ typed: "", items: [], server: Waiting }, [ask(ShowItems)])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match (msg, model.server) {
		(Typed(typed), _) => ({ ..model, typed }, [])
		# One call at a time, so an older answer never replaces a newer one.
		(Add(_), Waiting) | (Refresh, Waiting) => (model, [])
		(Add(item), _) => ({ ..model, typed: "", server: Waiting }, [ask(AddItem(item))])
		(Refresh, _) => ({ ..model, server: Waiting }, [ask(ShowItems)])
		(Listed(Ok(items)), _) => ({ ..model, items, server: Answered }, [])
		(Listed(Err(why)), _) => ({ ..model, server: Unreachable(why) }, [])
	}

## The server on this Mac, as a simulator reaches it.
address : Str
address = "http://localhost:8000"

ask : Shopping.Call -> Effect(Msg)
ask = |call| {
	{ path, method } = Shopping.send(call)
	url = "${address}${path}"
	request = match method {
		Get => Http.get(url)
		Post(bytes) => Http.post(url, { content_type: "application/json", bytes })
	}
	Effect.start(Job.fetch(request, |answer| Listed(items_of(answer))))
}

items_of : Try(Http.Response, Http.Failure) -> Try(List(Shopping.Item), Str)
items_of = |answer|
	match answer {
		Ok({ status: 200, body, .. }) => Shopping.items_from_json(body).map_err(|_| "The server sent something else than a list")
		Ok({ status, .. }) => Err("The server said ${status.to_str()}")
		Err(NotListed(url)) => Err("This app may not ask ${url}")
		Err(BadUrl(url)) => Err("${url} is no web address")
		Err(Offline) => Err("You're offline")
		Err(TimedOut) => Err("The server took too long")
		Err(Failed(why)) => Err(why)
	}

view : Model -> View(Msg)
view = |model|
	Draw.vstack(
		{ padding: All(24), spacing: Points(16), width: Fill, height: Fill },
		[
			Draw.text("Shopping", { font: Style(LargeTitle), weight: Bold }),
			Draw.text_area(model.typed, { placeholder: Placeholder("What do you need?"), height: AtLeast(44), test_id: TestId("typed") }, |typed| Typed(typed)),
			add_button(model),
			Draw.text(server_words(model.server), { test_id: TestId("server") }),
			# readme: lazy
			# Typing leaves the list as it is.
			Draw.lazy(items_list, model.items),
			# readme: end
			Draw.spacer(),
		],
	)

items_list : List(Shopping.Item) -> View(Msg)
items_list = |items| Draw.vstack({ spacing: Points(8), width: Fill }, items.map(|item| Draw.text(item.name(), {})))

add_button : Model -> View(Msg)
add_button = |model|
	match (Shopping.Item.parse(model.typed), model.server) {
		(Err(Blank), _) | (_, Waiting) => Draw.button_inert("Add", { enabled: False, test_id: TestId("add") })
		(Ok(item), _) => Draw.button("Add", { test_id: TestId("add") }, Add(item))
	}

server_words : Server -> Str
server_words = |server|
	match server {
		Waiting => "Asking the server"
		Answered => "Up to date"
		Unreachable(why) => why
	}

responded : U16, Str -> FakeHost.Answer
responded = |status, body| Responded(Ok({ status, headers: [], body: body.to_utf8() }))

names : Model -> List(Str)
names = |model| model.items.map(|item| item.name())

expect names(FakeHost.settled(init(), program, [responded(200, "[\"Tea\",\"Milk\"]")])) == ["Tea", "Milk"]
expect FakeHost.settled(init(), program, [responded(200, "tea")]).server == Unreachable("The server sent something else than a list")
expect FakeHost.settled(init(), program, [responded(500, "")]).server == Unreachable("The server said 500")

# readme: slow-test
# The server is slow, and the person types meanwhile: what they typed stays, and they can add it once it answers.
expect {
	test = {
		name: "typing while the server is slow",
		steps: [
			Do([See("Asking the server"), Type({ into: "typed", words: "Tea" })]),
			Arrive(First),
			Do([See("Up to date"), See("Tea"), Miss("Milk"), Tap("add"), See("Asking the server")]),
			Arrive(First),
			Do([See("Up to date")]),
		],
	}
	UiTest.run_slowly(test, FakeHost.slowly(init(), program, [responded(200, "[]")])).is_ok()
}

# readme: end

# It asks once at a time: a second tap while it waits does nothing, and no more answers are out than questions.
expect {
	twice = { name: "twice", steps: [Do([Type({ into: "typed", words: "Tea" })]), Arrive(First), Arrive(First)] }
	match UiTest.run_slowly(twice, FakeHost.slowly(init(), program, [responded(200, "[]")])) {
		Ok(_) => Bool.False
		Err(why) => why == "twice: arrive first: the app waits for no answer"
	}
}
