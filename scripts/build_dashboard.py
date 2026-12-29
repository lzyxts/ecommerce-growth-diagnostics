"""Build the interactive dashboard as one HTML file: docs/index.html.

    python scripts/build_dashboard.py

dashboard/page.html holds the layout, text and chart code; the numbers come from outputs/*.csv
and are embedded in the page, so it opens straight from disk. The chart library (d3) loads
from a CDN, so viewing it needs an internet connection. Re-run after changing any SQL result.
"""

import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCES = {
    "funnel": "02_funnel",
    "retention": "03_cohort_retention",
    "growth": "04_growth_accounting",
    "rfm": "05_rfm",
    "sale_buyers": "06_sale_buyers",
    "first_day": "07_repeat_by_first_day",
    "segment_gmv": "08_segment_gmv",
    "cohort_gmv": "09_cohort_gmv",
    "impulse": "10_impulse_or_planned",
    "sale_days": "11_sale_days",
    "repeat_split": "12_repeat_without_nov17",
    "next_purchase": "13_next_purchase_curve",
    "gmv_by_count": "14_gmv_by_purchase_count",
}

HEAD = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Driving Repeat Purchases</title>
<meta name="description" content="Product analytics case study: most of an online store's buyers stop after one order. What the data shows, and what to test first.">
<style>
:root{color-scheme:light dark;--color-fg:#191919;--color-fg-muted:#666;--color-bg:#f9f9f9;--color-panel:#fff;--color-border-line:#e0e0e0;
--cds-text-secondary:#666;--cds-chart-grid:#e7e7e7;--cds-chart-axis:#c2c2c2;--cds-chart-reference:#666;--cds-chart-muted:#999;
--cds-surface-popover:#fff;--cds-border:#d5d5d5;--cds-shadow-popover:0 4px 14px rgb(0 0 0/.14);
--font-anthropic-sans:system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;--font-anthropic-serif:Georgia,"Times New Roman",serif;
--c0:#257de0;--c1:#f47230;--c2:#00b894;--c3:#f2a600}
@media(prefers-color-scheme:dark){:root{--color-fg:#efefef;--color-fg-muted:#9c9c9c;--color-bg:#0b0b0b;--color-panel:#191919;--color-border-line:#303030;
--cds-text-secondary:#9c9c9c;--cds-chart-grid:#303030;--cds-chart-axis:#474747;--cds-chart-reference:#9c9c9c;--cds-chart-muted:#777;
--cds-surface-popover:#242424;--cds-border:#474747;--c0:#338ced;--c1:#e76624;--c2:#00a888;--c3:#d28e05}}
body{margin:0;padding:28px 20px 48px;background:var(--color-bg);color:var(--color-fg);font-size:15px}
.dash-select{font:inherit;font-size:14px;padding:5px 8px;border:1px solid var(--color-border-line);border-radius:6px;background:var(--color-panel);color:var(--color-fg)}
</style>
</head>
<body>
<noscript>This dashboard needs JavaScript to draw its charts.</noscript>
<div id="load-error" hidden>The chart library could not be loaded. Check the internet connection and reload.</div>
"""

# `dash` is the small layer page.html is written against: named datasets, values derived from
# them (calc), and drawing functions attached to data-draw="name" elements.
RUNTIME = """<script src="https://cdn.jsdelivr.net/npm/d3@7.9.0/dist/d3.min.js" integrity="sha384-CjloA8y00+1SDAUkjs099PVfnY2KmDC2BZnws9kh8D/lX1s46w6EPhpXdqMfjK6i" crossorigin="anonymous"></script>
<script>
const dash=(()=>{
  const data=__DATA__;
  const calcs={},draws={};
  const run=name=>document.querySelectorAll(`[data-draw="${name}"]`).forEach(draws[name]);
  const get=id=>{
    if(!(id in data)&&calcs[id])data[id]=calcs[id].fn(...calcs[id].inputs.map(i=>get(i).data));
    return id in data?{status:'ok',data:data[id]}:{status:'missing',data:[]};
  };
  let width=innerWidth;
  addEventListener('resize',()=>{if(innerWidth!==width){width=innerWidth;Object.keys(draws).forEach(run);}});
  return {colors:['var(--c0)','var(--c1)','var(--c2)','var(--c3)'],data:get,
    calc:(id,c)=>{calcs[id]=c;},
    draw:(name,fn)=>{if(fn)draws[name]=fn;else run(name);},
    start:()=>Object.keys(draws).forEach(run)};
})();
if(!window.d3)document.getElementById('load-error').hidden=false;
</script>
"""


def rows(name: str) -> list[dict]:
    with open(ROOT / "outputs" / f"{name}.csv", newline="") as f:
        return [{k: (v if v != "" else None) for k, v in r.items()} for r in csv.DictReader(f)]


def main() -> None:
    page = (ROOT / "dashboard" / "page.html").read_text()
    body, script = page.rsplit("<script>", 1)
    data = json.dumps({k: rows(v) for k, v in SOURCES.items()}, separators=(",", ":")).replace("</", "<\\/")
    script = script.rsplit("</script>", 1)[0]
    html = (HEAD + body + RUNTIME.replace("__DATA__", data)
            + "<script>\n(()=>{" + script + "dash.start();\n})();\n</script>\n</body>\n</html>\n")
    out = ROOT / "docs" / "index.html"
    out.parent.mkdir(exist_ok=True)
    out.write_text(html)
    print(f"{out.relative_to(ROOT)}: {len(html) / 1024:.0f} KB")


if __name__ == "__main__":
    main()
