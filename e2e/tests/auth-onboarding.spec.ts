import { expect, test } from "@playwright/test";
import { openApp, signIn, testUser } from "./support";

test.describe("intro, sign-in and onboarding", () => {
  test("first launch shows the three intro pages, then sign-in", async ({ page }) => {
    await openApp(page, testUser("intro"), { introSeen: false });
    await expect(page.getByRole("heading", { name: "Calorie tracking that knows Indian food" })).toBeVisible();
    await page.getByRole("button", { name: "Next" }).click();
    await page.getByRole("button", { name: "Next" }).click();
    await expect(page.getByRole("heading", { name: "Private by design" })).toBeVisible();
    await page.getByRole("button", { name: "Get started" }).click();
    await expect(page.getByRole("button", { name: "Continue with Google" })).toBeVisible();
    await expect(page.getByText("Snap your plate, know your calories.")).toBeVisible();
  });

  test("Skip on the intro goes straight to sign-in", async ({ page }) => {
    await openApp(page, testUser("skip"), { introSeen: false });
    await page.getByRole("button", { name: "Skip" }).click();
    await expect(page.getByRole("button", { name: "Continue with Google" })).toBeVisible();
  });

  test("a new account goes through onboarding to the Today screen", async ({ page }) => {
    await openApp(page, testUser("newuser"));
    await signIn(page);
    await expect(page.getByRole("heading", { name: "Your goal" })).toBeVisible();
    await page.getByRole("button", { name: /Lose weight/ }).click();
    await page.getByRole("button", { name: "Continue" }).click();

    await expect(page.getByRole("heading", { name: "About you" })).toBeVisible();
    await page.getByRole("button", { name: "Female" }).click();
    await page.getByRole("textbox", { name: "Year of birth" }).fill("1995");
    await page.getByRole("button", { name: "Continue" }).click();

    await expect(page.getByRole("heading", { name: "Your body" })).toBeVisible();
    await page.getByRole("textbox", { name: "Height, cm" }).fill("165");
    await page.getByRole("textbox", { name: "Current weight, kg" }).fill("70");
    await page.getByRole("textbox", { name: "Goal weight, kg" }).fill("65");
    await page.getByRole("button", { name: "Continue" }).click();

    await expect(page.getByRole("heading", { name: "Activity" })).toBeVisible();
    await page.getByRole("button", { name: /Moderate/ }).click();
    await page.getByRole("button", { name: "Continue" }).click();

    await expect(page.getByRole("heading", { name: "Pace" })).toBeVisible();
    await page.getByRole("button", { name: /0.5 kg a week/ }).click();
    await page.getByRole("button", { name: "Continue" }).click();

    await expect(page.getByRole("heading", { name: "Your plan" })).toBeVisible();
    await expect(page.getByText("Daily target")).toBeVisible();
    await page.getByRole("button", { name: "Start tracking" }).click();

    await expect(page.getByRole("button", { name: "Today", exact: true })).toBeVisible();
    await expect(page.getByText(/kilocalories/)).toBeVisible();
  });

  test("onboarding rejects an implausible birth year", async ({ page }) => {
    await openApp(page, testUser("badyear"));
    await signIn(page);
    await page.getByRole("button", { name: /Lose weight/ }).click();
    await page.getByRole("button", { name: "Continue" }).click();
    await page.getByRole("textbox", { name: "Year of birth" }).fill("1800");
    await page.getByRole("button", { name: "Continue" }).click();
    await expect(page.getByText("Enter the year you were born.")).toBeVisible();
    await expect(page.getByRole("heading", { name: "About you" })).toBeVisible();
  });
});
