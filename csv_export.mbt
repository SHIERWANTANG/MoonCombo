///|
/// Protect textual labels when the CSV is opened as a spreadsheet. Typed
/// numbers are formatted independently and keep their mathematical sign.
fn label_csv(value : String) -> String {
  for ch in value {
    if ch <= '\u0020' ||
      ch == '\uFEFF' ||
      ch == '\u00a0' ||
      ch == '\u3000' ||
      (ch >= '\u2000' && ch <= '\u200f') {
      continue
    }
    match ch {
      '=' | '+' | '-' | '@' | '＝' | '＋' | '－' | '＠' =>
        return "'" + value
      _ => break
    }
  }
  value
}

///|
fn[T : Show] opt_num(v : T?) -> String {
  match v {
    None => ""
    Some(n) => n.to_string()
  }
}

///|
fn csv_row(fields : Array[String]) -> String {
  "\"" +
  fields.map(s => s.replace_all(old="\"", new="\"\"")).join("\",\"") +
  "\"\r\n"
}

///|
fn SeriesKey::identity_columns(self : SeriesKey) -> Array[String] {
  [self.block, self.cell, self.time, self.plate, self.drug1, self.drug2].map(
    label_csv,
  )
}

///|
fn first_columns() -> Array[String] {
  ["group", "cell", "time", "plate", "drug1", "drug2"]
}

///|
/// Return a UTF-8-ready CSV string with BOM, CRLF and one row per series.
/// Only reportable midpoints enter the two IC50 columns.
pub fn Report::summary_csv(
  self : Report,
  include_review~ : Bool = true,
) -> String {
  let out = StringBuilder()
  let header = first_columns()
  header.append([
    "mode", "coordinates", "rel_ic50_uM", "abs_ic50_uM", "check_log_linear_uM", "check_isotonic_uM",
    "observed_peak_pct", "log10_auc", "normalized_auc_pct", "fit_bottom", "fit_top",
    "hill", "r_squared", "rmse_pp", "flags",
  ])
  out.write_string("\uFEFF")
  out.write_string(csv_row(header))
  let qc : Map[String, Array[String]] = Map([])
  for plate in self.plates {
    qc[plate.id] = plate.flags
  }
  for g in self.groups {
    let fields = g.id.identity_columns()
    fields.append([self.mode, g.points.length().to_string()])
    let c = g.curve
    let f = c.bind(z => z.fit)
    let other = c.bind(z => z.checks)
    fields.append([
      if f is Some(fit) && fit.relative_ok {
        fit.midpoint.to_string()
      } else {
        ""
      },
      opt_num(f.bind(t => t.absolute50)),
      opt_num(other.bind(t => t.linear50)),
      opt_num(other.bind(t => t.isotonic50)),
      opt_num(c.bind(z => z.peak)),
      opt_num(c.bind(z => z.log_auc)),
      opt_num(c.bind(z => z.normalized_auc)),
      opt_num(f.map(t => t.bottom)),
      opt_num(f.map(t => t.top)),
      opt_num(f.map(t => t.hill)),
      opt_num(f.bind(t => t.r2)),
      opt_num(f.map(t => t.rmse)),
    ])
    let flags = g.flags.filter(s => include_review || !s.contains("P90"))
    if qc.get(g.id.plate) is Some(extra) {
      flags.append(extra)
    }
    fields.push(label_csv(flags.join(" | ")))
    out.write_string(csv_row(fields))
  }
  out.to_string()
}

///|
fn audit_header() -> Array[String] {
  let head = first_columns()
  head.append([
    "conc1_uM", "conc2_uM", "record", "rep", "well", "role", "mode", "input", "inhibition_pct",
    "n", "mean_pct", "sd_pp", "ref_hsa_pct", "ref_bliss_pct", "delta_hsa_pp", "delta_bliss_pp",
    "rank_obs", "rank_hsa", "rank_bliss", "omit_record_mean_pct", "omit_record_rank_obs",
    "omit_record_delta_hsa_pp", "omit_record_rank_hsa", "omit_record_delta_bliss_pp",
    "omit_record_rank_bliss", "omit_dose_rel_ic50_uM", "omit_dose_abs_ic50_uM", "masked_linear_pct",
    "masked_gb3_pct", "residual_pp", "validation_p90_pp", "review_flag",
  ])
  head
}

///|
fn Point::audit_line(
  self : Point,
  id : SeriesKey,
  mode : String,
  idx : Int32,
  include_review : Bool,
) -> String {
  let row = self.records[idx]
  let values = id.identity_columns()
  let hit = self.scores
  let excluded = if idx < self.omit.length() {
    Some(self.omit[idx].score)
  } else {
    None
  }
  values.append([
    self.a.to_string(),
    if id.drug2 == "" {
      ""
    } else {
      self.b.to_string()
    },
    row.rec.to_string(),
    label_csv(row.rep),
    row.well,
    "sample",
    mode,
    row.input.to_string(),
    row.inhibition.to_string(),
    self.records.length().to_string(),
    self.avg.to_string(),
    opt_num(self.sd),
    opt_num(self.ref_hsa),
    opt_num(self.ref_bliss),
    opt_num(hit.bind(t => t.hsa).map(s => s.value)),
    opt_num(hit.bind(t => t.bliss).map(s => s.value)),
    opt_num(hit.map(t => t.observed.rank)),
    opt_num(hit.bind(t => t.hsa).map(s => s.rank)),
    opt_num(hit.bind(t => t.bliss).map(s => s.rank)),
    opt_num(excluded.map(t => t.observed.value)),
    opt_num(excluded.map(t => t.observed.rank)),
    opt_num(excluded.bind(t => t.hsa).map(s => s.value)),
    opt_num(excluded.bind(t => t.hsa).map(s => s.rank)),
    opt_num(excluded.bind(t => t.bliss).map(s => s.value)),
    opt_num(excluded.bind(t => t.bliss).map(s => s.rank)),
    opt_num(self.omit_dose.bind(t => t.relative)),
    opt_num(self.omit_dose.bind(t => t.absolute)),
  ])
  if include_review && self.review is Some(review) {
    values.append([
      review.linear.to_string(),
      review.predicted.to_string(),
      (self.avg - review.predicted).to_string(),
      review.reference_p90.to_string(),
      if self.alert {
        "1"
      } else {
        "0"
      },
    ])
  } else {
    values.append(["", "", "", "", ""])
  }
  csv_row(values)
}

///|
/// Export every input record (including raw controls) in original input order.
/// No preview exclusion changes these data. Unavailable scores are empty.
pub fn Report::audit_csv(
  self : Report,
  include_review~ : Bool = true,
) -> String {
  let head = audit_header()
  let rows = Array::make(self.records + 1, "")
  rows[0] = "\uFEFF" + csv_row(head)
  for plate in self.plates {
    for c in plate.controls {
      let fields = Array::make(head.length(), "")
      fields[3] = label_csv(plate.id)
      fields[8] = c.rec.to_string()
      fields[10] = c.well
      fields[11] = c.role
      fields[12] = self.mode
      fields[13] = c.input.to_string()
      rows[c.rec] = csv_row(fields)
    }
  }
  for g in self.groups {
    for p in g.points {
      for i, r in p.records {
        rows[r.rec] = p.audit_line(g.id, self.mode, i, include_review)
      }
    }
  }
  rows.join("")
}
