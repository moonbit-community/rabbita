///|
test "static HTML serialization escapes text and attributes without a DOM" {
  inspect(
    @html.div(title="\"<&>'", "<script>alert(1)</script> & 文本").render_to_string(),
    content=(
      #|<div title="&quot;&lt;&amp;&gt;&#39;">&lt;script&gt;alert(1)&lt;/script&gt; &amp; 文本</div>
    ),
  )
}

///|
test "static HTML serialization preserves form values and omits handlers" {
  let input = @html.input(
    value="\"<&>",
    checked=true,
    attrs=@html.Attrs::build().disabled(false),
    on_input=_ => @rabbita.none,
  ).render_to_string()
  assert_true(input.has_prefix("<input"))
  assert_true(input.contains("value=\"&quot;&lt;&amp;&gt;\""))
  assert_true(input.contains(" checked"))
  assert_false(input.contains("disabled"))
  assert_false(input.contains("oninput"))
  assert_false(input.contains("</input>"))
  inspect(
    @html.textarea(value="<tag> & text", "ignored").render_to_string(),
    content="<textarea>&lt;tag&gt; &amp; text</textarea>",
  )
}

///|
test "static HTML serialization evaluates memoized children once per call" {
  let calls = Ref(0)
  let html = @html.div([
    @html.memo(7, value => {
      calls.val += 1
      @html.span("memo \{value}")
    }),
    @html.span("tail"),
  ])
  assert_eq(calls.val, 0)
  inspect(
    html.render_to_string(),
    content="<div><span>memo 7</span><span>tail</span></div>",
  )
  assert_eq(calls.val, 1)
}

///|
test "node with namespace_uri creates a namespaced element" {
  let svg_ns = "http://www.w3.org/2000/svg"
  let svg = @html.node(
    "svg",
    @html.Attrs::build().attribute("viewBox", "0 0 10 10"),
    [
      @html.node(
        "circle",
        @html.Attrs::build().attribute("r", "4"),
        ([] : Array[@html.Html]),
        namespace_uri=svg_ns,
      ),
    ],
    namespace_uri=svg_ns,
  )
  guard svg.to_virtual_dom() is @vdom.Elem(tag, _, _, namespace_uri~) else {
    fail("expected an element")
  }
  inspect(tag, content="svg")
  debug_inspect(
    namespace_uri,
    content=(
      #|Some("http://www.w3.org/2000/svg")
    ),
  )
  let plain = @html.node("div", @html.Attrs::build(), ([] : Array[@html.Html]))
  guard plain.to_virtual_dom() is @vdom.Elem(_, _, _, namespace_uri~) else {
    fail("expected an element")
  }
  debug_inspect(
    namespace_uri,
    content=(
      #|None
    ),
  )
  inspect(
    svg.render_to_string(),
    content=(
      #|<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><circle r="4"></circle></svg>
    ),
  )
}

///|
test "Attrs::on and Attrs::property can be used from outside the package" {
  let attrs = @html.Attrs::build()
    .on("pointerdown", _ => @rabbita.none)
    .on("wheel", _ => @rabbita.none)
    .property("value", @variant.String("x"))
  inspect(
    @html.node("input", attrs, ([] : Array[@html.Html])).render_to_string(),
    content=(
      #|<input value="x">
    ),
  )
}
