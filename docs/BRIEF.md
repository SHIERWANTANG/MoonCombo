# MoonCombo 使用指南

> 体外药效数据分析与复核　　离线工作台操作速查

## 1．打开工作台

下载 [MoonCombo.html](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/MoonCombo.html)，用 Edge 或 Chrome 打开。左侧有「导入数据」和内置示例。首次打开会显示示例，点「导入数据」即可使用自己的表。文件由浏览器在本机处理。

## 2．从 Excel 整理读数

每行保留一条原始读数。同一浓度测了多次就写多行，用 `rep` 标出重复编号。保留能区分实验条件的列，例如药物、细胞系、时间、板号。不同批次可加 `block` 列分开。不要先把重复读数合并成均值，否则无法逐条回查。

## 3．选择对应的表格模板

模板中的数据均为模拟值。保留第一行表头，替换其余所有行。表头和列的含义见[字段说明](https://github.com/SHIERWANTANG/MoonCombo/blob/main/docs/USAGE.md)。

- **[单药曲线](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/examples/templates/single.csv)**　填写药名、细胞系、浓度 `dose`、单位 `unit` 和存活率 `viability`。已有抑制率时，把列名改为 `inhibition`，不要同时填两种读数。
- **[双药联用](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/examples/templates/pair.csv)**　用 `drug1`、`drug2` 标记药物，`conc1`、`conc2` 填对应浓度。整张表保持两药顺序一致。把单药记录也放进同一组，未使用的那种药浓度填 0。
- **[孔板读数](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/examples/templates/plate.csv)**　填写板号、板型、孔位和原始信号。用 `role` 标记空白 `blank`、溶剂对照 `vehicle` 和样本 `sample`。每块板都要有自己的两类对照。

## 4．导入并开始分析

复制包含表头的单元格，粘贴到「表格内容」。也可以将文件另存为 CSV UTF-8 或 TSV，再点「选择文件」。工作台不直接读取 .xlsx 文件。确认读数类型，点「开始分析」。百分数按百分数值填写，例如 85% 填 85。

## 5．在图上核对结果

单药选浓度点，查看参与计算的记录和拟合曲线。双药选热图中的格子，切换实测值、ΔHSA 或 ΔBliss。格内有多条记录时，点其中一条可预览暂时排除它后的排名变化，点「还原」退出预览。带孔位的表可点「查看孔板」回查原始信号。

## 6．遇到空白结果时

单药有效正浓度不足或拟合质量不够时，程序会保留读数并提示原因。实测范围未跨过 50% 抑制时，绝对 IC₅₀ 留空。双药缺少对应浓度的单药读数时，仍能查看实测值，但无法计算相应参照差值。

## 7．保存分析结果

点「导出结果」。整理多个实验组选「分组汇总 CSV」，按原始记录或孔位核对选「逐条核查 CSV」，做汇报选 PNG 或 SVG。要让同事继续查看图中明细，可保存「可交互离线报告 HTML」。报告含原始表格，分享前请确认内容。刷新页面前先保存结果。

## 8．使用范围与帮助

本工具用于分析已有的体外实验记录。模型提示只供复核，不参与实测排名。结果不能用于判断患者疗效或选择用药。[项目首页](https://github.com/SHIERWANTANG/MoonCombo)　[算法说明](https://github.com/SHIERWANTANG/MoonCombo/blob/main/docs/ARCHITECTURE.md)　[验证报告](https://github.com/SHIERWANTANG/MoonCombo/blob/main/docs/VALIDATION.md)　[第三方声明](https://github.com/SHIERWANTANG/MoonCombo/blob/main/THIRD_PARTY_NOTICES.md)
