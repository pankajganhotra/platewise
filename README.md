# PlateWise

Calorie and diet tracker that understands Indian food. Spec and plan: `pankajganhotra/tvc-core` → `docs/superpowers/specs/2026-11-28-platewise-design.md`, `docs/superpowers/plans/2026-11-28-platewise-phase1.md`.

```sh
cd app && flutter test
```

## Firestore rules

```sh
PATH=$HOME/sdk/jdk/bin:$PATH firebase emulators:exec --project demo-platewise --only firestore "npm --prefix rules test"
```

## Visitor counts (TVC-9)

All four hosts (settle-up, platewise, app.settle-up, app.platewise) load Vercel Web Analytics (cookieless) and write one
anonymous row per page load to the create-only `visits` collection in `tvc-platewise` (rules in `firestore.rules`):
host, path, `utm_source`, `utm_campaign`, `ref`, referrer host, server time. No visitor id, no cookies.
Unique visitors are only in the Vercel Web Analytics dashboard (owner login).

```sh
FIREBASE_TOKEN=... python3 scripts/visits.py --from 2026-12-11 --to 2026-12-18 [--host H] [--json]
```
