///|
/// Decorative icon: callers must provide the semantic label on the enclosing
/// control. `size` is a CSS length for the layout box, independent of `view_box`.
pub fn ui_icon(
  path : String,
  view_box~ : String = "0 0 24 24",
  fill~ : String = "none",
  stroke~ : String = "currentColor",
  stroke_width~ : Int32 = 2,
  size~ : String = "1rem",
) -> @html.Html {
  @html.span(
    style=[
      UiBoxSizing,
      "display:inline-flex;width:\{size};height:\{size};flex:none;align-items:center;justify-content:center;pointer-events:none",
    ],
    attrs=@html.Attrs::build().aria_hidden("true"),
    @svg.svg(
      width=16,
      height=16,
      view_box~,
      style=["display:block;width:100%;height:100%"],
      [
        @svg.path(
          d=path,
          fill~,
          stroke~,
          stroke_width~,
          attrs=@svg.Attrs::build()
            .stroke_linecap("round")
            .stroke_linejoin("round"),
        ),
      ],
    ),
  )
}

///|
pub fn ui_check_icon() -> @html.Html {
  ui_icon("M20 6 9 17l-5-5")
}

///|
pub fn ui_chevron_right_icon() -> @html.Html {
  ui_icon("m9 18 6-6-6-6")
}

///|
pub fn ui_chevron_left_icon() -> @html.Html {
  ui_icon("m15 18-6-6 6-6")
}

///|
pub fn ui_x_icon() -> @html.Html {
  ui_icon("M18 6 6 18M6 6l12 12")
}

///|
pub fn ui_chevron_down_icon() -> @html.Html {
  ui_icon("m6 9 6 6 6-6")
}

///|
pub fn ui_chevron_up_icon() -> @html.Html {
  ui_icon("m18 15-6-6-6 6")
}

///|
pub fn ui_minus_icon() -> @html.Html {
  ui_icon("M5 12h14")
}

///|
pub fn ui_search_icon() -> @html.Html {
  ui_icon("m21 21-4.3-4.3M19 11a8 8 0 1 1-16 0 8 8 0 0 1 16 0Z")
}

///|
pub fn ui_calendar_icon() -> @html.Html {
  ui_icon(
    "M8 2v4M16 2v4M3 10h18M5 4h14a2 2 0 0 1 2 2v13a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2Z",
  )
}
