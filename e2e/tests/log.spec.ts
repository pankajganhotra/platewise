import { expect, test } from "@playwright/test";
import { goTo, onboardNewUser, openApp, testUser } from "./support";

async function openLog(page: import("@playwright/test").Page) {
  await page.getByRole("button", { name: "Add food" }).click();
  await expect(page.getByRole("heading", { name: "Log" }).or(page.getByText("Take photo"))).toBeVisible();
}

test.describe("Log screen", () => {
  test("photo: consent, read the plate, review, and save to the chosen meal", async ({ page }) => {
    await openApp(page, testUser("photo"), { reader: "plate" });
    await onboardNewUser(page);
    await openLog(page);

    await page.getByRole("button", { name: "Take photo" }).click();
    await expect(page.getByText("Before your first photo")).toBeVisible();
    await page.getByRole("button", { name: "I agree" }).click();

    await expect(page.getByText("roti")).toBeVisible();
    await expect(page.getByText("dal tadka")).toBeVisible();
    await expect(page.getByText("Not sure, check this")).toBeVisible();

    await page.getByRole("button", { name: "Lunch" }).click();
    await page.getByRole("button", { name: "Save to Lunch" }).click();
    await expect(page.getByText("Added to Lunch")).toBeVisible();

    await goTo(page, "Today");
    await expect(page.getByText("Meals")).toBeVisible();
    await expect(page.getByText("roti")).toBeVisible();
  });

  test("photo: Not now on consent does not read the photo", async ({ page }) => {
    await openApp(page, testUser("consent"), { reader: "plate" });
    await onboardNewUser(page);
    await openLog(page);

    await page.getByRole("button", { name: "Take photo" }).click();
    await expect(page.getByText("Before your first photo")).toBeVisible();
    await page.getByRole("button", { name: "Not now" }).click();
    await expect(page.getByText("roti")).toHaveCount(0);
    await expect(page.getByRole("button", { name: "Take photo" })).toBeVisible();
  });

  test("photo: an unreadable plate shows the add-by-hand message", async ({ page }) => {
    await openApp(page, testUser("unread"), { reader: "unreadable" });
    await onboardNewUser(page);
    await openLog(page);

    await page.getByRole("button", { name: "Take photo" }).click();
    await page.getByRole("button", { name: "I agree" }).click();
    await expect(page.getByText("Couldn't read that plate, add it by hand.")).toBeVisible();
  });

  test("search: describing a meal reads it into the review", async ({ page }) => {
    await openApp(page, testUser("search"), { reader: "plate" });
    await onboardNewUser(page);
    await openLog(page);

    const field = page.getByRole("textbox", { name: /Search or describe/ });
    await field.fill("2 roti and dal");
    await expect(page.getByRole("button", { name: "Read description" })).toBeVisible();
    await field.press("Enter");
    await expect(page.getByText("roti")).toBeVisible();
    await expect(page.getByRole("button", { name: /Save to/ })).toBeVisible();
  });

  test("review: discard clears the plate without saving", async ({ page }) => {
    await openApp(page, testUser("discard"), { reader: "plate" });
    await onboardNewUser(page);
    await openLog(page);

    await page.getByRole("button", { name: "Take photo" }).click();
    await page.getByRole("button", { name: "I agree" }).click();
    await expect(page.getByText("roti")).toBeVisible();
    await page.getByRole("button", { name: "Discard" }).click();
    await expect(page.getByText("dal tadka")).toHaveCount(0);

    await goTo(page, "Today");
    await expect(page.getByText("Nothing logged yet today. Open Log to add a meal.")).toBeVisible();
  });

  test("bottom bar moves between Today, Progress and Settings", async ({ page }) => {
    await openApp(page, testUser("tabs"));
    await onboardNewUser(page);
    await goTo(page, "Progress");
    await expect(page.getByRole("heading", { name: "Progress" })).toBeVisible();
    await goTo(page, "Settings");
    await expect(page.getByRole("heading", { name: "Settings" })).toBeVisible();
    await goTo(page, "Today");
    await expect(page.getByText(/kilocalories/)).toBeVisible();
  });
});
