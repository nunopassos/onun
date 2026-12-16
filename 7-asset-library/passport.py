"""Write passports/<family>/<name>.md from a manifest row + the cleanup report.
   python3 passport.py MANIFEST NAME   |   python3 passport.py --index"""
import csv, json, sys, os, datetime, glob
os.chdir(os.path.dirname(os.path.abspath(__file__)))
if sys.argv[1] == "--index":
    rows = []
    for p in sorted(glob.glob("passports/*/*.md")):
        fam, name = p.split("/")[1], os.path.basename(p)[:-3]
        rep = json.load(open(f"out/{fam}/{name}.json")) if os.path.exists(f"out/{fam}/{name}.json") else {}
        rows.append(f"| [{name}]({fam}/{name}.md) | {fam} | {rep.get('tris_out','')} | {' x '.join(map(str, rep.get('size_m',[])))} | {rep.get('bones',0)} |")
    open("passports/INDEX.md", "w").write("# Asset library index\n\n| Asset | Family | Triangles | Size (m) | Bones |\n| --- | --- | --- | --- | --- |\n" + "\n".join(rows) + "\n")
    sys.exit()
man, name = sys.argv[1], sys.argv[2]
row = next(r for r in csv.DictReader(open(man)) if r["name"] == name)
fam = row["family"]
rep = json.load(open(f"out/{fam}/{name}.json"))
size = " x ".join(f"{v} m" for v in rep["size_m"])
md = f"""# {name}

| Field | Value |
| --- | --- |
| Family | {fam} |
| Subject | {row['subject']} |
| Purpose | Study library, Sprint 0 |
| Ladder rung | 2 (generated and cleaned) |
| Tripo model | {row['tripo_model_id']} |
| Credits | {row['credits']} |
| Triangles | {rep['tris_in']} raw, {rep['tris_out']} cleaned |
| Size (width x depth x height) | {size} |
| Parts | {rep['parts']} |
| Bones | {rep['bones']} |
| Animations | {', '.join(rep['animations']) or 'none'} |
| Files | `out/{fam}/{name}.glb`, `out/{fam}/{name}.fbx`, `blend/{fam}/{name}.blend` |
| Render | `renders/{fam}/{name}.png` |
| Made | {datetime.date.today().isoformat()} |

## Known flaws

- (to fill after review)

## Next rung

- Retopology, UVs and painted materials (rung 3 and 4) if this asset is promoted.

{('Notes: ' + row['notes']) if row.get('notes') else ''}
"""
open(f"passports/{fam}/{name}.md", "w").write(md)
print("PASSPORT", name)
