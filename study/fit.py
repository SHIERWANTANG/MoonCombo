"""Fit and freeze first. 'evaluate' requires the frozen model and its input fingerprint."""
from __future__ import annotations

import hashlib
import json
import sys
from collections import defaultdict
from importlib.metadata import version

import numpy as np
from sklearn.ensemble import GradientBoostingRegressor
from sklearn.linear_model import Ridge
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler
from threadpoolctl import threadpool_limits

from observations import RESULTS, WORK, ROOT, TRAIN, SEED, partition

BASE = {
    "mono": ("log_linear", "isotonic", "four_pl"),
    "combo": ("local_linear", "hsa", "bliss", "local_bliss", "local_hsa")
}
MODELS = ("ridge1","ridge100","gb2","gb3")
CONTRACT = "masked-v1"


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def dump(path, obj, small=False):
    path.write_text(json.dumps(obj, indent=None if small else 2, sort_keys=True,
                               allow_nan=False, separators=(",",":") if small else None)+"\n",
                    encoding="utf8", newline="\n")


def load(task, splits):
    result = defaultdict(list)
    ids = {}
    with (WORK/"features.jsonl").open(encoding="utf8") as f:
        for line in f:
            split, st, g, cell, label, features, n = json.loads(line)
            if (len(features) == 24) != (task == "mono"):
                continue
            assert len(features) == (24 if task == "mono" else 32)
            if split != "external":
                assert partition(task,g) == split and st in TRAIN[task]
            assert ids.setdefault(g,split) == split
            if split in splits:
                result[split].append((st,g,cell,label,features,n))
    for split in splits:
        st,g,cell,y,x,n = map(np.array,zip(*result[split]))
        assert np.isfinite(y).all() and np.isfinite(x).all()
        result[split] = dict(st=st,g=g,cell=cell,y=y,x=x,n=n)
    return result


def fit_one(name, x, y):
    residual = y - x[:,0]
    if name.startswith("ridge"):
        model = make_pipeline(StandardScaler(),Ridge(alpha=int(name[5:])))
        model.fit(x,residual)
        scaler,lin = model.steps[0][1],model.steps[1][1]
        w = lin.coef_/scaler.scale_
        return model,dict(mode="ridge",weights=w.tolist(),bias=float(lin.intercept_-w@scaler.mean_))
    model = GradientBoostingRegressor(n_estimators=60,learning_rate=.07,max_depth=int(name[-1]),
             random_state=SEED,min_samples_leaf=60,loss="squared_error")
    model.fit(x,residual)
    trees = []
    for row in model.estimators_:
        t = row[0].tree_
        # Arrays of nodes. Leaves contain the already scaled residual correction.
        trees.append([[int(t.feature[i]),float(t.threshold[i]),int(t.children_left[i]),
                       int(t.children_right[i]),float(t.value[i,0,0])*model.learning_rate]
                       for i in range(t.node_count)])
    return model,dict(mode="tree",bias=float(model.init_.constant_.item()),trees=trees)


def predict(p,x):
    if p["mode"] == "base":
        return x[:,p["column"]]
    if p["mode"] == "ridge":
        return x[:,0]+x@p["weights"]+p["bias"]
    y = np.full(len(x),p["bias"])
    xf = x.astype("float32").astype("float64")
    for tree in p["trees"]:
        nodes=np.array(tree)
        i=np.zeros(len(x),dtype=int)
        while True:
            rows=np.where(nodes[i,0]>=0)[0]
            if not len(rows):
                break
            a=nodes[i[rows]]
            i[rows]=np.where(xf[rows,a[:,0].astype(int)]<=a[:,1],a[:,2],a[:,3]).astype(int)
        y+=nodes[i,4]
    return y+x[:,0]


def groups(data):
    for st in sorted(set(data["st"])):
        ix=np.where(data["st"]==st)[0]
        keys,inv=np.unique(data["g"][ix],return_inverse=True)
        yield str(st),ix,inv,keys


def stats(data, output, baseline=None):
    errors = output-data["y"]
    assert np.isfinite(errors).all()
    by={}
    for st,ix,inv,keys in groups(data):
        err=errors[ix]
        num=np.bincount(inv)
        ma=np.bincount(inv,weights=abs(err))/num
        entry=dict(n=int(len(err)),groups=int(len(keys)),mae=float(ma.mean()),
                   point_mae=float(abs(err).mean()),rmse=float(np.sqrt(np.mean(err**2))),
                   p90=float(np.quantile(abs(err),.90)),bias=float(err.mean()))
        if baseline is not None:
            base=np.bincount(inv,weights=abs(baseline[ix]-data["y"][ix]))/num
            delta=ma-base
            entry["delta_vs_linear"]=float(delta.mean())
            if len(keys)>1:
                rng=np.random.default_rng(SEED)
                boot=rng.choice(delta,size=(2000,len(keys)),replace=True).mean(axis=1)
                entry["cluster_ci95"]=np.quantile(boot,[.025,.975]).tolist()
        by[st]=entry
    return dict(n=len(errors),mae=float(np.mean([v["mae"] for v in by.values()])),studies=by)


def inputs():
    return {p.name:digest(p) for p in (ROOT/"PROTOCOL.md",ROOT/"SHA256SUMS",WORK/"features.jsonl")}


def train():
    pack = {"schema":CONTRACT}
    record = {"inputs":inputs(),"seed":SEED,
              "versions":{s:version(s) for s in ("scikit-learn","numpy","scipy","openpyxl")}}
    for task in BASE:
        data = load(task,("train","valid"))
        tr,va = data["train"],data["valid"]
        print(task,"train",len(tr["y"]),"validation",len(va["y"]),flush=True)
        candidates = {k:dict(mode="base",column=i) for i,k in enumerate(BASE[task])}
        for name in MODELS:
            model,params = fit_one(name,tr["x"],tr["y"])
            np.testing.assert_allclose(predict(params,va["x"]),
                       model.predict(va["x"])+va["x"][:,0],rtol=1e-10,atol=1e-9)
            candidates[name] = params
        scores={k:stats(va,predict(p,va["x"])) for k,p in candidates.items()}
        winner=min(scores,key=lambda k:scores[k]["mae"])
        print({k:round(v["mae"],4) for k,v in scores.items()},winner,flush=True)
        # Store a diagnostic validation residual threshold, not a confidence bound.
        delta=abs(predict(candidates[winner],va["x"])-va["y"])
        pack[task]=dict(name=winner,p90=float(np.quantile(delta,.90)),**candidates[winner])
        record[task]=dict(train_points=len(tr["y"]),train_groups=len(set(tr["g"])),
                          selected=winner,validation=scores)
        dump(WORK/(task+"-candidates.json"),candidates,True)
        record[task]["candidates_sha256"]=digest(WORK/(task+"-candidates.json"))
    dump(RESULTS/"weights.json",pack,True)
    record["weights_sha256"]=digest(RESULTS/"weights.json")
    dump(RESULTS/"selection.json",record)


def evaluate():
    locked=json.loads((RESULTS/"selection.json").read_text())
    assert locked["inputs"]==inputs(), "Training data or protocol changed"
    assert locked["weights_sha256"]==digest(RESULTS/"weights.json")
    results={}
    for task in BASE:
        chosen=locked[task]["selected"]
        path=WORK/(task+"-candidates.json")
        assert locked[task]["candidates_sha256"]==digest(path)
        params=json.loads(path.read_text())
        pair={}
        for split,ds in load(task,("test","external")).items():
            estimates={name:predict(p,ds["x"]) for name,p in params.items()}
            pair[split]={k:stats(ds,pred,ds["x"][:,0] if k==chosen else None)
                         for k,pred in estimates.items()}
            print(task,split,"selected",chosen)
            print({k:round(v["mae"],3) for k,v in pair[split].items()})
            for s,row in pair[split][chosen]["studies"].items():
                print(s,row["n"],row["groups"],round(row["mae"],4),
                    round(row["delta_vs_linear"],4),np.round(row.get("cluster_ci95",[]),3))
        results[task]=dict(selected=chosen,**pair)
    dump(RESULTS/"test.json",results)


if __name__=="__main__":
    with threadpool_limits(limits=2):
        if sys.argv[1:]==["train"]:
            train()
        elif sys.argv[1:]==["evaluate"]:
            evaluate()
        else:
            raise SystemExit("Use train, then freeze the selection before evaluate.")
