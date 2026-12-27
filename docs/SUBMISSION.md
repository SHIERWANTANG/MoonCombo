# MoonCombo 项目申报书

## 1．项目名称

MoonCombo（基于 MoonBit 的体外药效分析与数据复核工作台）

## 2．项目简介

同一张联用表，抑制率最高的格子和相对单药参照增幅最大的格子，可能落在不同位置。即使某格排名第一，也可能由一条偏高的读数拉动。MoonCombo 把实测值、参照值、原始记录和排名变化放在一起，帮助研究者说明结论由哪些观测支持。

## 3．项目方向与通用性

数据处理与科学计算方向。核心库用 MoonBit 实现，浏览器和命令行共用。用户可直接打开单文件网页，导入 CSV 或粘贴表格，按药物、细胞、时间、板号和实验组分别分析。全程可断网运行，无需上传数据或安装训练环境。

## 4．预期使用场景

- **联用筛选复盘。** O'Neil 公开示例中，一格的实测均值为 57.77%，比 Bliss 参照高 53.32 个百分点，排第 1。暂时移除第 7 条记录后，差值降到 42.02，排名变为第 6。可随时恢复预览。
- **单药与孔板复核。** 比较不同细胞模型的浓度反应曲线，区分相对中点和绝对 50% 抑制浓度。按孔位核对原始信号与同板对照，检查重复读数差异，保留缺测和超界提示。

## 5．拟实现的核心功能与实测结果

v0.1.0 已实现有界四参数拟合、两种插值核对、AUC、HSA 与 Bliss 逐格差值、96 / 384 孔定位、逐条移除预览和离线交互报告。对一个实测内点及其全部重复暂时遮挡，用其余点估计该处读数。模型预测仅供复核，不改写观测或排名。

主研究含 DrugComb 1.5 和 HMS LINCS 的 66,100 个遮挡点。验证集从单药 7 种、联用 9 种方法中均选出梯度提升树。下表按药物或药对汇总平均绝对误差，单位为百分点，越低越好。

| 复核任务 | 内部测试 · 插值 → 模型 | 外部研究 · 插值 → 模型 |
| --- | --- | --- |
| 单药内点 | 6.424 → 6.056 | 7.836 → 7.102 |
| 联用内格 | 7.844 → 4.086 | 7.346 → 5.427 |

FLOBAK 上模型误差高于插值。另测 708,333 条 PRISM 曲线，模型误差仍有 27.36 个百分点。独立模拟中，1,000 条不含真实交点的曲线有 19 条被四参数拟合误报。仅供体外研究与教学，不能据此判断患者疗效或决定用药。

## 6．项目性质

原创项目。AI 辅助设计、编码、测试和文档。MoonBit 负责解析、统计、拟合、模型推理与 CSV 导出，Python 用于离线训练和独立验证。JS、Wasm、Wasm GC 各通过 25 项测试，并有命令行及断网浏览器验收。

## 7．移植来源与许可证

无上游项目移植。原创代码采用 MIT，MoonBit 核心库采用 Apache-2.0。GDSC 示例保留 DrugComb 的 CC BY 4.0 归属，O'Neil 示例取自 synergyfinder，按 MPL-2.0 提供。仓库保留数据来源、修改说明和许可。

## 8．GitHub 仓库与开发记录

[SHIERWANTANG/MoonCombo](https://github.com/SHIERWANTANG/MoonCombo) · [提交历史](https://github.com/SHIERWANTANG/MoonCombo/commits/main/) · [发行版本](https://github.com/SHIERWANTANG/MoonCombo/releases/tag/v0.1.0) · [自动验收](https://github.com/SHIERWANTANG/MoonCombo/actions) · [验证报告](https://github.com/SHIERWANTANG/MoonCombo/blob/main/docs/VALIDATION.md) · [第三方声明](https://github.com/SHIERWANTANG/MoonCombo/blob/main/THIRD_PARTY_NOTICES.md)
