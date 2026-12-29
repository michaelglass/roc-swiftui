## Requests over the web (`Job.fetch`) and what comes back. A request is made by its method (`get`,
## `post`, …), so one that carries no body cannot be given one. The host sends it with iOS's own
## networking, which refuses plain `http://` unless the app's Info.plist allows it.
Http := [].{

	## What a request carries: bytes, and what they are (`application/json`).
	Body : { content_type : Str, bytes : List(U8) }

	Header := { name : Str, value : Str }.{
		is_eq : _
	}

	Method := [Get, Head, Delete, Post(Http.Body), Put(Http.Body), Patch(Http.Body)].{
		is_eq : _
	}

	Request := { method : Http.Method, url : Str, headers : List(Http.Header) }.{
		is_eq : _

		## The request with a header more.
		with_header : Http.Request, Str, Str -> Http.Request
		with_header = |request, name, value| { ..request, headers: request.headers.append({ name, value }) }

		## The request with `name=value` more in its URL's query, both written so that any words are safe
		## there. The URL has no `#fragment`.
		with_query : Http.Request, Str, Str -> Http.Request
		with_query = |request, name, value| {
			mark = if (request.url.contains("?")) "&" else "?"
			{ ..request, url: "${request.url}${mark}${escaped(name)}=${escaped(value)}" }
		}
	}

	## What the server said, whatever its status: a 404 is a response.
	Response := { status : U16, headers : List(Http.Header), body : List(U8) }.{
		is_eq : _

		## A header the server sent, its name in any case.
		header : Http.Response, Str -> Try(Str, [NoHeader])
		header = |response, name|
			match response.headers.find_first(|sent| sent.name.with_ascii_lowercased() == name.with_ascii_lowercased()) {
				Ok(found) => Ok(found.value)
				Err(_) => Err(NoHeader)
			}
	}

	## Why there is no response: the URL is no web address; the phone is offline; the server took
	## too long; or anything else, in iOS's words.
	Failure := [BadUrl(Str), Offline, TimedOut, Failed(Str)].{
		is_eq : _
	}

	get : Str -> Http.Request
	get = |url| { method: Get, url, headers: [] }

	head : Str -> Http.Request
	head = |url| { method: Head, url, headers: [] }

	delete : Str -> Http.Request
	delete = |url| { method: Delete, url, headers: [] }

	post : Str, Http.Body -> Http.Request
	post = |url, body| { method: Post(body), url, headers: [] }

	put : Str, Http.Body -> Http.Request
	put = |url, body| { method: Put(body), url, headers: [] }

	patch : Str, Http.Body -> Http.Request
	patch = |url, body| { method: Patch(body), url, headers: [] }

}

## Every byte but an ASCII letter, a digit, `-`, `.`, `_` and `~` as `%` and its hex (RFC 3986).
escaped : Str -> Str
escaped = |words|
	Str.join_with(
		words.to_utf8().map(
			|byte|
				if is_plain(byte) {
					Str.from_utf8_lossy([byte])
				} else {
					"%${hex(byte // 16)}${hex(byte % 16)}"
				},
		),
		"",
	)

is_plain : U8 -> Bool
is_plain = |byte|
	(byte >= 'a' and byte <= 'z') or (byte >= 'A' and byte <= 'Z') or (byte >= '0' and byte <= '9') or byte == '-' or byte == '.' or byte == '_' or byte == '~'

hex : U8 -> Str
hex = |digit| Str.from_utf8_lossy([if (digit < 10) '0' + digit else 'A' + digit - 10])

expect Http.get("https://a.example/s").with_query("q", "é & b").with_query("n", "1").url == "https://a.example/s?q=%C3%A9%20%26%20b&n=1"
expect Http.Response.header({ status: 200, headers: [{ name: "Content-Type", value: "text/plain" }], body: [] }, "content-type") == Ok("text/plain")
expect Http.Response.header({ status: 200, headers: [], body: [] }, "content-type") == Err(NoHeader)
