# MoonCombo

MoonCombo 是用 MoonBit 编写的体外药效分析库。它读取 CSV 或 TSV 文本，拟合单药浓度反应曲线，计算双药联用的 HSA 与 Bliss 参照值，并保留每条读数的记录号和孔位。

MoonCombo analyzes in-vitro dose responses and two-drug combinations. It accepts a CSV or TSV string and returns a report with the original measurements, fitted curves and reference scores. The library uses only MoonBit core and performs no file I/O or network calls.

[Offline studio and CLI](https://github.com/SHIERWANTANG/MoonCombo/releases/tag/v0.1.0) · [Examples](https://github.com/SHIERWANTANG/MoonCombo/tree/v0.1.0/examples) · [Validation and limitations](https://github.com/SHIERWANTANG/MoonCombo/blob/main/docs/VALIDATION.md)

## Installation

```sh
moon add SHIERWANTANG/mooncombo@0.1.2
```

## Minimal consumer

Import the root package in `moon.pkg`.

```moonbit
import {
  "SHIERWANTANG/mooncombo" @mc,
}
```

Place this test in your consumer module. It uses only synthetic numbers.

```moonbit
test "read a table and compare references" {
  let report = @mc.analyze("dose,unit,viability\n25,nM,72\n50,nM,63")
  assert_eq(report.records, 2)
  let p = report.groups[0].points[0]
  assert_eq(p.avg, 28.0)
  assert_eq(p.records[0].rec, 1)
  let (hsa, bliss) = @mc.references(20.0, 30.0)
  assert_eq(hsa, 30.0)
  assert_eq(bliss, 44.0)
  assert_true(report.audit_csv().contains("inhibition_pct"))
  assert_true(report.summary_csv().contains("abs_ic50_uM"))
}
```

Use `moon test --target js`, `moon test --target wasm` or `moon test --target wasm-gc`. Invalid rows raise `@mc.Invalid(message)`. JSON serialization uses the report schema `MoonCombo/1`. Missing estimates are optional fields.

## Reading results

- `analyze` accepts inhibition or viability as percentages, or raw signals with matched plate controls. An ambiguous `response` column needs `readout="inhibition"` or `readout="viability"`. Group identifiers and record numbers remain attached. Concentrations are normalized to µM.
- `fit_curve` fits a bounded ascending four-parameter logistic curve on positive concentrations. Report the relative midpoint only when `relative_ok` holds. `absolute50` is optional. `crossings` independently calculates direct and isotonic interpolated crossings.
- `references` returns HSA and Bliss reference percentages. Subtract the matched reference from the observed inhibition for a difference in percentage points. `scores` uses competition ranking. `omit` previews one record at a time without removing the underlying observations.
- `analyze` defaults to no predictive model. To check a held-out interior coordinate, read the trusted [frozen weights](https://github.com/SHIERWANTANG/MoonCombo/blob/v0.1.0/study/results/weights.json) outside this library, then call `@mc.analyze(text, model=@mc.load_review_model(weights))`. The loader checks the schema, tree depth, parent links, feature indices and finite weights. Predictions never replace observations. See [sources and attribution](https://github.com/SHIERWANTANG/MoonCombo/blob/main/THIRD_PARTY_NOTICES.md) if redistributing the weights.

The registry archive contains the numerical core, tests, this guide and the MIT license. The GitHub release contains the browser, command line, examples and full study. For retrospective in-vitro research and education only. These results cannot establish clinical efficacy, drug interactions in patients or treatment decisions.
