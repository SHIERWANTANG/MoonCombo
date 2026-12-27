///|
test "Relative midpoint differs from 50 percent inhibition for partial response" {
  let x : Array[Double] = [0.001, 0.01, 0.1, 1.0, 10.0, 100.0, 1000.0]
  let f = @mooncombo.fit_curve(x, x.map(z => 40.0 * z / (1.0 + z)))
  assert_true(f.relative_ok)
  assert_true((f.midpoint - 1.0).abs() < 0.0001)
  assert_true(f.absolute50 is None)
  assert_true(f.rmse < 0.001)
}

///|
test "50 percent crossing checked independently" {
  let x : Array[Double] = [0.001, 0.01, 0.1, 1.0, 10.0, 100.0, 1000.0]
  let f = @mooncombo.fit_curve(x, x.map(z => 10.0 + 60.0 * z / (1.0 + z)))
  assert_true(f.relative_ok)
  assert_true((f.absolute50.unwrap() - 2.0).abs() < 0.001)
  assert_true(f.r2.unwrap() > 0.99999)
}

///|
test "Flat or falling data cannot establish inhibitory midpoint" {
  for y in [[8.0, 8.0, 8.0, 8.0, 8.0], [90.0, 70.0, 50.0, 30.0, 2.0]] {
    let f = @mooncombo.fit_curve([1, 2, 3, 4, 5], y)
    assert_false(f.relative_ok)
    assert_true(f.absolute50 is None)
  }
}

///|
test "Nonpositive, duplicate or misordered doses rejected" {
  let bad : Array[Array[Double]] = [
    [0, 1, 2, 3, 4],
    [1, 1, 2, 3, 4],
    [3, 2, 1, 4, 5],
  ]
  for x in bad {
    try @mooncombo.fit_curve(x, x) catch {
      @mooncombo.Invalid(_) => ()
    } noraise {
      _ => fail("bad dose axis accepted")
    }
  }
}

///|
test "No target or replicated target can leak into one-dimensional features" {
  let x : Array[Double] = [1, 2, 4, 8, 16, 32, 64]
  let y : Array[Double] = [0, 12, 20, 10, 80, 90, 100]
  let a = @mooncombo.mono_features(x, y, 3)
  y[3] = 4444.0
  let b = @mooncombo.mono_features(x, y, 3)
  assert_eq(a, b)
  assert_eq(a.length(), 24)
  assert_true((a[0] - 50.0).abs() < 1.0e-8)
}

///|
test "No target leakage into matrix features, symmetric on exchanging drugs" {
  let x : Array[Double] = [0, 1, 3, 5]
  let y : Array[Double] = [0, 2, 4, 8, 12]
  let v = Array::makei(4, i => Array::makei(5, j => (5 * i + j).to_double()))
  let a = @mooncombo.combo_features(x, y, v, 2, 2)
  v[2][2] = -50.0
  let b = @mooncombo.combo_features(x, y, v, 2, 2)
  assert_eq(a, b)
  assert_eq(a.length(), 32)
  let transposed = Array::makei(5, j => Array::makei(4, i => v[i][j]))
  let c = @mooncombo.combo_features(y, x, transposed, 2, 2)
  for i, s in a {
    assert_true((s - c[i]).abs() < 1.0e-8)
  }
}
