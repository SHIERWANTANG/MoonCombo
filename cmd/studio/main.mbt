///|
/// File and session text are data only. The worker never evaluates imported text.
extern "js" fn connect(
  f : (String, String, String) -> String,
  export_rows : (Bool, Bool) -> String,
) -> Unit =
  #| (run,exportRows) => {
  #| self.onmessage = ({data}) => {
  #|   const {seq, text, mode, weights, sheet, includeReview}=data;
  #|   try {
  #|     if (sheet) {
  #|       const csv=exportRows(sheet==='audit',includeReview);
  #|       self.postMessage({seq,sheet,csv});return;
  #|     }
  #|     const result = JSON.parse(run(text,mode,weights || ''));
  #|     self.postMessage({seq,...result});
  #|   } catch (_) { self.postMessage({seq,sheet,error:"分析过程出错。请检查输入，或按实验拆分重试。"}) }
  #| };
  #| }

///|
fn main {
  let mut model : @mc.ReviewModel? = None
  let mut latest : @mc.Report? = None
  connect(
    fn(text, mode, weights) {
      try {
        if weights != "" {
          model = Some(@mc.load_review_model(weights))
        }
        guard model is Some(m) else {
          raise @mc.Invalid("没有载入离线复核模型")
        }
        let r = @mc.analyze(text, readout=mode, model=m)
        let result = @json.to_json(r).stringify()
        latest = Some(r)
        result
      } catch {
        @mc.Invalid(s) => Json::object({ "error": Json::string(s) }).stringify()
      }
    },
    fn(audit, review) {
      guard latest is Some(r) else { return "" }
      if audit {
        r.audit_csv(include_review=review)
      } else {
        r.summary_csv(include_review=review)
      }
    },
  )
}
