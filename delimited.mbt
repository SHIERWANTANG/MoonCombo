///|
/// A narrow, strict CSV/TSV reader. Quoted separators, CRLF, doubled quotes
/// and BOM are supported. Keep nonempty data record numbers for traceability.
fn table(text : String) -> Array[Array[String]] raise InputError {
  if text.length() > 8000000 {
    raise Invalid(
      "单次导入上限为 800 万个 UTF-16 码元，请按实验拆分",
    )
  }
  let source = text.trim_start(chars="\uFEFF")
  let chars = source.to_owned().to_array()
  let mut sep = ','
  let mut first_quoted = false
  for c in chars {
    if c == '"' {
      first_quoted = !first_quoted
    }
    if !first_quoted {
      if c == '\t' {
        sep = '\t'
        break
      }
      if c == '\n' || c == '\r' {
        break
      }
    }
  }
  let rows : Array[Array[String]] = []
  let mut row : Array[String] = []
  let field = StringBuilder()
  let mut quoted = false
  let mut closed = false
  let mut started = false
  let mut idx = 0
  while idx <= chars.length() {
    let eof = idx == chars.length()
    let c = if eof { '\n' } else { chars[idx] }
    idx += 1
    if quoted {
      if eof {
        raise Invalid("CSV 中存在未闭合的双引号")
      }
      if c == '"' {
        if idx < chars.length() && chars[idx] == '"' {
          field.write_char('"')
          idx += 1
        } else {
          quoted = false
          closed = true
        }
      } else {
        field.write_char(c)
      }
    } else if c == sep || c == '\r' || c == '\n' {
      row.push(field.to_string().trim().to_owned())
      field.reset()
      if row.length() > 80 {
        raise Invalid("最多支持 80 列，请移除无关列")
      }
      if c != sep {
        if c == '\r' && idx < chars.length() && chars[idx] == '\n' {
          idx += 1
        }
        if row.any(v => v != "") {
          if !rows.is_empty() && row.length() != rows[0].length() {
            raise Invalid(
              "数据第 \{rows.length()} 行列数不符，请检查分隔符和引号",
            )
          }
          rows.push(row)
          if rows.length() > 20001 {
            raise Invalid("单次最多分析 20000 行")
          }
        }
        row = []
      }
      started = false
      closed = false
    } else if c == '"' {
      if started || closed {
        raise Invalid("CSV 字段中有未转义的双引号")
      }
      quoted = true
      started = true
    } else if closed {
      if c != ' ' {
        raise Invalid("CSV 引号后有多余字符")
      }
    } else {
      started = true
      field.write_char(c)
    }
  }
  if rows.length() < 2 {
    raise Invalid("请粘贴带表头的 CSV 或制表符分隔数据")
  }
  rows
}

///|
fn column(name : String) -> String {
  match name.to_lower() {
    "dose"
    | "concentration"
    | "conc"
    | "conc1"
    | "conc_r"
    | "dose_a"
    | "浓度"
    | "浓度a" => "x"
    "conc2" | "conc_c" | "dose_b" | "浓度b" => "y"
    "compound"
    | "drug"
    | "drug1"
    | "drug_row"
    | "drug_a"
    | "药物"
    | "药物a" => "drug1"
    "drug2" | "drug_col" | "drug_b" | "药物b" => "drug2"
    "unit" | "conc_unit" | "浓度单位" | "单位" => "unit"
    "conc_r_unit" | "unit_a" | "conc_unit1" | "单位a" => "unit_a"
    "conc_c_unit" | "unit_b" | "conc_unit2" | "单位b" => "unit_b"
    "block" | "block_id" | "group" | "experiment" | "组别" | "分组" =>
      "block"
    "cell" | "cell_line" | "cell_line_name" | "细胞系" => "cell"
    "time" | "timepoint" | "时间" => "time"
    "plate_id" | "plate" | "板号" => "plate"
    "plate_size" | "板型" => "size"
    "well" | "孔位" => "well"
    "role" | "孔类型" => "role"
    "rep" | "replicate" | "重复" => "rep"
    "inhibition"
    | "inhibition_pct"
    | "抑制率"
    | "抑制率(%)"
    | "抑制率（%）" => "inhibition"
    "viability"
    | "viability_pct"
    | "存活率"
    | "存活率(%)"
    | "存活率（%）" => "viability"
    "raw" | "signal" | "od" | "读数" | "吸光度" => "signal"
    "response" | "value" | "响应" | "响应值" => "response"
    s => s
  }
}

///|
fn columns(names : Array[String]) -> Map[String, Int32] raise InputError {
  let dict : Map[String, Int32] = Map([])
  for i, name in names {
    let k = column(name)
    if name == "" || dict.contains(k) {
      raise Invalid("表头为空或存在重复含义的列：\{name}")
    }
    dict[k] = i
  }
  dict
}

///|
fn number(text : String, rec : Int32, what : String) -> Double raise InputError {
  let v = @string.parse_double(text) catch {
    _ => raise Invalid("数据第 \{rec} 行的\{what}不是数值")
  }
  if !v.is_finite() {
    raise Invalid("数据第 \{rec} 行有非有限值")
  }
  v
}

///|
fn factor(unit : String, rec : Int32) -> Double raise InputError {
  match unit.to_lower() {
    "μm" | "µm" | "um" => 1.0
    "nm" => 0.001
    "pm" => 0.000001
    "mm" => 1000.0
    "m" => 1000000.0
    _ =>
      raise Invalid(
        "数据第 \{rec} 行缺少有效浓度单位，支持 pM、nM、µM、mM、M",
      )
  }
}

///|
fn dose(v : String, unit : String, rec : Int32) -> Double raise InputError {
  let d = number(v, rec, "浓度") * factor(unit, rec)
  if !d.is_finite() || d < 0.0 || d > 1.0e30 || (d > 0.0 && d < 1.0e-30) {
    raise Invalid("数据第 \{rec} 行浓度为负或超出范围")
  }
  // Stable equivalence of units in a group. Avoid merging nearly distinct
  // doses beyond this precision silently in downstream log-axis calculations.
  if d == 0.0 {
    return 0.0
  }
  let k = @math.pow(10.0, 11.0 - @math.log10(d).floor())
  (d * k).round() / k
}

///|
fn well_code(text : String, rec : Int32) -> (String, Bool) raise InputError {
  if text == "" {
    return ("", false)
  }
  let u = text.to_upper()
  if u.length() < 2 ||
    u.length() > 3 ||
    u[0] < 'A' ||
    u[0] > 'P' ||
    u[1] < '0' ||
    u[1] > '9' ||
    (u.length() == 3 && (u[2] < '0' || u[2] > '9')) {
    raise Invalid("数据第 \{rec} 行孔位格式有误，示例为 A01")
  }
  let c = @string.parse_int(u[1:], radix=10) catch {
    _ => raise Invalid("数据第 \{rec} 行孔位列号有误")
  }
  if c < 1 || c > 24 {
    raise Invalid("数据第 \{rec} 行孔位列号越界")
  }
  (u[:1].to_owned() + c.to_string(), u[0] > 'H' || c > 12)
}
