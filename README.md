# MoonCombo

用 MoonBit 编写的离线体外药效数据分析与复核工具，用于生成单药剂量反应曲线、双药联用矩阵热图及可溯源的结果表。

MoonCombo 支持直接粘贴 Excel 表格或导入 UTF-8 编码的 CSV / TSV 文件，按药物、细胞系与批次自动分组分析；选中曲线节点或热图单元即可追溯参与计算的每条原始读数、对应孔位及重复测量离散度。全部计算在本地浏览器完成，无需联网或上传数据。

[下载离线工作台](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/MoonCombo.html) · [表格模板](examples/templates/) · [使用指南](docs/BRIEF.md)（[PDF](docs/MoonCombo-brief.pdf)） · [项目申报书](docs/SUBMISSION.md)（[PDF 参考稿](docs/MoonCombo-proposal.pdf)） · [Mooncakes](https://mooncakes.io/docs/SHIERWANTANG/mooncombo@0.1.2)

## 分析模式与数据模板

| 分析模式与模板 | 适用输入数据 | 核心分析与导出输出 |
| --- | --- | --- |
| [单药剂量反应](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/examples/templates/single.csv)（`single.csv`） | 单药浓度梯度与存活率 / 抑制率读数 | 叠加多组曲线并执行四参数 Logistic 拟合，报告实测点、相对/绝对 IC₅₀、实测峰值与曲线下面积（AUC），导出每组一行的汇总表。 |
| [双药联用矩阵](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/examples/templates/pair.csv)（`pair.csv`） | 含对应单药对照的双药浓度组合抑制率 | 在热图中切换实测抑制率、ΔHSA 与 ΔBliss 参照差值；选中组合格可预览暂时排除单条重复读数后的均值与排名变化。 |
| [孔板原始信号](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/examples/templates/plate.csv)（`plate.csv`） | 带板号、孔位与空白/溶剂对照的原始信号 | 按同板对照自动换算抑制率，在 96 孔或 384 孔板视图中定位重复孔并核对原始信号与离散度，导出含孔位的逐条核查表。 |

## 快速开始

1. **打开离线工作台**：保存 [MoonCombo.html](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/MoonCombo.html) 并使用 Edge 或 Chrome 本地打开。初始界面载入内置示例，点击左侧 **导入数据** 即可切换为自有表格，无需注册或安装额外软件。
2. **按模板整理表头**：下载上表对应的模板，保留首行表头并替换全部示例行。每行记录一条读数，同一浓度的重复测量分行填写；不同实验批次使用 `block` 列区分。
3. **导入并执行分析**：从 Excel 复制含表头的单元格并粘贴至「表格内容」，或选择 UTF-8 编码的 CSV / TSV 文件（网页暂不直接解析 `.xlsx` 工作簿）。确认读数类型后点击 **开始分析**。
4. **交互核查与导出**：选择目标实验组，点击曲线浓度点、联用组合格或板图孔位查看原始明细，通过右上角 **导出结果** 按需保存文件。

![在 MoonCombo 中导入表格并选择读数类型开始分析](docs/import.png)

以下为[单药模板](examples/templates/single.csv)的前两条记录，展示单药存活率表的基本列结构以及同一浓度下重复读数的分行写法：

```csv
drug,cell,dose,unit,viability,rep
DrugA,Line1,0.01,uM,99,1
DrugA,Line1,0.01,uM,97,2
```

存活率填写于 `viability` 列，抑制率填写于 `inhibition` 列，百分数均按 0 到 100 的尺度填写（例如 85% 填写 `85`）。仅有单个浓度时仅展示读数汇总，不执行曲线拟合。完整字段规范、浓度单位、对照标记及导入限制见[数据格式](docs/USAGE.md)。

## 输出格式与结果复核

- **图表导出（PNG / SVG）**：导出单药曲线与联用热图用于汇报或归档。单药分析同时给出拟合曲线的相对中点（相对 IC₅₀）与达到 50% 抑制的浓度（绝对 IC₅₀）；实测范围未跨过 50% 抑制时，绝对 IC₅₀ 留空。
- **结构化表格（分组汇总 CSV / 逐条核查 CSV）**：「分组汇总 CSV」用于横向比较各实验组指标；「逐条核查 CSV」保留记录号、重复编号、孔位与原始读数，便于溯源复核。联用分析缺少对应单药对照时仍保留实测值，参照差值留空。
- **可交互离线报告（HTML）**：打包当前分析结果与图表交互视图，便于协作者本地点选复查明细。计算在本机内存完成，刷新页面前请先导出；**交互报告包含原始表格**，外发前请核对数据内容。

![联用热图与右侧原始读数明细核查视图](docs/studio.png)

## 分析方法与适用范围

单药剂量反应曲线采用有界四参数 Logistic（4PL）拟合。双药联用分析分别以效应较强的单药（HSA）与两药独立作用下的预期抑制率（Bliss）作为参照模型；参照差值仅用于比较同一实验组内的实测组合，不能单凭差值判断统计显著性。

可选的模型复核功能对已测内部浓度点执行留点估计（遮蔽该浓度点的全部重复读数并由其余观测推算），以标记潜在异常记录供人工复核。预测值不用于填补缺失结果，也不改变实测排名。详见[计算方法](docs/ARCHITECTURE.md)、[验证报告及局限](docs/VALIDATION.md)与[研究复现步骤](study/README.md)。

**适用范围**：MoonCombo 仅用于已有体外实验数据的回顾性分析与教学，不可据此判断患者疗效或指导临床用药。

## 命令行与 MoonBit 库

### 命令行

需要批量或重复处理同构表格时，可使用 Node.js 24 运行[试用包](https://github.com/SHIERWANTANG/MoonCombo/releases/download/v0.1.0/MoonCombo-v0.1.0-demo.zip)中的命令行工具。将表格保存为 `input.csv` 并置于解压目录后执行：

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

环境要求：[MoonBit](https://www.moonbitlang.com/download/)（`moonc` 至少 `1.0.0-rc3`）与 [Node.js](https://nodejs.org/) 24。仓库已内置模型权重，本地构建与运行分析无需安装 Python 或重新训练。在仓库根目录依次执行：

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

构建产物为 `MoonCombo.html` 和 `dist/mooncombo.cjs`。[测试说明](docs/DEMO.md)包含独立模块调用及 Playwright 离线回归步骤。[GitHub Actions](https://github.com/SHIERWANTANG/MoonCombo/actions/workflows/verify.yml) 在 Linux、Windows、macOS 检查工具链、构建并运行调试和发布模式测试；Linux 作业额外校验许可文件、示例数据、注册表归档、命令行和离线网页，并在重建前后分别执行断网浏览器回归测试。

## 许可与数据来源

原创代码采用 [MIT 许可证](LICENSE)。GDSC1 示例取自 DrugComb，O’Neil 示例取自 SynergyFinder。派生结果、内嵌运行库及字体的出处和条款见[第三方声明](THIRD_PARTY_NOTICES.md)。设计、编程、测试和文档整理使用了 AI 辅助。
