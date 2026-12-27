///|
fn lerp(a : Double, b : Double, t : Double) -> Double {
  a + (b - a) * t
}

///|
/// Unit weights per dose. Pool adjacent violators.
fn monotone(y : Array[Double]) -> Array[Double] {
  let levels : Array[Double] = []
  let sizes : Array[Int32] = []
  for v in y {
    levels.push(v)
    sizes.push(1)
    while levels.length() >= 2 {
      let j = levels.length() - 1
      if levels[j - 1] <= levels[j] {
        break
      }
      let n = sizes[j - 1] + sizes[j]
      levels[j - 1] = (
          levels[j - 1] * sizes[j - 1].to_double() +
          levels[j] * sizes[j].to_double()
        ) /
        n.to_double()
      sizes[j - 1] = n
      ignore(levels.pop())
      ignore(sizes.pop())
    }
  }
  let output = []
  for i, v in levels {
    for _ in 0..<sizes[i] {
      output.push(v)
    }
  }
  output
}

///|
/// Leave out an entire interior dose. The response at 'at' is never read.
/// The first three outputs are local interpolation, isotonic and 4PL baselines.
/// Model features are fixed for the v1 study only.
pub fn mono_features(
  x : Array[Double],
  y : Array[Double],
  at : Int32,
) -> Array[Double] raise InputError {
  if x.length() != y.length() ||
    x.length() < 7 ||
    at < 1 ||
    at >= x.length() - 1 {
    raise Invalid(
      "内点复核需要至少 7 个不同正浓度，且复核点两侧均有实测值",
    )
  }
  validate_axis(x, zero=false)
  let logs = x.map(z => @math.ln(z))
  let known = []
  let doses = []
  for i in 0..<x.length() {
    if i != at {
      validate_observation(y[i])
      known.push(y[i])
      doses.push(logs[i])
    }
  }
  let j = at - 1
  let width = logs[at + 1] - logs[j]
  let fraction = (logs[at] - logs[j]) / width
  let left = known[j]
  let right = known[at]
  let linear = lerp(left, right, fraction)
  let m = monotone(known)
  let iso = lerp(m[j], m[at], fraction)
  let f = optimize(doses, known)
  let logistic = predict(f, logs[at])
  let n = known.length()
  let mut dev = 0.0
  for k, v in known {
    dev += (v - predict(f, doses[k])).abs()
  }
  let avg = mean(known)
  let diffs = [ for i in 1..<n => known[i] - known[i - 1] ]
  let local_before = if j > 0 { left - known[j - 1] } else { 0.0 }
  let local_after = if at + 1 < n { known[at + 1] - right } else { 0.0 }
  [
    linear,
    iso,
    logistic,
    iso - linear,
    logistic - linear,
    left,
    right,
    right - left,
    local_before,
    local_after,
    width,
    fraction,
    avg,
    median(known),
    median(diffs.map(v => v.abs())),
    known[0],
    known[n - 1],
    n.to_double(),
    at.to_double() / n.to_double(),
    dev / n.to_double(),
    f.slope,
    f.high - f.low,
    span(known),
    (logs[at] - f.center) * f.slope,
  ]
}

///|
fn fraction(x : Array[Double], i : Int32) -> Double {
  let q = @math.ln(x[i - 1])
  (@math.ln(x[i]) - q) / (@math.ln(x[i + 1]) - q)
}

///|
fn extend_symmetric(features : Array[Double], p : Double, q : Double) -> Unit {
  features.push((p + q) / 2.0)
  features.push((p - q).abs())
}

///|
/// Compare reported inhibition percentages. The results are differences in
/// percentage points, never evidence of statistical significance.
///
/// ```mbt check
/// test {
///   let (h, b) = @mooncombo.references(20.0, 30.0)
///   assert_eq(h, 30.0)
///   assert_eq(b, 44.0)
/// }
/// ```
pub fn references(a : Double, b : Double) -> (Double, Double) raise InputError {
  validate_observation(a)
  validate_observation(b)
  (larger(a, b), a + b - a * b / 100.0)
}

///|
/// Leave out an interior cell and its replicates. Symmetric under transposition.
/// Axes include zero and the observed monotherapies. The origin is not used.
/// Outputs start with local interpolation, HSA, Bliss and local Bliss residual.
pub fn combo_features(
  x : Array[Double],
  y : Array[Double],
  v : Array[Array[Double]],
  i : Int32,
  j : Int32,
) -> Array[Double] raise InputError {
  if i < 2 ||
    j < 2 ||
    i >= x.length() - 1 ||
    j >= y.length() - 1 ||
    v.length() != x.length() ||
    v.any(row => row.length() != y.length()) {
    raise Invalid("复核格须有同剂量单药和四周相邻的正浓度")
  }
  validate_axis(x, zero=true)
  validate_axis(y, zero=true)
  let t = fraction(x, i)
  let u = fraction(y, j)
  let a = v[i][0]
  let b = v[0][j]
  let (hsa, bliss) = references(a, b)
  let l = v[i - 1][j]
  let r = v[i + 1][j]
  let d = v[i][j - 1]
  let z = v[i][j + 1]
  let corners = [
    v[i - 1][j - 1],
    v[i + 1][j - 1],
    v[i - 1][j + 1],
    v[i + 1][j + 1],
  ]
  let border = [l, r, d, z]
  for s in border {
    validate_observation(s)
  }
  for s in corners {
    validate_observation(s)
  }
  let row = lerp(l, r, t)
  let col = lerp(d, z, u)
  let base = (row + col) / 2.0
  let (lh, lb) = references(v[i - 1][0], b)
  let (rh, rb) = references(v[i + 1][0], b)
  let (dh, db) = references(a, v[0][j - 1])
  let (zh, zb) = references(a, v[0][j + 1])
  let adj_b = bliss + base - (lerp(lb, rb, t) + lerp(db, zb, u)) / 2.0
  let adj_h = hsa + base - (lerp(lh, rh, t) + lerp(dh, zh, u)) / 2.0
  let diag = lerp(
    lerp(corners[0], corners[1], t),
    lerp(corners[2], corners[3], t),
    u,
  )
  let result = [
    base,
    hsa,
    bliss,
    adj_b,
    adj_h,
    diag,
    diag - base,
    base - bliss,
    base - hsa,
    adj_b - base,
    adj_h - base,
    smaller(a, b),
    median(border),
    span(border),
    corners[0],
    corners[3],
  ]
  extend_symmetric(result, row, col)
  extend_symmetric(result, l, d)
  extend_symmetric(result, r, z)
  extend_symmetric(result, r - l, z - d)
  extend_symmetric(result, corners[1], corners[2])
  extend_symmetric(
    result,
    a - lerp(v[i - 1][0], v[i + 1][0], t),
    b - lerp(v[0][j - 1], v[0][j + 1], u),
  )
  extend_symmetric(result, t, u)
  extend_symmetric(
    result,
    @math.ln(x[i + 1]) - @math.ln(x[i - 1]),
    @math.ln(y[j + 1]) - @math.ln(y[j - 1]),
  )
  result
}
