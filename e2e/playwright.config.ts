import { defineConfig } from "@playwright/test";

const port = 8090;

export default defineConfig({
  testDir: "tests",
  // One worker: every test shares one Auth and Firestore emulator on a small laptop.
  workers: 1,
  fullyParallel: false,
  timeout: 120_000,
  expect: { timeout: 15_000 },
  reporter: [["list"], ["html", { open: "never", outputFolder: "playwright-report" }]],
  use: {
    baseURL: `http://localhost:${port}`,
    channel: "chrome",
    viewport: { width: 390, height: 844 },
    screenshot: "only-on-failure",
    trace: "retain-on-failure",
  },
  webServer: {
    command: `python3 -m http.server ${port} --bind 127.0.0.1 --directory ../app/build/web`,
    url: `http://localhost:${port}`,
    reuseExistingServer: true,
  },
});
