#import "../jianzi.typ": init-track

#set page(width: 160mm, height: auto, margin: 12mm)
#set text(font: "STKaiti", size: 16pt)
#let adapter = init-track(fallback-fonts: ("STKaiti", "KaiTi"))
#assert.eq(adapter.height, 2em)
#assert.eq(adapter.gap, 0em)
#assert.eq(init-track(height: 1.8em).height, 1.8em)
#assert.eq(init-track(height: 24pt).height, 24pt)
#let parse = adapter.parse
#let render-item = adapter.render-item
#let items = parse("大九 a[琴] a[('大九')琴九甲] g1[大九,a[琴九]] _ | g[琴,大九]")
#assert.eq(items.len(), 6)
#assert.eq(items.at(4), none)
#assert.eq(items.at(3).reference, 1)
#assert.eq(items.at(5).reference, 0)
#assert.eq(parse("g[ 大九, a[琴九] ]\n_ | 九").len(), 3)
#assert.eq(parse("大九。"), parse("大九 。"))
#assert.eq(parse("大九。"), parse("g[大九,。]"))
#assert.eq(parse("g1[琴,大九]。"), parse("g1[琴,大九,。]"))
#assert.eq(parse("g1[琴,大九] 。"), parse("g1[琴,大九,。]"))
#assert.eq(parse("a[琴九]。"), parse("g[a[琴九],。]"))
#assert.eq(parse("大九。。九"), parse("g[大九,。,。] 九"))
#assert.eq(parse("大九 |\n。 九").len(), 2)
#let grouped-period = (kind: "normal", text: "。")
#assert.eq(parse("g[大九,。]").first().members.last(), grouped-period)
#let annotation-period = parse("a[琴。]").first()
#assert.eq(annotation-period.kind, "annotation")
#assert.eq(annotation-period.members.last(), grouped-period)
#assert.eq(parse("g1[大九,a[琴。]]").first().reference, 1)
#assert.eq(parse("g1[大九,a[琴。]]").first().members.last(), annotation-period)

// Whitespace advances score slots; commas merge within a slot at either size.
#assert.eq(parse("大九,a[琴九],六,a[甲]"), parse("g[大九,a[琴九],六,a[甲]]"))
#assert.eq(parse("大九, a[琴九] , 六"), parse("g[大九,a[琴九],六]"))
#assert.eq(parse("大九, 。 , a[琴]"), parse("g[大九,。,a[琴]]"))
#assert.eq(parse("a{琴九 六,七 _ | 甲}"), parse("a[琴九] a[六],a[七] _ a[甲]"))
#assert.eq(parse("a{琴 a{九 六} 甲}"), parse("a[琴] a[九] a[六] a[甲]"))
#assert.eq(parse("a[琴,九]"), parse("a[琴],a[九]"))
#assert.eq(parse("a[琴,九]").first().members.len(), 2)
#assert.eq(parse("a[琴九]").first().members.len(), 2)
#assert.eq(parse("a[琴(大/九)甲]").first().members.map(member => member.text), ("琴", "(大/九)", "甲"))
#assert.eq(parse("a[琴((大/九)&七)甲]").first().members.at(1).text, "((大/九)&七)")
#assert.eq(parse("a[琴掐撮三声甲]").first().members.at(1).text, "掐撮三声")
#assert.eq(parse("a[琴绰勾踢甲]").first().members.map(member => member.text), ("琴", "绰勾", "踢", "甲"))
#assert.eq(parse("a[甲乙]").first().members.map(member => member.text), ("甲", "乙"))
#assert.eq(parse("a{琴(大/九)甲 六,七}"), parse("a[琴(大/九)甲] a[六],a[七]"))
#assert.eq(parse("a{上九 就下十八,('游吟')}"), parse("a[上九] a[就下十八],a[('游吟')]"))
#assert.eq(parse("a{下九,吟}"), parse("a[下九],a[吟]"))
#assert.eq(parse("a[下九,吟]"), parse("a{下九,吟}"))
#assert.eq(parse("a['游吟']"), parse("a[('游吟')]"))
#assert.eq(parse("a[游吟]").first().members, ((kind: "normal", text: "游吟"),))
#assert.eq(parse("a[泛起泛止游吟]").first().members.map(member => member.text), ("泛起", "泛止", "游吟"))
#assert.eq(parse("a[急吟]").first().members.len(), 2)
#assert.eq(parse("a[上'游吟'九]"), parse("a[上('游吟')九]"))
#assert.eq(parse("a['游吟','泛起']"), parse("a[('游吟'),('泛起')]"))
#assert.eq(parse("a{上九 就下十八,'游吟'}"), parse("a{上九 就下十八,('游吟')}"))
#assert.eq(parse("a['吟''猱']").first().members.len(), 2)
#assert.eq(parse("a{'游吟'九 上'泛起'}"), parse("a['游吟'九] a[上'泛起']"))
#assert.eq(parse("a[上('游吟'/九)甲]").first().members.at(1).text, "('游吟'/九)")
#assert.eq(parse("a[甲,乙,丙,丁,戊]").first().members.len(), 5)
#assert.eq(parse("a[甲乙,丙丁]"), parse("a[甲乙],a[丙丁]"))
#assert.eq(parse("a[琴(大/九),掐撮三声甲]"), parse("a[琴(大/九)],a[掐撮三声甲]"))
#assert.eq(parse("g1[大九,a[下九,吟]]").first().members.at(1), parse("a[下九,吟]").first())
#assert.eq(parse("大九,a[吟] a{上九 就下十八,('游吟')}"),
  parse("大九,a[吟] a[上九] a[就下十八],a[('游吟')]"))
#assert.eq(parse("a{g1[琴九,六]}"), parse("g1[a[琴九],a[六]]"))

#context {
  let rendered = items.filter(item => item != none).map(render-item)
  for item in rendered {
    let bounds = measure(item.body)
    assert.eq(bounds.height, 20pt)
    assert(item.anchor-x > 0pt and item.anchor-x < bounds.width)
  }
  let normal = render-item(parse("大九").first())
  for source in ("大九", "a[琴九]", "g1[琴,大九]") {
    let original = render-item(parse(source).first())
    let punctuated = render-item(parse(source + "。").first())
    assert.eq(punctuated.anchor-x, original.anchor-x)
    assert(measure(punctuated.body).width > measure(original.body).width)
    assert.eq(measure(punctuated.body).height, 20pt)
    punctuated.body
  }
  let overhanging = render-item(parse("散勾一").first())
  assert.eq(measure(overhanging.body), measure(normal.body))
  let missing = render-item(parse("大龘").first())
  assert.eq(measure(missing.body), measure(normal.body))
  for source in ("a[('大龘')]", "a[('大九')('大龘')]", "g1[大九,大龘]") {
    let item = render-item(parse(source).first())
    assert.eq(measure(item.body).height, 20pt)
    item.body
  }
  for source in ("琴", "甲") {
    let fallback = render-item(parse(source).first())
    assert.eq(measure(fallback.body).width, measure(normal.body).width)
  }
  let mixed = render-item(parse("g[大九,琴]").first())
  assert.eq(measure(mixed.body).width, 20pt * 2)
  let annotation = render-item(parse("a[('大九')]").first())
  assert.eq(measure(annotation.body).width, measure(normal.body).width / 2)
  let first = render-item(parse("g[大九,琴]").first())
  let second = render-item(parse("g1[大九,琴]").first())
  assert.eq(measure(first.body).width, measure(second.body).width)
  assert(second.anchor-x > first.anchor-x)
  assert.eq(first.anchor-x, 10pt)
  assert.eq(second.anchor-x, 30pt)
  let annotation-row = render-item(parse("a[琴,九]").first())
  assert.eq(measure(annotation-row.body).width, 20pt)
  assert.eq(annotation-row.anchor-x, 5pt)
  let referenced-row = render-item(parse("a[g1[琴,九]]").first())
  assert.eq(referenced-row.anchor-x, 15pt)
  for source in ("a['游吟']", "a[上'游吟'九]", "a['泛起','游吟']", "a[琴(大/九)甲]", "a[琴掐撮三声甲]", "大九,a[琴,九],六,a[甲]") {
    let item = render-item(parse(source).first())
    assert.eq(measure(item.body).height, 20pt)
    item.body
  }
  for source in (
    "a[('大九')九]", "a[('大九')九('大九')]", "a[('大九')九('大九')九]",
    "a[琴甲]", "a[琴甲琴]", "a[琴甲琴甲]",
  ) {
    let item = render-item(parse(source).first())
    assert.eq(measure(item.body).height, 20pt)
  }
  stack(dir: ttb, spacing: 8pt, ..rendered.map(item => item.body))
}
