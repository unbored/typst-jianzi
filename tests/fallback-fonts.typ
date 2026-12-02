#import "../jianzi.typ": init, init-track, recommended-fallback-fonts, resolve-fallback-fonts
#import "../assets/styles.typ": bundled-styles, bundled-fallback-fonts

#assert.eq(bundled-fallback-fonts.keys().sorted(), bundled-styles.sorted())
#assert.eq(recommended-fallback-fonts, bundled-fallback-fonts.at("kai"))
#for style in bundled-styles {
  let fonts = bundled-fallback-fonts.at(style)
  assert(fonts.len() > 0)
  assert.eq(resolve-fallback-fonts(style, auto), fonts)
  assert.eq(resolve-fallback-fonts(style, "KaiTi"), ("KaiTi",))
  assert.eq(resolve-fallback-fonts(style, ("STKaiti", "KaiTi")), ("STKaiti", "KaiTi"))
  let render = init(style: style)
  [#style: #render("琴")]
  let track = init-track(style: style)
  assert.eq(track.height, 2em)
}

Style-specific fallback tests passed.
