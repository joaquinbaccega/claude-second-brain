"""Rebuild Tareas/Tablero.md from the task notes.

Usage: tablero.py <vault dir>

Reads <vault>/Tareas/T-* *.md (frontmatter only) and <vault>/Tareas/Grupos.md
(a table `| priority | group | ... |`, priority being a number or `cerrado`).
Writes the grouped board that hooks/brain-context parses: one `## N. Group`
section per open group in priority order, then closed groups, tasks without a
group, and the last 15 finished tasks.
"""
import glob, os, re, sys, datetime

if len(sys.argv) != 2:
    sys.exit("usage: tablero.py <vault dir>")
vault = sys.argv[1]
tdir = os.path.join(vault, "Tareas")


def fm(path):
    s = open(path, encoding="utf-8-sig").read().replace("\r\n", "\n")
    m = re.match(r"---\n(.*?)\n---", s, re.S)
    d = {}
    for line in (m.group(1) if m else "").splitlines():
        if ":" in line:
            k, v = line.split(":", 1)
            d[k.strip()] = v.strip()
    return d


def lst(v):
    return [x.strip() for x in (v or "").strip("[]").split(",") if x.strip()]


tasks = {}
for p in glob.glob(os.path.join(tdir, "T-* *.md")):
    d = fm(p)
    d["title"] = os.path.basename(p)[:-3]
    tasks[d.get("id") or d["title"].split()[0]] = d

groups = []  # (priority, name)
gfile = os.path.join(tdir, "Grupos.md")
if os.path.exists(gfile):
    for line in open(gfile, encoding="utf-8-sig"):
        m = re.match(r"\|\s*([0-9]+|cerrado)\s*\|\s*([^|]+?)\s*\|", line)
        if m:
            groups.append((m.group(1), m.group(2)))
names = {g for _, g in groups}


def free(t):
    return t.get("estado") == "pendiente" and all(
        tasks.get(x, {}).get("estado") == "hecha" for x in lst(t.get("depende_de"))
    )


def label(t):
    e = t.get("estado")
    if e == "pendiente":
        return "libre" if free(t) else "bloqueada"
    return {"en-curso": "en curso"}.get(e, e)


ORDER = {"en curso": 0, "preparando": 1, "libre": 2, "esperando": 3, "lista": 4, "bloqueada": 5, "hecha": 6}
HEAD = "| Tarea | Estado | Camino | Tamaño | Depende de | Repos | Sesión | Actualizada |\n|---|---|---|---|---|---|---|---|"


def row(t):
    unprep = " (sin preparar)" if t.get("estado") == "pendiente" and t.get("preparada") != "true" else ""
    deps = ", ".join(lst(t.get("depende_de"))) or "—"
    repos = ", ".join(lst(t.get("repos"))) or "—"
    return (
        f"| [[{t['title']}]]{unprep} | {label(t)} | {t.get('camino','')} | {t.get('tamaño','')} "
        f"| {deps} | {repos} | {t.get('sesion') or '—'} | {t.get('actualizada') or '—'} |"
    )


def idn(t):
    return int(re.sub(r"\D", "", t.get("id", "0")) or 0)


out = ['---\nhub: "[[Inicio]]"\n---\n# Tablero de tareas\n',
       f"Generado por /tareas el {datetime.date.today().isoformat()}. No editar a mano. Prioridades y regla: [[Grupos]].\n"]
closed = []
for prio, g in sorted([x for x in groups if x[0] != "cerrado"], key=lambda x: int(x[0])):
    gt = [t for t in tasks.values() if t.get("grupo") == g]
    done = sum(t.get("estado") == "hecha" for t in gt)
    open_ = sorted([t for t in gt if t.get("estado") != "hecha"], key=lambda t: (ORDER.get(label(t), 9), idn(t)))
    out.append(f"## {prio}. {g}\n\nHechas: {done} de {len(gt)}.\n")
    if open_:
        out.append(HEAD + "\n" + "\n".join(row(t) for t in open_) + "\n")
for prio, g in groups:
    if prio == "cerrado":
        closed.append(f"- {g}: {sum(t.get('grupo') == g for t in tasks.values())} tareas.")
if closed:
    out.append("## Grupos cerrados\n\n" + "\n".join(closed) + "\n")
nog = sorted([t for t in tasks.values() if t.get("grupo") not in names and t.get("estado") != "hecha"], key=idn)
if nog:
    out.append("## Sin grupo\n\n" + HEAD + "\n" + "\n".join(row(t) for t in nog) + "\n")
done = sorted([t for t in tasks.values() if t.get("estado") == "hecha"],
              key=lambda t: (t.get("actualizada") or "", idn(t)), reverse=True)[:15]
out.append("## Hechas (últimas 15)\n\n" + HEAD + "\n" + "\n".join(row(t) for t in done) + "\n")
open(os.path.join(tdir, "Tablero.md"), "w", encoding="utf-8", newline="\n").write("\n".join(out))
