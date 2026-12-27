///|
/// Prepare the benchmark with exactly the same pure MoonBit features as the UI.
fn compute(line : String) -> String raise {
  guard @json.parse(line)
    is [split, study, group, cell, doses, doses_b, at, values, count] else {
    fail("Unexpected record")
  }
  let x : Array[Double] = @json.from_json(doses)
  let y : Array[Double] = @json.from_json(doses_b)
  let idx : Array[Int32] = @json.from_json(at)
  let i = idx[0]
  let (outcome, features) = if y.is_empty() {
    let obs : Array[Double] = @json.from_json(values)
    let target = obs[i]
    obs[i] = 0.0
    (target, @mc.mono_features(x, obs, i))
  } else {
    let obs : Array[Array[Double]] = @json.from_json(values)
    let j = idx[1]
    let target = obs[i][j]
    obs[i][j] = 0.0
    (target, @mc.combo_features(x, y, obs, i, j))
  }
  Json::array([
    split,
    study,
    group,
    cell,
    Json::number(outcome),
    @json.to_json(features),
    count,
  ]).stringify()
}

///|
extern "js" fn stream(
  f : (String) -> String,
  source : String,
  target : String,
) -> Unit =
  #| (f,source,target) => {
  #| const fs=require('node:fs'), dir='study/work/';
  #| const buff = fs.readFileSync(dir+source+'.jsonl','utf8');
  #| const out=fs.openSync(dir+target+'.jsonl','w');
  #| let n=0, chunk='';
  #| try{
  #| for(const s of buff.split('\n')) {
  #| if(!s.trim())continue;
  #| chunk+=f(s)+'\n';n++;
  #| if(n%256===0){fs.writeFileSync(out,chunk);chunk='';}
  #| if(n%100000===0)console.log('Processed:',n);
  #| }
  #| if(chunk)fs.writeFileSync(out,chunk);
  #| } finally {fs.closeSync(out);}
  #| console.log('Masked features:',n);
  #| }

///|
extern "js" fn is_audit() -> Bool =
  #| () => process.argv.includes('--audit')

///|
extern "js" fn is_prism() -> Bool =
  #| () => process.argv.includes('--prism')

///|
extern "js" fn check_curves() -> Bool =
  #| () => process.argv.includes('--curves')

///|
fn curve_row(line : String) -> String raise {
  guard @json.parse(line) is [_, doses, values, _] else {
    fail("Invalid synthetic curve")
  }
  let x : Array[Double] = @json.from_json(doses)
  let y : Array[Double] = @json.from_json(values)
  Json::array([
    @json.to_json(@mc.fit_curve(x, y)),
    @json.to_json(@mc.crossings(x, y)),
  ]).stringify()
}

///|
fn prism_row(line : String, model : @mc.ReviewModel) -> String raise {
  guard @json.parse(line) is [_, _, doses, obs, at] else {
    fail("Invalid transport record")
  }
  let i : Int32 = @json.from_json(at)
  let x : Array[Double] = @json.from_json(doses)
  let y : Array[Double] = @json.from_json(obs)
  let outcome = y[i]
  y[i] = 0.0
  let f = @mc.mono_features(x, y, i)
  @json.to_json([outcome, f[0], f[1], f[2], model.review(f).predicted]).stringify()
}

///|
extern "js" fn read_model() -> String =
  #| () => require("node:fs").readFileSync("study/results/weights.json","utf8")

///|
fn audit_line(line : String, model : @mc.ReviewModel) -> String raise {
  guard @json.parse(line) is [_, _, _, _, _, _, at, values, _] else {
    fail("Unexpected audit record")
  }
  let idx : Array[Int32] = @json.from_json(at)
  let input = @json.parse(compute(line))
  guard input is [_, _, _, _, _, features, _] else { fail("Invalid features") }
  let x : Array[Double] = @json.from_json(features)
  let output = model.review(x)
  let original : Double = if idx.length() == 1 {
    let v : Array[Double] = @json.from_json(values)
    v[idx[0]]
  } else {
    let v : Array[Array[Double]] = @json.from_json(values)
    v[idx[0]][idx[1]]
  }
  @json.to_json([output.predicted, output.linear, original]).stringify()
}

///|
fn main {
  if check_curves() {
    stream(line => try! curve_row(line), "ic50", "ic50-fits")
  } else if is_prism() {
    let model = try! @mc.load_review_model(read_model())
    stream(line => try! prism_row(line, model), "prism", "prism-predicted")
  } else if is_audit() {
    let model = try! @mc.load_review_model(read_model())
    stream(line => try! audit_line(line, model), "series", "runtime")
  } else {
    stream(line => try! compute(line), "series", "features")
  }
}
