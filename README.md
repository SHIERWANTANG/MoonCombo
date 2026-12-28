# MoonCombo

用 MoonBit 编写的体外药效分析工具，支持单药浓度反应曲线拟合、双药联用矩阵分析和孔板读数复核。

[下载离线工作台](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/MoonCombo.html) · [v0.1.0 发布页](https://github.com/SHIERWANTANG/MoonCombo/releases/tag/v0.1.0) · [数据格式](docs/USAGE.md) · [Mooncakes](https://mooncakes.io/docs/SHIERWANTANG/mooncombo@0.1.2) · [MoonBit API](LIBRARY.md) · [验证报告](docs/VALIDATION.md) · [复现指南](docs/ACCEPTANCE.md)

MoonCombo 读取 CSV 或 TSV，按实验组、细胞系、时间、板号和药物分组。同一浓度下的多条读数参与均值计算，结果保留原始读数、记录号和表中提供的孔位。

- **单药**　拟合四参数 Logistic 曲线（4PL），分别报告相对 IC₅₀ 和绝对 IC₅₀，计算实测峰值与对数浓度轴上的曲线下面积（AUC）。
- **联用**　用同剂量的单药读数计算 HSA 和 Bliss 参照值，比较各浓度组合的实测抑制率、参照差值和排名。可预览暂时移除一条读数后的排名变化。
- **孔板**　按同板空白和溶剂对照换算原始信号，在 96 孔或 384 孔板上定位重复孔，检查读数离散程度。

![O’Neil 联用数据。左侧为 MK-1775 与 Niraparib 的 ΔBliss 矩阵，右侧为所选浓度组合的四条原始记录及逐条移除后的排名](docs/studio.png)

## 快速开始

### 离线工作台

下载 [MoonCombo.html](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/MoonCombo.html)，用 Edge 或 Chrome 打开即可。页面内置四组[示例数据](examples/)，也可以拖入文件或粘贴带表头的表格。计算在本机浏览器中完成，无需启动服务或上传数据。

默认打开的是 [O’Neil 联用筛选数据](examples/oneil.csv)。在 OCUBM 细胞系中，选中的浓度组合有四条读数。点击右侧的 `#7`，可以比较该条记录对结果的影响。

| 参与计算的记录 | 平均抑制率 | Bliss 参照 | ΔBliss（百分点） | ΔBliss 排名 |
| --- | ---: | ---: | ---: | ---: |
| 全部 4 条 | 57.77% | 4.45% | +53.32 | 1 / 16 |
| 暂时排除 #7 | 46.46% | 4.45% | +42.02 | 6 / 16 |

预览只改变当前格的均值。两条单药轴和其余 15 格保持不变，原始记录仍保留在导出表中。计算使用未舍入的值，详见[复算过程](docs/ARCHITECTURE.md)。

在「导出结果」中可保存逐条核查表、分组汇总表、JSON、SVG 或 PNG。交互式 HTML 报告可以离线重开，**其中包含导入的原始表格**。

### 命令行

解压 [v0.1.0 试用包](https://github.com/SHIERWANTANG/MoonCombo/releases/download/v0.1.0/MoonCombo-v0.1.0-demo.zip)，在解压目录中用 Node.js 运行。已在 Node.js 24 上验证。

```sh
node mooncombo.cjs --format summary examples/gdsc.csv > summary.csv
node mooncombo.cjs --format audit examples/oneil.csv > audit.csv
```

第一条命令按细胞系汇总 CUDC-101 的单药数据。下表摘自 [summary.csv](examples/results/gdsc-summary.csv)，浓度单位为 µM。

| 细胞系 | 正浓度数 | 相对 IC₅₀ | 绝对 IC₅₀ | 实测峰值 |
| --- | ---: | ---: | ---: | ---: |
| 786-0 | 9 | 0.3061 | 0.3362 | 91.15% |
| NCI-H211 | 9 | 0.1896 | 0.1775 | 98.53% |
| RXF 393 | 9 | 0.2726 | 0.2282 | 93.80% |

相对 IC₅₀ 对应拟合曲线上下平台的中间响应，绝对 IC₅₀ 对应 50% 抑制率。若实测曲线在给定浓度范围内没有跨过 50%，绝对 IC₅₀ 留空。可用[部分响应示例](examples/partial.csv)核对这一情形。

![CUDC-101 在三个细胞系中的实测点和拟合曲线](docs/curves.png)

第二条命令保留每条输入记录。在 [audit.csv](examples/results/oneil-audit.csv) 中查找 `record=7`，可直接核对 `rank_bliss` 和 `omit_record_rank_bliss` 两列。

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

## 数据复核与验证

模型用于检查已有读数。程序临时遮住某一内部浓度点及其全部重复记录，用其余观测估计该点的抑制率。预测值单独列出，不填补缺测，也不参与联用排名。使用 `--no-model` 可关闭命令行预测。

主研究使用 DrugComb 1.5 抽样数据和 HMS LINCS 数据，共 66,100 个遮挡点。按药物或无序药对划分开发数据，在验证集上分别比较 7 种单药方法和 9 种联用方法。下表为选出的梯度提升树与局部插值的平均绝对误差，单位为百分点，按研究等权汇总。

| 任务 | 内部测试 · 插值 | 内部测试 · 模型 | 外部研究 · 插值 | 外部研究 · 模型 |
| --- | ---: | ---: | ---: | ---: |
| 单药 | 6.424 | 6.056 | 7.836 | 7.102 |
| 联用 | 7.844 | 4.086 | 7.346 | 5.427 |

不同研究间的误差差异较大。在 FLOBAK 上，模型误差比插值高 0.612 个百分点。另用 708,333 条 PRISM 曲线检验同一单药模型，平均绝对误差为 27.36 个百分点。[验证报告](docs/VALIDATION.md)列出了分研究结果、数据重叠检查和 5,000 条模拟曲线的 IC₅₀ 检验。[研究目录](study/README.md)提供数据清单和复现步骤。

本工具仅供体外研究和教学。HSA、Bliss 差值不代表统计显著性，体外读数不能据以判断患者疗效或决定用药。

## 从源码构建

在仓库根目录运行以下命令。安装 [MoonBit](https://www.moonbitlang.com/download/)（`moonc` 至少 `1.0.0-rc3`）和 [Node.js](https://nodejs.org/) 24。已提供模型权重，运行分析无需安装 Python 或重新训练。

```sh
moon run --target js --deny-warn scripts/check_toolchain.mbtx
moon run --target js cmd/main -- --format summary examples/gdsc.csv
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
