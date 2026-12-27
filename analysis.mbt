///|
/// Competition ranking with ties. Only measured double-positive cells rank.
#derive(Debug, ToJson)
pub struct Rank {
  value : Double
  rank : Int32
  total : Int32
}

///|
#derive(Debug, ToJson)
pub struct Scores {
  observed : Rank
  hsa : Rank?
  bliss : Rank?
}

///|
/// Sensitivity to one input record at this coordinate. Other cells remain fixed.
#derive(Debug, ToJson)
pub struct Omission {
  rec : Int32
  score : Scores
}

///|
#derive(Debug, ToJson)
pub struct Midpoints {
  relative : Double?
  absolute : Double?
}

///|
#derive(Debug, ToJson)
pub struct Point {
  i : Int32
  j : Int32
  a : Double
  b : Double
  avg : Double
  sd : Double?
  records : Array[Reading]
  ref_hsa : Double?
  ref_bliss : Double?
  scores : Scores?
  omit : Array[Omission]
  omit_dose : Midpoints?
  review : Review?
  alert : Bool
}

///|
/// AUC uses measured positive-dose means and log10 concentration, never the fit.
#derive(Debug, ToJson)
pub struct Curve {
  fit : Fit?
  checks : Crossings?
  path : Array[(Double, Double)]
  log_auc : Double?
  normalized_auc : Double?
  peak : Double?
}

///|
#derive(Debug, ToJson)
pub struct Series {
  id : SeriesKey
  kind : String
  xs : Array[Double]
  ys : Array[Double]
  points : Array[Point]
  curve : Curve?
  reviewed : Int32
  alerts : Int32
  flags : Array[String]
}

///|
#derive(Debug, ToJson)
pub struct Report {
  schema : String
  mode : String
  records : Int32
  plates : Array[Plate]
  groups : Array[Series]
}

///|
fn coordinate_axis(
  values : Array[Double],
  add_zero : Bool,
  limit : Int32,
) -> Array[Double] raise InputError {
  let result : Array[Double] = if add_zero { [0.0] } else { [] }
  for v in values {
    if !result.contains(v) {
      result.push(v)
    }
    if result.length() > limit {
      raise Invalid(
        "单药每组最多 64 个正浓度，联用每轴最多 24 个正浓度",
      )
    }
  }
  result.sort()
  if result.length() == limit && result[0] > 0.0 {
    raise Invalid("单药每组最多 64 个正浓度")
  }
  validate_axis(result, zero=result[0] == 0.0)
  result
}

///|
fn DoseCell::point(self : DoseCell, i : Int32, j : Int32) -> Point {
  let y = self.records.map(r => r.inhibition)
  {
    i,
    j,
    a: self.a,
    b: self.b,
    avg: mean(y),
    sd: sd(y),
    records: self.records,
    ref_hsa: None,
    ref_bliss: None,
    scores: None,
    omit: [],
    omit_dose: None,
    review: None,
    alert: false,
  }
}

///|
fn Point::assess(
  self : Point,
  model : ReviewModel,
  x : Array[Double],
) -> Point raise InputError {
  let r = model.review(x)
  {
    ..self,
    review: Some(r),
    alert: (self.avg - r.predicted).abs() > r.reference_p90,
  }
}

///|
fn curve_summary(
  x : Array[Double],
  y : Array[Double],
  flags : Array[String],
) -> Curve raise InputError {
  let n = x.length()
  let mut auc = 0.0
  for i in 1..<n {
    auc += (@math.log10(x[i]) - @math.log10(x[i - 1])) * (y[i] + y[i - 1]) / 2.0
  }
  let fit = if n >= 5 {
    let f = fit_curve(x, y)
    for hint in f.flags {
      flags.push(hint)
    }
    Some(f)
  } else {
    flags.push("正浓度少于 5 个，保留读数，暂不拟合 4PL")
    None
  }
  let path = []
  if fit is Some(f) {
    let left = @math.ln(x[0])
    let width = @math.ln(x[n - 1]) - left
    for i in 0..<=160 {
      let z = left + width * i.to_double() / 160.0
      let v = f.bottom +
        (f.top - f.bottom) * sigmoid((z - @math.ln(f.midpoint)) * f.hill)
      path.push((@math.exp(z), v))
    }
  }
  {
    fit,
    checks: if n >= 2 {
      Some(crossings(x, y))
    } else {
      None
    },
    path,
    peak: if n > 0 {
      Some(y.fold(init=y[0], larger))
    } else {
      None
    },
    log_auc: if n >= 2 {
      Some(auc)
    } else {
      None
    },
    normalized_auc: if n >= 2 {
      Some(auc / (@math.log10(x[n - 1]) - @math.log10(x[0])))
    } else {
      None
    },
  }
}

///|
fn single(
  points : Array[Point],
  flags : Array[String],
  model : ReviewModel?,
) -> Curve raise InputError {
  let pos = points.filter(p => p.a > 0.0)
  let x = pos.map(p => p.a)
  let y = pos.map(p => p.avg)
  let n = x.length()
  let result = curve_summary(x, y, flags)
  if n >= 6 {
    for k, p in pos {
      let dx = x.copy()
      let dy = y.copy()
      ignore(dx.remove(k))
      ignore(dy.remove(k))
      let f = fit_curve(dx, dy)
      let sens : Midpoints = {
        relative: if f.relative_ok {
          Some(f.midpoint)
        } else {
          None
        },
        absolute: f.absolute50,
      }
      let assessed = if n >= 7 && k > 0 && k < n - 1 && model is Some(m) {
        p.assess(m, mono_features(x, y, k))
      } else {
        p
      }
      points[p.i] = { ..assessed, omit_dose: Some(sens), }
    }
  }
  result
}

///|
priv struct Distribution {
  measured : Array[Double]
  hsa : Array[Double]
  bliss : Array[Double]
}

///|
/// Insert into the original distribution with the old value removed.
fn rank(sorted : Array[Double], old : Double, value : Double) -> Rank {
  let mut lo = 0
  let mut hi = sorted.length()
  while lo < hi {
    let m = (lo + hi) / 2
    if sorted[m] <= value {
      lo = m + 1
    } else {
      hi = m
    }
  }
  let better = sorted.length() - lo - (if old > value { 1 } else { 0 })
  { value, rank: 1 + better, total: sorted.length(), }
}

///|
fn Distribution::score(self : Distribution, p : Point, v : Double) -> Scores {
  let observed = rank(self.measured, p.avg, v)
  if p.ref_hsa is Some(h) && p.ref_bliss is Some(b) {
    {
      observed,
      hsa: Some(rank(self.hsa, p.avg - h, v - h)),
      bliss: Some(rank(self.bliss, p.avg - b, v - b)),
    }
  } else {
    { observed, hsa: None, bliss: None, }
  }
}

///|
fn matrix(
  points : Array[Point],
  x : Array[Double],
  y : Array[Double],
  flags : Array[String],
  model : ReviewModel?,
) -> Unit raise InputError {
  let rows = x.length()
  let cols = y.length()
  let v = Array::makei(rows, _ => Array::make(cols, 0.0))
  let captured = Array::makei(rows, _ => Array::make(cols, false))
  for p in points {
    v[p.i][p.j] = p.avg
    captured[p.i][p.j] = true
  }
  let dist : Distribution = { measured: [], hsa: [], bliss: [], }
  for k, p in points {
    if p.i == 0 || p.j == 0 {
      continue
    }
    dist.measured.push(p.avg)
    if captured[p.i][0] && captured[0][p.j] {
      let (h, b) = references(v[p.i][0], v[0][p.j])
      dist.hsa.push(p.avg - h)
      dist.bliss.push(p.avg - b)
      points[k] = { ..p, ref_hsa: Some(h), ref_bliss: Some(b), }
    }
  }
  dist.measured.sort()
  dist.hsa.sort()
  dist.bliss.sort()
  let missing = (rows - 1) * (cols - 1) - dist.measured.length()
  let unsupported = dist.measured.length() - dist.hsa.length()
  let complete = points.length() ==
    rows * cols - (if captured[0][0] { 0 } else { 1 })
  if dist.measured.is_empty() {
    flags.push("没有两种药同时为正浓度的实测格")
  }
  if missing > 0 {
    flags.push("缺少 \{missing} 个双药格，空格不插补")
  }
  if unsupported > 0 {
    flags.push(
      "\{unsupported} 个实测格缺同剂量单药轴，不计算 HSA / Bliss 差值",
    )
  }
  if rows < 4 || cols < 4 || !complete {
    flags.push(
      "联用模型复核要求每轴至少 3 个正浓度，单药轴和双药格齐全",
    )
  }
  for k, p in points {
    if p.i == 0 || p.j == 0 {
      continue
    }
    let base = dist.score(p, p.avg)
    let n = p.records.length()
    if n >= 2 {
      let total = p.records.fold(init=0.0, (s, r) => s + r.inhibition)
      for r in p.records {
        let value = (total - r.inhibition) / (n - 1).to_double()
        p.omit.push({ rec: r.rec, score: dist.score(p, value), })
      }
    }
    let result = { ..p, scores: Some(base), }
    points[k] = if complete &&
      p.i >= 2 &&
      p.j >= 2 &&
      p.i < rows - 1 &&
      p.j < cols - 1 &&
      model is Some(m) {
      result.assess(m, combo_features(x, y, v, p.i, p.j))
    } else {
      result
    }
  }
}

///|
fn summarize(
  id : SeriesKey,
  grid : Map[String, DoseCell],
  model : ReviewModel?,
) -> Series raise InputError {
  let combo = id.drug2 != ""
  let cells = grid.values().collect()
  let xs = coordinate_axis(
    cells.map(c => c.a),
    combo,
    if combo {
      25
    } else {
      65
    },
  )
  let ys = if combo {
    coordinate_axis(cells.map(c => c.b), true, 25)
  } else {
    [0.0]
  }
  let points : Array[Point] = []
  let flags : Array[String] = []
  for i, a in xs {
    for j, b in ys {
      if grid.get(dose_key(a, b)) is Some(c) {
        points.push(c.point(i, j))
      }
    }
  }
  let mut outside = 0
  let mut spread = 0
  let mut identical = 0
  for p in points {
    for r in p.records {
      if r.inhibition < 0.0 || r.inhibition > 100.0 {
        outside += 1
      }
    }
    if p.sd is Some(s) {
      if s >= 10.0 {
        spread += 1
      }
      if s == 0.0 {
        identical += 1
      }
    }
  }
  if outside > 0 {
    flags.push("\{outside} 条抑制率超出 0–100%，已按实测值保留")
  }
  if spread > 0 {
    flags.push(
      "\{spread} 个坐标的记录标准差达到 10 个百分点，请复核重复间差异",
    )
  }
  if identical > 0 {
    flags.push(
      "\{identical} 个坐标的多条读数完全相同，请核对是否复用了记录",
    )
  }
  let curve = if combo {
    matrix(points, xs, ys, flags, model)
    None
  } else {
    Some(single(points, flags, model))
  }
  let reviewed = points.filter(p => p.review is Some(_)).length()
  let alerts = points.filter(p => p.alert).length()
  if alerts > 0 {
    flags.push(
      "\{alerts} 个内点的遮挡预测误差大于验证集 P90，请回查原始记录",
    )
  }
  {
    id,
    kind: if combo {
      "combo"
    } else {
      "mono"
    },
    xs,
    ys,
    points,
    curve,
    reviewed,
    alerts,
    flags,
  }
}

///|
/// Analyze a CSV or TSV document locally. Use readout="inhibition" or "viability"
/// when importing a generic response column. Percentages use a 0–100 scale.
///
/// ```mbt check
/// test {
///   let r = @mooncombo.analyze("dose,unit,viability\n25,nM,72\n50,nM,63")
///   assert_eq(r.groups[0].points[0].avg, 28.0)
/// }
/// ```
pub fn analyze(
  text : String,
  readout~ : String = "auto",
  model? : ReviewModel,
) -> Report raise InputError {
  let batch = parse_input(text, readout)
  let groups = []
  for id, grid in batch.data {
    groups.push(summarize(id, grid, model))
  }
  {
    schema: "MoonCombo/1",
    mode: batch.mode,
    records: batch.count,
    plates: batch.plates,
    groups,
  }
}
