#let base = plugin("../assets/jianzinote.wasm")
#let library = cbor("../assets/libraries/kai.cbor")
#assert(not ("绰勾踢" in library.glyphs))
#assert("绰勾" in library.glyphs and "勾踢" in library.glyphs)
#let instance = plugin.transition(base.init, cbor.encode(library))
#let render(input) = cbor(instance.render_natural(bytes(input)))
#let composed = render("绰勾踢")
#assert.eq(composed.status, "renderable")
#assert.eq(composed, render("(绰/勾踢)"))
#assert.eq(render("绰勾"), render("(绰勾)"))
#assert.eq(render("勾踢"), render("(勾踢)"))
#assert.eq(render("名九绰勾踢一"), render("((名&九)^(绰/(勾踢*一)))"))
#assert.eq(render("龘").status, "fallback")
#let no-annotation-aliases = library
#{ no-annotation-aliases.aliases = library.aliases.filter(entry => not entry.at("natural", default: false)) }
#let ordinary = plugin.transition(base.init, cbor.encode(no-annotation-aliases))
#for name in ("泛起", "泛止", "游吟", "泛起吟") {
  assert.eq(instance.render_natural(bytes(name)), ordinary.render_natural(bytes(name)))
}

// A locally longer word must not leave an unknown suffix when a complete
// alternative exists. Both glyph and alias names participate in the search.
#let derived = library
#{
  derived.aliases += (
    (alias: "探测", glyph: "大", type: "Other"),
    (alias: "测试", glyph: "九", type: "Other"),
    (alias: "探", glyph: "一", type: "Other"),
  )
}
#let alternate = plugin.transition(base.init, cbor.encode(derived))
#assert.eq(alternate.render_natural(bytes("探测试")), alternate.render_natural(bytes("(探/测试)")))

#import "../jianzi.typ": init
#let jianzi = init()
#set text(size: 20pt)

自然输入：#jianzi("绰勾踢")

显式算式：#jianzi("(绰/勾踢)")

保留字形：#jianzi("绰勾") #jianzi("勾踢")
