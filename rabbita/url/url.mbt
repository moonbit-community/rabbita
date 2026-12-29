///|
/// Represent the URL change request from the user, trigger by `@html.a` tag.
/// The `Internal` means the target URL is in the same domain.
/// The `External` means the target URL is in another site.
#derive(Debug, Eq, Compare)
pub(all) enum UrlRequest {
  Internal(Url)
  External(String)
}

///|
pub extend UrlRequest with Debug::{to_repr}

///|
pub extend UrlRequest with Eq::{equal, not_equal}

///|
pub extend UrlRequest with Compare::{compare, ge, gt, le, lt}

///|
pub impl Show for UrlRequest with fn output(self, buf) {
  Show::output(@debug.Debug::to_repr(self), buf)
}

///|
pub extend UrlRequest with Show::{output, to_string}

///|
/// Url
/// 
/// ```text
///  https://example.com:8042/over/there?name=ferret#nose
///  \___/   \______________/\_________/ \_________/ \__/
///    |            |            |            |        |
///  scheme     authority       path        query   fragment
/// ```
/// 
/// This diagram is from https://package.elm-lang.org/packages/elm/url/latest/Url
#derive(Debug, Eq, Compare)
pub(all) struct Url {
  protocol : Protocol
  host : String
  port : Int32?
  path : String
  query : String?
  fragment : String?
}

///|
pub extend Url with Debug::{to_repr}

///|
pub extend Url with Eq::{equal, not_equal}

///|
pub extend Url with Compare::{compare, ge, gt, le, lt}

///|
pub impl Show for Url with fn output(self, buf) {
  Show::output(@debug.Debug::to_repr(self), buf)
}

///|
pub extend Url with Show::{output}

///|
#derive(Debug, Eq, Compare)
pub(all) enum Protocol {
  Http
  Https
  Other(String)
}

///|
pub extend Protocol with Debug::{to_repr}

///|
pub extend Protocol with Eq::{equal, not_equal}

///|
pub extend Protocol with Compare::{compare, ge, gt, le, lt}

///|
pub impl Show for Protocol with fn output(self, buf) {
  Show::output(@debug.Debug::to_repr(self), buf)
}

///|
pub extend Protocol with Show::{output, to_string}

///|
/// Formats the URL so that parsing the result gives the same value.
pub fn Url::to_string(self : Url) -> String {
  let scheme = match self.protocol {
    Http => "http://"
    Https => "https://"
    Other("") => ""
    Other(name) => "\{name}://"
  }
  let port = match self.port {
    Some(p) => ":\{p}"
    None => ""
  }
  let query = match self.query {
    Some(q) => "?\{q}"
    None => ""
  }
  let fragment = match self.fragment {
    Some(f) => "#\{f}"
    None => ""
  }
  // Without a scheme there may be no path to separate, as in `mailto:a@b.c`.
  let path = if scheme.is_empty() && self.path.is_empty() {
    ""
  } else {
    "/\{self.path}"
  }
  "\{scheme}\{self.host}\{port}\{path}\{query}\{fragment}"
}

///|
/// Splits `input` at the first `separator`, which belongs to neither part.
fn split_first(
  input : StringView,
  separator : StringView,
) -> (StringView, StringView?) {
  match input.find(separator) {
    Some(i) => (input[:i], Some(input[i + separator.length():]))
    None => (input, None)
  }
}

///|
/// Splits a trailing `:port` from an authority. Other colons, as in the IPv6
/// address `[::1]` or `user:password@host`, stay in the host.
fn split_port(authority : StringView) -> (StringView, Int32?) {
  guard authority.rev_find(":") is Some(i) else { return (authority, None) }
  let digits = authority[i + 1:]
  if digits.is_empty() {
    return (authority[:i], None)
  }
  guard digits.iter().all(c => c.is_ascii_digit()) else {
    return (authority, None)
  }
  try @string.parse_int(digits) catch {
    _ => (authority, None)
  } noraise {
    port => (authority[:i], Some(port))
  }
}

///|
/// Parses an absolute URL.
///
/// Each delimiter counts only where it can start a component, so a query or
/// fragment may itself contain a URL: the fragment starts at the first `#`, and
/// the query at the first `?` before it.
///
/// Input without `://` is accepted and has the protocol `Other("")`.
pub fn parse(url : String) -> Url raise Error {
  let (rest, fragment) = split_first(url, "#")
  let (rest, query) = split_first(rest, "?")
  let (protocol, rest) = match split_first(rest, "://") {
    ("", Some(_)) => fail("Invalid protocol")
    ("http", Some(rest)) => (Http, rest)
    ("https", Some(rest)) => (Https, rest)
    (name, Some(rest)) if !name.contains("/") => (Other(name.to_owned()), rest)
    _ => (Other(""), rest)
  }
  let (authority, path) = split_first(rest, "/")
  let (host, port) = split_port(authority)
  {
    protocol,
    host: host.to_owned(),
    port,
    path: path.map(StringView::to_owned).unwrap_or(""),
    // A bare trailing `?` carries no query.
    query: query.filter(q => !q.is_empty()).map(StringView::to_owned),
    fragment: fragment.map(StringView::to_owned),
  }
}
