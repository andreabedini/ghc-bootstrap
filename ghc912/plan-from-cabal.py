"""Turn cabal-install's dist-newstyle/cache/plan.json into a Hadrian
bootstrap plan (hadrian/bootstrap/plan-bootstrap-*.json), as GHC's
hadrian-bootstrap-gen does: the units hadrian:exe:hadrian depends on, in
dependency order, the boot compiler's own packages as "builtin" and the
rest as Hackage or local sources. cabal-install >= 3.10 writes each
package's revision and hashes into plan.json, so no Hackage index is read.

    python3 plan-from-cabal.py dist-newstyle/cache/plan.json > plan-bootstrap.json
"""
import json
import sys

plan = json.load(open(sys.argv[1]))
units = {u["id"]: u for u in plan["install-plan"]}


def deps(u):
    if "components" in u:
        comps = u["components"].values()
    else:
        comps = [u]
    out = []
    for c in comps:
        out += c.get("depends", []) + c.get("exe-depends", [])
    return out


def component(u):
    if "component-name" in u:
        name = u["component-name"]
    else:
        (name,) = u["components"].keys()
    return "lib:" + u["pkg-name"] if name == "lib" else name


(root,) = [u for u in units.values()
           if u["pkg-name"] == "hadrian" and component(u) == "exe:hadrian"]
order, seen = [], set()


def visit(uid):
    if uid in seen:
        return
    seen.add(uid)
    for d in deps(units[uid]):
        visit(d)
    order.append(units[uid])


visit(root["id"])

builtin, dependencies = [], []
for u in order:
    if u["type"] == "pre-existing":
        builtin.append({"package": u["pkg-name"], "version": u["pkg-version"]})
        continue
    hackage = u["pkg-src"]["type"] == "repo-tar"
    dependencies.append({
        "cabal_sha256": u.get("pkg-cabal-sha256") if hackage else None,
        "component": component(u),
        "flags": [("+" if v else "-") + k for k, v in sorted(u.get("flags", {}).items())],
        "package": u["pkg-name"],
        "revision": u.get("pkg-revision", 0) if hackage else None,
        "source": "hackage" if hackage else "local",
        "src_sha256": u.get("pkg-src-sha256") if hackage else None,
        "version": u["pkg-version"],
    })

json.dump({"builtin": builtin, "dependencies": dependencies}, sys.stdout,
          indent=2, sort_keys=True)
print()
