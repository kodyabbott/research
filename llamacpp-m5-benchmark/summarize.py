"""Turn runs/*.json from llama-bench into a markdown table and summary.json."""
import json
import pathlib

here = pathlib.Path(__file__).parent
order = [l.split("\t")[0] for l in (here / "models.tsv").read_text().splitlines() if l and not l.startswith("#")]

rows = []
for name in order:
    f = here / "runs" / f"{name}.json"
    try:
        results = json.loads(f.read_text())
    except (FileNotFoundError, json.JSONDecodeError):
        rows.append({"name": name, "error": "no results"})
        continue
    row = {"name": name}
    for r in results:
        row.update(model_type=r["model_type"], size_gb=r["model_size"] / 1e9, params_b=r["model_n_params"] / 1e9)
        key = f"pp{r['n_prompt']}" if r["n_prompt"] else f"tg{r['n_gen']}"
        row[key] = (r["avg_ts"], r["stddev_ts"])
    rows.append(row)

(here / "summary.json").write_text(json.dumps(rows, indent=2))

print("| Model | llama.cpp type | Size GB | Params B | pp512 tok/s | pp4096 tok/s | tg128 tok/s |")
print("|---|---|---:|---:|---:|---:|---:|")
for r in rows:
    if "error" in r:
        print(f"| {r['name']} | {r['error']} | | | | | |")
        continue
    cell = lambda k: f"{r[k][0]:.1f} ± {r[k][1]:.1f}" if k in r else "--"
    print(f"| {r['name']} | {r['model_type']} | {r['size_gb']:.1f} | {r['params_b']:.1f} | {cell('pp512')} | {cell('pp4096')} | {cell('tg128')} |")
