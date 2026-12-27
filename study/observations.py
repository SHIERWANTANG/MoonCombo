"""Reference study inputs. No network, pickles or automatic dataset downloads."""
from __future__ import annotations

import csv
import hashlib
import io
import json
import math
from collections import Counter, defaultdict
from dataclasses import dataclass
from itertools import groupby
from pathlib import Path

import numpy as np
import openpyxl

ROOT = Path(__file__).resolve().parent
DATA = ROOT / "data"
WORK = ROOT / "work"
RESULTS = ROOT / "results"
TRAIN = {"mono": ("CTRPV2", "GDSC1"), "combo": ("ONEIL", "ALMANAC")}
OUT = {"mono": ("CCLE", "HMS20268"), "combo": ("FLOBAK", "NCATS_DIPG", "NCATS_HL",
        "NCATS_ES(FAKI/AURKI)", "NCATS_ES(NAMPT+PARP)")}
WHITELIST = {s for d in (TRAIN, OUT) for group in d.values() for s in group}
HMS = "Screen20268_HeiserDS1.xlsx"
SEED = 20261227
UNITS = {"um": 1.0, "μm": 1.0, "nm": 1e-3, "mm": 1e3, "m": 1e6, "pm": 1e-6}


def keynum(key: str) -> int:
    return int.from_bytes(hashlib.sha256(f"MoonCombo/{SEED}/{key}".encode()).digest()[:8], "big")


def partition(task, group):
    k = keynum(task + ":" + group) % 100
    return "train" if k < 60 else ("valid" if k < 80 else "test")


def verified_inputs():
    files = []
    for line in (ROOT / "SHA256SUMS").read_text().splitlines():
        expected, name = line.split("  ")
        path = DATA / name
        with path.open("rb") as f:
            found = hashlib.file_digest(f, "sha256").hexdigest()
        if found != expected:
            raise ValueError(f"{name}: checksum mismatch, expected {expected} got {found}")
        files.append(path)
    return files


@dataclass(frozen=True)
class Series:
    study: str
    group: str
    line: str
    x: tuple[float, ...]
    y: tuple[float, ...]  # Empty for a single drug. Otherwise both axes start at zero.

    @property
    def task(self):
        return "combo" if self.y else "mono"

    def index(self):
        # Determined only by IDs and coordinates. Never pick a target based on response.
        h = keynum(str((self.study, self.group, self.line, self.x, self.y)))
        if not self.y:
            return (1 + h % (len(self.x) - 2),)
        u, v = divmod(h % ((len(self.x) - 3) * (len(self.y) - 3)), len(self.y) - 3)
        return u + 2, v + 2


def dc_block(rows):
    r = rows[0]
    study = r[12]
    label = r[11] if r[11] not in ("", "0", "NA", "NULL") else r[8]
    if not label or label in ("NA", "NULL"):
        return "no_cell"
    mono = study in TRAIN["mono"] or study == "CCLE"
    try:
        left, right = int(r[9]), int(r[10]) if not mono else 0
        if left <= 0 or (not mono and (right <= 0 or left == right)):
            return "no_distinct_cid"
        if mono and r[5] not in ("NULL", "NA", ""):
            return "not_single"
        swap = not mono and left > right
        pair = str(left) if mono else f"{min(left,right)}+{max(left,right)}"
        scale = UNITS[r[6].strip().casefold()]
        scale_y = 1.0 if mono else UNITS[r[7].strip().casefold()]
        readings = defaultdict(list)
        for v in rows:
            if v[4:] != r[4:]:
                return "ambiguous_block"
            a, b, z = float(v[1]) * scale, float(v[2]) * scale_y, float(v[3])
            if not all(map(math.isfinite, (a,b,z))) or min(a,b) < 0:
                return "bad_number"
            if mono:
                if b != 0:
                    return "not_single"
                if a == 0:
                    continue
            readings[(b, a) if swap else (a, b)].append(z)
    except (ValueError, KeyError, OverflowError):
        return "missing_or_unit"
    x = tuple(sorted({k[0] for k in readings}))
    y = tuple(sorted({k[1] for k in readings}))
    if mono and len(x) < 7:
        return "too_short"
    if not mono:
        if len(x) < 4 or len(y) < 4 or min(x) != 0 or min(y) != 0:
            return "too_short_or_no_axes"
        # Origin is optional, never used as feature.
        readings[(0., 0.)] = [0.]
        if len(readings) != len(x) * len(y):
            return "incomplete"
    vals = np.array([[sum(readings[a, b]) / len(readings[a, b]) for b in y] for a in x])
    return Series(study, pair, label, x, () if mono else y), vals[:,0] if mono else vals


def read_slice(path, audit):
    raw = path.read_bytes()
    # The byte range can start inside a quoted field or UTF-8 character. Discard the
    # first and final physical lines, then the two boundary blocks conservatively.
    first = raw.index(b"\n") + 1
    stop = raw.rindex(b"\n")
    rows = list(csv.reader(io.StringIO(raw[first:stop].decode("utf8"), newline=""), strict=True))
    if not rows or any(len(row) != 13 or not row[0].isdigit() for row in rows):
        raise ValueError(f"{path.name}: unexpected DrugComb schema")
    seen = set()
    for k, grp in groupby(rows, key=lambda r:r[0]):
        block = list(grp)
        study = block[0][12]
        if study not in WHITELIST:
            continue
        if k in seen:
            raise ValueError(f"non-contiguous block {k}")
        seen.add(k)
        if k in (rows[0][0],rows[-1][0]):
            audit[study]["edge_blocks"] += 1
            continue
        audit[study]["input_blocks"] += 1
        audit[study]["input_readings"] += len(block)
        sample = dc_block(block)
        if isinstance(sample, str):
            audit[study][sample] += 1
        else:
            audit[study]["eligible_blocks"] += 1
            audit[study]["eligible_readings"] += len(block)
            yield sample


def hms(path, audit):
    """Dose-level relative cell counts, not GR or the published fit parameters."""
    book = openpyxl.load_workbook(path, read_only=True, data_only=True)
    rows = iter(book["Data"].values)
    header = next(rows)
    assert header[10] == "Relative Cell Count" and header[7] == "Perturbagen Concentration"
    items = defaultdict(lambda:defaultdict(list))
    record = audit["HMS20268"]
    for v in rows:
        record["input_readings"] += 1
        try:
            drug = str(v[3] or v[4] or "")
            line = str(v[0] or "")
            x = float(v[7]) * UNITS[str(v[8]).strip().casefold()]
            response = 100 * (1.0 - float(v[10]))
            if not line or not drug or x <= 0 or not math.isfinite(x + response):
                raise ValueError()
        except (ValueError, TypeError, KeyError):
            record["bad_row"] += 1
            continue
        items[drug, line][x].append(response)
    book.close()
    for (drug,line), b in items.items():
        record["input_blocks"] += 1
        x = tuple(sorted(b))
        if len(x) < 7:
            record["too_short"] += 1
            continue
        record["eligible_blocks"] += 1
        record["eligible_readings"] += sum(map(len,b.values()))
        yield Series("HMS20268","HMS:"+drug,line,x,()), np.array([np.mean(b[t]) for t in x])


def prepare():
    audit = defaultdict(Counter)
    blocks = {}
    for path in verified_inputs():
        data = hms(path,audit) if path.name == HMS else read_slice(path,audit)
        for key, values in data:
            if key in blocks:
                prev, size = blocks[key]
                prev += (values - prev) / (size + 1)
                blocks[key] = prev, size + 1
            else:
                blocks[key] = values, 1
    dev = {k.group for k in blocks if k.study in TRAIN[k.task]}
    kept = {}
    fingerprints = defaultdict(set)
    # A duplicate signal under different identifiers must not straddle partitions.
    for k, (v,n) in blocks.items():
        stats = audit[k.study]
        stats["consolidated"] += 1
        if k.study in OUT[k.task]:
            if k.group in dev:
                stats["overlap_excluded"] += 1
                continue
            split = "external"
        else:
            split = partition(k.task,k.group)
        key = hashlib.sha256(repr((k.x,k.y)).encode() + v.round(7).tobytes()).digest()
        fingerprints[key].add(split)
        kept[k] = (split, v, n, key)
    WORK.mkdir(exist_ok=True)
    RESULTS.mkdir(exist_ok=True)
    records = Counter()
    with (WORK/"series.jsonl").open("w",encoding="utf-8",newline="\n") as f:
        for k, (split, values, n, fp) in kept.items():
            if len(fingerprints[fp]) > 1:
                audit[k.study]["duplicate_signal_excluded"] += 1
                continue
            audit[k.study][split] += 1
            records[k.task,split] += 1
            f.write(json.dumps([split, k.study,k.group,k.line, k.x,k.y,k.index(),values.tolist(),n],
                               allow_nan=False, separators=(",",":"))+"\n")
    (RESULTS/"cohorts.json").write_text(json.dumps(dict(audit), indent=2, sort_keys=True)+"\n",newline="\n")
    print(dict(records))
    for st,row in sorted(audit.items()):
        print(st, dict(row))


if __name__ == "__main__":
    prepare()
