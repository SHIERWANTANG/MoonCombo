"""Post-lock transport check. This file cannot fit or change a model."""
from __future__ import annotations

from collections import Counter, defaultdict
import csv
import json
import math
import re
import sys

import numpy as np

from observations import ROOT, WORK, DATA, RESULTS, Series
from fit import digest, dump, stats

WEIGHTS = "fe4861b8531d1b85ac067265c306257d1156f3cb4320cb95f343c0fdfc27a074"
SOURCE = WORK / "prism.jsonl"
PRED = WORK / "prism-predicted.jsonl"
LOG = WORK / "prism-log.json"
STUDY = "PRISM20Q2"
NAMES = ("log_linear", "isotonic", "four_pl", "gb3")


def prepare():
    for item in (ROOT / "PRISM-SHA256SUMS").read_text().splitlines():
        expected, name = item.split("  ")
        if digest(DATA / name) != expected:
            raise ValueError("Unexpected PRISM input " + name)
    index = defaultdict(set)
    with (DATA/"prism-treatments.csv").open(encoding="utf8",newline="") as f:
        for r in csv.DictReader(f):
            index[r["column_name"]].add((r["broad_id"], r["screen_id"], float(r["dose"])))
    count = Counter()
    WORK.mkdir(exist_ok=True)
    with (DATA/"prism-log2.csv").open(encoding="utf8", newline="") as f:
        reader = csv.reader(f)
        head = next(reader)
        assert len(set(head)) == len(head)
        full = defaultdict(list)
        for i, name in enumerate(head[1:], 1):
            assert len(index[name]) == 1
            drug, screen, dose = next(iter(index[name]))
            full[drug, screen].append((dose, i))
        designs = []
        for (drug, screen), items in sorted(full.items()):
            if len(items)!=8 or len(set(x for x,_ in items))!=8 or min(items)[0]<=0:
                count["ambiguous_designs_excluded"] += 1
                continue
            code = "-".join(drug.split("-")[:2])
            assert re.fullmatch(r"BRD-[A-Z]\d+",code)
            designs.append((code, drug, screen, sorted(items)))
        count["designs"] = len(designs)
        rows = defaultdict(list)
        observed_labels = set()
        for r in reader:
            assert len(r)==len(head) and r[0] not in observed_labels
            observed_labels.add(r[0])
            label = re.fullmatch(r"(PR300|PR500)_(ACH-\d{6})", r[0])
            if not label:
                count["excluded_rows"] += 1
                continue
            rows[label[2]].append((label[1], r))
    count["distinct_cells"] = len(rows)
    with SOURCE.open("w",encoding="utf8",newline="\n") as f:
        for cell, records in sorted(rows.items()):
            best = {}
            for prefix, row in records:
                for code, drug, screen, items in designs:
                    series = []
                    for dose,i in items:
                        if row[i] in ("","NA","NaN"):
                            continue
                        z = float(row[i])
                        if not math.isfinite(z):
                            continue
                        try:
                            val = 100.0*(1-2.0**z)
                        except OverflowError:
                            val = math.inf
                        series.append((dose,val))
                    if len(series)<7:
                        count["short_or_absent"] += 1
                        continue
                    if any(abs(v)>1e8 for _,v in series):
                        count["out_of_range"] += 1
                        continue
                    count["eligible"] += 1
                    key=(-len(series),prefix,drug,screen)
                    if code not in best or key<best[code][0]:
                        best[code] = key,series
            for code, (key, series) in sorted(best.items()):
                x, v = zip(*series)
                sample = Series(STUDY,code,cell,x,())
                j, = sample.index()
                count["n"] += 1
                count[key[1]] += 1
                count["readings"] += len(x)
                f.write(json.dumps([code,cell,x,v,j],allow_nan=False,separators=(",",":"))+"\n")
    count["overlapping_drug_cell_excluded"] = count["eligible"]-count["n"]
    dump(LOG,dict(counts=dict(count),series_sha256=digest(SOURCE)))
    print(dict(count),flush=True)


def evaluate():
    record = json.loads(LOG.read_text())
    assert record["series_sha256"]==digest(SOURCE)
    assert digest(RESULTS/"weights.json")==WEIGHTS
    params = json.loads((RESULTS/"weights.json").read_text())
    n = record["counts"]["n"]
    bydrug = np.empty(n,dtype="U16")
    numbers = np.empty((n,5),dtype=np.float64)
    with SOURCE.open() as source, PRED.open() as pred:
        for k,(row,estimate) in enumerate(zip(source,pred,strict=True)):
            code,cell,x,v,j = json.loads(row)
            assert Series(STUDY,code,cell,tuple(x),()).index()==(j,)
            expected, baseline, monotone, curve, gb3 = json.loads(estimate)
            assert abs(expected-v[j])<1e-8
            f = (math.log(x[j])-math.log(x[j-1]))/(math.log(x[j+1])-math.log(x[j-1]))
            assert abs(baseline-v[j-1]-(v[j+1]-v[j-1])*f)<1e-7
            numbers[k] = expected,baseline,monotone,curve,gb3
            bydrug[k] = code
    assert k+1 == n
    info = dict(y=numbers[:,0],st=np.full(n,STUDY),g=bydrug)
    report = {name:stats(info,numbers[:,i],numbers[:,1] if name=="gb3" else None)["studies"][STUDY]
              for i,name in enumerate(NAMES,1)}
    threshold = params["mono"]["p90"]
    record.update(study=STUDY,weights_sha256=WEIGHTS,predictions_sha256=digest(PRED),
                  validation_p90=threshold,exceedance=float(np.mean(abs(numbers[:,0]-numbers[:,4])>threshold)),
                  results=report)
    print(json.dumps(record,indent=2))
    dump(RESULTS/"prism.json",record)


if __name__=="__main__":
    if sys.argv[1:]==["prepare"]:
        prepare()
    elif sys.argv[1:]==["evaluate"]:
        evaluate()
    else:
        raise SystemExit("Choose prepare or evaluate.")
