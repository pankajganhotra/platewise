import { expect, type Page } from "@playwright/test";

const PROJECT = "demo-platewise";
const AUTH = "http://localhost:9099";
const FIRESTORE = "http://localhost:8085";
const DOCS = `${FIRESTORE}/v1/projects/${PROJECT}/databases/(default)/documents`;
const OWNER = { Authorization: "Bearer owner" }; // Firestore emulator: bypasses rules for test setup and checks
const API_KEY = "fake-api-key";
const PASSWORD = "e2e-password";

export type Tab = "Today" | "Log" | "Progress" | "Settings";

/** A unique emulator account per test, so no test depends on another's data. */
export function testUser(label: string): string {
  return `${label}-${Date.now().toString(36)}${Math.floor(Math.random() * 1e6).toString(36)}`;
}

export function ymd(d: Date): string {
  const p = (n: number) => String(n).padStart(2, "0");
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

export async function openApp(page: Page, user: string, opts: { reader?: string; introSeen?: boolean } = {}) {
  if (opts.introSeen !== false) {
    await page.addInitScript(() => window.localStorage.setItem("flutter.tvc_onboarding_seen_v1", "true"));
  }
  await page.goto(`/?user=${encodeURIComponent(user)}&reader=${opts.reader ?? "plate"}`);
}

export async function uidFor(user: string): Promise<string> {
  const res = await fetch(`${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${API_KEY}`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ email: `${user}@e2e.test`, password: PASSWORD, returnSecureToken: true }),
  });
  const body = (await res.json()) as { localId?: string };
  if (!body.localId) throw new Error(`no emulator account for ${user}: ${res.status}`);
  return body.localId;
}

export async function getDoc(path: string): Promise<Record<string, unknown> | null> {
  const res = await fetch(`${DOCS}/${path}`, { headers: OWNER });
  if (res.status === 404) return null;
  return (await res.json()) as Record<string, unknown>;
}

export async function listDocs(path: string): Promise<Record<string, unknown>[]> {
  const res = await fetch(`${DOCS}/${path}`, { headers: OWNER });
  if (res.status === 404) return [];
  const body = (await res.json()) as { documents?: Record<string, unknown>[] };
  return body.documents ?? [];
}

/** Sets only the given fields on users/{uid}. Values use the Firestore REST encoding. */
export async function seedUser(uid: string, fields: Record<string, { stringValue: string } | { integerValue: string }>) {
  const mask = Object.keys(fields).map((k) => `updateMask.fieldPaths=${k}`).join("&");
  const res = await fetch(`${DOCS}/users/${uid}?${mask}`, {
    method: "PATCH",
    headers: { ...OWNER, "content-type": "application/json" },
    body: JSON.stringify({ fields }),
  });
  if (!res.ok) throw new Error(`seedUser failed: ${res.status} ${await res.text()}`);
}

/** Names of Flutter widgets are read from the semantics tree, so every step waits on visible text. */
export async function signIn(page: Page) {
  await page.getByRole("button", { name: "Continue with Google" }).click();
}

export async function goTo(page: Page, tab: Tab) {
  await page.getByRole("button", { name: tab, exact: true }).click();
}

/** Signs in as a new account and runs onboarding to the Today screen. */
export async function onboardNewUser(page: Page) {
  await signIn(page);
  await expect(page.getByRole("heading", { name: "Your goal" })).toBeVisible();
  await page.getByRole("button", { name: /Lose weight/ }).click();
  await page.getByRole("button", { name: "Continue" }).click();
  await page.getByRole("button", { name: "Female" }).click();
  await page.getByRole("textbox", { name: "Year of birth" }).fill("1995");
  await page.getByRole("button", { name: "Continue" }).click();
  await page.getByRole("textbox", { name: "Height, cm" }).fill("165");
  await page.getByRole("textbox", { name: "Current weight, kg" }).fill("70");
  await page.getByRole("textbox", { name: "Goal weight, kg" }).fill("65");
  await page.getByRole("button", { name: "Continue" }).click();
  await page.getByRole("button", { name: /Moderate/ }).click();
  await page.getByRole("button", { name: "Continue" }).click();
  await page.getByRole("button", { name: /0.5 kg a week/ }).click();
  await page.getByRole("button", { name: "Continue" }).click();
  await page.getByRole("button", { name: "Start tracking" }).click();
  await expect(page.getByRole("button", { name: "Today", exact: true })).toBeVisible();
}
