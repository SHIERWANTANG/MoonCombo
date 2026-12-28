# 数据格式与命令行

[项目首页](../README.md) · [示例数据](../examples/) · [演示与测试](DEMO.md) · [算法与验证](VALIDATION.md)

## 导入表格

第一次使用可从[单药](../examples/templates/single.csv)、[双药](../examples/templates/pair.csv)或[孔板](../examples/templates/plate.csv)模板开始。保留表头，删除模拟数据并替换为自己的读数。下表列出工作台内置的演示文件。

工作台接受 UTF-8 编码的 CSV、TSV 和制表符分隔的剪贴板文本。第一行为表头，每行对应一条记录。同一浓度有多个读数时分行填写。请将 Excel 工作簿另存为 CSV UTF-8。

| 示例文件 | 主要字段 | 输出 |
| --- | --- | --- |
| [单药](../examples/gdsc.csv) | `drug,cell,dose,unit,inhibition` | 各组的 IC₅₀、峰值、AUC、拟合参数及质量提示 |
| [双药](../examples/oneil.csv) | `drug1,drug2,cell,conc1,conc2,unit,inhibition` | 每格均值、单药参照、差值、排名与逐条移除结果 |
| [原始信号](../examples/plate.csv) | `plate,plate_size,well,role,drug,cell,dose,unit,signal` | 同板对照、孔位、原始信号和换算后的抑制率 |
| [部分响应](../examples/partial.csv) | `drug,cell,dose,unit,viability,rep` | 存活率换算、拟合中点与缺失的绝对交点 |

单次输入上限为 20,000 条记录和 256 个实验组。单药每组最多 64 个正浓度，联用每轴最多 24 个。网页文件选择器的大小上限为 24 MB。

### 读数与单位

`inhibition` 和 `viability` 按百分数输入。存活率 85% 填 `85`，程序换算为抑制率 15%。表头若为 `response`，需明确指定读数含义。超出 0–100% 的抑制率按原值保留，并在结果中标记。

浓度单位支持 pM、nM、µM、uM、mM 和 M。双药可分别提供 `unit_a` 和 `unit_b`，缺省时使用 `unit`。浓度先换算至 µM，再按 12 位有效数字归组。

### 分组与重复记录

按 `block`、`cell`、`time`、`plate`、`drug1` 和 `drug2` 的组合分组。单药的 `drug` 对应 `drug1`。不同批次可用 `block` 区分。联用数据需统一两种药物的列顺序。缺少分组标识时，同一浓度下不同批次的记录可能被合并。

同一坐标的有效记录等权计算均值和样本标准差。`rep` 是原表提供的重复编号，`record` 是程序按输入顺序分配的记录号，从表头后的首条非空数据记为 1。样本标准差描述当前记录间的离散程度，不能由此推断有多少独立生物学重复。

### 联用矩阵与单药轴

下面的模拟表含两条单药记录和一个双药组合。可直接复制到「导入数据」。

```csv
drug1,drug2,conc1,conc2,unit,inhibition
A,B,1,0,uM,20
A,B,0,2,uM,30
A,B,1,2,uM,55
```

两种单药抑制率分别为 20% 和 30%。HSA 取较大值 30%，Bliss 参照值为 20 + 30 − 20 × 30 / 100 = 44%。双药抑制率为 55%，因此 ΔHSA 为 +25 个百分点，ΔBliss 为 +11 个百分点。

缺少对应单药轴时，双药实测值仍保留，参照差值留空。未测的浓度组合不填零。仅有一条记录的组合无法预览逐条移除。模型复核另需完整网格和内部邻点，以上三行只用于检查参照公式。

### 原始信号与板号

`signal` 适用于信号随相对存活量升高的表格。用 `role` 区分空白 `blank`、溶剂对照 `vehicle` 和样本 `sample`。每块板分别计算空白与溶剂对照均值。缺任一类对照或均值差无法用于计算时会拒绝导入。

抑制率（%）= 100 × [1 − (样本信号 − 空白均值) / (溶剂对照均值 − 空白均值)]。

板号由 `plate` 指定。多块板不要共用空板号，同一板号下的孔位不能重复。`plate_size` 填 `96` 或 `384`，省略时按已出现的孔位推断。仅填写了 384 孔板左上角区域时，请显式填写板型。

## 命令行

以下命令在解压后的[试用包](https://github.com/SHIERWANTANG/MoonCombo/releases/download/v0.1.0/MoonCombo-v0.1.0-demo.zip)目录执行。若从源码运行，把 `node mooncombo.cjs` 替换为 `moon run --target js cmd/main --`。

```sh
node mooncombo.cjs --help
node mooncombo.cjs examples/plate.csv > plate.json
node mooncombo.cjs --no-model --format audit examples/oneil.csv > audit.csv
node mooncombo.cjs --format summary examples/partial.csv > partial.csv
```

| 参数 | 说明 |
| --- | --- |
| `FILE` | 每次读取一个本地文件，`-` 表示标准输入 |
| `--format json` | 默认输出完整的 `MoonCombo/1` 报告 |
| `--format audit` | 逐条核查 CSV，保留记录号、重复编号、原始值和对照 |
| `--format summary` | 分组汇总 CSV，每个实验组一行 |
| `--readout` | 用 `inhibition`、`viability` 或 `signal` 解释通用读数列 |
| `--no-model` | 关闭模型预测，保留拟合、参照、排名和敏感性分析 |
| `--model FILE` | 读取兼容的已验证权重 JSON，不能和 `--no-model` 同时使用 |

正常结果写入标准输出，错误信息写入标准错误并返回非零退出码。CSV 按 UTF-8 编码，文字字段中可能触发表格公式的内容加单引号。使用重定向时请另取输出文件名，以免覆盖输入。

## 结果字段

| CSV 字段 | 解释 |
| --- | --- |
| `mean_pct`、`sd_pp` | 当前浓度坐标的平均抑制率（%）和样本标准差（百分点） |
| `rank_obs`、`rank_hsa`、`rank_bliss` | 按实测值、ΔHSA、ΔBliss 分别计算的名次。只在同组、同一指标有值的双正浓度格中排名 |
| `omit_record_rank_bliss` | 仅排除本行读数后重新计算的 ΔBliss 排名，其余格及单药轴固定 |
| `rel_ic50_uM`、`abs_ic50_uM` | 拟合曲线上下平台的中点和绝对 50% 抑制交点，单位 µM。未达到报告条件时留空 |
| `normalized_auc_pct` | 实测均值对 log₁₀ 浓度积分后除以横轴跨度。跨组比较要先核对浓度范围、时间和读数类型 |
| `masked_linear_pct`、`masked_gb3_pct` | 遮住该坐标的全部重复后，插值和提升树各自给出的预测。边缘点或不满足条件的组不报告 |
| `review_flag` | 复核误差是否超出相应验证集的第 90 百分位。跨来源使用前需重新评估该阈值 |

## 保存与共享

网页不会自动保存新导入的表格，刷新前请导出需要的文件。可交互 HTML 含原表和当前视图。只需展示曲线或矩阵时可单独导出 SVG 或 PNG。文件名、图例和分组字段仍可能含实验标识，分享前请核对。
