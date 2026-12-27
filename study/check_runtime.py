"""Independent held-out label, interpolation, reference and runtime consistency checks."""
import json
import numpy as np
from fit import predict, dump, digest
from observations import WORK, RESULTS

params = json.loads((RESULTS/"weights.json").read_text())
locked = json.loads((RESULTS/"selection.json").read_text())
assert digest(RESULTS/"weights.json") == locked["weights_sha256"]
assert digest(WORK/"features.jsonl") == locked["inputs"]["features.jsonl"]
seen = {"mono": {}, "combo": {}}
max_abs = {"linear":0., "hsa":0., "bliss":0.}
splits = {"mono":[],"combo":[]}
with (WORK/"series.jsonl").open(encoding="utf-8") as a, (WORK/"features.jsonl").open(
        encoding="utf-8") as b, (WORK/"runtime.jsonl").open(encoding="utf-8") as c:
    for raw, ready, run in zip(a,b,c,strict=True):
        split,study,group,cell,x,y,idx,obs,n=json.loads(raw)
        split2,study2,group2,cell2,target,feat,n2=json.loads(ready)
        assert (split,study,group,cell,n)==(split2,study2,group2,cell2,n2)
        estimate,linear,t=json.loads(run)
        task="combo" if y else "mono"
        assert seen[task].setdefault(group,split)==split
        i=idx[0]
        assert 0<i<len(x)-1
        if y:
            j=idx[1]
            assert i>1 and 1<j<len(y)-1
            actual=obs[i][j]
            p,q=obs[i][0],obs[0][j]
            max_abs["hsa"]=max(max_abs["hsa"], abs(max(p,q)-feat[1]))
            max_abs["bliss"]=max(max_abs["bliss"], abs(100*(1-(1-p/100)*(1-q/100))-feat[2]))
            col=np.interp(np.log(y[j]),np.log([y[j-1],y[j+1]]),[obs[i][j-1],obs[i][j+1]])
            row=np.interp(np.log(x[i]),np.log([x[i-1],x[i+1]]),[obs[i-1][j],obs[i+1][j]])
            base=(col+row)/2
        else:
            actual=obs[i]
            base=np.interp(np.log(x[i]),np.log([x[i-1],x[i+1]]),[obs[i-1],obs[i+1]])
        max_abs["linear"]=max(max_abs["linear"],abs(linear-base))
        assert abs(t-target)<1e-10 and abs(target-actual)<1e-10
        splits[task].append((feat,estimate))
report={"max_abs_error":max_abs}
for task,rows in splits.items():
    x,y=map(np.array,zip(*rows))
    err=abs(predict(params[task],x)-y)
    report[task]={"n":len(x),"groups":len(seen[task]),"runtime_max_abs":float(err.max())}
    assert err.max() < 1e-8
assert max(max_abs.values()) < 1e-8
dump(RESULTS/"runtime_check.json",report)
print(report)
