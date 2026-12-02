#import "assets/styles.typ": bundled-styles, bundled-fallback-fonts
#import "track.typ": make-track

#let recommended-fallback-fonts = bundled-fallback-fonts.at("kai")

#let resolve-fallback-fonts(style, fallback-fonts) = {
  assert(type(style) == str, message: "jianzi: style must be a string")
  assert(style in bundled-styles, message: "jianzi: unknown style '" + style + "'")
  let configured = if fallback-fonts == auto { bundled-fallback-fonts.at(style) } else { fallback-fonts }
  let fonts = if type(configured) == str { (configured,) } else { configured }
  assert(type(fonts) == array, message: "jianzi: fallback-fonts must be a font name or array")
  assert(fonts.len() > 0, message: "jianzi: fallback-fonts must not be empty")
  for font in fonts {
    assert(type(font) == str and font.trim() != "", message: "jianzi: invalid fallback font name")
  }
  fonts
}

#let initialize-renderer(style: "kai", fallback-fonts: auto) = {
  let fonts = resolve-fallback-fonts(style, fallback-fonts)
  let base = plugin("assets/jianzinote.wasm")
  let instance = plugin.transition(
    base.init,
    read("assets/libraries/" + style + ".cbor", encoding: none),
  )
  let metrics = cbor(instance.metrics())
  let render(input) = {
    assert(type(input) == str, message: "jianzi: input must be a string")
    let result = cbor(instance.render_natural(bytes(input)))
    if result.status == "empty" {
      none
    } else if result.status == "fallback" {
      text(font: fonts, fallback: false, result.text)
    } else if result.status == "missing" {
      context {
        let em = text.size
        let stroke = 0.04em
        let warning = "[jianzi warning] " + input + ": missing components: " + result.names.join(", ")
        box(width: metrics.advance * em, height: em,
          baseline: metrics.descent * em + text.baseline)[
          // Typst has no custom warning hook; an empty font probe emits a
          // non-fatal diagnostic without adding visible text or box width.
          #text(font: warning, "")
          #place(top + left, dx: stroke / 2, dy: stroke / 2,
            rect(width: em - stroke, height: em - stroke, stroke: stroke))
          #place(top + left, dx: 0.2em, dy: 0.2em,
            line(end: (0.6em, 0.6em), stroke: stroke))
          #place(top + left, dx: 0.2em, dy: 0.8em,
            line(end: (0.6em, -0.6em), stroke: stroke))
        ]
      }
    } else if result.status == "renderable" {
      context {
        let em = text.size
        let bounds = result.bounds
        box(
          width: metrics.advance * em,
          height: em,
          baseline: metrics.descent * em + text.baseline,
          place(top + left, dx: bounds.left * em, dy: bounds.top * em,
            image(result.svg, format: "svg", width: bounds.width * em,
              height: bounds.height * em, alt: input)),
        )
      }
    } else {
      panic("jianzi: unknown render status")
    }
  }
  (render: render, metrics: metrics)
}

#let init(style: "kai", fallback-fonts: auto) = {
  initialize-renderer(style: style, fallback-fonts: fallback-fonts).render
}

// The track adapter reuses the same initialized renderer as the single-item API.
#let init-track(style: "kai", fallback-fonts: auto, height: 2em) = {
  assert(type(height) == length, message: "jianzi: track height must be a length")
  let renderer = initialize-renderer(style: style, fallback-fonts: fallback-fonts)
  // Include natural:true annotation-only alias names here. The core excludes
  // those records from replacement and natural-token candidates.
  let library = cbor("assets/libraries/" + style + ".cbor")
  let names = (library.glyphs.keys() + library.at("aliases", default: ()).map(entry => entry.alias))
    .dedup().filter(name => name != "").sorted(key: name => -name.len())
  (..make-track(renderer.render, renderer.metrics.descent, names: names), height: height, gap: 0em)
}
