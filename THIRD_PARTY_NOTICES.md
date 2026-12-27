# 第三方声明与数据出处

本项目的原创代码采用 [MIT](LICENSE)。第三方数据、字体和依赖保留各自的许可。本仓库不包含研究用原始数据库、研究者私有数据或患者资料。

## 对外分发的内容

| 内容 | 来源与使用方式 | 许可 |
| --- | --- | --- |
| MoonBit 核心库 | [moonbitlang/core](https://github.com/moonbitlang/core)，通过编译进入单文件网页和命令行程序。保留 International Digital Economy Academy 及底层数学实现的声明 | [Apache-2.0](docs/MoonBit-Core-LICENSE.txt) 与 [NOTICE](docs/MoonBit-Core-NOTICE.txt) |
| [联用示例](examples/oneil.csv) | Shuyu Zheng、Jing Tang，[synergyfinder](https://github.com/shuyuzheng/synergyfinder/blob/master/DESCRIPTION) 的 [ONEIL_screening_data.rda](https://github.com/shuyuzheng/synergyfinder/blob/master/data/ONEIL_screening_data.rda)，原始 Git blob `892694edbf33014b037537ff72461c0405e25006`。从第 1 块提取 100 行，重排为 CSV，按每个坐标的原顺序添加 rep。原始研究见 [O’Neil 等，2016](https://pubmed.ncbi.nlm.nih.gov/26983881/)。未移植该包源代码 | 转换后的示例文件按原包的 [MPL-2.0](docs/MPL-2.0.txt) 单独提供。网页「导入数据」可直接下载对应 CSV 源文件 |
| [单药示例](examples/gdsc.csv) | Jing Tang，[DrugComb Raw Data and Identifiers](https://doi.org/10.5281/zenodo.24780030)，2026。取 GDSC1 区块 493797、493409、493231，保留原始浓度和抑制率，选择字段、改列名和顺序。这三条来自开发数据，仅供示例 | [CC BY 4.0](docs/CC-BY-4.0.txt) · [条款网址](https://creativecommons.org/licenses/by/4.0/) |
| 速查页内的 Noto Sans SC 字形 | © 2014-2021 Adobe (http://www.adobe.com/), with Reserved Font Name 'Source'. 使用系统提供的 Noto Sans SC 子集，PDF 附许可。网页使用系统字体 | [SIL OFL 1.1](docs/NotoSansSC-OFL.txt) |
| 其他两个示例 | [plate.csv](examples/plate.csv)、[partial.csv](examples/partial.csv) 为项目构造的模拟数据。所有示例中复用的数值不能据以断言重复独立性 | 随项目 MIT |

[GDSC1 汇总表](examples/results/gdsc-summary.csv)由单药示例逐组拟合生成，数据归属沿用 DrugComb 的 CC BY 4.0。[O’Neil 核查表](examples/results/oneil-audit.csv)在联用示例中增加了参考值、排名和复核结果，沿用该示例的 MPL-2.0。网页内置的示例和截图沿用上述归属。点击网页「使用说明」可查到数据出处及离线许可文本。除明确列出的示例和统计结果外，不随发布附件分发大批量原始观测。

## 模型开发与独立检验

- **DrugComb 1.5**。Jing Tang 的[版本化数据存档](https://zenodo.org/records/24780030)标注 CC BY 4.0。使用 `dose_response_v1_5_without_astrazeneca.csv` 的部分字节区间，过滤研究、去边界、对齐坐标和均值，按协议生成训练特征、模型权重及汇总统计。研究背景见 [Zheng 等，DrugComb update](https://pmc.ncbi.nlm.nih.gov/articles/PMC8218202/)。CTRPV2、GDSC1、ONEIL、ALMANAC、FLOBAK 与四个 NCATS 研究标签均来自这一汇集文件。CCLE 筛选后与开发组重合，未计入成绩。
- **HMS LINCS 20268**。Hafner、Niepel、Chung、Sorger，[Growth rate inhibition metrics](https://lincs.hms.harvard.edu/hafner-natmethods-2016/)，2016。只用公开表格的相对细胞数作独立检验，不把 GR 当成百分比。源站文件不随包分发。
- **Broad DepMap PRISM Repurposing 20Q2 v1**。[数据页](https://doi.org/10.6084/m9.figshare.20564034.v1) · [项目说明](https://depmap.org/repurposing/) · [原团队处理代码](https://github.com/broadinstitute/repurposing/blob/master/depmap_reprocessing_script_for_secondary.R)。从已合并的 log2 信号换算相对抑制率。只用于锁定模型后追加检验，不参与参数学习和选择。源站文件不随包分发。

数据获取与处理记录见 [研究复现步骤](study/README.md)。两组树模型在本项目中从头训练，未使用第三方预训练权重。再利用者应保留 DrugComb 数据致谢与派生过程说明。上游机构未对本工具或结论背书。

## 方法与开发工具

- [GraphPad 对相对和绝对 IC₅₀ 的定义](https://graphpad.com/guides/prism/latest/curve-fitting/reg_absolute_ic50.htm)和 [SynergyFinder 参考模型说明](https://bioconductor.org/packages/3.24/bioc/vignettes/synergyfinder/inst/doc/User_tutorual_of_the_SynergyFinder_plus.html)用于核对术语。此处采用逐格实测均值与匹配单药参照，自行用 MoonBit 实现，不声称与其他软件的预处理、曲线约束或全矩阵聚合值等价。
- 训练和核查使用 [scikit-learn](https://scikit-learn.org/)、[NumPy](https://numpy.org/)、[SciPy](https://scipy.org/)、openpyxl 和线程控制工具。自动化浏览器测试使用 Playwright。上述 Python 包只作为开发和研究依赖，不内嵌于交付网页。
