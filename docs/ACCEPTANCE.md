# MoonCombo · 主分支复现指南

从一条原始读数追到联用排名，再核对模型和网页的输出。 本页适用于 [main](https://github.com/SHIERWANTANG/MoonCombo/tree/main)。v0.1.0 的 GitHub Release 保留首发时的文件。

## 导入自己的数据

可先按[使用指南](BRIEF.md)选择模板，替换表格内容，导入并导出核查表。命令行测试会判断每份模板的 CSV 文件与制表符粘贴文本是否生成同一份报告。下面的固定示例用于回归检查。

## 打开示例

下载 [MoonCombo.html](https://github.com/SHIERWANTANG/MoonCombo/raw/refs/heads/main/MoonCombo.html)，断网后打开默认的 O’Neil 示例。选中格有 4 条读数，ΔBliss 为 +53.32 个百分点，排名 1/16。点击右侧 #7，预览变为 +42.02 和 6/16。还原后导出核查表，记录仍在。见[其他示例](DEMO.md)。

## 从干净的目录构建

安装 [MoonBit](https://www.moonbitlang.com/download/)、[Node.js 24](https://nodejs.org/) 和 Git。`moonc -v` 至少为 `1.0.0-rc3`。以下命令使用 JS 后端运行应用。

```sh
git clone https://github.com/SHIERWANTANG/MoonCombo.git
cd MoonCombo
moon version --all
moon run --target js --deny-warn scripts/check_toolchain.mbtx
moon fmt --check
moon check --target all --deny-warn
moon build --release --target js --deny-warn cmd/main cmd/study cmd/studio
moon test --target js --deny-warn
moon test --target wasm --deny-warn
moon test --target wasm-gc --deny-warn
moon run --target js --deny-warn scripts/bundle.mbtx
moon run --target js --deny-warn scripts/verify.mbtx
node dist/mooncombo.cjs --format summary examples/gdsc.csv
```

预期输出含三组汇总。786-0 的相对中点约为 0.3061 µM，绝对交点约为 0.3362 µM。命令行验证使用仓库随附的冻结权重，核对文件指纹，覆盖错误输入与关闭模型的路径。CI 不下载研究数据库或重新训练。复现实验另见[研究说明](../study/README.md)。

[工作流](../.github/workflows/verify.yml) 在 Ubuntu、Windows 和 macOS 运行 `moon test --target all --deny-warn` 及带 `--release` 的第二轮。Native 目标需要本机 C 编译器。四个目标各运行同一批 28 项测试。 运行记录见 [Actions](https://github.com/SHIERWANTANG/MoonCombo/actions/workflows/verify.yml)。

## 核对实际分发包

在空白 MoonBit 模块中运行以下命令，再按[库文档](../LIBRARY.md)放置 `moon.pkg` 与测试代码，运行 `moon test --target js`。

```sh
moon add SHIERWANTANG/mooncombo@0.1.2
moon tree
```

- [Mooncakes](https://mooncakes.io/docs/SHIERWANTANG/mooncombo@0.1.2) · [版本清单](https://mooncakes.io/api/v0/manifest/SHIERWANTANG/mooncombo@0.1.2) · [公开归档](https://download.mooncakes.io/user/SHIERWANTANG/mooncombo/0.1.2.zip)
- 发布包 SHA-256 为 `cd07afa1fdf27fb15d606e5d6bcc9cabc92478797b272a9629ef9f3f1d511d7c`。
- 源码中的 `mooncombo/mooncombo` 是本地模块名。发布脚本在临时目录中写入注册表命名空间，只打包核心库、测试、文档和许可。工作台与命令行由 GitHub 分发。

## 验证归档与离线交互

在仓库根目录使用 Python 3.12。归档检查只需要标准库，浏览器测试另装 Playwright。

```sh
moon run --target js --deny-warn scripts/registry.mbtx
python -m pip install playwright==1.66.1
python -m playwright install --only-shell chromium
python tests/test_offline.py
```

归档脚本在临时目录解包并逐项比较 17 个文件，构建包文档，提取 GitHub 首页及库文档中的代码，在独立调用方内测试。JS、Wasm、Wasm GC 每个目标共 30 项，包含 28 项包内测试和 2 项调用方测试。不会上传文件。Linux CI 在重建前后各跑一次浏览器检查。

## 代码和来源

入口为 [analysis.mbt](../analysis.mbt)，拟合见 [numeric.mbt](../numeric.mbt)，联用参照见 [features.mbt](../features.mbt)，预测与模型结构校验见 [review.mbt](../review.mbt)。[研究结果和限制](VALIDATION.md)给出跨数据集误差，结果仅适用于体外数据的回顾性分析。
原创代码采用 [MIT](../LICENSE)，示例、字体与编译进应用的核心库许可见[第三方声明](../THIRD_PARTY_NOTICES.md)。
