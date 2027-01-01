## Requests over the web (`Job.fetch`) and what comes back. A request is made by its method (`get`,
## `post`, …), so one that carries no body cannot be given one. The host sends it with iOS's own
## networking, which refuses plain `http://` unless the app's Info.plist allows it. It goes only to the websites
## `program.websites` lists.
Http := [].{

	## The websites an app may send requests to: those listed, an empty list for none, or any at all, for an
	## app whose addresses are the person's to give (a feed reader, say).
	Websites := [Only(List(Http.Site)), Anywhere].{

		## The platform and its fake host only: whether `url` is on one of them. It must begin as the site
		## is written (upper and lower case are the same), so another way to write the same address is refused.
		cover : Http.Websites, Str -> Bool
		cover = |websites, url|
			match websites {
				Anywhere => Bool.True
				Only(sites) => sites.any(|site| Http.Site.covers(site, url))
			}
	}

	## A website: a scheme, a host and perhaps a port, with every path there. Written in quotes where one is
	## wanted, `"https://api.example.com"`, and one written wrong fails `roc check`.
	Site :: { origin : Str }.{
		from_quote : Str -> Try(Http.Site, [BadQuotedBytes(Str)])
		from_quote = |words| Http.Site.parse(words).map_err(|NotASite| BadQuotedBytes("a website is https:// or http://, a host, and perhaps a port, with nothing after: \"https://api.example.com\""))

		## The site `words` names, for one that is not in the app's code.
		parse : Str -> Try(Http.Site, [NotASite])
		parse = |words| {
			origin = words.with_ascii_lowercased()
			host_and_port =
				if origin.starts_with("https://") {
					origin.drop_prefix("https://")
				} else if origin.starts_with("http://") {
					origin.drop_prefix("http://")
				} else {
					""
				}
			named =
				match host_and_port.split_on(":") {
					[host] => is_host(host)
					[host, port] => is_host(host) and is_port(port)
					_ => Bool.False
				}
			if (named) Ok({ origin: origin }) else Err(NotASite)
		}

		## The platform only: the site as its address begins.
		address : Http.Site -> Str
		address = |site| site.origin

		covers : Http.Site, Str -> Bool
		covers = |{ origin }, url| {
			sent = url.with_ascii_lowercased()
			after = sent.drop_prefix(origin)
			sent.starts_with(origin) and (after == "" or after.starts_with("/") or after.starts_with("?") or after.starts_with("#"))
		}
	}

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

	## Why there is no response: the URL is on no website the app lists; it is no web address; the phone is offline; the server took
	## too long; or anything else, in iOS's words.
	Failure := [NotListed(Str), BadUrl(Str), Offline, TimedOut, Failed(Str)].{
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

is_host : Str -> Bool
is_host = |words| words != "" and words.split_on(".").all(|part| part != "" and part.to_utf8().all(|byte| (byte >= 'a' and byte <= 'z') or (byte >= '0' and byte <= '9') or byte == '-'))

is_port : Str -> Bool
is_port = |words|
	match U16.from_str(words) {
		Ok(port) => port.to_str() == words
		Err(_) => Bool.False
	}

is_plain : U8 -> Bool
is_plain = |byte|
	(byte >= 'a' and byte <= 'z') or (byte >= 'A' and byte <= 'Z') or (byte >= '0' and byte <= '9') or byte == '-' or byte == '.' or byte == '_' or byte == '~'

hex : U8 -> Str
hex = |digit| Str.from_utf8_lossy([if (digit < 10) '0' + digit else 'A' + digit - 10])

expect Http.get("https://a.example/s").with_query("q", "é & b").with_query("n", "1").url == "https://a.example/s?q=%C3%A9%20%26%20b&n=1"
expect Http.Response.header({ status: 200, headers: [{ name: "Content-Type", value: "text/plain" }], body: [] }, "content-type") == Ok("text/plain")
expect Http.Response.header({ status: 200, headers: [], body: [] }, "content-type") == Err(NoHeader)

expect ["example.com", "ftp://example.com", "https://", "https://example.com/", "https://a@example.com", "https://a..b", "https://example.com:", "https://example.com:080", "https://example.com:1:2"].all(|words| Http.Site.parse(words).is_err())
expect ["https://example.com", "HTTP://LocalHost:8000", "http://127.0.0.1"].all(|words| Http.Site.parse(words).is_ok())

on_example : Str -> Bool
on_example = |url| Http.Websites.cover(Only(["https://example.com", "http://localhost:8000"]), url)

expect ["https://example.com", "https://Example.com/a", "https://example.com?q=1", "http://localhost:8000/x"].all(on_example)
expect ["http://example.com/", "https://example.com.evil.net/", "https://example.com@evil.net/", "https://example.com:444/", "https://example.com\\@evil.net/", " https://example.com/", "https://api.example.com/", "http://localhost:80001/"].all(|url| !on_example(url))
expect Http.Websites.cover(Anywhere, "https://evil.net") and !Http.Websites.cover(Only([]), "https://example.com/")
