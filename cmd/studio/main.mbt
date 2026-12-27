///|
/// File and session text are data only. The worker never evaluates imported text.
extern "js" fn connect(f : (String, String, String) -> String) -> Unit =
  #| run => {
  #| self.onmessage = ({data}) => {
  #|   const {seq, text, mode, weights}=data;
  #|   try {
  #|     const result = JSON.parse(run(text,mode,weights || ''));
  #|     self.postMessage({seq,...result});
  #|   } catch (_) { self.postMessage({seq,error:"分析过程出错。请检查输入，或按实验拆分重试。"}) }
  #| };
  #| }

///|
fn main {
  let mut model : @mc.ReviewModel? = None
  connect(fn(text, mode, weights) {
    try {
      if weights != "" {
        model = Some(@mc.load_review_model(weights))
      }
      guard model is Some(m) else {
        raise @mc.Invalid("没有载入离线复核模型")
      }
      let r = @mc.analyze(text, readout=mode, model=m)
      @json.to_json(r).stringify()
    } catch {
      @mc.Invalid(s) => Json::object({ "error": Json::string(s) }).stringify()
    }
  })
}
