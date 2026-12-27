# MoonCombo

[![持续验证](https://github.com/SHIERWANTANG/MoonCombo/actions/workflows/verify.yml/badge.svg)](https://github.com/SHIERWANTANG/MoonCombo/actions/workflows/verify.yml)
[![MIT](https://img.shields.io/badge/code-MIT-0D7469)](LICENSE)

**把一张体外药效表变成可以逐条核对的结果。** MoonCombo 用 MoonBit 处理浓度反应、联用矩阵与重复读数。打开一个 HTML 就能在断网状态下导入 CSV、回查原始记录、试算排名变化、导出图表和可重开的分析报告。

[下载离线工作台](https://github.com/SHIERWANTANG/MoonCombo/releases/download/v0.1.0/MoonCombo.html) · [两分钟演示](docs/DEMO.md) · [运行与验证速查 PDF](docs/MoonCombo-brief.pdf) · [速查正文](docs/BRIEF.md) · [版本与附件](https://github.com/SHIERWANTANG/MoonCombo/releases)

[从一条读数看源码](docs/ARCHITECTURE.md) · [MoonBit 库示例](LIBRARY.md) · [算法与验证](docs/VALIDATION.md) · [研究复现](study/README.md) · [数据与许可](THIRD_PARTY_NOTICES.md)

> 下载后保存为 `MoonCombo.html`，用现代浏览器直接打开。无需服务器、账户、网络、Python 或 GPU。仅用于已有体外读数的研究和教学，不能据此判断患者疗效或决定用药。

![MoonCombo 联用矩阵及逐条移除预览](docs/studio.png)

## 先看一个会改变排名的读数

1. 打开工作台，默认载入 O’Neil 联用示例。选中的格子有四条记录，抑制率均值为 **57.77%**，减去 Bliss 参照 **4.45%**，差值为 **+53.32 个百分点**，位列 16 格中的第 1。
2. 点击右侧 **#7**。只在预览里暂时移除这一条，差值变成 **+42.02**，排名降到 **第 6**。换点 #57，差值变为 +67.10。原始记录和导出数据保持原样。
3. 切换到「实测」并点「定位最高值」，另一个格子的实测抑制率为 **93.38%**。保持选中并切回 ΔBliss，这一格的差值为 **+15.16**。两个指标回答的问题不同。
4. 打开「模型与验证」查看每个数据来源上的误差，或使用「导出结果」生成核查 CSV、JSON、SVG、PNG 和交互报告。

## 用自己的数据

直接粘贴带表头的制表符表格，或拖入 UTF-8 CSV / TSV。每个输入文件最多 20,000 条、256 组，单药每组最多 64 个正浓度，联用每轴最多 24 个正浓度。

| 输入示例 | 需要的列 | 能核对什么 |
| --- | --- | --- |
| [GDSC1 单药](examples/gdsc.csv) | `drug,cell,dose,unit,inhibition` | 三组曲线叠加，4PL、相对和绝对 IC₅₀、实测峰值与对数 AUC |
| [联用](examples/oneil.csv) | `drug1,drug2,conc1,conc2,unit,inhibition` | 实测值、ΔHSA、ΔBliss、单药轴和逐条移除敏感性 |
| [模拟原始信号](examples/plate.csv) | `plate,plate_size,well,role,drug,cell,dose,unit,signal` | 同板空白与溶剂对照、重复孔、96 或 384 孔定位 |
| [模拟部分响应](examples/partial.csv) | `drug,cell,dose,unit,viability` | 有相对中点却没有 50% 抑制交点的情况 |

- **读数**按百分数输入。如 85 表示 85%。表头 `response` 含义不明时需指定读数类型。原始信号必须同板具备 `blank`、`vehicle` 及 `sample` 标签，信号越大对应相对存活越高。
- **分组**采用 `block + cell + time + plate + drug1 + drug2`，缺省字段按空值处理。同组同浓度的记录等权，`rep` 只用于追溯。不同实验请填写不同分组，避免被当成重复。
- **单位**支持 pM、nM、uM / µM、mM、M，可分别用 `unit_a`、`unit_b`，统一换算至 µM 后按 12 位有效数字归组。
- **缺测**保留空白。联用两条对应单药轴不齐时无法计算该格差值。模型只做遮挡复核，预测永远不回填。超出 0–100% 的值保留并提示。
- **隐私**不上传、不自动持久化。刷新会丢失未保存的导入。交互 HTML 含本次的原始表格，分享前请核对敏感信息。

![GDSC1 示例中的三组实测点和 4PL 曲线](docs/curves.png)

## 模型究竟学了什么

每条曲线或矩阵遮住一个实测内点及其重复，只用同一组的其他观测预测它。模型学习相对局部插值的修正量，训练与推理共用 MoonBit 特征。按药物或无序药对隔离，按验证集误差从单药 7 种、联用 9 种方法中选出两个深度上限为 3 的梯度提升树模型。汇总 MAE 以百分点表示，先在药物或药对内平均，再按研究等权。

| 主研究 | 训练 / 验证 | 内部测试 · 插值 → 模型 | 外部研究 · 插值 → 模型 |
| --- | ---: | ---: | ---: |
| 单药 | 15,518 / 4,418 | 6.424 → **6.056**，4,491 条 | 7.836 → **7.102**，4,858 条 |
| 联用 | 19,804 / 7,205 | 7.844 → **4.086**，7,163 条 | 7.346 → **5.427**，2,643 条 |

主研究共 66,100 个遮挡点，来自 DrugComb 1.5 抽样和 HMS LINCS。FLOBAK 上模型比插值多错 0.612 个百分点。另用 708,333 条 PRISM 曲线检验冻结模型，误差从 29.47 降至 27.36，但原验证集阈值会标记 59.7% 的点。**换平台后需重新核对误差尺度。** 这些分数不能证明协同机制，也不能衡量临床药效或 IC₅₀ 真值。另有 5,000 条模拟曲线用于检查已知交点。

## 从源码运行

实测环境为 MoonBit `0.1.20261126`、Node.js 24、Python 3.12。普通分析无需重训或下载数据库。在仓库根目录运行以下命令。

```sh
moon run --target js cmd/main -- examples/gdsc.csv
moon run --target js cmd/main -- --no-model examples/oneil.csv
moon check --target all --deny-warn
moon test --target js --deny-warn
moon test --target wasm --deny-warn
moon test --target wasm-gc --deny-warn
moon build --target js --release cmd/main cmd/studio cmd/study
moon run --target js scripts/bundle.mbtx
moon run --target js scripts/verify.mbtx
node dist/mooncombo.cjs examples/plate.csv
node dist/mooncombo.cjs --format audit examples/oneil.csv > audit.csv
node dist/mooncombo.cjs --format summary examples/gdsc.csv > summary.csv
```

文件名 `-` 从标准输入读表，`--readout inhibition|viability|signal` 指定 `response` 含义。默认将 JSON 写入标准输出，`--format audit` 和 `--format summary` 分别生成逐条和汇总 CSV。网页和命令行共用 MoonBit 导出逻辑。失败诊断写入标准错误并以非零状态退出。`--no-model` 只关闭预测。浏览器自动验收另需 Playwright，详见 [演示与验收](docs/DEMO.md)。

## 作为 MoonBit 库使用

[核心库文档](LIBRARY.md)的例子可以直接放进独立的 MoonBit 项目。默认的 `analyze` 无需模型，不读写文件。在源码根目录执行 `moon package --list` 可构建核心包。`.moonignore` 只保留核心、测试、库文档、许可证和模块配置。完整程序、案例、数据出处及研究记录见 GitHub Release 和仓库。

本地验收命令 `moon run --target js --deny-warn scripts/registry.mbtx` 使用系统临时目录构建并解开真实归档，逐项对比文件，再用独立模块运行库文档示例。需 MoonBit、Node.js 及 Python 3 标准库，每个目标运行 25 项库测试和 1 项调用方测试。

源码中的 `mooncombo/mooncombo` 是本地模块名。若维护者已运行 `moon login` 并通过 `moon whoami` 核对用户名，可给上面的验收命令追加 `-- --account`，在临时目录生成以实际账号为前缀的候选包。仓库源文件保持原样。脚本不会上传文件，也不会把任何登录信息打进包中。发布前需在输出的 `package` 目录中执行 `moon publish --dry-run`，远端状态以 [Mooncakes](https://mooncakes.io/) 为准。

## 代码与许可

- `delimited.mbt`、`readings.mbt`、`analysis.mbt` 解析数据、处理单位和对照、保留行号并计算敏感性。
- `numeric.mbt`、`crossings.mbt`、`features.mbt`、`review.mbt` 实现有界 4PL、插值核对、遮挡特征和树模型推理。
- `cmd/main` 是 Node 命令行，`cmd/studio` 驱动浏览器 Worker，`studio/` 负责交互和图表。`cmd/study` 是批量核查入口。纯 MoonBit 核心无文件或网络依赖，可作为模块复用，见 [公开 API](pkg.generated.mbti)。
- `study/` 的 Python 代码用于离线模型训练与独立统计。测试、权重指纹和按来源分数均随源码提供，原始数据库按校验清单另行获取。
- 原创代码采用 [MIT](LICENSE)。内嵌运行库和示例按[第三方许可](THIRD_PARTY_NOTICES.md)分别提供。开发采用 AI 辅助，涉及设计、编码、试验、测试与文档。
