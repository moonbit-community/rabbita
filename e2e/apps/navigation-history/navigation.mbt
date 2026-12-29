///|
using @rabbita {type Cmd, type Emit, type Html, type Val}

///|
using @html {a, button, div, h1, p}

///|
#derive(Eq)
priv struct Model {
  location : String
  count : Int32
  routing : Bool
  disabled : Bool
  request : String
}

///|
priv enum Msg {
  PushFirst
  ReplaceSecond
  GoBack
  GoForward
  Increment
  ToggleRouting
  ToggleDisabled
  UrlChanged(@url.Url)
  UrlRequest(@url.UrlRequest)
}

///|
fn location_label(url : @url.Url) -> String {
  let query = match url.query {
    Some(value) => "?\{value}"
    None => ""
  }
  let fragment = match url.fragment {
    Some(value) => "#\{value}"
    None => ""
  }
  "/" + url.path + query + fragment
}

///|
fn current_location() -> String {
  location_label(try! @url.parse(@dom.window().current_url()))
}

///|
fn update(model : Model, message : Msg, _ : Emit[Msg]) -> (Model, Cmd) {
  match message {
    PushFirst => (model, @nav.push_url("/first?from=push"))
    ReplaceSecond => (model, @nav.replace_url("/second?from=replace"))
    GoBack => (model, @nav.back())
    GoForward => (model, @nav.forward())
    Increment => ({ ..model, count: model.count + 1, }, @rabbita.none)
    ToggleRouting =>
      ({ ..model, routing: !model.routing, request: "", }, @rabbita.none)
    ToggleDisabled => ({ ..model, disabled: !model.disabled, }, @rabbita.none)
    UrlRequest(Internal(url)) =>
      (
        { ..model, request: "internal \{location_label(url)}", },
        @nav.push_url(url.to_string()),
      )
    // Recorded instead of followed, so the test page stays loaded.
    UrlRequest(External(href)) =>
      ({ ..model, request: "external \{href}", }, @rabbita.none)
    UrlChanged(url) =>
      ({ ..model, location: location_label(url), }, @rabbita.none)
  }
}

///|
fn subscriptions(model : Model, emit : Emit[Msg]) -> @sub.Sub {
  @sub.batch([
    @sub.on_url_changed(emit.map(url => UrlChanged(url))),
    if model.routing {
      @sub.on_url_request(emit.map(request => UrlRequest(request)))
    } else {
      @sub.none
    },
  ])
}

///|
/// A link that cancels its own click while `disabled`, as RUI links do.
fn cancellable_link(disabled : Bool) -> Html {
  let attrs = @html.Attrs::build()
  if disabled {
    ignore(
      attrs
      .aria_disabled("true")
      .on_click(event => {
        event.prevent_default()
        @rabbita.none
      }),
    )
  }
  a(href="/cancelled", attrs~, "Cancellable link")
}

///|
fn app() -> Val[Html] {
  let (model, emit) = @rabbita.create_state(
    {
      location: current_location(),
      count: 0,
      routing: false,
      disabled: false,
      request: "",
    },
    update~,
    subscriptions~,
  )
  model.view(model => {
    div <| [
      h1("Navigation and history"),
      p(id="location", model.location),
      p(id="preserved-count", "count: \{model.count}"),
      button(on_click=emit(Increment), "Increment preserved state"),
      button(on_click=emit(PushFirst), "Push first URL"),
      button(on_click=emit(ReplaceSecond), "Replace with second URL"),
      button(on_click=emit(GoBack), "Go back"),
      button(on_click=emit(GoForward), "Go forward"),
      button(on_click=emit(ToggleRouting), "Toggle link routing"),
      button(on_click=emit(ToggleDisabled), "Toggle disabled link"),
      p(id="routing", "routing: \{model.routing}"),
      p(id="request", model.request),
      div <| [
        a(href="/linked", "Plain link"),
        a(href="/login?next=https://example.com/a?b=1#top", "Nested URL link"),
        a(href="https://example.com/elsewhere", "External link"),
        a(href="mailto:team:rabbita@example.com", "Mail link"),
        a(href="/blank", target=Blank, "New tab link"),
        a(href="/report", download="report.html", "Download link"),
        cancellable_link(model.disabled),
      ],
    ]
  })
}
