"""Actual-file browser checks for MoonCombo. All network calls are forbidden."""
from __future__ import annotations

import argparse
import csv
import io
import json
import math
import subprocess
from pathlib import Path
import xml.etree.ElementTree as ET

from playwright.sync_api import sync_playwright, expect

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "dist" / "checks"
EDGE = Path("C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe")
FILE = ROOT / "MoonCombo.html"


def load(page, src=FILE):
    page.goto(src.as_uri(), wait_until="networkidle")
    page.locator('#workspace[aria-busy="false"]').wait_for(timeout=12000)
    assert not page.locator("#failure").is_visible(),page.locator("#failure").text_content()
    page.locator(".panels").wait_for()


def shot(page,name,w,h,full=False):
    page.set_viewport_size({"width":w,"height":h})
    page.screenshot(path=OUT/(name+".png"),full_page=full)
    assert page.evaluate("document.documentElement.scrollWidth <= innerWidth+1"),name


def inspect(page):
    print(page.locator("#workspace").inner_text()[:650])
    print(page.locator("button:visible").evaluate_all("bs=>bs.slice(0,16).map(b=>b.dataset.do+' '+b.textContent.trim().slice(0,16))"))
    shot(page,"desktop",1440,960)
    shot(page,"laptop",1200,800)
    shot(page,"mobile",390,844,True)
    page.set_viewport_size({"width":1380,"height":940})


def capture_download(page,kind,suffix=''):
    page.locator('[data-do="export"]').click()
    with page.expect_download(timeout=10000) as downloaded:
        page.locator(f'[data-do="download"][data-type="{kind}"]').click()
    d = downloaded.value
    dest = OUT / (suffix+d.suggested_filename)
    d.save_as(dest)
    assert dest.stat().st_size>32
    return dest


def choose(page,key):
    page.locator(f'.rail [data-do="sample"][data-key="{key}"]').click()
    expect(page.locator(f'.rail [data-key="{key}"]')).to_have_attribute("aria-pressed","true")


def exercise(page):
    loc=page.locator
    act=lambda what:loc(f'button[data-do="{what}"]:visible').first.click()
    metric=lambda m:loc(f'button[data-metric="{m}"]').click()
    preview=lambda n:loc(f'button[data-do="omit"][data-index="{n}"]').click()
    def text_is(css,txt):
        expect(loc(css)).to_have_text(txt)
    def contains(css,txt):
        expect(loc(css)).to_contain_text(txt)
    def import_csv(csv_text,mode="auto"):
        act("import")
        loc("#csvInput").fill(csv_text)
        expect(loc("#readout")).to_have_value("auto")
        if mode!="auto":
            loc("#readout").select_option(mode)
        act("analyze")
    text_is("#primaryValue","+53.32")
    preview(7)
    contains("#preview","从 1 变为 6")
    text_is("#primaryValue","+53.32")
    preview(0)
    preview(57)
    contains("#preview","+67.10")
    metric("hsa")
    text_is("#primaryValue","+55.40")
    metric("observed")
    text_is("#primaryValue","57.77")
    act("peak")
    text_is("#primaryValue","93.38")
    metric("bliss")
    text_is("#primaryValue","+15.16")
    loc('svg g[data-index="12"]').click()
    contains(".reviewBand","模型预测")
    act('review')
    contains(".reviewBand","已隐藏")
    act("review")
    loc('svg g[data-index="6"]').press("Enter")
    text_is("#primaryValue","+53.32")
    act('qc')
    contains('#bottom','复用了记录')
    loc('[data-tab="method"]').click()
    contains('#bottom','Bliss = A + B')
    loc('[data-tab="data"]').click()
    loc('[data-do="page"][data-index="1"]').click()
    assert loc('.dataTbl tbody tr').count()==9
    act("benchmark")
    contains("#modalbody","FLOBAK")
    loc('#modalbody [data-key="mono"]').click()
    contains("#modalbody","708,333")
    contains("#modalbody","59.7%")
    shot(page,"benchmark",1320,930)
    act("close")
    act("help")
    contains("#modalbody","MPL 2.0")
    act("close")
    preview(7)
    js=json.loads(capture_download(page,"json").read_bytes())
    assert js["groups"][0]["points"][6]["omit"][0]["score"]["bliss"]["rank"]==6
    with capture_download(page,"audit").open(encoding="utf-8-sig",newline='') as f:
        rows=list(csv.DictReader(f))
        assert len(rows)==100 and rows[6]["record"]=="7"
        assert rows[6]["rank_bliss"]=="1" and rows[6]["omit_record_rank_bliss"]=="6"
        assert rows[6]["masked_gb3_pct"]=="" and rows[12]["masked_gb3_pct"]!=""
    compare_cli("audit", "oneil", OUT/"MoonCombo-audit.csv")
    act('review')
    with capture_download(page,"audit","hidden-").open(encoding="utf-8-sig",newline='') as f:
        assert list(csv.DictReader(f))[12]["masked_gb3_pct"]==""
    act('review')
    svg=capture_download(page,"svg")
    root=ET.parse(svg).getroot()
    assert root.tag.endswith("svg") and "MK-1775" in svg.read_text(encoding="utf8")
    png=capture_download(page,"png")
    assert png.read_bytes()[:8]==b'\x89PNG\r\n\x1a\n' and png.stat().st_size>20000
    snap=capture_download(page,"session")
    load(page,snap)
    contains("#preview","从 1 变为 6")
    print("PASS matrix / holdouts / links to readings / SVG, PNG, CSV, JSON, HTML")
    choose(page,"gdsc")
    assert loc('.curveKey').count()==3
    text_is("#abs50","0.3362")
    text_is("#rel50","0.3061")
    loc(".auditHelp summary").click()
    contains(".auditHelp", "保序后插值")
    shot(page,"gdsc",1430,980)
    act("compare")
    assert loc('.curveKey').count()==1
    loc('#groupSelect').select_option("2")
    contains(".summary","RXF 393")
    assert loc('.mainChart g[role=button]').count()==9
    contains(".reviewBand","偏差超过")
    with capture_download(page,"summary").open(encoding="utf-8-sig",newline='') as f:
        rows=list(csv.DictReader(f));assert len(rows)==3 and abs(float(rows[0]["abs_ic50_uM"])-.336234)<.0001
    compare_cli("summary","gdsc",OUT/"MoonCombo-groups.csv")
    choose(page,"partial")
    text_is("#abs50","—")
    assert loc("#rel50").inner_text()!="—"
    choose(page,"plate")
    assert loc('.plategrid .well').count()==36
    assert loc('.emptyWell').count()==60
    contains('.platebody','空白均值 0.043')
    loc('.well[data-do="well"]').first.click()
    contains('.platebody','B1')
    loc('.well[aria-label^="B3 · #9 ·"]').click()
    contains('.platebody','B3、C3、D3')
    contains('.platebody','溶剂对照均值 0.951')
    assert "4.65%" in loc('.well[aria-label^="B3 · #9 ·"]').get_attribute("aria-label")
    shot(page,"plate",1330,930,True)
    with capture_download(page,"audit","plate-").open(encoding="utf-8-sig",newline='') as f:
        rows=list(csv.DictReader(f));assert len(rows)==36 and rows[0]['role']=='blank' and rows[-1]['role']=='sample'
        column = [rows[k - 1] for k in (9, 19, 29)]
        assert [row["well"] for row in column] == ["B3", "C3", "D3"]
        assert float(column[0]["input"]) == 0.9088
        check = [100 * (1 - (float(row["input"]) - 0.043) / (0.951 - 0.043)) for row in column]
        assert round(check[0], 2) == 4.65 and round(sum(check) / 3, 2) == 5.00
        assert all(abs(float(row["mean_pct"]) - sum(check) / 3) < 1e-10 for row in column)
    print("PASS single agent / IC50 / comparator / raw plate / audit export")
    import_csv("dose,unit,response\n1,uM,25")
    contains("#inputError","读数含义")
    loc("#readout").select_option("viability")
    act("analyze")
    expect(loc("#modal")).not_to_be_visible()
    contains(".inspector","75.00%")
    act("import")
    loc("#filePick").set_input_files(ROOT/"examples"/"oneil.csv")
    contains("#picked","oneil.csv")
    act("analyze")
    text_is("#primaryValue","+53.32")
    import_csv('dose,unit,inhibition\n-1,uM,2')
    contains('#inputError','浓度')
    act("close")
    text_is("#primaryValue","+53.32")
    tricky='=A1+</script><img src=x onerror=alert(1)>&'
    import_csv('drug\tdose\tunit\tinhibition\n'+tricky+'\t1\tuM\t55\n'+tricky+'\t2\tuM\t25')
    text_is("h1",tricky)
    assert loc("img").count()==0
    with capture_download(page,"audit","safe-").open(encoding='utf-8-sig',newline='') as f:
        assert list(csv.DictReader(f))[0]["drug1"]=="'"+tricky
    saved=capture_download(page,"session","safe-")
    load(page,saved)
    text_is("h1",tricky)
    assert loc('img').count()==0
    ET.parse(capture_download(page,"svg","safe-"))
    act('raw')
    assert tricky in loc("#csvInput").input_value()
    act('close')
    print("PASS upload / response ambiguity / invalid input / untrusted labels / saved report reload")
    import_csv('plate,plate_size,well,drug,dose,unit,inhibition\nQ,384,P24,A,1,nM,45')
    act('plate')
    assert loc('.emptyWell').count()==383
    import_csv('conc1,conc2,unit,inhibition\n0,1,uM,30\n1,0,uM,20\n1,1,uM,60\n2,1,uM,80\n2,2,uM,90')
    text_is("#primaryValue","+16.00")
    contains("#mainChart","缺测")
    contains("#mainChart","缺轴")
    loc('svg g[data-index="4"]').click()
    text_is("#primaryValue","—")
    choose(page,'oneil')
    shot(page,'mobile-final',390,844,True)
    assert page.evaluate("document.getElementById('plotbox').scrollWidth <= document.getElementById('plotbox').clientWidth+1")
    act("drawer")
    choose(page,"gdsc")
    shot(page,'mini-curve',350,780)
    assert loc('.curveKey').count()==3
    act('import')
    shot(page,'mobile-import',350,780)
    act('close')
    print("PASS 384 / sparse matrices / mobile")


def compare_cli(fmt, sample, exported):
    cli = ROOT / "dist" / "mooncombo.cjs"
    if cli.exists():
        raw = subprocess.check_output(["node",str(cli),"--format",fmt,str(ROOT/"examples"/(sample+".csv"))])
        other = exported.read_bytes()
        if raw==other:
            print("PASS byte-for-byte UI/CLI parity",fmt)
            return
        # Edge and Node can use different transcendental function implementations.
        # Compare only derived numerical columns within explicit tolerances.
        cols = {"rel_ic50_uM","abs_ic50_uM","check_log_linear_uM","check_isotonic_uM",
                "log10_auc","normalized_auc_pct","fit_bottom","fit_top","hill","r_squared","rmse_pp",
                "masked_linear_pct","masked_gb3_pct","residual_pp","omit_dose_rel_ic50_uM","omit_dose_abs_ic50_uM"}
        maxima = {}
        def parsed(data):
            assert data.startswith(b'\xef\xbb\xbf')
            return csv.DictReader(io.StringIO(data.decode("utf-8-sig"),newline=""))
        ref,got=parsed(raw),parsed(other)
        assert ref.fieldnames==got.fieldnames
        for a,b in zip(ref,got,strict=True):
            for name,value in a.items():
                if value==b[name]:
                    continue
                assert name in cols and value and b[name],(name,value,b[name])
                x,y=float(value),float(b[name])
                if name in {"fit_bottom","fit_top","hill"}:
                    assert math.isclose(x,y,rel_tol=1e-6,abs_tol=5e-6),(name,x,y)
                elif "ic50" in name:
                    assert math.isclose(x,y,rel_tol=1e-6,abs_tol=1e-12),(name,x,y)
                else:
                    assert math.isclose(x,y,rel_tol=1e-10,abs_tol=1e-9),(name,x,y)
                maxima[name]=max(maxima.get(name,0),abs(x-y))
        print("PASS numeric UI/CLI parity",fmt,maxima)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inspect",action="store_true",help="Inspect the initial view only")
    parser.add_argument("--file",type=Path,default=FILE,help="Local HTML file to test, including downloaded release assets")
    ns=parser.parse_args()
    OUT.mkdir(exist_ok=True,parents=True)
    errors=[]
    urls=[]
    with sync_playwright() as pw:
        browser=pw.chromium.launch(headless=True,executable_path=str(EDGE) if EDGE.exists() else None)
        ctx=browser.new_context(offline=True,viewport={"width":1440,"height":960},accept_downloads=True)
        page=ctx.new_page()
        page.set_default_timeout(6000)
        page.on("console",lambda msg: errors.append(msg.text) if msg.type=="error" else None)
        page.on("pageerror",lambda e:errors.append(str(e)))
        ctx.on("request",lambda r:urls.append(r.url) if r.url.startswith(("http:","https:")) else None)
        try:
            load(page,ns.file.resolve())
            inspect(page)
            if not ns.inspect:
                exercise(page)
        finally:
            print("Browser errors:",errors)
            print("Network requests:",urls)
            browser.close()
        assert not urls and not errors
    print("PASS")


if __name__=="__main__":
    main()
