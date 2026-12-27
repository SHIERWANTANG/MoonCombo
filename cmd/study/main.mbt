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
extern "js" fn stream(f : (String) -> String) -> Unit =
  #| f => {
  #| const fs=require('node:fs'), dir='study/work/';
  #| const buff = fs.readFileSync(dir+'series.jsonl','utf8');
  #| const out=fs.openSync(dir+'features.jsonl','w');
  #| let n=0, chunk='';
  #| try{
  #| for(const s of buff.split('\n')) {
  #| if(!s.trim())continue;
  #| chunk+=f(s)+'\n';n++;
  #| if(n%256===0){fs.writeFileSync(out,chunk);chunk='';}
  #| }
  #| if(chunk)fs.writeFileSync(out,chunk);
  #| } finally {fs.closeSync(out);}
  #| console.log('Masked features:',n);
  #| }

///|
fn main {
  stream(line => try! compute(line))
}
