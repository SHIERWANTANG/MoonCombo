///|
extern "js" fn read_text(path : String) -> String =
  #| path => {
  #| const fs = require('node:fs');
  #| const full = path === '' ? require('node:path').resolve(__dirname, '../../../../../../study/results/weights.json') : path;
  #| if (path === '' && typeof globalThis.MoonComboWeights === 'string') return globalThis.MoonComboWeights;
  #| return new TextDecoder('utf-8', {fatal:true}).decode(fs.readFileSync(full === '-' ? 0 : full));
  #| }

///|
extern "js" fn die(message : String) -> Unit =
  #| message => { console.error("MoonCombo: "+message); process.exitCode=2; }

///|
extern "js" fn entry(run : () -> Unit) -> Unit =
  #| run => {
  #| try {run()} catch(e){console.error('MoonCombo: '+e.message);process.exitCode=2;}
  #| }

///|
fn help() -> Unit {
  println("MoonCombo 0.1.0  /  UTF-8 CSV or TSV to JSON or CSV")
  println(
    "Usage: mooncombo [--format json|audit|summary] [--readout auto|inhibition|viability|signal] [--no-model | --model weights.json] FILE",
  )
  println(
    "Use - as FILE to read stdin. Output units: µM, %, percentage points.",
  )
}

///|
extern "js" fn output(text : String) -> Unit =
  #| text => {process.stdout.write(text)}

///|
fn run() -> Unit raise @mc.InputError {
  let args = @env.args()[2:].to_owned()
  if args.is_empty() || args.contains("--help") || args.contains("-h") {
    help()
    return
  }
  let mut how = "auto"
  let mut format = "json"
  let mut skip = false
  let mut path = ""
  let mut filename = ""
  let mut i = 0
  while i < args.length() {
    match args[i] {
      "--format" if i + 1 < args.length() => {
        i += 1
        format = args[i]
      }
      "--readout" if i + 1 < args.length() => {
        i += 1
        how = args[i]
      }
      "--no-model" => skip = true
      "--model" if i + 1 < args.length() => {
        i += 1
        path = args[i]
      }
      s if s.has_prefix("--") =>
        raise @mc.Invalid("未知选项或缺少参数 \{s}，请查看 --help")
      s if filename == "" => filename = s
      _ => raise @mc.Invalid("每次仅接受一个输入文件")
    }
    i += 1
  }
  if filename == "" || (skip && path != "") || path == "-" {
    raise @mc.Invalid("缺失文件或模型选项冲突，请查看 --help")
  }
  let csv = read_text(filename)
  let result = if skip {
    @mc.analyze(csv, readout=how)
  } else {
    let model = @mc.load_review_model(read_text(path))
    @mc.analyze(csv, readout=how, model~)
  }
  match format {
    "json" => println(@json.to_json(result).stringify())
    "audit" => output(result.audit_csv())
    "summary" => output(result.summary_csv())
    _ => raise @mc.Invalid("--format 支持 json、audit 或 summary")
  }
}

///|
fn main {
  entry(fn() { run() catch { @mc.Invalid(s) => die(s) } })
}
