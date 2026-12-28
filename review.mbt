///|
#derive(FromJson)
priv struct Ensemble {
  mode : String
  name : String
  p90 : Double
  bias : Double
  trees : Array[Array[(Int32, Double, Int32, Int32, Double)]]
}

///|
/// A pair of residual regressors with a fixed masked-cell feature schema.
#derive(FromJson)
priv struct ReviewBundle {
  schema : String
  mono : Ensemble
  combo : Ensemble
}

///|
struct ReviewModel(ReviewBundle)

///|
fn Ensemble::validate(self : Ensemble, width : Int32) -> Unit raise InputError {
  if self.mode != "tree" ||
    self.name != "gb3" ||
    self.trees.length() != 60 ||
    self.p90 <= 0.0 ||
    !self.p90.is_finite() ||
    !self.bias.is_finite() ||
    self.bias.abs() > 1.0e6 {
    raise Invalid("模型类型、权重或尺度无效")
  }
  for tree in self.trees {
    if tree.is_empty() || tree.length() > 15 {
      raise Invalid("树结构长度无效")
    }
    // The gb3 exporter writes a depth-three tree in parent-first order.
    // Each non-root node must have exactly one incoming edge.
    let depth = Array::make(tree.length(), -1)
    depth[0] = 0
    for j, node in tree {
      if depth[j] < 0 {
        raise Invalid("模型包含未连接的节点")
      }
      let (feat, t, l, r, v) = node
      if !t.is_finite() || !v.is_finite() || v.abs() > 1.0e6 {
        raise Invalid("模型权重超出范围")
      }
      if feat == -2 {
        if l != -1 || r != -1 {
          raise Invalid("叶子不能有子节点")
        }
      } else if feat < 0 ||
        feat >= width ||
        l <= j ||
        r <= j ||
        l >= tree.length() ||
        r >= tree.length() {
        raise Invalid("非法特征或节点引用")
      } else {
        if l == r || depth[l] >= 0 || depth[r] >= 0 || depth[j] >= 3 {
          raise Invalid("模型子节点重复或树深度超过 3")
        }
        depth[l] = depth[j] + 1
        depth[r] = depth[j] + 1
      }
    }
  }
}

///|
/// Load the trusted, frozen study/results/weights.json. No pickle or code execution.
pub fn load_review_model(text : String) -> ReviewModel raise InputError {
  if text.length() > 300000 {
    raise Invalid("模型文件过大")
  }
  let bundle : ReviewBundle = @json.from_json(
    @json.parse(text, reject_duplicate_keys=true),
  ) catch {
    _ => raise Invalid("模型数据损坏")
  }
  guard bundle.schema == "masked-v1" else {
    raise Invalid("不匹配的模型版本")
  }
  bundle.mono.validate(24)
  bundle.combo.validate(32)
  ReviewModel(bundle)
}

///|
/// predicted and linear are masked predictions, not replacements for observations.
/// reference_p90 is a descriptive percentile in validation, not a significance limit.
#derive(ToJson, Debug)
pub struct Review {
  predicted : Double
  linear : Double
  reference_p90 : Double
}

///|
fn Ensemble::predict(self : Ensemble, x : Array[Double]) -> Review {
  let mut shift = self.bias
  for tree in self.trees {
    let mut pos = 0
    for ;; {
      let (f, t, l, r, v) = tree[pos]
      if f < 0 {
        shift += v
        break
      }
      // scikit-learn casts input features to float32 before binary thresholding.
      pos = if Float::from_double(x[f]).to_double() <= t { l } else { r }
    }
  }
  { predicted: x[0] + shift, linear: x[0], reference_p90: self.p90, }
}

///|
/// Evaluate the frozen estimator on mono_features or combo_features.
pub fn ReviewModel::review(
  self : ReviewModel,
  features : Array[Double],
) -> Review raise InputError {
  let ReviewModel(bundle) = self
  if features.any(v => !v.is_finite()) {
    raise Invalid("复核特征无效")
  }
  match features.length() {
    24 => bundle.mono.predict(features)
    32 => bundle.combo.predict(features)
    _ => raise Invalid("复核特征维度不匹配")
  }
}
