///|
/// A tiny deterministic ensemble isolates the loader from the study files.
fn model_text(tree : String, width~ : Int32 = 60) -> String {
  let trees = Array::make(width, tree).join(",")
  let model =
    $|{"mode":"tree","name":"gb3","p90":3,"bias":1,"trees":[\{trees}]}
  (
    $|{"schema":"masked-v1","mono":\{model},"combo":\{model}}
  )
}

///|
test "review applies all trees and selects the left branch on equality after float32 conversion" {
  let text = model_text("[[1,1,1,2,0],[-2,-2,-1,-1,0.5],[-2,-2,-1,-1,-0.5]]")
  let model = @mooncombo.load_review_model(text)
  for width in [24, 32] {
    let features = Array::make(width, 0.0)
    features[0] = 50.0
    features[1] = 1.000000001
    let a = model.review(features)
    assert_eq(a.predicted, 81.0)
    assert_eq(a.linear, 50.0)
    assert_eq(a.reference_p90, 3.0)
    features[1] = 1.1
    assert_eq(model.review(features).predicted, 21.0)
  }
}

///|
test "reject damaged tree topology and invalid feature or leaf references" {
  let leaf = "[-2,-2,-1,-1,0]"
  for
    tree in [
      "[[0,0,1,1,0],\{leaf}]",
      "[\{leaf},\{leaf}]",
      "[[0,0,1,2,0],[0,0,2,3,0],\{leaf},\{leaf}]",
      "[[0,0,1,2,0],\{leaf},[0,0,3,4,0],\{leaf},[0,0,5,6,0],\{leaf},[0,0,7,8,0],\{leaf},\{leaf}]",
      "[[24,0,1,2,0],\{leaf},\{leaf}]",
      "[[0,0,0,2,0],\{leaf},\{leaf}]",
      "[[-2,-2,1,1,0],\{leaf}]",
    ] {
    try @mooncombo.load_review_model(model_text(tree)) catch {
      @mooncombo.Invalid(_) => ()
    } noraise {
      _ => fail("accepted malformed tree \{tree}")
    }
  }
}

///|
test "reject incomplete ensembles, duplicate keys and invalid feature vectors" {
  let leaf = "[[-2,-2,-1,-1,0]]"
  let data = model_text(leaf)
  for
    damaged in [
      model_text(leaf, width=59),
      data.replace(old="masked-v1", new="masked-v2"),
      data.replace(old="\"bias\":1", new="\"bias\":0,\"bias\":1"),
      data.replace(old="\"p90\":3", new="\"p90\":0"),
    ] {
    try @mooncombo.load_review_model(damaged) catch {
      @mooncombo.Invalid(_) => ()
    } noraise {
      _ => fail("accepted damaged model")
    }
  }
  let model = @mooncombo.load_review_model(data)
  for vector in [Array::make(23, 0.0), Array::make(32, 0.0 / 0.0)] {
    try model.review(vector) catch {
      @mooncombo.Invalid(_) => ()
    } noraise {
      _ => fail("accepted invalid feature vector")
    }
  }
}
