# PageWeave

A MoonBit library for aligning extracted table pages by header, retaining source coordinates, and separating ambiguous records for review.

把月报、订单或分页清单拼在一起时，有两种错误很难从结果看出来。某页把“货号”和“件数”调换了位置，两个数字仍然都能填进去。每月最后一行的“合计”也可以正常参与求和，全年金额就多算了一遍。

PageWeave 先按明确的列名和别名对齐，再将可用明细与需要检查的原始行分开。输入是已经提取的二维文本表格，输出保留原页号、行号和列号。库本身不联网，不需要模型或第三方依赖。

**[查看对照实验与离线演示说明](EXPERIMENTS.md)**。在 12 张合成月表中，取消合计行规则会让明细总额从 8,394 元变成 16,788 元。可以在本地开关这条规则，点击复核项回到原表，也可以粘贴自己的表格。

## 离线核对一批表

1. 按下文的构建步骤生成离线页面，粘贴表格或导入 UTF-8 CSV。处理新批次时，可先在“我的表格”中载入已有的列名与合计规则模板。
2. 展开“逐页核对”。先看每个来源的输入、合并和待核行数，再检查表头异常。程序用每页原始数据行数核对两个列表，数量不符时暂停导出。计数相符只说明行数对得上，仍需判断列的含义是否正确。
3. 可以选一列校验十进制数、日期或空白。校验失败的明细进入待核。日期和数值允许空值。勾选“检查整行重复”后可在首次和再次出现的原行之间跳转，疑似重复的行继续保留在明细里。这两项是本批次的临时设置。
4. 分别导出明细和待核 CSV，或保存包含原始输入、逐页计数和全部重复提示的 JSON 报告。处理敏感数据时注意报告也包含文件名和原值。

## 用一张表看懂结果

目标字段依次为“编号、数量、备注”。调用方明确声明“货号”对应“编号”，“件数”对应“数量”。第 2 页的表头却是“件数、货号”。

| 输入位置 | 源数据 | 处理结果 |
| --- | --- | --- |
| 第 1 页第 2 行 | 0012，3，空字符串 | 编号 0012，数量 3，备注为空字符串 |
| 第 2 页第 2 行 | 5，0014 | 编号 0014 来自原第 2 列，数量 5 来自原第 1 列，备注缺列 |
| 第 2 页第 3 行 | 件数，货号 | 与本页表头完全相同，标记为疑似表头 |
| 第 2 页第 4 行 | 2 | 行宽错误，保留原行等待核对 |
| 第 2 页第 5 行 | 0，0015 | 编号 0015，数量 0，原行号仍为 5 |
| 第 3 页表头 | 编号，货号，数量 | 两个源列指向同一字段，整页隔离 |

## 快速运行

本地验证使用 MoonBit 1.0.0-rc3、moon 0.1.20261218 及 Node.js 22.23.2。安装 [MoonBit 工具链](https://www.moonbitlang.com/download/) 和 Node.js 22.12 或更新版本，在仓库根目录运行以下命令。

```sh
moon check
moon test
moon build
moon test --target js
moon build --target js
node run.mjs warehouse.json
node verify.mjs
```

如需生成单文件离线演示，继续运行以下命令，打开生成的 `pageweave-offline.html`。该文件内嵌编译后的 MoonBit 核心、示例和许可声明。构建脚本默认在 `~/.moon/lib/core` 查找标准库的许可证和 NOTICE，自定义安装路径可设置 `MOON_HOME`。

```sh
moon build --target js --release
node build-demo.js
node offline.test.js
```

默认示例有 7 条数据，保留 4 条明细，3 条数据和 1 条表头等待复核。命令行把计数写入标准错误，JSON 结果写入标准输出。也可以从标准输入读取。默认遇到复核项仍然输出结果，添加 `--strict` 后有复核项就返回退出码 1，输入无法解码时返回 2。

```sh
node run.mjs orders.json > orders-report.json
node run.mjs - --strict < statement.json
```

第二条命令故意返回 1。流水第 3 页只有一个未说明方向的“金额”列，程序不能替业务人员决定这是收入还是支出。

## 在 MoonBit 里调用

将此库作为依赖后，在使用方的 `moon.pkg` 中导入 `"jdbyygbmgz-star/pageweave"`。仓库使用本地构建即可运行，暂未发布到 Mooncakes。

```moonbit
let fields : Array[@pageweave.Field] = [
  { name: "编号", aliases: ["货号"], required: true },
  { name: "数量", aliases: ["件数"], required: true },
]
let pages : Array[@pageweave.Page] = [
  { number: 2, header: ["件数", "货号"], rows: [["5", "0014"], ["5", "合计"]] },
]
let result = @pageweave.align(fields, pages, markers=[
  { field: "编号", value: "合计" },
])
// result.records[0].cells[0] == Some({ text: "0014", column: 2 })
// result.review[0].reason == "review_marker"
```

## 输入和核对规则

- `fields` 定义输出顺序、非空唯一名称、显式别名和是否必须出现。必填限制作用于列，不校验某一格是否为空。名称按原文精确匹配。两个字段共用一个别名时，遇到该别名的页进入复核。
- `pages` 的 `number` 必须是唯一正整数，也可用工作表序号。每页第一行是表头。数据行、列编号从 1 开始计，第一条数据的行号为 2。单元格必须是字符串，不会把 0007 或长订单号转换成数值。
- 可选的 `markers` 仅在指定的目标字段中做整格精确匹配，例如“编号”等于“合计”。没有规则时不判断小计。普通备注出现“合计”不会触发编号列的规则。
- `records` 按输入顺序返回。单元格为 `{"text":"0014","column":2}`，缺失的可选列为 `null`，已提供的空字符串仍是实际单元格。相同订单的多条商品明细全部保留。
- `review` 包含原始内容副本、来源和原因。表头有误时，第 1 行说明原因，该页每一条数据单独标记为 `blocked_by_header`。统计明细数时只计算行号大于 1 的项。

| 复核范围 | 原因码 |
| --- | --- |
| 字段配置或页号无效 | `invalid_schema` · `invalid_page` · `duplicate_page` |
| 表头缺失、空列名或未知列 | `missing_header` · `empty_label` · `unknown_label` |
| 别名冲突、列重复或缺少必填列 | `ambiguous_label` · `duplicate_field` · `missing_required` |
| 表头阻断、行宽异常、重复表头、指定标记 | `blocked_by_header` · `wrong_width` · `possible_header` · `review_marker` |

## 复现实验与边界

[仓库清单](warehouse.json)、[订单明细](orders.json) 和 [银行流水](statement.json) 全部为合成数据。[独立核对脚本](verify.mjs) 会回查每个输出单元格的原位置，检查有无掉行或重复计入，再生成 12 个月的测试表。每月 100 条明细、1 行重复表头和 1 行合计。预期保留 1,200 条，隔离 24 条，明细总额为 839,400 分。金额由测试脚本用整数独立核算，库不会修改原值。

当前版本处理内存中的单层表头。它不读取 PDF、图片或 XLSX，不做 OCR、模糊列名推断、跨页断行拼接、日期转换或金额方向推断。若上游已把 0014 转成 14，库无法恢复丢掉的前导零。

[公开的分页表格整理需求](https://www.freelancer.com/projects/data-management/accurate-pdf-tables-excel-40880754)与[月表合并教程](https://www.xiaohongshu.com/explore/6b2c6c1a0000000014021eab)提供了问题背景。教程属于示例。未复制第三方数据或代码。与[按主键比较两个快照的 csv-reconcile](https://mooncakes.io/docs/WanderHY/csv-reconcile@0.4.0)及[校验字段约束的 MoonFriction](https://mooncakes.io/docs/Kleinrat/frictionless@0.44.6)相比，本库关注各页进入统一表结构前的列映射、逐格来源和错行隔离。

## 开发说明

本项目为原创实现。Codex 根据用户指定的业务方向辅助完成了案例检索、代码编写、样例构造、测试和文档整理。尚无生产数据验证。许可证为 [MIT](LICENSE)。

## 逐页核对

在输入 JSON 的顶层增加 `"audit": true`，或在 MoonBit 中对同一次合并调用 `audit_pages(pages, result)`。每个页号都列出已合并行数、待核数据行数、待核表头数和各类原因的次数。逐页比较 `accepted + held` 与原始数据行数即可发现差异。重复页号的异常计入同一组，空页也保留零计数。默认输出格式保持不变。

## 整行查重

传入 `"duplicates": true` 或调用 `find_duplicates(result.records)`，可以查出列对齐后所有值都相同的明细。每条提示会指出当前行和首次出现的页码、行号。缺列与空值分别比较，列顺序不影响结果。同一订单下的不同商品仍是独立明细。即使整行相同，也只提示，不删行、不改合计。只在需要时开启此项以控制内存用量。

## 可选的单元格校验

在输入中添加 `"checks":[{"field":"金额","kind":"decimal"},{"field":"交易日","kind":"date"}]`。字段必须用配置中的标准名。也可以向 MoonBit 的 `align` 传入 `checks`。

- `decimal` 允许可选的正负号、整数部分及可选的小数部分。不接受千位符或指数。原值始终保留为字符串。
- `date` 按公历检查 YYYY-MM-DD，包括闰年和每月实际天数。
- `nonblank` 拦截空白值或缺列。前两项允许空字符串，必填值需再配置本项。

先按结构和标记筛查，再按规则顺序报告首个问题，原因分别为 `invalid_decimal`、`invalid_date`、`empty_value`。未指定规则时不改变旧行为。未知字段和规则会触发 `invalid_schema`。

## MoonBit CSV 读写

`read_csv(text)` 返回 `Ok(rows)` 或含逻辑行号、列号和原因的 `Err(problem)`。支持逗号分列、首部 BOM、双引号转义及字段内换行。读入时保留空字段、前导零和列数异常的行，便于交给 `align` 复核。空文件返回零行。

`write_csv(rows)` 对所有字段加引号，用 CRLF 分行。每行至少对应一格，零列的行写成一个空字段。编译到 JS 后，`decode_csv(text)` 和 `encode_csv(JSON.stringify(rows))` 分别返回含 rows 或 text 的 JSON 字符串。底层编码器忠实保留公式样式的文本，交给电子表格软件前须由调用方检查。

## 离线批量导入和导出

打开生成的离线页面，点击“导入 CSV”一次选取多份 UTF-8 逗号分隔文件。每份文件追加为一页，保留文件名。遇到无效编码、空文件或引号错误会停止整批导入，之前的工作不变。可切换“明细”和“待核”分别导出包含全部对应行的 CSV。待核清单含文件名、原行号、原因和原文。公式样式的单元格会阻止电子表格导出，仍可保存原始 JSON。导入电子表格时请把编号列设为文本以保留前导零。

完成 JS 发布构建后运行 `node offline.test.js` 验证 CSV 和离线操作逻辑。

## 跨月复用规则

“我的表格”支持保存和载入本地 JSON 模板。所有表头核对完毕后点“保存模板”。模板只写入目标列、别名和标记规则，不保存文件名和明细。新批次可先载入模板再导入 CSV，也可在已有表格上应用模板。模板决定列顺序并要求各列齐全，缺列、新列和多列映射冲突会触发复核。解除模板后保留表格，按第一页重新设置规则。只载入可信的规则，并核对标记列和值。
