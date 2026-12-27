# MoonCombo 运行与验证速查

## 1．离线入口

保存 MoonCombo.html，用 Edge 或 Chrome 打开。四份示例、计算程序和复核模型均已内置。刷新会清除未保存的本地导入。

## 2．联用矩阵　哪一条记录影响名次

默认 O'Neil 表有 100 条记录。当前格均值为 57.77%，减去 Bliss 参照 4.45%，差值为 +53.32 个百分点，排第 1。点右侧 #7，暂时移除这一条，差值变为 +42.02，排名降到第 6。点「还原」恢复预览。原始读数不变，排序敏感不能作为删点的依据。

## 3．单药曲线　两个中点如何区分

打开「GDSC 单药曲线」中的 786-0。达到上下平台中间响应的浓度约为 0.3061 µM，达到绝对 50% 抑制的浓度约为 0.3362 µM。切换「部分响应」，前者有值，后者显示横线。检查实测是否跨越 50%，再核对直接插值和保序插值。

## 4．孔板质控　从图中回到原始值

点击「孔板质控」，选中模拟表的 B3 孔。原始信号为 0.9088，同板空白均值为 0.043，溶剂均值为 0.951，换算出的抑制率为 4.65%。在逐条核查 CSV 中按记录号 9、19、29 找到 B3、C3、D3，三孔均值约为 5.00%。导出的交互 HTML 包含原表，分享前请检查敏感信息。

## 5．模型复核　只遮住已有读数

每次遮挡一个实测内点及其全部重复，用同组其他观测估计该处读数。主研究有 66,100 个遮挡点。用 DrugComb 1.5 的部分研究训练，另用保留的研究及 HMS LINCS 外部检验。单药 7 种、联用 9 种候选中，验证集均选出梯度提升树。表中为平均绝对误差，单位为百分点，越低越好。

| 复核任务 | 内部测试 · 插值 → 模型 | 外部研究 · 插值 → 模型 |
| --- | --- | --- |
| 单药内点 | 6.424 → 6.056 | 7.836 → 7.102 |
| 联用内格 | 7.844 → 4.086 | 7.346 → 5.427 |

FLOBAK 上的模型误差高于插值。另测 708,333 条 PRISM 曲线，模型误差仍达 27.36 个百分点。独立模拟中，1,000 条不含真实交点的曲线有 19 条被四参数拟合误报。仅供体外研究与教学，不能据此判断患者疗效或决定用药。

## 6．程序验收

MoonBit 核心在 JS、Wasm、Wasm GC 上各通过 25 项测试，另有命令行及断网浏览器验收。模型结果不改写原表或实测排名。Python 只用于离线训练和独立验证。

## 7．来源与使用限制

原创代码采用 MIT。GDSC 示例来自 DrugComb，按 CC BY 4.0 归属。O'Neil 示例来自 synergyfinder，按 MPL-2.0 提供。本页由 AI 辅助整理，仅供软件演示与技术复核。

## 8．查看源码与实测记录

[SHIERWANTANG/MoonCombo](https://github.com/SHIERWANTANG/MoonCombo) · [提交历史](https://github.com/SHIERWANTANG/MoonCombo/commits/main/) · [发行版本](https://github.com/SHIERWANTANG/MoonCombo/releases/tag/v0.1.0) · [自动验收](https://github.com/SHIERWANTANG/MoonCombo/actions) · [验证报告](https://github.com/SHIERWANTANG/MoonCombo/blob/main/docs/VALIDATION.md) · [第三方声明](https://github.com/SHIERWANTANG/MoonCombo/blob/main/THIRD_PARTY_NOTICES.md)
