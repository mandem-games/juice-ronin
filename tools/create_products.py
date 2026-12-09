"""Create every developer product and game pass from IDS.txt on Roblox (Open Cloud), write the ids back, rebuild.

  1. Creator Hub -> Open Cloud -> API Keys -> Create API key:
       access: developer-product (read + write) and game-pass (read + write), experience = Juice Ronin.
  2. In your own terminal (the key never goes into chat or a file here):
       $env:ROBLOX_API_KEY = "<key>"
  3. python tools/create_products.py           -> dry run: prints what would be created
     python tools/create_products.py --go      -> creates, fills IDS.txt, runs tools/apply_ids.py

Items that already have an id in IDS.txt are skipped. Before creating, existing products/passes of the experience are
listed and matched by name, so a second run does not make duplicates. The subscription (club) has no Open Cloud
endpoint: create it by hand in Creator Hub -> Monetization -> Subscriptions and put its EXP-... id into IDS.txt.
Docs: create.roblox.com/docs/cloud/reference/features/developer-products, .../game-passes
"""
import json, os, re, subprocess, sys, time, urllib.error, urllib.request, uuid

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IDS = os.path.join(ROOT, "IDS.txt")
UNIVERSE = 10782156978  # Juice Ronin (placeId 108844899135984)
API = "https://apis.roblox.com"
PRODUCTS = f"{API}/developer-products/v2/universes/{UNIVERSE}/developer-products"
PASSES = f"{API}/game-passes/v1/universes/{UNIVERSE}/game-passes"


class ApiError(SystemExit):
    def __init__(self, code, msg):
        super().__init__(msg)
        self.code = code


def request(method, url, key, fields=None):
    headers = {"x-api-key": key}
    body = None
    if fields is not None:
        boundary = uuid.uuid4().hex
        parts = []
        for k, v in fields.items():
            parts.append(f'--{boundary}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n')
        body = ("".join(parts) + f"--{boundary}--\r\n").encode("utf-8")
        headers["Content-Type"] = f"multipart/form-data; boundary={boundary}"
    req = urllib.request.Request(url, data=body, method=method, headers=headers)
    for attempt in range(5):
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                txt = r.read().decode("utf-8")
                return json.loads(txt) if txt else {}
        except urllib.error.HTTPError as e:
            if e.code == 429 and attempt < 4:
                time.sleep(2 ** attempt)
                continue
            raise ApiError(e.code, f"{method} {url} -> HTTP {e.code}: {e.read().decode('utf-8', 'replace')[:400]}")


def list_all(url, key):
    """Existing items as {name: id}. The list wraps items in the first list-valued field."""
    out, token = {}, None
    while True:
        res = request("GET", f"{url}/creator?pageSize=100" + (f"&pageToken={token}" if token else ""), key)
        items = next((v for v in res.values() if isinstance(v, list)), [])
        for it in items:
            iid = it.get("productId") or it.get("gamePassId") or it.get("id")
            if it.get("name") and iid:
                out[it["name"]] = iid
        token = res.get("nextPageToken")
        if not token:
            return out


def parse():
    rows, section = [], None
    for n, line in enumerate(open(IDS, encoding="utf-8")):
        s = line.strip()
        if s.startswith("["):
            section = s.split("]")[0].strip("[")
        if not s or s.startswith("#") or "| id =" not in s:
            continue
        cols = [c.strip() for c in s.split("|")]
        key, name, desc, price = cols[0], cols[1], cols[2], cols[3]
        idv = s.split("| id =", 1)[1].strip()
        kind = "pass" if section == "GAME PASSES" else "sub" if section == "SUBSCRIPTION" else "product"
        robux = int(re.sub(r"\D", "", price)) if "R$" in price else None
        rows.append({"line": n, "key": key, "name": name, "desc": desc, "robux": robux, "id": idv, "kind": kind})
    return rows


def write_id(line_no, new_id):
    lines = open(IDS, encoding="utf-8").read().split("\n")
    lines[line_no] = re.sub(r"\| id =.*$", f"| id = {new_id}", lines[line_no])
    open(IDS, "w", encoding="utf-8", newline="\n").write("\n".join(lines))


def main():
    go = "--go" in sys.argv
    rows = [r for r in parse() if not r["id"]]
    todo = [r for r in rows if r["kind"] != "sub"]
    if any(r["kind"] == "sub" for r in rows):
        print("club (subscription): create by hand in Creator Hub -> Subscriptions, then put EXP-... into IDS.txt")
    print(f"{len(todo)} items without an id: {sum(r['kind'] == 'product' for r in todo)} products, "
          f"{sum(r['kind'] == 'pass' for r in todo)} passes")
    if not go:
        for r in todo:
            print(f"  {r['kind']:7} {r['robux']:>4} R$  {r['name']}")
        print("dry run. Add --go to create them.")
        return
    key = os.environ.get("ROBLOX_API_KEY")
    if not key:
        raise SystemExit('set the key first:  $env:ROBLOX_API_KEY = "<key>"')
    have = {}
    for kind, url in (("product", PRODUCTS), ("pass", PASSES)):
        try:
            have[kind] = list_all(url, key)
        except ApiError as e:
            if e.code != 403:
                raise
            # no read scope: ids already in IDS.txt still prevent duplicates, since each id is written right after creation
            print(f"warning: the key cannot list {kind}s (no read scope), skipping the duplicate check by name")
            have[kind] = {}
    print(f"already on Roblox: {len(have['product'])} products, {len(have['pass'])} passes")
    made = 0
    for r in todo:
        existing = have[r["kind"]].get(r["name"])
        if existing:
            new_id, how = existing, "found"
        else:
            fields = {"name": r["name"], "description": r["desc"], "price": r["robux"], "isForSale": "true"}
            res = request("POST", PRODUCTS if r["kind"] == "product" else PASSES, key, fields)
            new_id = res.get("productId") if r["kind"] == "product" else res.get("gamePassId")
            if not new_id:
                raise SystemExit(f"no id in the answer for {r['name']}: {res}")
            how = "created"
            made += 1
            time.sleep(0.4)  # products 3/s, passes 5/s
        write_id(r["line"], new_id)
        print(f"  {how:7} {r['kind']:7} {new_id:>12}  {r['name']}")
    print(f"created {made}, ids written to IDS.txt")
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "apply_ids.py")], check=True)


if __name__ == "__main__":
    main()
