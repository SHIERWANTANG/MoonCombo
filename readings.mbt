///|
/// Each series is identified by all six fields, including the physical plate.
/// Distinct records are never deduplicated by a repeat label.
#derive(Debug, ToJson, Eq, Hash)
pub struct SeriesKey {
  block : String
  cell : String
  time : String
  plate : String
  drug1 : String
  drug2 : String
}

///|
/// rec is the one-based data record number, excluding the CSV header and blank rows.
#derive(Debug, ToJson)
pub struct Reading {
  rec : Int32
  rep : String
  well : String
  input : Double
  inhibition : Double
}

///|
#derive(Debug, ToJson)
pub struct Control {
  rec : Int32
  well : String
  role : String
  input : Double
}

///|
#derive(Debug, ToJson)
pub struct Plate {
  id : String
  size : Int32
  wells : Int32
  controls : Array[Control]
  blank : Double?
  vehicle : Double?
  blank_sd : Double?
  vehicle_sd : Double?
  flags : Array[String]
}

///|
priv struct PlateInput {
  id : String
  mut size : Int32
  mut big : Bool
  wells : Map[String, Int32]
  controls : Array[Control]
  blank : Array[Double]
  vehicle : Array[Double]
}

///|
priv struct Sample {
  id : SeriesKey
  a : Double
  b : Double
  rec : Int32
  well : String
  rep : String
  value : Double
}

///|
priv struct DoseCell {
  a : Double
  b : Double
  records : Array[Reading]
}

///|
priv struct Batch {
  data : Map[SeriesKey, Map[String, DoseCell]]
  plates : Array[Plate]
  count : Int32
  mode : String
}

///|
fn sd(v : Array[Double]) -> Double? {
  if v.length() < 2 {
    return None
  }
  let m = mean(v)
  let ss = v.fold(init=0.0, (s, t) => s + (t - m) * (t - m))
  Some((ss / (v.length() - 1).to_double()).sqrt())
}

///|
fn PlateInput::finish(self : PlateInput, raw : Bool) -> Plate raise InputError {
  let id = self.id
  let flags = []
  if self.big && self.size == 96 {
    raise Invalid("板 \{id} 孔位超出了 96 孔板范围")
  }
  let size = if self.size != 0 {
    self.size
  } else if self.big {
    384
  } else {
    96
  }
  if self.size == 0 && !self.wells.is_empty() {
    flags.push(
      "已按出现的孔位推断为 \{size} 孔，必要时请填写 plate_size",
    )
  }
  let (blank, vehicle) = if raw {
    if self.blank.is_empty() || self.vehicle.is_empty() {
      raise Invalid(
        "板 \{id} 缺少同板空白 blank 或溶剂对照 vehicle",
      )
    }
    let b = mean(self.blank)
    let v = mean(self.vehicle)
    if v - b <= 1.0e-12 * larger(1.0, larger(b.abs(), v.abs())) {
      raise Invalid(
        "板 \{id} 的溶剂对照均值须高于空白，当前读数无法换算",
      )
    }
    if self.blank.length() < 2 || self.vehicle.length() < 2 {
      flags.push("部分对照只有一条读数，无法估计其标准差")
    }
    if 3.0 * (sd(self.blank).unwrap_or(0.0) + sd(self.vehicle).unwrap_or(0.0)) >=
      v - b {
      flags.push("对照分散较大，请复核原始读数和对照定义")
    }
    (Some(b), Some(v))
  } else {
    (None, None)
  }
  {
    id,
    size,
    wells: self.wells.length(),
    controls: self.controls,
    blank,
    vehicle,
    blank_sd: sd(self.blank),
    vehicle_sd: sd(self.vehicle),
    flags,
  }
}

///|
fn resolve_mode(
  head : Map[String, Int32],
  how : String,
) -> (String, Int32) raise InputError {
  let valid = ["inhibition", "viability", "signal"]
  if how == "auto" {
    let choices = valid.filter(k => head.contains(k))
    if choices.length() != 1 || head.contains("response") {
      raise Invalid(
        "读数含义不明确。请使用 inhibition、viability 或 signal 表头，或在导入时指定 response 的含义",
      )
    }
    return (choices[0], head[choices[0]])
  }
  if !valid.contains(how) {
    raise Invalid("读数选项须为 auto、inhibition、viability 或 signal")
  }
  if head.get(how) is Some(i) {
    return (how, i)
  }
  if head.get("response") is Some(i) {
    return (how, i)
  }
  raise Invalid(
    "缺少 \{how} 或 response 列，请核对表头和所选读数类型",
  )
}

///|
fn dose_key(a : Double, b : Double) -> String {
  "\{a}/\{b}"
}

///|
fn parse_input(text : String, how : String) -> Batch raise InputError {
  let rows = table(text)
  let head = columns(rows[0])
  let (mode, col) = resolve_mode(head, how)
  let raw = mode == "signal"
  if !head.contains("x") {
    raise Invalid("缺少浓度列，可用 dose、conc1 或 浓度")
  }
  if head.contains("drug2") && !head.contains("y") {
    raise Invalid("联用表需要第二个浓度列 conc2")
  }
  if raw && !head.contains("role") {
    raise Invalid(
      "原始读数需要 role 列区分 blank、vehicle 和 sample",
    )
  }
  let plates : Map[String, PlateInput] = Map([])
  let samples : Array[Sample] = []
  for rec in 1..<rows.length() {
    let row = rows[rec]
    fn field(k : String) -> String {
      if head.get(k) is Some(i) {
        row[i]
      } else {
        ""
      }
    }
    let id = field("plate")
    let p = plates.get_or_init(id, () => {
      id,
      size: 0,
      big: false,
      wells: Map([]),
      controls: [],
      blank: [],
      vehicle: [],
    })
    let size = match field("size") {
      "" => 0
      "96" => 96
      "384" => 384
      _ => raise Invalid("数据第 \{rec} 行板型只能为 96 或 384")
    }
    if size != 0 {
      if p.size != 0 && size != p.size {
        raise Invalid("数据第 \{rec} 行同一块板出现两种板型")
      }
      p.size = size
    }
    let (well, big) = well_code(field("well"), rec)
    if well != "" {
      if p.wells.get(well) is Some(old) {
        raise Invalid(
          "数据第 \{rec} 与第 \{old} 行占用同一孔 \{well}，请核对板号",
        )
      }
      p.wells[well] = rec
      p.big = p.big || big
    }
    let value = number(row[col], rec, "读数")
    if value.abs() > 1.0e15 {
      raise Invalid("数据第 \{rec} 行读数过大")
    }
    let role = match field("role").to_lower() {
      "sample" | "样本" => "sample"
      "" if !raw => "sample"
      "blank" | "空白" if raw => "blank"
      "vehicle" | "溶剂对照" if raw => "vehicle"
      _ =>
        raise Invalid(
          "数据第 \{rec} 行孔类型无效。仅 signal 使用 blank、vehicle，其他行请标 sample",
        )
    }
    if role != "sample" {
      p.controls.push({ rec, well, role, input: value, })
      if role == "blank" {
        p.blank.push(value)
      } else {
        p.vehicle.push(value)
      }
      continue
    }
    let drug1 = if head.contains("drug1") { field("drug1") } else { "A" }
    let drug2 = if head.contains("drug2") {
      field("drug2")
    } else if head.contains("y") {
      "B"
    } else {
      ""
    }
    if drug1 == "" || (drug2 != "" && drug1 == drug2) {
      raise Invalid(
        "数据第 \{rec} 行第一种药物为空或两种药物同名",
      )
    }
    if drug2 == "" &&
      field("y") != "" &&
      number(field("y"), rec, "第二浓度") != 0.0 {
      raise Invalid("数据第 \{rec} 行第二种药物为空但浓度非零")
    }
    fn unit(k : String) -> String {
      if field(k) != "" {
        field(k)
      } else {
        field("unit")
      }
    }
    let a = dose(field("x"), unit("unit_a"), rec)
    let b = if drug2 == "" {
      0.0
    } else {
      dose(field("y"), unit("unit_b"), rec)
    }
    let key : SeriesKey = {
      block: field("block"),
      cell: field("cell"),
      time: field("time"),
      plate: id,
      drug1,
      drug2,
    }
    samples.push({ id: key, a, b, rec, well, rep: field("rep"), value, })
  }
  if samples.is_empty() {
    raise Invalid("没有可分析的样本行")
  }
  let qc : Map[String, Plate] = Map([])
  for k, p in plates {
    qc[k] = p.finish(raw)
  }
  let data : Map[SeriesKey, Map[String, DoseCell]] = Map([])
  for s in samples {
    let inhibition = if raw {
      let plate = qc[s.id.plate]
      let blank = plate.blank.unwrap()
      100.0 * (1.0 - (s.value - blank) / (plate.vehicle.unwrap() - blank))
    } else if mode == "viability" {
      100.0 - s.value
    } else {
      s.value
    }
    validate_observation(inhibition)
    let grid = data.get_or_init(s.id, () => Map([]))
    let entry = grid.get_or_init(dose_key(s.a, s.b), () => {
      a: s.a,
      b: s.b,
      records: [],
    })
    entry.records.push({
      rec: s.rec,
      rep: s.rep,
      well: s.well,
      input: s.value,
      inhibition,
    })
  }
  if data.length() > 256 {
    raise Invalid("单次最多 256 组，请分批导入")
  }
  {
    data,
    plates: qc.values().filter(p => p.wells > 0 || raw).collect(),
    count: rows.length() - 1,
    mode,
  }
}
