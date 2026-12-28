# 示例操作与自动化测试

## 联用排名对单条读数的敏感性

断网打开 [MoonCombo.html](../MoonCombo.html)。默认的公开 O’Neil 示例有 100 条记录，25 个浓度坐标，去除两条零浓度轴后有 16 个参与排名的双药格。当前格实测 57.77%，Bliss 参照 4.45%，ΔBliss +53.32 个百分点，排名第 1。

在右侧点击 **#7**。它的读数为 91.69%。暂时移除该条记录后，差值降到 +42.02，排名变成第 6。点击 #57，差值变成 +67.10。点击「还原」恢复预览。重复标签根据每个坐标的记录顺序添加，未证明各条独立。

## 实测抑制率与参照差值

点击「实测」和「定位最高值」，当前实测抑制率为 93.38%。切回 ΔBliss，保留同一格，差值为 +15.16。切到 ΔHSA 可改看相对最佳单药的差值。点击灰色轴核对原始单药读数。缺对照的格子不计差值。

## 相对 IC₅₀、绝对 IC₅₀ 与孔板读数

点「GDSC 单药曲线」，查看同一种药物在三个细胞模型上的实测点和拟合曲线。786-0 的相对和绝对 IC₅₀ 分别约为 0.3061 和 0.3362 µM。「交叉核对」显示直接和保序插值。点「部分响应」，仍有相对中点，绝对 IC₅₀ 显示横线。切换到「孔板质控」，选中 B3 孔。模拟板的空白均值为 0.043，溶剂对照均值为 0.951。B3 孔的原始信号为 0.9088，换算后的抑制率为 4.65%。用记录号 9、19、29 可以在导出表中找到 B3、C3、D3 三个孔，均值为 5.00%（保留两位小数）。

## 模型复核与报告导出

选中曲线内点，点「定位偏差最大点」。工具临时遮住整组该浓度，比较实测、插值与模型预测。关闭复核，原始排名与数据保持不变。打开「模型与验证」查看跨库表现，说明 FLOBAK 例外和 PRISM 的高偏差。导出「可交互离线报告 HTML」，断网重新打开，恢复选中状态。

## 构建与测试

在仓库根目录准备 MoonBit（moonc 1.0.0-rc3 或更新版本）和 Node.js 24。归档检查使用 Python 3.12 标准库。验证网页还需 Python 3.12 和 Playwright 1.66.1。

```sh
moon fmt --check
moon run --target js --deny-warn scripts/check_toolchain.mbtx
moon fmt --check scripts/check_toolchain.mbtx scripts/bundle.mbtx scripts/verify.mbtx scripts/registry.mbtx
moon check --target all --deny-warn
moon test --target js --deny-warn
moon test --target wasm --deny-warn
moon test --target wasm-gc --deny-warn
moon build --release --target js --deny-warn cmd/main cmd/study cmd/studio
moon run --target js --deny-warn scripts/bundle.mbtx
moon run --target js --deny-warn scripts/verify.mbtx
moon run --target js --deny-warn scripts/registry.mbtx
python -m pip install playwright==1.66.1
python -m playwright install --only-shell chromium
python tests/test_offline.py
```

- **库测试**覆盖相对/绝对中点、部分响应、无跨越、目标遮挡、矩阵对称性、混合单位、CSV 引号、重复孔和同板对照、缺格、并列排名、逐条移除、CSV 文字转义与原始顺序。另有模型加载、分支舍入与结构损坏测试。每个目标 28 项，同一组测试按目标重复运行。
- **独立依赖测试**从实际归档重建一个本地工作区，用第二个模块编译运行 [核心库示例](../LIBRARY.md)。归档与工作台分开，工作区每个目标共 30 项，包括 28 项库测试、1 项包文档测试及 1 项 GitHub 首页示例。此项随主分支补充，复核原 v0.1.0 发行包时请用该快照内的命令。
- **命令行**检查四个内置示例、模型指纹、标准输入、关闭预测、损坏权重、读数方向和非法参数。`--format audit` 的记录号对应非空数据行序号，`--format summary` 按实验组汇总。表头和文字字段加引号，潜在表格公式以单引号保护，数值负号保留。
- **网页**离线打开实际文件，执行矩阵、单药、孔板、导入错误、下载、交互报告重开及含特殊字符标签的测试。实际网络请求或浏览器脚本错误会令验收失败。Windows 优先使用系统 Edge，否则使用 Playwright Chromium。测试其他文件可传 `--file 路径`。
- **跨端**原始读数、记录号、排名、提示和缺值逐项一致。O’Neil 核查 CSV 在本机两个运行时逐字节相同。GDSC 汇总表的拟合交点受不同数学实现的尾数影响，本次绝对交点差最大约 2.4 × 10⁻⁹ µM。上下平台差最大约 2.2 × 10⁻⁶ 个百分点。测试仅对明确列出的派生数值允许数值容差，详见 [compare_cli](../tests/test_offline.py)。
- **云端**[GitHub Actions](https://github.com/SHIERWANTANG/MoonCombo/actions/workflows/verify.yml)在 Linux 上先测试提交的网页，再编译重建并复测。模型分组与重训不依赖 CI，见 [研究步骤](../study/README.md)。

## 从 Mooncakes 安装核心库

[SHIERWANTANG/mooncombo@0.1.2](https://mooncakes.io/docs/SHIERWANTANG/mooncombo@0.1.2) 已公开发布，许可证为 MIT。在独立的 MoonBit 模块中运行以下命令。

```sh
moon view SHIERWANTANG/mooncombo@0.1.2
moon add SHIERWANTANG/mooncombo@0.1.2
```

按[调用示例](../LIBRARY.md)设置 `moon.pkg` 并添加测试文件。使用 `moon tree` 确认依赖来自注册表，在 JS、Wasm 和 Wasm GC 上分别执行测试。发布包只含核心库及其说明和测试。网页、命令行和研究材料见 [GitHub Release](https://github.com/SHIERWANTANG/MoonCombo/releases/tag/v0.1.0)。

[公开版本清单](https://mooncakes.io/api/v0/manifest/SHIERWANTANG/mooncombo@0.1.2)中的归档 SHA-256 为 `cd07afa1fdf27fb15d606e5d6bcc9cabc92478797b272a9629ef9f3f1d511d7c`。公开归档包含 17 个文件。0.1.2 加强了对重复子节点、孤立节点及超深树的检查，并补充了模型加载与预测测试。原始权重保持不变。GitHub 的 v0.1.0 Release 保留首发文件，当前网页请从主分支下载。

## 核心库打包

运行 `moon package --list` 可查看随库分发的文件。清单由 [`.moonignore`](../.moonignore) 指定，只包含核心源码、测试、模块配置、说明和许可证。

为保持 v0.1.0 的构建结果可复现，工作台源码保留本地模块名 `mooncombo/mooncombo`。`scripts/registry.mbtx` 在临时目录准备 `SHIERWANTANG/mooncombo`，将 `LIBRARY.md` 作为包内的 `README.md`，再从实际归档构建文档，核对包名、版本与安装示例。维护者可在 `moon whoami` 确认账号后，执行 `moon run --target js --deny-warn scripts/registry.mbtx -- --account`。脚本在临时目录准备账号对应的模块，测试实际归档和独立调用示例，不上传文件。进入脚本输出的 `package` 目录执行 `moon publish --dry-run` 可检查发布条件。

## 计算方法与适用范围

原始信号的换算为 100 × [1 − (信号 − 空白均值) / (溶剂均值 − 空白均值)]。仅适用于信号随相对存活上升的表格。均值和标准差按同一坐标的记录计算。SD 描述离散程度，不能当成生物学重复的置信区间。逐条移除时保持单药轴和其他格不变。若第 1 名变化，说明排序敏感，不能据此删除读数。

4PL 只拟合正浓度的抑制率均值。对给定的对数中点和斜率，解析求解上下平台并检查边界，再进行网格与局部搜索。上下平台在 −25 到 125 之间，Hill 斜率在 0.1 到 8 之间。原始值保持不变。相对中点要求平台覆盖，绝对交点要求端点跨 50%，两者均有曲线质量限制。峰值为观测剂量均值的最大值。归一化 AUC 是实测均值对 log₁₀ 浓度积分再除以跨度，比较前应核对横轴范围、时间和读出类型。

联用用同一浓度的两条轴读数 A、B。HSA 参照为 max(A,B)，Bliss 参照为 A+B−AB/100。差值为该格实测均值减去参照值，单位为百分点。排名按每种指标有值的双正浓度格单独计算，并列同名次。结果不代表统计显著性、药理机制证明或临床疗效。
