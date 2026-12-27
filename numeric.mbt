///|
/// Invalid or ambiguous analytical input. No automatic clipping or imputation.
#derive(Debug)
pub(all) suberror InputError {
  Invalid(String)
}

///|
fn clamp(x : Double, lo : Double, hi : Double) -> Double {
  if x < lo {
    lo
  } else if x > hi {
    hi
  } else {
    x
  }
}

///|
fn smaller(x : Double, y : Double) -> Double {
  if x < y {
    x
  } else {
    y
  }
}

///|
fn larger(x : Double, y : Double) -> Double {
  if x > y {
    x
  } else {
    y
  }
}

///|
fn mean(y : Array[Double]) -> Double {
  y.fold(init=0.0, (s, v) => s + v) / y.length().to_double()
}

///|
fn span(y : Array[Double]) -> Double {
  y.fold(init=y[0], larger) - y.fold(init=y[0], smaller)
}

///|
fn median(y : Array[Double]) -> Double {
  let z = y.copy()
  z.sort()
  let n = z.length()
  (z[n / 2] + z[(n - 1) / 2]) / 2.0
}

///|
fn validate_axis(x : Array[Double], zero~ : Bool) -> Unit raise InputError {
  if x.is_empty() || (zero && x[0] != 0.0) {
    raise Invalid("浓度轴为空或缺少零浓度单药轴")
  }
  for i, v in x {
    if !v.is_finite() ||
      v < 0.0 ||
      (v > 0.0 && (v < 1.0e-30 || v > 1.0e30)) ||
      (v == 0.0 && !zero) ||
      (i > 0 && (v <= x[i - 1] || @math.ln(v) <= @math.ln(x[i - 1]))) {
      raise Invalid("浓度须有限、按升序排列且互不重合")
    }
  }
}

///|
fn validate_observation(y : Double) -> Unit raise InputError {
  if !y.is_finite() || y.abs() > 1.0e8 {
    raise Invalid(
      "读数非有限或超出可计算范围，请核对单位与对照",
    )
  }
}

///|
fn sigmoid(x : Double) -> Double {
  if x > 0.0 {
    1.0 / (1.0 + @math.exp(-x))
  } else {
    let t = @math.exp(x)
    t / (1.0 + t)
  }
}

///|
/// Bounded increasing logistic fit to inhibition percentages.
/// bottom and top are fitted asymptotes, midpoint is relative, in the input unit.
#derive(ToJson, Debug)
pub struct Fit {
  bottom : Double
  top : Double
  midpoint : Double
  hill : Double
  rmse : Double
  r2 : Double?
  absolute50 : Double?
  relative_ok : Bool
  flags : Array[String]
}

///|
priv struct Trial {
  low : Double
  high : Double
  center : Double
  slope : Double
  loss : Double
}

///|
/// For a fixed log-midpoint and slope, solve the two remaining parameters
/// analytically. Test the edges of the bounded region when the OLS fit is outside.
fn trial(
  logx : Array[Double],
  y : Array[Double],
  center : Double,
  slope : Double,
) -> Trial {
  let n = y.length().to_double()
  let mut ss = 0.0
  let mut s = 0.0
  let mut sy = 0.0
  let mut sum = 0.0
  let mut yy = 0.0
  for i, v in y {
    let t = sigmoid((logx[i] - center) * slope)
    ss += t * t
    s += t
    sy += t * v
    sum += v
    yy += v * v
  }
  let flat = clamp(sum / n, -25.0, 125.0)
  let mut lo = flat
  let mut hi = flat
  let mut best = yy + n * flat * flat - 2.0 * flat * sum
  fn consider(b : Double, a : Double) -> Unit {
    if b >= -25.0 && a <= 125.0 && a >= b {
      let d = a - b
      let v = yy + n * b * b + ss * d * d + 2.0 * (b * d * s - b * sum - d * sy)
      if v < best {
        best = v
        lo = b
        hi = a
      }
    }
  }
  let det = n * ss - s * s
  if det > 1.0e-12 {
    let d = (n * sy - s * sum) / det
    let b = (sum - d * s) / n
    consider(b, b + d)
  }
  if ss > 1.0e-12 {
    consider(-25.0, clamp(-25.0 + (sy + 25.0 * s) / ss, -25.0, 125.0))
  }
  let den = n - 2.0 * s + ss
  if den > 1.0e-12 {
    consider(clamp((sum - sy - 125.0 * (s - ss)) / den, -25.0, 125.0), 125.0)
  }
  { low: lo, high: hi, center, slope, loss: larger(0.0, best), }
}

///|
fn optimize(logx : Array[Double], y : Array[Double]) -> Trial {
  let n = y.length()
  let width = logx[n - 1] - logx[0]
  let mut best = trial(logx, y, logx[n / 2], 1.0)
  for k in -2..<=10 {
    for h in [0.25, 0.5, 1.0, 2.0, 4.0, 8.0] {
      let p = trial(logx, y, logx[0] + k.to_double() * width / 8.0, h)
      if p.loss < best.loss {
        best = p
      }
    }
  }
  let mut step = width / 8.0
  let mut rate = 0.5
  for _ in 0..<64 {
    let before = best
    for
      (dc, dh) in [
        (1, 0),
        (-1, 0),
        (0, 1),
        (0, -1),
        (1, 1),
        (-1, -1),
        (-1, 1),
        (1, -1),
      ] {
      let c = clamp(
        before.center + step * dc.to_double(),
        logx[0] - width / 2.0,
        logx[n - 1] + width / 2.0,
      )
      let h = clamp(before.slope * @math.exp(rate * dh.to_double()), 0.1, 8.0)
      let p = trial(logx, y, c, h)
      if p.loss < best.loss {
        best = p
      }
    }
    if best.loss >= before.loss {
      step *= 0.5
      rate *= 0.5
      if rate < 1.0e-7 {
        break
      }
    }
  }
  best
}

///|
/// Fit a bounded four-parameter curve, with equal weight per distinct dose.
/// Zero concentration controls must be supplied separately from positive doses.
/// A midpoint may describe a poor fit. Check relative_ok before reporting it.
///
/// ```mbt check
/// test {
///   let f = @mooncombo.fit_curve([0.01,0.1,1.0,10.0,100.0], [1.0,9.1,50.0,90.9,99.0])
///   assert_true((f.midpoint-1.0).abs() < 0.02)
/// }
/// ```

///|
pub fn fit_curve(x : Array[Double], y : Array[Double]) -> Fit raise InputError {
  if x.length() != y.length() || x.length() < 5 {
    raise Invalid(
      "四参数拟合至少需要 5 个不同的正浓度及对应均值",
    )
  }
  validate_axis(x, zero=false)
  for v in y {
    validate_observation(v)
  }
  let logx = x.map(z => @math.ln(z))
  let fit = optimize(logx, y)
  let mu = mean(y)
  let mut sse = 0.0
  let mut sst = 0.0
  let mut reversed = 0
  for i, v in y {
    let residual = v - predict(fit, logx[i])
    sse += residual * residual
    sst += (v - mu) * (v - mu)
    if i > 0 && y[i - 1] - v > 10.0 {
      reversed += 1
    }
  }
  let flags : Array[String] = []
  let n = x.length()
  let mid = @math.exp(fit.center)
  let r2 = if sst < 1.0e-9 { None } else { Some(1.0 - sse / sst) }
  if fit.high - fit.low < 10.0 || span(y) < 10.0 {
    flags.push("响应幅度不足 10 个百分点")
  }
  if mid < x[0] || mid > x[n - 1] {
    flags.push("相对中点落在实测范围外")
  }
  if r2.unwrap_or(-1.0) < 0.8 {
    flags.push("拟合解释度低或响应持平")
  }
  if fit.slope >= 7.99 ||
    fit.slope <= 0.101 ||
    fit.low <= -24.99 ||
    fit.high >= 124.99 {
    flags.push("参数触及拟合边界")
  }
  if reversed > 0 {
    flags.push("相邻浓度出现超过 10 个百分点的反向变化")
  }
  let bracket = y[0] <= 50.0 && y[n - 1] >= 50.0
  let allow_abs = flags.is_empty()
  if sigmoid((logx[0] - fit.center) * fit.slope) > 0.2 ||
    sigmoid((logx[n - 1] - fit.center) * fit.slope) < 0.8 {
    flags.push("实测点未充分覆盖两端平台")
  }
  let relative_ok = flags.is_empty()
  let mut absolute50 = None
  if !bracket {
    flags.push("两端实测均值未跨越 50% 抑制率")
  } else if allow_abs && fit.low < 50.0 && fit.high > 50.0 {
    let a = @math.exp(
      fit.center + @math.ln((50.0 - fit.low) / (fit.high - 50.0)) / fit.slope,
    )
    if a >= x[0] && a <= x[n - 1] {
      absolute50 = Some(a)
    } else {
      flags.push("拟合交点位于实测范围外")
    }
  }
  {
    bottom: fit.low,
    top: fit.high,
    midpoint: mid,
    hill: fit.slope,
    rmse: (sse / n.to_double()).sqrt(),
    r2,
    absolute50,
    relative_ok,
    flags,
  }
}

///|
fn predict(t : Trial, logx : Double) -> Double {
  t.low + (t.high - t.low) * sigmoid((logx - t.center) * t.slope)
}
