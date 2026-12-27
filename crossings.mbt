///|
/// Two descriptive 50% crossings for checking a 4PL result, in the input unit.
/// A missing value indicates that endpoints do not bracket a rising crossing.
#derive(Debug, ToJson)
pub struct Crossings {
  linear50 : Double?
  isotonic50 : Double?
}

///|
fn first_crossing(x : Array[Double], y : Array[Double]) -> Double? {
  if y[0] > 50.0 || y[y.length() - 1] < 50.0 {
    return None
  }
  if y[0] == 50.0 {
    return Some(x[0])
  }
  for i in 1..<y.length() {
    if y[i] >= 50.0 {
      if y[i] == 50.0 {
        return Some(x[i])
      }
      let f = (50.0 - y[i - 1]) / (y[i] - y[i - 1])
      return Some(@math.exp(lerp(@math.ln(x[i - 1]), @math.ln(x[i]), f)))
    }
  }
  None
}

///|
/// Compare first log-linear upcrossing to interpolation after isotonic pooling.
/// These descriptive checks do not fill a withheld 4PL field.
pub fn crossings(
  x : Array[Double],
  y : Array[Double],
) -> Crossings raise InputError {
  if x.length() < 2 || x.length() != y.length() {
    raise Invalid(
      "交叉核对需要至少两个不同正浓度的实测均值",
    )
  }
  validate_axis(x, zero=false)
  for v in y {
    validate_observation(v)
  }
  {
    linear50: first_crossing(x, y),
    isotonic50: first_crossing(x, monotone(y)),
  }
}
