## The unlisted test's fixture: an app that asks two websites, of which it lists one.
app [program] { pf: platform "../../main.roc", view: "../../../packages/view/roc/main.roc" }

import pf.Effect
import pf.FakeHost
import pf.Http
import pf.Job
import view.View

Model : List(Str)

Msg : [Answered(Try(Http.Response, Http.Failure))]

program = { init, update, view, opening: Closed, subscriptions: |_| [], websites: Only(["https://listed.example"]) }

init : () -> (Model, List(Effect(Msg)))
init = || ([], ["https://unlisted.example/a", "https://listed.example/b"].map(|url| Effect.start(Job.fetch(Http.get(url), |answer| Answered(answer)))))

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, Answered(answer)| (
	model.append(
		match answer {
			Ok(_) => "answered"
			Err(NotListed(url)) => "refused ${url}"
			Err(_) => "failed"
		},
	),
	[],
)

view : Model -> View(Msg)
view = |model| View.element("ui-vstack", [], model.map(|words| View.element("ui-text", [], [Text(words)])))

expect FakeHost.settled(init(), program, [Responded(Ok({ status: 200, headers: [], body: [] }))]) == ["refused https://unlisted.example/a", "answered"]
