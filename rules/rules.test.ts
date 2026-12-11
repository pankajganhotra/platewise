import { readFileSync } from "node:fs";
import { afterAll, beforeAll, beforeEach, describe, it } from "vitest";
import { assertFails, assertSucceeds, initializeTestEnvironment, type RulesTestEnvironment } from "@firebase/rules-unit-testing";
import { doc, getDoc, setDoc, deleteDoc, serverTimestamp } from "firebase/firestore";

// Runs only against the Firestore emulator: firebase emulators:exec --only firestore "npm --prefix rules test"
const run = process.env.FIRESTORE_EMULATOR_HOST ? describe : describe.skip;
let env: RulesTestEnvironment;

run("firestore rules", () => {
  beforeAll(async () => {
    env = await initializeTestEnvironment({ projectId: "demo-platewise", firestore: { rules: readFileSync("../firestore.rules", "utf8") } });
  });
  afterAll(async () => env?.cleanup());
  beforeEach(async () => {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "users/owner"), { profile: { heightCm: 175 } });
      await setDoc(doc(db, "users/owner/entries/e1"), { date: "2026-12-01", totals: { kcal: 210 } });
      await setDoc(doc(db, "users/owner/weights/2026-12-01"), { grams: 80000 });
    });
  });

  it("owner reads and writes their own data", async () => {
    const db = env.authenticatedContext("owner").firestore();
    await assertSucceeds(getDoc(doc(db, "users/owner")));
    await assertSucceeds(getDoc(doc(db, "users/owner/entries/e1")));
    await assertSucceeds(setDoc(doc(db, "users/owner/entries/e2"), { date: "2026-12-02" }));
    await assertSucceeds(setDoc(doc(db, "users/owner/favourites/f1"), { items: [] }));
    await assertSucceeds(deleteDoc(doc(db, "users/owner/weights/2026-12-01")));
  });

  it("a stranger is denied", async () => {
    const db = env.authenticatedContext("stranger").firestore();
    await assertFails(getDoc(doc(db, "users/owner")));
    await assertFails(getDoc(doc(db, "users/owner/entries/e1")));
    await assertFails(setDoc(doc(db, "users/owner/entries/e3"), { date: "2026-12-02" }));
    await assertFails(setDoc(doc(db, "users/owner"), { aiCount: 0 }));
  });

  it("signed-out users and other paths are denied", async () => {
    const anon = env.unauthenticatedContext().firestore();
    await assertFails(getDoc(doc(anon, "users/owner")));
    const owner = env.authenticatedContext("owner").firestore();
    await assertFails(setDoc(doc(owner, "publicSnapshots/x"), { a: 1 }));
    await assertFails(getDoc(doc(owner, "users/owner/entries/e1/deeper/x")));
  });

  const visit = (over: Record<string, unknown> = {}) => ({
    host: "platewise.thevibecoder.co.in", path: "/", utm_source: "x", utm_campaign: "", ref: "", referrer: "",
    ts: serverTimestamp(), ...over,
  });
  it("visits: anyone may create a well-formed visit, nobody may read or change it", async () => {
    const db = env.unauthenticatedContext().firestore();
    await assertSucceeds(setDoc(doc(db, "visits/v1"), visit()));
    await assertFails(getDoc(doc(db, "visits/v1")));
    await assertFails(setDoc(doc(db, "visits/v1"), visit()));
    await assertFails(deleteDoc(doc(db, "visits/v1")));
  });
  it("visits: rejects extra fields, unknown hosts and forged timestamps", async () => {
    const db = env.unauthenticatedContext().firestore();
    await assertFails(setDoc(doc(db, "visits/v2"), visit({ visitor: "abc" })));
    await assertFails(setDoc(doc(db, "visits/v3"), visit({ host: "evil.example" })));
    await assertFails(setDoc(doc(db, "visits/v4"), visit({ ts: new Date("2020-01-01") })));
    await assertFails(setDoc(doc(db, "visits/v5"), visit({ path: "x".repeat(101) })));
  });
});
