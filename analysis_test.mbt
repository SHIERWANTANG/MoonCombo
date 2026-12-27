///|
fn rejects(input : String) -> Unit raise {
  try @mooncombo.analyze(input) catch {
    @mooncombo.Invalid(s) => assert_true(s.length() > 0)
  } noraise {
    _ => fail("invalid data accepted: \{input}")
  }
}

///|
test "Quoted CSV and TSV preserve labels, record numbers and percentages" {
  let r = @mooncombo.analyze(
    "\uFEFF药物,浓度,浓度单位,存活率\r\n\"A, \"\"two\"\"\",100,nM,102\r\n\r\n\"A, \"\"two\"\"\",0.1,μM,56\r\n",
  )
  assert_eq(r.records, 2)
  assert_eq(r.groups[0].id.drug1, "A, \"two\"")
  assert_eq(r.groups[0].xs, [0.1])
  let p = r.groups[0].points[0]
  assert_eq(p.records[1].rec, 2)
  assert_eq(p.records[0].inhibition, -2.0)
  assert_eq(p.avg, 21.0)
  assert_true(p.sd.unwrap() > 32.0)
  let t = @mooncombo.analyze(
    "dose\tunit\tresponse\n2e-6\tM\t100.5\n",
    readout="inhibition",
  )
  assert_eq(t.groups[0].xs, [2.0])
  assert_eq(t.groups[0].points[0].avg, 100.5)
}

///|
test "Reject ambiguous inputs, duplicate headers and chemical unit errors" {
  for
    bad in [
      "dose,unit,value\n1,uM,11", "dose,unit,viability,inhibition\n1,uM,11,89", "dose,浓度,unit,inhibition\n1,1,uM,10",
      "dose,unit,inhibition\n1,mg,10", "dose,unit,viability\n-1,uM,10", "dose,inhibition\n1,23",
      "dose,unit,inhibition\n1,uM,NaN", "dose,unit,inhibition\n1,uM,1e9999", "dose,unit,inhibition\n1,uM,",
      "dose,unit,inhibition\n1,uM", "dose,unit,inhibition\n1,uM,2,3", "dose,unit,viability\n1,uM,\"10",
      "dose,unit,viability\n1,uM,\"10\"tail", "drug1,drug2,conc1,conc2,unit,inhibition\nA,A,1,2,uM,32",
      "drug1,drug2,conc1,conc2,unit,inhibition\nA,,1,2,uM,32",
    ] {
    rejects(bad)
  }
}

///|
test "Plate controls do not become observations and cannot cross plates" {
  let head = "plate,well,role,dose,unit,signal\n"
  let t = head +
    "P,A01,blank,,,10\nP,A02,vehicle,,,110\nP,b04,sample,50,nM,40\n"
  let r = @mooncombo.analyze(t)
  assert_eq(r.plates[0].wells, 3)
  assert_eq(r.plates[0].controls.length(), 2)
  let p = r.groups[0].points[0]
  assert_eq(p.avg, 70.0)
  assert_eq(p.records[0].rec, 3)
  assert_eq(p.records[0].well, "B4")
  rejects(t + "P,A1,sample,20,nM,50")
  rejects(t + "Q,B4,sample,50,nM,40")
  rejects(head + "P,A1,blank,,,20\nP,A2,vehicle,,,10\nP,B1,sample,50,nM,40")
  rejects(head + "P,A1,blank,,,0\nP,A2,vehicle,,,0\nP,B1,sample,50,nM,4")
}

///|
test "Physical well size and grouping restrict aggregation" {
  let t = "plate,well,plate_size,dose,unit,inhibition\n"
  let r = @mooncombo.analyze(t + "P,P24,384,1,uM,100\nQ,P24,,1,uM,25")
  assert_eq(r.groups.length(), 2)
  assert_eq(r.plates[1].size, 384)
  rejects(t + "P,H13,96,1,uM,25")
  rejects(t + "P,B25,384,1,uM,25")
  rejects(t + "P,A00,96,1,uM,25")
  rejects(t + "P,B4,96,1,uM,25\nP,B5,384,1,uM,40")
  let g = @mooncombo.analyze(
    "cell,time,block,dose,unit,inhibition\na,1,x,1,uM,20\na,2,x,1,uM,20\na,2,y,1,uM,20\nb,2,y,1,uM,20",
  )
  assert_eq(g.groups.length(), 4)
}

///|
test "Area is trapezoidal on positive logs, zero control kept, no midpoint for two doses" {
  let r = @mooncombo.analyze(
    "dose,unit,inhibition\n10,uM,90\n0,uM,-3\n0.1,uM,20\n0.1,uM,0",
  )
  let g = r.groups[0]
  assert_eq(g.xs, [0.0, 0.1, 10.0])
  let c = g.curve.unwrap()
  assert_true(c.fit is None)
  assert_true((c.log_auc.unwrap() - 100.0).abs() < 1.0e-10)
  assert_true((c.normalized_auc.unwrap() - 50.0).abs() < 1.0e-10)
  assert_eq(c.peak.unwrap(), 90.0)
}

///|
test "One positive dose and control-only data stay inspectable" {
  for t in ["0", "1"] {
    let c = @mooncombo.analyze("dose,unit,inhibition\n" + t + ",uM,10").groups[0].curve.unwrap()
    assert_true(c.normalized_auc is None)
    assert_true(c.log_auc is None)
    assert_true(c.fit is None)
  }
}

///|
test "Missing combinations stay absent, unmatched axes never score" {
  let t = "conc1,conc2,unit,inhibition\n0,1,uM,30\n1,0,uM,20\n1,1,uM,60\n2,1,uM,80\n2,2,uM,90"
  let g = @mooncombo.analyze(t).groups[0]
  assert_eq(g.points.length(), 5)
  assert_eq(g.points[2].ref_bliss.unwrap(), 44.0)
  let s = g.points[2].scores.unwrap()
  assert_eq(s.hsa.unwrap().value, 30.0)
  assert_eq(s.bliss.unwrap().value, 16.0)
  assert_eq(s.bliss.unwrap().total, 1)
  assert_eq(s.observed.rank, 3)
  assert_true(g.points[3].scores.unwrap().hsa is None)
  assert_eq(g.reviewed, 0)
}

///|
test "Leave one record updates ranks with tied neighbors and no self competition" {
  let t = "conc1,conc2,unit,inhibition\n0,1,uM,0\n0,2,uM,0\n0,3,uM,0\n1,0,uM,0\n1,1,uM,10\n1,1,uM,90\n1,2,uM,50\n1,3,uM,55"
  let p = @mooncombo.analyze(t).groups[0].points[4]
  assert_eq(p.scores.unwrap().bliss.unwrap().rank, 2)
  assert_eq(p.omit[0].rec, 5)
  assert_eq(p.omit[0].score.observed.rank, 1)
  assert_eq(p.omit[1].score.bliss.unwrap().rank, 3)
  assert_eq(p.records.length(), 2)
  assert_eq(p.avg, 50.0)
}

///|
test "Raw record exclusion is distinct from entire-dose sensitivity" {
  let t = "dose,unit,inhibition\n0,uM,-4\n0.01,uM,1\n0.1,uM,9\n0.5,uM,33\n1,uM,50\n2,uM,67\n10,uM,91\n100,uM,99"
  let g = @mooncombo.analyze(t).groups[0]
  assert_true(g.points[0].omit_dose is None)
  assert_true(
    (g.points[4].omit_dose.unwrap().absolute.unwrap() - 1.0).abs() < 0.05,
  )
  assert_eq(g.curve.unwrap().path.length(), 161)
}
