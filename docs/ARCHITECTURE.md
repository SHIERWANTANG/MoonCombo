# 联用矩阵的计算与复核

以 [O’Neil 示例](../examples/oneil.csv)中第 7 条记录为例，按输入顺序追踪分组、评分和排名。下文的记录号与[核查表](../examples/results/oneil-audit.csv)的 `record` 列一致，表头不计入编号。

## 1．浓度坐标与单药参照

[delimited.mbt](../delimited.mbt) 处理分隔符和引号。[readings.mbt](../readings.mbt) 保留输入序号、检查单位和读数类型，按实验组和浓度坐标归并。同一格的原记录留在 `Point.records`。重复编号 `rep` 只是示例中按出现次序增加的标签，不能证明各条读数相互独立。

本例是第 1 块、OCUBM、两个轴坐标 0.0325 与 0.223 µM。该格的四条记录和对应的两条单药轴足以复算三个分数。

| 输入或运算 | 结果 |
| --- | ---: |
| 第 7、32、57、82 条实测百分数 | 91.6905、62.4965、16.4285、60.4665 |
| 四条均值 | 57.7705% |
| 对应轴上单药 A、B 各自的均值 | 2.3710%、2.1275% |
| HSA 参照取两者较高值 | 2.3710% |
| Bliss 参照按 A + B − A × B / 100 计算 | 4.4480% |
| 实测均值分别减去参照 | ΔHSA +55.3995、ΔBliss +53.3224 个百分点 |

表中只在显示时舍入。[analysis.mbt](../analysis.mbt) 的 `matrix` 分别为实测、ΔHSA 和 ΔBliss 建立已排序的分数数组。只计算两个浓度均为正的格子，差值还要求同剂量的两个单药参照均存在。本例三个名次依次为 13、2 和 1，共 16 格。

## 2．逐条移除与排名更新

令其他格和单药轴保持不变。去掉第 7 条后，本格剩余均值为 46.4638%，再减去 4.4480%，得 +42.0158 个百分点。其他格中有 5 个差值严格更大，名次是 6。

`rank` 二分查找大于新分数的元素个数。如果旧分数也在其中，就扣掉它，最后加一。分数相同的格子并列。每次预览单独计算，写入 `Point.omit`，不会覆盖 `Point.avg` 或累计删除记录。这个变化提示结论对一条记录敏感，不能当作剔除依据。

## 3．对比启用和关闭模型时的结果

下面两次运行都输出 `MoonCombo/1` 报告，前者含复核，后者不加载模型。使用源码包时，从根目录运行。

```sh
moon run --target js cmd/main -- examples/oneil.csv
moon run --target js cmd/main -- --no-model examples/oneil.csv
```

两份结果的 `groups[0].points` 中找到 `i = 1, j = 1`。核对 `scores.bliss.rank` 为 1、`omit[0].rec` 为 7、`omit[0].score.bliss.rank` 为 6。该格位于正浓度网格的边缘，本身没有模型预测。有完整邻域的内部格才能另做模型复核。模型开关不改变任何一格的观测分、参照差值或名次。

模型复核会同时遮住目标坐标的**所有**重复，随后 [features.mbt](../features.mbt) 用其余读数构成特征，[review.mbt](../review.mbt) 用锁定的提升树估计对插值的修正。误差超过验证集的第 90 百分位时提示回查。该阈值会随平台失准，见 [PRISM 追加检验](VALIDATION.md)。单药分析由 [numeric.mbt](../numeric.mbt) 和 [crossings.mbt](../crossings.mbt) 完成拟合和交点核对。

## 4．核心库与各端入口

| 路径 | 入口 | 共享的部分 |
| --- | --- | --- |
| 网页 | [Web Worker](../cmd/studio/main.mbt) 在本机计算，[界面](../studio/) 绘图和保存视图 | `analyze` 返回 `Report`，保留当前成功的报告供 CSV 导出 |
| 命令行 | [cmd/main](../cmd/main/main.mbt) 读文件或标准输入 | 同一 `analyze` 和 [CSV 导出](../csv_export.mbt)，可在无模型模式使用 |
| 研究 | [cmd/study](../cmd/study/main.mbt) 批量提取特征和复查推理 | 与交互程序共用特征、拟合和树推理，Python 负责拟合树模型与独立统计 |

[运行时记录](../study/results/runtime_check.json)保存了单药 29,285 个和联用 36,815 个遮挡点的比对结果。两组中，MoonBit 编译到 JavaScript 后与 Python 的模型预测最大绝对误差均为 0。它验证了实现的一致性。预测对真实读数的误差另见[验证报告](VALIDATION.md)。

网页和命令行来自 [打包脚本](../scripts/bundle.mbtx)，内嵌固定权重。交互报告保存输入表和视图，重开时重新计算，分享前需检查原表。对外交流只需图表时，可单独导出 SVG 或 PNG。
