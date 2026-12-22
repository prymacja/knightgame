"""Build a local, visual review of alternative charge illustrations."""
from collections import defaultdict
from html import escape
from pathlib import Path
import json
import re
import unicodedata

ROOT = Path(__file__).resolve().parents[1]
MANIFESTS = ("catalog", "charges-extra", "charges-coverage", "charges-ai",
             "charges-reference", "charges-medieval", "charges-boreyko", "charges-site")


def readable(text):
    for encoding in ("cp1250", "cp1252", "latin1"):
        try:
            candidate = text.encode(encoding).decode("utf-8")
            if candidate != text:
                return candidate
        except (UnicodeEncodeError, UnicodeDecodeError):
            pass
    return text


def main():
    rows = {r["id"]: r for name in MANIFESTS for r in
            json.loads((ROOT / "assets" / (name + ".json")).read_text(encoding="utf-8-sig"))
            if r.get("category") != "Top"}
    studio = (ROOT / "studio.js").read_text(encoding="utf-8-sig")
    aliases = dict(re.findall(r"'([^']+)':'([^']+)'",
                   studio.split("const ART_ALIASES = {", 1)[1].split("};", 1)[0]))
    excluded = set(re.findall(r"'([^']+)'",
                   studio.split("const OUT_OF_SCOPE_ART = new Set([", 1)[1].split("]);", 1)[0]))
    hidden = set(re.findall(r"'([^']+)'",
                 studio.split("const USER_HIDDEN_ART = new Set([", 1)[1].split("]);", 1)[0]))
    parent = {key: key for key in rows}

    def find(key):
        while parent[key] != key:
            key = parent[key]
        return key

    def join(a, b):
        if a in parent and b in parent:
            parent[find(a)] = find(b)

    for a, b in aliases.items():
        join(a, b)
    names = {}
    for key, row in rows.items():
        name = unicodedata.normalize("NFKC", readable(row["name"])).casefold()
        if name in names:
            join(key, names[name])
        names[name] = key
    for group in (
        ("crown-2", "crown-flory-7"),
        ("coverage-buckle-5", "coverage-buckle-2"),
        ("reference-wyvern", "reference-wyvern-erect"),
        ("extra-horse-salient-1", "reference-horse-passant"),
        ("sun-1", "reference-sun-in-his-splendor"),
    ):
        for key in group[1:]:
            join(group[0], key)
    # Preserve the reviewed groups even when no aliases remain after selection.
    choices = ROOT / "reviews" / "charge-choices.json"
    if choices.exists():
        for group in json.loads(choices.read_text(encoding="utf-8-sig"))["groups"]:
            for key in group["options"][1:]:
                join(group["options"][0], key)
    groups = defaultdict(list)
    for key in rows:
        if key not in excluded:
            groups[find(key)].append(key)
    groups = sorted((sorted(g) for g in groups.values() if len(g) > 1),
                    key=lambda g: readable(rows[g[0]]["name"]).casefold())
    sections = []
    for number, group in enumerate(groups, 1):
        cards = []
        for key in group:
            row = rows[key]
            checked = "" if key in aliases or key in hidden else " checked"
            source = row.get("page", "")
            license_note = row.get("license", "")
            if "BY-NC" in str(license_note) + str(row.get("attribution", "")):
                license_note = "Noncommercial"
            same = "Same source as another option" if row.get("source") and sum(
                rows[k].get("source") == row.get("source") for k in group) > 1 else ""
            cards.append(f"""<label class="card">
              <img src="../assets/art/{escape(key)}.png" alt="">
              <span><input type="checkbox" value="{escape(key)}"{checked}> Keep</span>
              <strong>{escape(readable(row["name"]))}</strong><code>{escape(key)}</code>
              <small>{escape(str(license_note or same))}</small>
              <a href="{escape(source, quote=True)}" target="_blank" rel="noreferrer">Source</a>
            </label>""")
        title = readable(rows[group[0]]["name"])
        sections.append(f'<section><h2>{number}. {escape(title)}</h2><div class="cards">'
                        + "".join(cards) + "</div></section>")
    page = """<!doctype html><meta charset="utf-8">
<title>Heraldry charge review</title>
<style>
body{background:#211e19;color:#eee1c6;font:16px system-ui;margin:2rem auto;max-width:1100px;padding:0 1rem}
h1,h2{font-family:Georgia,serif;color:#e3ba77}section{border-top:1px solid #62523d;padding:1rem 0}
.cards{display:flex;flex-wrap:wrap;gap:12px}.card{width:180px;background:#302a22;border:1px solid #66533b;
border-radius:8px;padding:10px;display:flex;flex-direction:column;gap:5px;overflow-wrap:anywhere}
.card img{width:100%;height:130px;object-fit:contain;background:#171613}.card:has(input:checked){border-color:#e3ba77}
small{color:#c3b39a}a{color:#e3ba77}button,.import{padding:10px;background:#e3ba77;color:#201b13;border:0;border-radius:4px;cursor:pointer}
header{position:sticky;top:0;background:#211e19;padding:8px 0;z-index:2}
</style>
<header><button id="save">Download choices</button> <label class="import">Import choices<input id="load" type="file" accept="application/json,.json" hidden></label> <span id="status" aria-live="polite"></span></header>
<h1>Charge illustration review</h1>
<p>Compare the drawings and check each version you want to keep. The current gallery
choices are preselected. You can leave an entire group unchecked. Changes are saved
in this browser when storage is available. Download the choices to apply them.</p>
""" + "".join(sections) + """
<script>
const storageKey='heraldry-charge-review-v2';
const reviewStatus=document.querySelector('#status');
const sections=Array.from(document.querySelectorAll('section'));
function readGroups(){
 return sections.map(section=>({
   options:Array.from(section.querySelectorAll('input')).map(x=>x.value),
   keep:Array.from(section.querySelectorAll('input:checked')).map(x=>x.value)
 }));
}
function saveLocal(){
 try {localStorage.setItem(storageKey,JSON.stringify({groups:readGroups()}));
   reviewStatus.textContent='Saved in this browser.';
 } catch {reviewStatus.textContent='Download to save your choices.';}
}
function restore(data){
 if(!data || !Array.isArray(data.groups)) throw Error('Invalid choices file.');
 const targets=new Map(sections.map(section=>{
   const inputs=Array.from(section.querySelectorAll('input'));
   return [inputs.map(x=>x.value).sort().join('|'),inputs];
 }));
 const changes=[];
 for(const group of data.groups){
   if(!Array.isArray(group.options)||!Array.isArray(group.keep)||
      !group.keep.every(id=>group.options.includes(id))) throw Error('Invalid choices file.');
   const inputs=targets.get([...group.options].sort().join('|'));
   if(!inputs) throw Error('This file does not match the review groups.');
   changes.push([inputs,new Set(group.keep)]);
 }
 for(const [inputs,keep] of changes) for(const input of inputs) input.checked=keep.has(input.value);
}
try {const saved=localStorage.getItem(storageKey); if(saved) restore(JSON.parse(saved));} catch {}
document.addEventListener('change',event=>{if(event.target.type==='checkbox') saveLocal();});
document.querySelector('#load').onchange=async event=>{
 try {const file=event.target.files[0]; if(!file) return;
   restore(JSON.parse(await file.text())); saveLocal();
 } catch(error){reviewStatus.textContent=error.message;} finally {event.target.value='';}
};
document.querySelector('#save').onclick=()=>{
 saveLocal();
 const blob=new Blob([JSON.stringify({groups:readGroups()},null,2)],{type:'application/json'});
 const url=URL.createObjectURL(blob), a=document.createElement('a');
 a.href=url;a.download='heraldry-duplicate-choices.json';a.click();
 setTimeout(()=>URL.revokeObjectURL(url),1000);
 reviewStatus.textContent='Choices downloaded.';
};
</script>"""
    out = ROOT / "reviews" / "charge-duplicates.html"
    out.parent.mkdir(exist_ok=True)
    out.write_text(page, encoding="utf-8")
    print("Wrote", out, "with", len(groups), "groups")


if __name__ == "__main__":
    main()
