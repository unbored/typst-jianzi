# typst-jianzi

将 JianziNote 编译成 WASM，在 Typst 文档中生成单个内联减字。第一版仅支持自然输入（含自然解析器兼容的公式）、固定黑色 SVG，以及初始化时配置的普通字符 fallback 字体。

## 构建

需要 CMake 3.21+、Ninja、Emscripten、vcpkg、wasi-stub，以及用于验证的 Typst 0.13+。先初始化子模块，并将外部产出的 StrokeDesc v2 字库放入 `assets/libraries/<style>.cbor`；至少需要 `kai.cbor`。

本机 PowerShell 示例：

```powershell
git submodule update --init --recursive
./scripts/build.ps1 -Emsdk D:/tools/emsdk -VcpkgRoot D:/vcpkg `
  -WasiStub D:/tools/wasi-stub/wasi-stub.exe -Typst D:/tools/typst/typst.exe
```

脚本自动设置 SDK 的 Python、Node 和工具链环境变量，依次配置、编译、执行 wasi-stub、检查导入、运行 Typst 测试。需要只构建时可使用 `-SkipTests`。也可以设置 `EMSDK`、`EMSCRIPTEN_ROOT`、`EMSDK_PYTHON`、`EMSDK_NODE`、`VCPKG_ROOT`、`WASI_STUB`、`TYPST` 后直接使用 `cmake --preset wasm-release`、`cmake --build --preset wasm-release`、`ctest --preset wasm-release`。

最终产物是 `assets/jianzinote.wasm` 和自动生成的 `assets/styles.typ`；原始 WASM 保存在 `build/wasm-release/wasm/`。最终 WASM、字库和风格表均由本地或发布流程提供，暂不提交 Git。可以通过 `-DJIANZI_LIBRARY_DIR=<目录>` 从另一个指定目录组装包内字库，公开 Typst API 仍只允许选择包内风格。

在 VS Code 中构建时，推荐使用不提交 Git 的 `CMakeUserPresets.json`，创建继承 `wasm-release` 的本机 preset（例如 `wasm-local`），将 SDK、vcpkg、Typst 等路径放在该 preset 的 `environment` 中，并按需要显式指定 `CMAKE_MAKE_PROGRAM` 为 Ninja 的路径。不要仅依赖 `.vscode/settings.json` 中的 `cmake.environment` 来展开 preset 的 `$env{...}`：编辑器可能在应用这些覆盖之前就完成了 preset 展开。保存后重载窗口，选择本机 configure/build/test preset；命令行也可使用 `cmake --preset wasm-local`、`cmake --build --preset wasm-local` 和 `ctest --preset wasm-local`。

Windows 本机 preset 还应在 `environment.PATH` 前置 Emscripten 自带 Python、Node 及 Ninja 的目录，并保留 `$penv{PATH}`。vcpkg 的子进程会过滤部分环境变量，不能只设置 `EMSDK_PYTHON`、`EMSDK_NODE`；否则编译器检测中的 `emcc.exe -v` 可能调用到 Microsoft Store 的 Python 占位程序。

## 使用

```typst
#import "jianzi.typ": init
#let jianzi = init(style: "kai")
#set text(size: 16pt)

正文 #jianzi("大九挑七")，#jianzi("名十一中食抹一")。
#jianzi("(大/九)") // 公式使用完整的外层括号
#text(size: 24pt)[#jianzi("大九")]
#text(baseline: 2pt)[#jianzi("大九")]
```

`init()` 默认使用 `kai`；`init()` 与 `init-track()` 的 `fallback-fonts` 默认值均为 `auto`，按所选 `style` 使用构建时生成的字体列表。`fallback-fonts` 也支持一个字体名或非空列表，自定义值完整替换该风格的默认列表。字体需要安装在 Typst 运行环境中，不随包提供。

默认 fallback 顺序：

- `kai`：`Kaiti TC` → `Kaiti SC` → `STKaiti` → `KaiTi`。
- `song`：`Songti SC` → `Songti TC` → `STSong` → `SimSun` → `Noto Serif CJK SC` → `Noto Serif CJK TC`。

例如 `init(style: "song")` 自动选宋体，`init(style: "song", fallback-fonts: "SimSun")` 则只使用宋体 SimSun。原有导出 `recommended-fallback-fonts` 仍表示本次构建的 `kai` 字体列表，兼容已有调用；它不代表全部风格的默认值。跨平台列表中的字体若未安装，Typst 仍可能产生 unknown font family 提醒，可显式传入本机已有字体。

### 构建时定制默认字体

配置位于 `cmake/fallback-fonts.cmake`，使用 CMake 缓存变量 `JIANZI_FALLBACK_FONTS_<风格名>`，多个字体以英文分号分隔。构建环境初始化后，可覆盖默认值：

```powershell
cmake --preset wasm-release "-DJIANZI_FALLBACK_FONTS_kai=STKaiti;KaiTi" `
  "-DJIANZI_FALLBACK_FONTS_song=STSong;SimSun"
cmake --build --preset wasm-release
```

以后加入 `newstyle.cbor`，可用 `-DJIANZI_FALLBACK_FONTS_newstyle=字体一;字体二` 定制；也可在配置文件里新增相应变量。未配置的风格使用 `JIANZI_FALLBACK_FONTS_DEFAULT` 的通用衬线字体列表。缓存变量会保留前次配置，修改文件中的初始值不会覆盖已有缓存；请用 `-D` 显式更新，或清除对应缓存后重新配置。

CMake 把已打包风格及其字体列表一起生成到 `assets/styles.typ`，发布时随包安装；不要直接修改生成文件，也不需要为新增字体重新编译 C++。空字体列表或空白字体名会在配置阶段报错。

公式兼容遵循 JianziNote 自然解析器的约定：整个输入用一对外层括号包住，例如 `"(大/九)"`；没有完整外层括号的字符串按自然输入处理。

自然分词会比较完整候选方案，依次减少未知字符、分词数量、非修饰词数量。例如字库保留“绰勾”和“勾踢”但没有“绰勾踢”时，仍可直接输入“绰勾踢”，自动按“绰＋勾踢”组合。`tests/natural.typ` 展示并验证该行为；这与注释 track 的整体词切分是独立功能。

渲染函数只接收一个字符串：空输入返回 `none`；可渲染减字返回一个随当前字号缩放的方形 inline box；单个未知字符用配置字体显示普通文本；组合中的未知部分返回方框带叉的 1em 占位盒，并输出含原始输入和缺失名称的非致命 warning。减字采用参考字体的固定基线和 1em 字位，用户调整使用普通的 `text(size: ...)` 和 `text(baseline: ...)`。SVG 为黑色，fallback 文本会继承文字颜色。内联图片不参与字体连字、字距等 shaping。

编译示例：

```powershell
D:/tools/typst/typst.exe compile --root . examples/basic.typ build/basic.pdf
```

## 附属 track 适配器

少数笔画会超出标准字位。SVG 视口按路径范围扩展并补偿绘制位置，避免底部等边缘被裁切；字号、基线和 `1em` 排版字位保持不变。更新此实现时须同时重新构建 WASM，不能只复制 Typst 入口。

Typst 暂无原生自定义 warning 接口，缺失组件的提醒通过空文本的不存在字体诊断实现，因此控制台会带有 `unknown font family: [jianzi warning] ...` 前缀。这不会阻止生成文档，也不依赖用户安装某种占位字体；方框和叉均使用矢量线条绘制。此容错仅针对 `missing` 状态，解析错误、无效配置及 WASM 调用失败仍会报错。

`init-track(style: "kai", fallback-fonts: auto, height: 2em)` 初始化单字渲染器，返回不依赖简谱包的描述字典：

```typst
#import "jianzi.typ": init-track
#let adapter = init-track()
```

字典提供 `parse`、`render-item`、默认 `height: 2em` 和 `gap: 0em`，可直接注册到支持此协议的排版包。不同音符下的减字盒之间不额外留最小间隙，但仍保留盒宽避让并跟随旋律对齐；`g[...]` 内部成员间距不变：

可用 `init-track(height: 1.8em)` 调整整体高度。接入 `jianpu` 时，`em` 相对于简谱字号；也可传入 `24pt` 等绝对长度。宽度随高度等比缩放，单字注释仍为普通减字的一半大小。

````typst
#let qin-score = jianpu.with(tracks: (jianzi: adapter))
#qin-score(
  ```melody
  1 2 3 4 |
  ```,
  ```jianzi
  大九挑七 a[琴] g1[大九,a[琴九]] _
  ```,
)
````

语法约定：

字库 alias 可显式声明注释自然组合，例如 `{alias: "泛起", glyph: "", natural: true}`。track 将名称视为完整单元，核心则跳过该记录、自然解析名称本身，不进行自引用替换。只有启用 `natural: true` 才允许空目标，而且此时目标必须为空；未声明的空目标仍报错。kai 已配置“泛起、泛止、游吟”，因此直接写 `a[泛起]`、`a[游吟]` 即可，不必加引号；“急吟”等默认仍拆开。原有非空目标 alias 的替换和类型语义保持不变。

- 顶层以空白分隔，一项对应一个音符；`_` 跳过一个音符，独立 `|` 只帮助阅读。
- 顶层中文句号 `。` 自动并入前一项，不消耗新音符位置。`大九。`、`大九 。` 均等同于 `g[大九,。]`；已有横向组直接追加句号，如 `g1[琴,大九]。` 等同于 `g1[琴,大九,。]`，原参考索引保持不变。前项是 `a[...]` 时保留注释列，将整列与句号横向成组。开头或 `_` 后的句号会报错。
- 已在 `g[...]` 或 `a[...]` 内的句号按普通字符处理，不触发自动归组。例如 `g[大九,。]` 的句号是横向成员，`a[琴。]` 的句号是竖排注释成员。
- `a[甲]` 是半高、贴底的单字注释；`a[甲乙]` 从上到下竖排，最多四个单元。内容按当前风格字库的减字名称和 alias 从左到右最长匹配，未匹配处取单字。`a[]` 内不允许空格。
- 括号算式整体作为一个单元，例如 `a[琴(大/九)甲]` 是三个竖排单元；alias 即使展开为算式，也不再拆分。单引号界定一个自然输入组合：`a['游吟']` 是一个单元，`a[上'游吟'九]` 是三个单元。单引号不可嵌套、无转义且内容不得为空；旧写法 `a[('游吟')]` 仍有效。引号段先整体识别，内部括号和逗号不作为 track 分隔符，但内容仍须符合自然输入规则，且 `a[]` 内依然禁止空白。
- 英文逗号将相邻项横向合组，默认以第一项为定位点。`大九,a[琴九],六,a[甲]` 等同于 `g[大九,a[琴九],六,a[甲]]`，整体仅占一个音符位置。逗号两侧可留空白。
- `a[]` 先按英文逗号分列，再在各列内匹配名称、竖排，最多每列四个单元。`a[甲乙,丙丁]` 横排“甲乙”和“丙丁”两列；`a[下九,吟]` 等同于 `a[下九],a[吟]`。单单元列半高贴底，多单元列占满盒高，各列独立缩放，默认以第一列为定位点。
- `a{琴九 六,七 _ 甲}` 为连续音符的注释作用域，等同于 `a[琴九] a[六],a[七] _ a[甲]`；空格仍分隔音符位置，逗号合并完整的注释列，而非列内的单个单元。`a{上九 就下十八,'游吟'}` 等同于 `a[上九] a[就下十八],a['游吟']`。`_` 仍跳过一个位置，`gN[]` 的定位点保持不变。作用域不用作横向组成员。
- 单个音符位置优先写 `a[]`（包括多列），跨多个音符位置才用 `a{...}`。跟在普通减字后面的注释仍保留 `大九,a[吟]`，不要把其中的 `a[]` 与后续位置合并，以保持主减字和附注的关系直观。
- `g1[甲,乙]` 横排，以第二个成员作为参考；索引从 `0` 起算，`g[甲,乙]` 等同于 `g0[甲,乙]`。
- `a[]` 可嵌套在 `g[]` 中（包括多列注释）；`a[]` 内也可用 `gN[]` 明确组合边界或选择参考成员。横向组合按实际子盒宽度递归计算定位点。
- `g[]` 成员两侧可留空白，`a[]` 内则严格禁止空白。空成员、中文逗号、组内 `_`、索引越界和括号不匹配会报错。旧谱中 `a[上,九]` 应迁移为 `a[上九]`。

`(adapter.parse)(source)` 返回语义数据数组，`none` 表示占位。`(adapter.render-item)(data)` 必须在 Typst context 内调用，返回 `(body: box, anchor-x: length)`；它完成 SVG/fallback 混合排版，盒高固定为内部基准 `20pt`，锚点是相对盒左缘的缩放前坐标。使用者通常只需要将适配器交给简谱包。

简谱包按 `height` 缩放整个盒子及锚点。单字注释填充下半部，宽度为缩小后的实际宽度；多字注释占完整高度，竖向间隙为基准盒高的 `0.04` 倍。横向组内成员按盒宽紧邻排列，不额外添加间隙。fallback 与 SVG 使用相同字号及 em 字位，保留原生字宽，不按笔画边界逐字放大。基础单字 `init()` 接口保持不变。

## 打包

```powershell
cmake --install build/wasm-release --prefix build/package
```

打包目录包含 Typst 入口、清单、许可证、处理后的 WASM、风格表和 CBOR。源码子模块和中间产物不进入包。字库风格名使用小写 ASCII 字母、数字、`-`、`_`，以字母开头；增加字库后重新构建会更新白名单。

架构约定与限制见 [docs/architecture.md](docs/architecture.md)。

本机已通过 Typst 0.14.2 的完整集成测试，以及官方 Typst 0.13.0 的 ABI、内联排版和打包入口验证。Web App 与其他平台仍待验证。
