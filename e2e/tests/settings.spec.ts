import { expect, test } from "@playwright/test";
import { getDoc, goTo, listDocs, onboardNewUser, openApp, signIn, testUser, uidFor } from "./support";

test.describe("Settings", () => {
  test("lists edit profile, the estimates note, sign out and delete account", async ({ page }) => {
    await openApp(page, testUser("settings-list"));
    await onboardNewUser(page);
    await goTo(page, "Settings");

    await expect(page.getByRole("heading", { name: "Settings" })).toBeVisible();
    await expect(page.getByRole("button", { name: "Edit profile" })).toBeVisible();
    await expect(page.getByText("About estimates")).toBeVisible();
    await expect(page.getByText("PlateWise is not medical advice.")).toBeVisible();
    await expect(page.getByRole("button", { name: "Sign out" })).toBeVisible();
    await expect(page.getByRole("button", { name: "Delete account" })).toBeVisible();
  });

  test("sign out returns to the Google sign-in screen", async ({ page }) => {
    await openApp(page, testUser("signout"));
    await onboardNewUser(page);
    await goTo(page, "Settings");
    await page.getByRole("button", { name: "Sign out" }).click();
    await expect(page.getByRole("button", { name: "Continue with Google" })).toBeVisible();
  });

  test("signing back in after sign out restores the same profile", async ({ page }) => {
    await openApp(page, testUser("resignin"));
    await onboardNewUser(page);
    await goTo(page, "Settings");
    await page.getByRole("button", { name: "Sign out" }).click();
    await expect(page.getByRole("button", { name: "Continue with Google" })).toBeVisible();

    await signIn(page);
    await expect(page.getByRole("button", { name: "Today", exact: true })).toBeVisible();
    await expect(page.getByText(/kilocalories/)).toBeVisible();
  });

  test("edit profile opens the onboarding flow with the saved profile", async ({ page }) => {
    await openApp(page, testUser("editprofile"));
    await onboardNewUser(page);
    await goTo(page, "Settings");
    await page.getByRole("button", { name: "Edit profile" }).click();
    await expect(page.getByRole("heading", { name: "Your goal" })).toBeVisible();
  });

  test("delete account stays disabled until DELETE is typed, and Cancel keeps the account", async ({ page }) => {
    const user = testUser("cancel-delete");
    await openApp(page, user);
    await onboardNewUser(page);
    await goTo(page, "Settings");
    await page.getByRole("button", { name: "Delete account" }).click();

    await expect(page.getByText("Delete account?")).toBeVisible();
    await page.getByRole("textbox").fill("delete");
    await expect(page.getByRole("button", { name: "Delete", exact: true })).toBeDisabled();
    await page.getByRole("button", { name: "Cancel" }).click();

    await expect(page.getByRole("button", { name: "Sign out" })).toBeVisible();
    await goTo(page, "Today");
    await expect(page.getByText(/kilocalories/)).toBeVisible();
  });

  test("delete account removes the Firestore user data and returns to sign-in", async ({ page }) => {
    const user = testUser("delete-me");
    await openApp(page, user);
    await onboardNewUser(page);
    const uid = await uidFor(user);

    await goTo(page, "Settings");
    await page.getByRole("button", { name: "Delete account" }).click();
    await page.getByRole("textbox").fill("DELETE");
    await page.getByRole("button", { name: "Delete", exact: true }).click();

    await expect(page.getByRole("button", { name: "Continue with Google" })).toBeVisible();
    await expect.poll(() => getDoc(`users/${uid}`)).toBeNull();
    await expect.poll(async () => (await listDocs(`users/${uid}/entries`)).length).toBe(0);
    await expect.poll(async () => (await listDocs(`users/${uid}/weights`)).length).toBe(0);
    await expect.poll(async () => (await listDocs(`users/${uid}/favourites`)).length).toBe(0);
  });
});
