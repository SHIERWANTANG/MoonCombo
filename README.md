# MoonCombo

**把细胞药效实验的读数表做成剂量反应曲线、双药联用热图和可回查的结果表。**

MoonCombo 面向需要整理药物筛选数据的实验人员和学生。你可以把 Excel 里的浓度和读数直接粘贴到浏览器，按药物、细胞系和批次分别分析。选中曲线上的点或热图里的格子，就能看到它用了哪些读数、来自哪些孔，以及重复测量之间相差多少。

[下载离线工作台](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/MoonCombo.html) · [表格模板](examples/templates/) · [使用指南](docs/BRIEF.md)（[PDF](docs/MoonCombo-brief.pdf)） · [项目申报书](docs/SUBMISSION.md)（[PDF 参考稿](docs/MoonCombo-proposal.pdf)） · [Mooncakes](https://mooncakes.io/docs/SHIERWANTANG/mooncombo@0.1.2)

## 你的表格适合做什么分析？

| 手里的数据 | 想回答的问题 | 打开后可以做什么 |
| --- | --- | --- |
| [单药浓度与存活率](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/examples/templates/single.csv) | 药物浓度升高时，细胞反应如何变化？实测范围内是否达到 50% 抑制？ | 叠加不同组的曲线，查看实测点、半数抑制浓度（IC₅₀）和曲线下面积（AUC），导出每组一行的汇总表。 |
| [双药浓度组合与抑制率](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/examples/templates/pair.csv) | 哪些组合的抑制率高于同剂量单药构成的参照？个别读数会改变排序吗？ | 在热图中切换实测值、HSA 和 Bliss 参照差值。选中一个组合，预览暂时排除一条记录后的排名变化。 |
| [带孔位与对照的原始信号](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/examples/templates/plate.csv) | 同一条件下的几个孔读数差得很大，应该回查哪个孔？ | 在 96 孔或 384 孔板图上选孔，核对原始信号、同板对照及换算后的抑制率，导出带孔位的明细。 |

## 用自己的数据开始

1. **打开工作台。** 保存 [MoonCombo.html](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/MoonCombo.html)，用 Edge 或 Chrome 打开。初始画面展示内置示例。点击左侧 **导入数据** 即可换成自己的表格，无需注册或安装分析软件。
2. **整理表头。** 下载上表中对应的模板，保留表头，把演示行全部换成自己的记录。每行填一条读数，同一浓度的重复测量分别占行。不同批次用 `block` 区分。
3. **粘贴并分析。** 从 Excel 复制包含表头的单元格，粘贴到「表格内容」，或选择 UTF-8 编码的 CSV / TSV 文件。确认读数类型，点 **开始分析**。网页不直接读取 `.xlsx` 文件。
4. **核对并导出。** 选中要看的实验组，点图上的浓度点、组合格或孔位查看明细。点右上角 **导出结果**，按用途保存文件。

![在 MoonCombo 中导入自己的表格，选择读数类型后开始分析](docs/import.png)

例如，已有的单药存活率表只需保留药名、细胞系、浓度、单位和存活率等列。下面是[单药模板](examples/templates/single.csv)的前两条记录，展示同一浓度下的重复读数如何填写。

```csv
drug,cell,dose,unit,viability,rep
DrugA,Line1,0.01,uM,99,1
DrugA,Line1,0.01,uM,97,2
```

存活率填在 `viability`，抑制率填在 `inhibition`。百分数按 0 到 100 的尺度填写，例如 85% 填 `85`。只有一个浓度时可以查看读数，但无法拟合曲线。完整字段、单位、对照类型与导入限制见[数据格式](docs/USAGE.md)。

## 结果怎么用

- **做汇报**　将曲线或热图导出为 PNG 或 SVG。比较单药时可同时查看拟合曲线的相对中点和达到 50% 抑制的浓度。没有足够依据时，后者留空。
- **复核结果**　用「分组汇总 CSV」比较各组，用「逐条核查 CSV」按记录号、重复编号或孔位查回原始读数。联用分析缺少对应单药对照时仍显示实测值，参照差值留空。
- **交给同事继续看**　保存「可交互离线报告 HTML」。对方可以重新点选图表查看明细。计算在本机完成，刷新前请先导出。**交互报告含原始表格**，分享前请核对内容。

![选中联用热图中的一个格子，在右侧核对参与计算的每条读数](docs/studio.png)

## 分析方法与适用范围

单药曲线采用四参数 Logistic 拟合。双药分析分别以效果较强的单药（HSA）和两药独立作用下的预期抑制率（Bliss）为参照。差值用于比较同一实验组中的实测组合，不能单凭差值判断统计显著性。

可选的模型复核会暂时遮住一个已测浓度点的全部读数，再用其余数据估计这个点，提示哪些记录值得回查。预测不会补写缺失结果或改变实测排名。详见[计算方法](docs/ARCHITECTURE.md)、[验证报告及局限](docs/VALIDATION.md)和[研究复现步骤](study/README.md)。

MoonCombo 仅用于已有体外实验数据的分析和教学，不能据此判断患者疗效或选择用药。

## 命令行与 MoonBit 库

### 命令行

需要重复处理同一格式的文件时，可用 Node.js 24 运行[试用包](https://github.com/SHIERWANTANG/MoonCombo/releases/download/v0.1.0/MoonCombo-v0.1.0-demo.zip)中的命令行。把自己的表格保存为 `input.csv`，放到解压目录，在该目录执行以下命令。

```sh
node mooncombo.cjs --format summary input.csv > summary.csv
node mooncombo.cjs --format audit input.csv > audit.csv
```

### MoonBit 库

在自己的 MoonBit 模块中安装 [SHIERWANTANG/mooncombo 0.1.2](https://mooncakes.io/docs/SHIERWANTANG/mooncombo@0.1.2)。

```sh
moon add SHIERWANTANG/mooncombo@0.1.2
```

在调用方的 `moon.pkg` 中导入根包。

```moonbit
import {
  "SHIERWANTANG/mooncombo" @mc,
}
```

[核心库](LIBRARY.md)接收表格字符串，返回带原始记录的 `Report`。将下例存为 `readout_test.mbt`，运行 `moon test --target js`。存活率 72% 对应抑制率 28%。

```moonbit
test "viability to inhibition" {
  let report = @mc.analyze("dose,unit,viability\n25,nM,72\n50,nM,63")
  assert_eq(report.groups[0].points[0].avg, 28.0)
}
```

解析、拟合、联用参照计算和 CSV 导出均由 MoonBit 实现。浏览器通过 [Web Worker](cmd/studio/) 调用核心库，[命令行](cmd/main/)通过 Node.js 读写文件。参见[公开接口](pkg.generated.mbti)和[独立模块示例](LIBRARY.md)。

## 从源码构建

在仓库根目录运行以下命令。安装 [MoonBit](https://www.moonbitlang.com/download/)（`moonc` 至少 `1.0.0-rc3`）和 [Node.js](https://nodejs.org/) 24。已提供模型权重，运行分析无需安装 Python 或重新训练。

```sh
moon run --target js --deny-warn scripts/check_toolchain.mbtx
moon run --target js cmd/main -- --format summary examples/templates/single.csv
moon check --target all --deny-warn
moon test --target js --deny-warn
moon test --target wasm --deny-warn
moon test --target wasm-gc --deny-warn
moon build --release --target js cmd/main cmd/studio cmd/study
moon run --target js scripts/bundle.mbtx
moon run --target js scripts/verify.mbtx
```

构建产物为 `MoonCombo.html` 和 `dist/mooncombo.cjs`。[测试说明](docs/DEMO.md)包含独立模块调用及 Playwright 离线回归步骤。[GitHub Actions](https://github.com/SHIERWANTANG/MoonCombo/actions/workflows/verify.yml) 在 Linux、Windows、macOS 检查工具链、构建并运行调试和发布模式测试。在 Linux 上额外验证许可、示例、库归档、命令行和网页，重建前后各跑一遍断网交互。

## 许可与数据来源

原创代码采用 [MIT 许可证](LICENSE)。GDSC1 示例取自 DrugComb，O’Neil 示例取自 SynergyFinder。派生结果、内嵌运行库及字体的出处和条款见[第三方声明](THIRD_PARTY_NOTICES.md)。设计、编程、测试和文档整理使用了 AI 辅助。
