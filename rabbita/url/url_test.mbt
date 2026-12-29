///|
test "basic_url" {
  let a = "http://localhost:5173/abcd"
  @debug.debug_inspect(
    @url.parse(a),
    content=(
      #|{
      #|  protocol: Http,
      #|  host: "localhost",
      #|  port: Some(5173),
      #|  path: "abcd",
      #|  query: None,
      #|  fragment: None,
      #|}
    ),
  )
  @debug.debug_inspect(
    @url.parse("https://example.com"),
    content=(
      #|{
      #|  protocol: Https,
      #|  host: "example.com",
      #|  port: None,
      #|  path: "",
      #|  query: None,
      #|  fragment: None,
      #|}
    ),
  )
  @debug.debug_inspect(
    @url.parse("https://example.com/"),
    content=(
      #|{
      #|  protocol: Https,
      #|  host: "example.com",
      #|  port: None,
      #|  path: "",
      #|  query: None,
      #|  fragment: None,
      #|}
    ),
  )
  @debug.debug_inspect(
    @url.parse("https://example.com/path1/path2"),
    content=(
      #|{
      #|  protocol: Https,
      #|  host: "example.com",
      #|  port: None,
      #|  path: "path1/path2",
      #|  query: None,
      #|  fragment: None,
      #|}
    ),
  )
  @debug.debug_inspect(
    @url.parse("https://example.com:8080/path/to/somewhere?query#fragment"),
    content=(
      #|{
      #|  protocol: Https,
      #|  host: "example.com",
      #|  port: Some(8080),
      #|  path: "path/to/somewhere",
      #|  query: Some("query"),
      #|  fragment: Some("fragment"),
      #|}
    ),
  )
  @debug.debug_inspect(
    @url.parse(
      "https://example.com:8080/path/to/somewhere?key=value&key2=value2#fragment",
    ),
    content=(
      #|{
      #|  protocol: Https,
      #|  host: "example.com",
      #|  port: Some(8080),
      #|  path: "path/to/somewhere",
      #|  query: Some("key=value&key2=value2"),
      #|  fragment: Some("fragment"),
      #|}
    ),
  )
}

///|
test "special url" {
  @debug.debug_inspect(
    @url.parse("localhost:8080/abcd"),
    content=(
      #|{
      #|  protocol: Other(""),
      #|  host: "localhost",
      #|  port: Some(8080),
      #|  path: "abcd",
      #|  query: None,
      #|  fragment: None,
      #|}
    ),
  )
}

///|
test "no_port" {
  @debug.debug_inspect(
    @url.parse("https://example.com/path/to/somewhere?query#fragment"),
    content=(
      #|{
      #|  protocol: Https,
      #|  host: "example.com",
      #|  port: None,
      #|  path: "path/to/somewhere",
      #|  query: Some("query"),
      #|  fragment: Some("fragment"),
      #|}
    ),
  )
}

///|
test "no_query" {
  @debug.debug_inspect(
    @url.parse("https://example.com:8080/path/to/somewhere#fragment"),
    content=(
      #|{
      #|  protocol: Https,
      #|  host: "example.com",
      #|  port: Some(8080),
      #|  path: "path/to/somewhere",
      #|  query: None,
      #|  fragment: Some("fragment"),
      #|}
    ),
  )
}

///|
test "no_fragment" {
  @debug.debug_inspect(
    @url.parse("https://example.com:8080/path/to/somewhere?query"),
    content=(
      #|{
      #|  protocol: Https,
      #|  host: "example.com",
      #|  port: Some(8080),
      #|  path: "path/to/somewhere",
      #|  query: Some("query"),
      #|  fragment: None,
      #|}
    ),
  )
}

///|
/// Parses `input` and describes every component on one line.
fn describe(input : String) -> String raise {
  let { protocol, host, port, path, query, fragment, } = @url.parse(input)
  let protocol = match protocol {
    Http => "http"
    Https => "https"
    Other(name) => "other(\{name})"
  }
  "\{protocol} | \{host} | \{port.map(p => p.to_string()).unwrap_or("-")} | \{path} | \{query.unwrap_or("-")} | \{fragment.unwrap_or("-")}"
}

///|
test "delimiters inside the query and fragment are kept" {
  assert_eq(
    describe("https://example.com/login?next=https://other.com:81/a?b=1#top"),
    "https | example.com | - | login | next=https://other.com:81/a?b=1 | top",
  )
  assert_eq(
    describe("http://localhost:3000?next=/a"),
    "http | localhost | 3000 |  | next=/a | -",
  )
  assert_eq(
    describe("https://example.com/a#one#two"),
    "https | example.com | - | a | - | one#two",
  )
  assert_eq(
    describe("https://example.com/archive/https://other.com/a"),
    "https | example.com | - | archive/https://other.com/a | - | -",
  )
  assert_eq(
    describe("example.com/login?next=https://other.com"),
    "other() | example.com | - | login | next=https://other.com | -",
  )
}

///|
test "a question mark after the hash belongs to the fragment" {
  assert_eq(
    describe("https://example.com/#/inbox?page=2"),
    "https | example.com | - |  | - | /inbox?page=2",
  )
}

///|
test "authorities with more than one colon" {
  assert_eq(describe("http://[::1]:8080/a"), "http | [::1] | 8080 | a | - | -")
  assert_eq(describe("http://[::1]/a"), "http | [::1] | - | a | - | -")
  assert_eq(
    describe("https://user:42@example.com/a"),
    "https | user:42@example.com | - | a | - | -",
  )
}

///|
test "to_string restores the parsed URL" {
  for
    input in [
      "https://example.com/login?next=https://other.com/a?b=1#top", "https://example.com/#/inbox?page=2",
      "http://[::1]:8080/a", "ftp://example.com/file", "file:///home/index.html",
      "mailto:team:rabbita@example.com",
    ] {
    assert_eq(@url.parse(input).to_string(), input)
  }
}

///|
test "a URL without a scheme name is rejected" {
  let rejected = try @url.parse("://example.com") catch {
    _ => true
  } noraise {
    _ => false
  }
  assert_true(rejected)
}
