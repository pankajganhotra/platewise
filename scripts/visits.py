#!/usr/bin/env python3
"""Print anonymous page-view counts (TVC-9) per host and day, with utm_source and referrer.

  FIREBASE_TOKEN=... python3 scripts/visits.py [--from 2026-12-11] [--to 2026-12-18] [--host H] [--json]

Reads the create-only `visits` collection in Firebase project tvc-platewise (UTC days).
There is no visitor id by design: unique visitors come from the Vercel Web Analytics dashboard.
Needs a FIREBASE_TOKEN (firebase login:ci) in the environment. Stdlib only; never prints the token.
"""
import argparse, collections, datetime as dt, json, os, sys, urllib.parse, urllib.request

PROJECT = "tvc-platewise"
# Public OAuth client of firebase-tools (the one `firebase login:ci` tokens belong to).
CLIENT_ID = "563584335869-fgrhgmd47bqnekij5i8b5pr03ho849e6.apps.googleusercontent.com"
CLIENT_SECRET = "j9iVZfS8kkCEFUPaAeJV0sAi"


def access_token():
    tok = os.environ.get("FIREBASE_TOKEN")
    if not tok:
        sys.exit("FIREBASE_TOKEN is not set")
    data = urllib.parse.urlencode({"grant_type": "refresh_token", "refresh_token": tok,
                                   "client_id": CLIENT_ID, "client_secret": CLIENT_SECRET}).encode()
    with urllib.request.urlopen(urllib.request.Request("https://oauth2.googleapis.com/token", data)) as r:
        return json.load(r)["access_token"]


def fetch(start, end, host):
    filters = [
        {"fieldFilter": {"field": {"fieldPath": "ts"}, "op": "GREATER_THAN_OR_EQUAL", "value": {"timestampValue": start.isoformat().replace("+00:00", "Z")}}},
        {"fieldFilter": {"field": {"fieldPath": "ts"}, "op": "LESS_THAN", "value": {"timestampValue": end.isoformat().replace("+00:00", "Z")}}},
    ]
    q = {"from": [{"collectionId": "visits"}], "where": {"compositeFilter": {"op": "AND", "filters": filters}}, "orderBy": [{"field": {"fieldPath": "ts"}}]}
    url = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents:runQuery"
    out, tok = [], access_token()
    last = None
    while True:  # page by ts cursor, 5000 per request
        body = {"structuredQuery": dict(q, limit=5000)}
        if last:
            body["structuredQuery"]["startAt"] = {"values": [{"timestampValue": last}], "before": False}
        req = urllib.request.Request(url, json.dumps(body).encode(), {"Authorization": "Bearer " + tok, "Content-Type": "application/json"})
        with urllib.request.urlopen(req) as r:
            rows = [x["document"] for x in json.load(r) if "document" in x]
        for d in rows:
            f = d["fields"]
            out.append({k: f[k].get("stringValue", "") for k in ("host", "path", "utm_source", "utm_campaign", "ref", "referrer")} | {"ts": f["ts"]["timestampValue"]})
        if len(rows) < 5000:  # host is filtered here: a server-side host filter would need a composite index
            return [o for o in out if not host or o["host"] == host]
        last = rows[-1]["fields"]["ts"]["timestampValue"]


def main():
    today = dt.datetime.now(dt.timezone.utc).date()
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--from", dest="start", default=today.isoformat())
    ap.add_argument("--to", dest="end", default=today.isoformat(), help="inclusive")
    ap.add_argument("--host")
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args()
    s = dt.datetime.fromisoformat(a.start).replace(tzinfo=dt.timezone.utc)
    e = dt.datetime.fromisoformat(a.end).replace(tzinfo=dt.timezone.utc) + dt.timedelta(days=1)
    rows = fetch(s, e, a.host)
    perday = collections.Counter((r["ts"][:10], r["host"]) for r in rows)
    src = collections.Counter((r["ts"][:10], r["host"], r["utm_source"] or "-", r["referrer"] or "-") for r in rows)
    if a.json:
        print(json.dumps({"page_views": [{"day": d, "host": h, "views": n} for (d, h), n in sorted(perday.items())],
                          "sources": [{"day": d, "host": h, "utm_source": u, "referrer": rf, "views": n} for (d, h, u, rf), n in sorted(src.items())]}, indent=2))
        return
    print(f"Page views {a.start}..{a.end} (UTC), total {len(rows)}")
    print(f"{'day':<11}{'host':<38}{'views':>6}")
    for (d, h), n in sorted(perday.items()):
        print(f"{d:<11}{h:<38}{n:>6}")
    print(f"\n{'day':<11}{'host':<38}{'utm_source':<18}{'referrer':<24}{'views':>6}")
    for (d, h, u, rf), n in sorted(src.items()):
        print(f"{d:<11}{h:<38}{u:<18}{rf:<24}{n:>6}")


if __name__ == "__main__":
    main()
