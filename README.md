# PlateWise

Calorie and diet tracker that understands Indian food. Spec and plan: `pankajganhotra/apps-infra` → `docs/superpowers/specs/2026-11-28-platewise-design.md`, `docs/superpowers/plans/2026-11-28-platewise-phase1.md`.

```sh
cd app && flutter test
```

## Firestore rules

```sh
PATH=$HOME/sdk/jdk/bin:$PATH firebase emulators:exec --project demo-platewise --only firestore "npm --prefix rules test"
```
