# 从公开观测复现模型选择与验证

普通用户直接打开 [MoonCombo.html](../MoonCombo.html)，以下步骤只给需要重跑研究的人。结果与解释见 [VALIDATION.md](../docs/VALIDATION.md)。所有命令从仓库根目录执行。建议在新副本操作，训练与评估会重写该副本的 `study/results` 同名文件。保持 Python 断言开启。

## 环境与输入

复现环境为 Windows x64、Python 3.12、Node.js 24.19、MoonBit 0.1.20261126。使用现成权重运行应用无需科学计算依赖。运行整套研究建议留出 2 GB 以上工作空间。固定数据目录 `study/data` 与中间文件夹 `study/work` 均不纳入版本库。

```powershell
python -m venv .venv
.venv\Scripts\python.exe -m pip install -r study/requirements.txt
.venv\Scripts\python.exe -m pip check
New-Item -ItemType Directory -Force study/data
curl.exe --config study/drugcomb.curl
curl.exe --config study/hms.curl
curl.exe --config study/prism.curl
moon build --release --target js cmd/study
```

以下用 `python` 表示刚创建的虚拟环境解释器。Windows 可将其替换为 `.venv\Scripts\python.exe`。其他平台用 `.venv/bin/python` 和 `curl`。所有来源都在 [第三方声明](../THIRD_PARTY_NOTICES.md)中列明。下载前请了解原数据提供方条款。

| 数据源 | 用途 | 文件 | 校验 |
| --- | --- | --- | --- |
| [DrugComb](https://doi.org/10.5281/zenodo.24780030) | 主研究开发、组合外部队列 | 1.5 无 AstraZeneca 文件的 50 个字节区间，非全库 | [区间](drugcomb.curl)与 [SHA256SUMS](SHA256SUMS) |
| [HMS LINCS](https://lincs.hms.harvard.edu/hafner-natmethods-2016/) | 单药跨库检验 | [20268 数据工作簿](hms.curl)，用 Data 页的 Relative Cell Count | [SHA256SUMS](SHA256SUMS) |
| [DepMap PRISM](https://doi.org/10.6084/m9.figshare.20564034.v1) | 追加外部检验 | [20Q2 次筛](prism.curl)的说明、处理条件和合并后 log₂FC | [PRISM-SHA256SUMS](PRISM-SHA256SUMS) |

程序按清单先核对字节散列。若网络代理忽略 HTTP Range、源站改变内容或下载中断，会拒绝处理。可针对未完成文件按相同地址和区间重新获取，保留原散列。无需上游的拟合参数、化学结构或患者信息。

## 主研究

[协议](PROTOCOL.md)记录任务、隔离、主指标与事先约定的选择方法。使用固定随机种子，不用留出集调参。研发时模型选择文件先于测试结果提交。

```sh
python study/observations.py
node _build/js/release/build/cmd/study/study.js
python study/fit.py train
python study/fit.py evaluate
node _build/js/release/build/cmd/study/study.js --audit
python study/check_runtime.py
```

1. `observations.py` 只读取通过校验的来源，过滤、归并并写入 `series.jsonl` 与 [cohorts.json](results/cohorts.json)。先按完整药物目标分配集合，再按稳定哈希选内点。
2. `cmd/study` 保存目标，屏蔽该坐标，再计算来自 [features.mbt](../features.mbt) 的 24 维单药或 32 维联用特征。正式网页与批量核查均用 MoonBit 实现。没有独立手写一套近似训练特征。
3. `fit.py train` 只以训练数据估计模型，以验证集决定候选。生成 [selection.json](results/selection.json)、[weights.json](results/weights.json) 和中间候选文件。只导出树节点与数值元数据，不加载 pickle。
4. `fit.py evaluate` 检查方案、特征、候选及权重的 SHA-256，计算 [test.json](results/test.json)。区间按同一药物或药对的配对误差差成组重采样 2,000 次。各研究单独报告。
5. `--audit` 在 MoonBit 中重新遮挡并推理，`check_runtime.py` 核查每个目标、分组、一致性及普通插值、HSA、Bliss 的独立公式，生成 [runtime_check.json](results/runtime_check.json)。核心库把输入特征按 scikit-learn 的 float32 阈值语义分支。

**v0.1.0 的权重 SHA-256** 为 `fe4861b8531d1b85ac067265c306257d1156f3cb4320cb95f343c0fdfc27a074`。可用 `git diff --exit-code -- study/results` 与原仓库结果比较。库版本、平台数学实现和浮点分支可能引起差异。若权重不同，请保留原始文件并区分新试验与已发布试验。运行库当前只接受 `masked-v1` 对应的两组深度 3、各 60 棵树的锁定结构。

## 追加验证和独立函数检验

PRISM 按[追加方案](PRISM.md)复用已发布权重，检查原始权重散列，未将追加测试用于更新模型。若只需重跑追加检验，可直接从干净仓库中的冻结权重运行。模拟实验只需编译后的 `cmd/study` 和 Python 依赖。

```sh
python study/prism.py prepare
node _build/js/release/build/cmd/study/study.js --prism
python study/prism.py evaluate
python study/ic50.py prepare
node _build/js/release/build/cmd/study/study.js --curves
python study/ic50.py evaluate
git diff --exit-code -- study/results
```

[prism.json](results/prism.json)列出各方法表现及原验证集阈值在新来源下的超出比例。[ic50.json](results/ic50.json)对应[独立模拟方案](IC50.md)，检查 4PL 的报告比例与交点误差，另逐项核对直接插值和保序插值的 10,000 个结果或缺值。新平台请先单独测量复核误差与报告率，不应直接沿用开发数据的阈值。

## 复现记录

已从提交 `56dd136` 的干净副本，仅复制两个校验清单指定的输入文件，重新生成主研究、PRISM 和模拟试验。七个版本化 JSON 结果文件与 Git 快照一致。后续 CSV 导出功能和文档不改变这些处理代码与结果。公开 CI 单独验证程序、权重指纹、示例和断网工作台，不会在每次提交下载大型研究库。
