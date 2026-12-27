///|
test "CSV round trip preserves row order, text escaping and measured signs" {
  let data = "drug,dose,unit,inhibition,rep\n\"=A, \"\"B\"\"\",2,uM,-9,@label\nQ,1,uM,130,z\n\"=A, \"\"B\"\"\",1,uM,42,-inject"
  let r = analyze(data)
  let rows = table(r.audit_csv())
  assert_eq(rows.length(), 4)
  assert_eq(rows[1][4], "'=A, \"B\"")
  assert_eq(rows[1][9], "'@label")
  assert_eq(rows[3][9], "'-inject")
  assert_eq(rows[2][4], "Q")
  assert_eq(rows[3][8], "3")
  assert_eq(@string.parse_double(rows[1][14]), -9.0)
  assert_eq(@string.parse_double(rows[2][14]), 130.0)
  assert_eq(table(r.summary_csv()).length(), 3)
}

///|
test "CSV raw controls and observation columns share a stable rectangular schema" {
  let t = "well,role,dose,unit,signal\nA1,blank,,,0\nB2,sample,1,nM,35\nA2,vehicle,,,100"
  let rows = table(analyze(t).audit_csv())
  assert_eq(rows.length(), 4)
  for r in rows {
    assert_eq(r.length(), 38)
  }
  assert_eq(rows[1][11], "blank")
  assert_eq(rows[2][11], "sample")
  assert_eq(rows[3][11], "vehicle")
  assert_eq(@string.parse_double(rows[2][14]), 65.0)
  assert_eq(rows[1][14], "")
  assert_eq(rows[2][37], "")
}

///|
test "Summary checks remain distinct from absent fitted values" {
  let r = analyze("dose,unit,inhibition\n1,uM,20\n10,uM,80")
  let row = table(r.summary_csv())[1]
  assert_eq(row.length(), 21)
  assert_eq(row[8], "")
  assert_eq(row[9], "")
  assert_true(@string.parse_double(row[10]) > 3.0)
  assert_eq(row[10], row[11])
}

///|
test "Some text can look like a formula even after a BOM" {
  assert_eq(label_csv("\uFEFF＝1+1"), "'\uFEFF＝1+1")
  assert_eq(label_csv("\t-2"), "'\t-2")
  assert_eq(label_csv("Line-1"), "Line-1")
}
