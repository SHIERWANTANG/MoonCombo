///|
test "First upward crossing is interpolated in log dose, without extrapolation" {
  let r = @mooncombo.crossings([0.1, 10.0], [10.0, 90.0])
  assert_true((r.linear50.unwrap() - 1.0).abs() < 1.0e-12)
  assert_eq(r.linear50, r.isotonic50)
  let f = @mooncombo.crossings([1, 2, 3], [10, 60, 30])
  assert_true(f.linear50 is None)
  assert_true(f.isotonic50 is None)
}

///|
test "Repeated crossings and pooled plateaus are distinguished" {
  let r = @mooncombo.crossings([1, 10, 100, 1000], [20, 70, 30, 90])
  assert_true(r.linear50.unwrap() < 10.0)
  assert_eq(r.isotonic50.unwrap(), 10.0)
  let s = @mooncombo.crossings([1, 2], [50, 50])
  assert_eq(s.linear50.unwrap(), 1.0)
}

///|
test "Cross-checks cannot manufacture missing fitted IC50s" {
  let r = @mooncombo.analyze("dose,unit,inhibition\n1,uM,25\n10,uM,75")
  let c = r.groups[0].curve.unwrap()
  assert_true(c.fit is None)
  assert_true(c.checks.unwrap().linear50 is Some(_))
}
