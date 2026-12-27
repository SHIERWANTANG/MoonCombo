"""Numerical simulation. No biological records are used in these known-answer tests."""
from __future__ import annotations

import json
import sys

import numpy as np
from scipy.optimize import brentq
from scipy.special import expit
from scipy.optimize import isotonic_regression

from observations import RESULTS, WORK, ROOT
from fit import digest, dump

SEED = 20261228
INP = WORK / "ic50.jsonl"
FITS = WORK / "ic50-fits.jsonl"
FAMILIES = ("exact", "noisy", "mixture", "one_offset", "partial")
ESTIMATORS = ("moonbit_4pl", "first_linear", "isotonic_linear")


def prepare():
    rng = np.random.default_rng(SEED)
    l = np.linspace(-2, 2, 9)
    x = np.power(10., l)
    WORK.mkdir(exist_ok=True)
    with INP.open("w",encoding="utf8",newline="\n") as f:
        for family in FAMILIES:
            for _ in range(1000):
                k = rng.uniform(.8,2.2)
                c = rng.uniform(-.8,.8)
                b = rng.uniform(0,10)
                a = rng.uniform(35,49) if family=="partial" else rng.uniform(80,100)

                def expected(z):
                    def s(mid):
                        return expit(np.log(10)*k*(z-mid))
                    value = .55*s(c-.45)+.45*s(c+.45) if family=="mixture" else s(c)
                    return b+(a-b)*value

                y = expected(l)
                target = None if family=="partial" else brentq(lambda z:expected(z)-50,-2,2)
                if family!="exact":
                    y+=rng.normal(0.,4.,size=l.size)
                if family=="one_offset":
                    y[rng.integers(1,l.size-1)]+=rng.choice([-25.,25.])
                f.write(json.dumps([family,x.tolist(),y.tolist(),target],allow_nan=False,separators=(",",":"))+"\n")


def crossing(l,y):
    if y[0]>50 or y[-1]<50:
        return np.nan
    if y[0]==50:
        return l[0]
    i = np.argmax(y>=50)
    return l[i-1]+(50-y[i-1])*(l[i]-l[i-1])/(y[i]-y[i-1])


def summary(errors):
    z=abs(errors)
    return dict(median_abs_log10=float(np.median(z)),p90_abs_log10=float(np.quantile(z,.9)),
                max_abs_log10=float(np.max(z)))


def evaluate():
    logs = {k:[] for k in FAMILIES}
    with INP.open() as a, FITS.open(encoding="utf8") as b:
        for line, output in zip(a,b,strict=True):
            family,x,y,target = json.loads(line)
            l=np.log10(x)
            y=np.asarray(y,dtype=np.float64)
            result,checks=json.loads(output)
            est=result.get("absolute50")
            if est is not None:
                assert x[0]<=est<=x[-1] and y[0]<=50<=y[-1]
            fitted=np.log10(est) if est is not None else np.nan
            linear,iso=crossing(l,y),crossing(l,isotonic_regression(y).x)
            for field,reference in (("linear50",linear),("isotonic50",iso)):
                got=checks.get(field)
                if np.isnan(reference):
                    assert got is None
                else:
                    assert got is not None and abs(np.log10(got)-reference)<1e-9
            logs[family].append([target,fitted,linear,iso])
    report = dict(seed=SEED,reference_interpolation_checks=10000,protocol_sha256=digest(ROOT/"IC50.md"),source_sha256=digest(INP),
                  fits_sha256=digest(FITS),families={})
    for family,rows in logs.items():
        assert len(rows)==1000
        vals=np.asarray(rows,dtype=np.float64)
        shared=np.isfinite(vals).all(axis=1)
        stats=dict(n=len(rows),common_n=int(shared.sum()),estimates={})
        for j,key in enumerate(ESTIMATORS,1):
            valid = np.isfinite(vals[:,j])
            d=dict(reported=int(sum(valid)),fraction=float(valid.mean()))
            if family=="partial":
                d["false_crossing"]=d["reported"]
            else:
                d["all_reported"]=summary(vals[valid,j]-vals[valid,0])
                d["common"]=summary(vals[shared,j]-vals[shared,0])
            stats["estimates"][key]=d
        report["families"][family]=stats
        print(family,stats["common_n"],{k:(d["reported"],round(d.get("common",{}).get("median_abs_log10",0.),6)) for k,d in stats["estimates"].items()})
    exact=report["families"]["exact"]["estimates"]["moonbit_4pl"]
    print("Exact 4PL check:",exact)
    dump(RESULTS/"ic50.json",report)


if __name__=="__main__":
    if sys.argv[1:]==["prepare"]:
        prepare()
    elif sys.argv[1:]==["evaluate"]:
        evaluate()
    else:
        raise SystemExit("Choose prepare or evaluate.")
