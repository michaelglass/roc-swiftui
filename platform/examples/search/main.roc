## A search over the web as the person types. It waits for a pause, and asks only for the latest
## words. The example of requests, waits and `Effect.latest`, and its test's fixture.
app [program] { pf: platform "../../main.roc", view: "../../../packages/view/roc/main.roc" }

import pf.Effect
import pf.FakeHost
import pf.FileImport
import pf.Subscription
import pf.Http
import pf.Job
import view.View

Model : { words : Str, results : Results }

Results : [NothingAsked, Searching, Found(Str), NotFound(Str)]

Msg : [Typed(Str), Paused(Str), Answered(Try(Http.Response, Http.Failure))]

program = { init, update, view, opening, subscriptions, websites: Only(["https://example.com"]) }

## The app takes no file opened into it.
opening : FileImport.Opening(Msg)
opening = Closed

## The app listens to nothing.
subscriptions : Model -> List(Subscription(Msg))
subscriptions = |_| []

init : () -> (Model, List(Effect(Msg)))
init = || ({ words: "", results: NothingAsked }, [])

# readme: latest
update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Typed("") => ({ words: "", results: NothingAsked }, [Effect.stop("search")])
		# Each keystroke starts the wait again, and drops the search before.
		Typed(words) => ({ ..model, words }, [Effect.latest("search", Job.after(Milliseconds(300), Paused(words)))])
		Paused(words) => ({ ..model, results: Searching }, [Effect.latest("search", Job.fetch(search_for(words), |answer| Answered(answer)))])
		Answered(answer) => ({ ..model, results: results_of(answer) }, [])
	}

search_for : Str -> Http.Request
search_for = |words| Http.get("https://example.com/search").with_query("q", words)

# readme: end

results_of : Try(Http.Response, Http.Failure) -> Results
results_of = |answer|
	match answer {
		Ok({ status: 200, body, .. }) => Found(Str.from_utf8_lossy(body))
		Ok({ status, .. }) => NotFound("The server said ${status.to_str()}")
		Err(NotListed(url)) => NotFound("This app may not ask ${url}")
		Err(BadUrl(url)) => NotFound("${url} is no web address")
		Err(Offline) => NotFound("You're offline")
		Err(TimedOut) => NotFound("The server took too long")
		Err(Failed(why)) => NotFound(why)
	}

view : Model -> View(Msg)
view = |model|
	View.element(
		"ui-vstack",
		[],
		[
			View.hearing("ui-text-area", [], [View.typed("input", |words| Typed(words))], [Text(model.words)]),
			View.element("ui-text", [], [Text(results_words(model.results))]),
		],
	)

results_words : Results -> Str
results_words = |results|
	match results {
		NothingAsked => "Type to search"
		Searching => "Searching"
		Found(found) => found
		NotFound(why) => why
	}

responded : U16, Str -> Try(Http.Response, Http.Failure)
responded = |status, body| Ok({ status, headers: [], body: body.to_utf8() })

typed : Str -> (Model, List(Effect(Msg)))
typed = |words| update({ words: "", results: NothingAsked }, Typed(words))

expect FakeHost.settled(typed("tea"), program, [Responded(responded(200, "3 teas"))]) == { words: "tea", results: Found("3 teas") }
expect FakeHost.settled(typed("tea"), program, [Responded(responded(404, ""))]).results == NotFound("The server said 404")
expect FakeHost.settled(typed("tea"), program, [Responded(Err(Offline))]).results == NotFound("You're offline")
expect FakeHost.settled(typed(""), program, []).results == NothingAsked

# Typing on while an answer is out: the older search waits no more, so only the newer one's answer comes.
expect {
	slow = FakeHost.slowly(typed("tea"), program, [Responded(responded(200, "teas"))])
	come = |held| (slow.arrive)(held, First) ?? crash "nothing waits"
	searching = come(slow.model)
	again = (slow.hear)(searching, Typed("teapot"))
	found = come(come(again))
	searching.model().results == Searching and again.model() == { words: "teapot", results: Searching } and found.model() == { words: "teapot", results: Found("teas") } and (slow.arrive)(found, First).is_err()
}
