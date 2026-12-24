# PlateWise v2 look: "Steel thali" (TVC-206)

The owner's note (TVC-205): the app looks like "boxy squares, rectangles". This spec replaces the stacked bordered cards with one real object, a steel thali, plus type and space.
Mock: `design/tvc-206/mock.html?s=intro|today|log|progress&dark=1&ts=2` (`node render.mjs` gives every shot in `shots/`). Before shots come from `app/tool/shots_test.dart` (the real screens with real fonts).

![before/after](shots/before-after.png)

## 1. Brief
- **Subject:** a calorie and protein tracker for Indian home food (dal, roti, sabzi, thali).
- **Audience:** Indian adults who are losing or keeping weight and eat at home, mostly on mid-range Android phones.
- **Job:** in one glance, show how much is left today, and make logging a plate feel quick.
- **Direction:** "Steel thali". The hero is a steel plate seen from above, and its katoris are today's meals. Cool counter-top ground, deep methi green as the only accent, a warm soft serif for numbers. This is not cream with terracotta, not black with neon, and has no card grid.

## 2. References (what we take from each)
1. **Oura** (ring readiness screen): one data object as the hero, with the number inside it and everything else as plain type on the ground.
2. **Gentler Streak** (Apple Design Award 2024): one friendly object per screen, capsule controls and a lot of space between groups instead of boxes.
3. **Airbnb 2025 app** (tactile icons and objects): drawn objects with real material (steel, light, contact shadow) instead of flat icons in circles.

## 3. Assets and licences
| Asset | Source | Licence | Where |
|---|---|---|---|
| Thali art (`art/thali-light.png`, `art/thali-dark.png`, 1120 px, transparent) | Our own drawing in code (`thali()` in mock.html) | Owned by TVC, no credit | Repo + Drive `TVC-Backups/TVC-Assets/platewise-tvc-206/` (with LICENCE.txt) |
| Fraunces (display) | google/fonts | SIL OFL 1.1 (`fonts/OFL-Fraunces.txt`) | bundle in app |
| Inter (body) | already in tvc_core | SIL OFL 1.1 | already bundled |

No credits are shown anywhere in the app. There is no icon-in-a-circle art and no stock art.

## 4. Plan
### Colours (5 named roles per theme, plus the existing macro colours)
| Role | Light | Dark | Use |
|---|---|---|---|
| Ground | `#EEF0EE` counter | `#0E1210` tawa | scaffold `surface` |
| Raised | `#FFFFFF` | `#181D1A` | nav capsule, tags, text field (`surfaceContainerLow`) |
| Ink | `#15201A` | `#E8ECE9` | `onSurface` |
| Muted | `#55605A` | `#A3ADA7` | `onSurfaceVariant` (only on ground or raised, **never on the plate**) |
| Hairline | `#D5DAD6` | `#2A322E` | `outlineVariant`, dividers, idle bars |
| Methi (accent) | `#1D6B47` / on `#FFFFFF` | `#74D3A6` / on `#06281A` | `primary`/`onPrimary`: one per screen (rim arc, primary capsule, active nav pill) |
| Methi wash | `#DCEBE2` | `#15352A` | `primaryContainer`: the single insight panel |
| Steel 1/2/3 | `#F7F8F7 #C5CCC8 #9AA39E` | `#5B625E #343A37 #232826` | plate and katori gradients only |
Macros stay as they are (`pwMacroColors`), always shown with a label and grams.

AA contrast (checked): ink/ground 14.6 and 15.8; muted/ground 5.7 and 8.2; methi/ground 5.6 and 10.4; on-methi/methi 6.5 and 8.8; ink/wash 13.6 and 11.2; ink on the plate is at least 10.2 (light) and 5.2 (dark). Add these pairs to `test/contrast_test.dart`.

### Type
- **Display: Fraunces** (variable font; set `wght 560, opsz 96, SOFT 60, WONK 0` with `FontVariation`). Pass it as `displayFamily` to the tvc_core text theme. Use it for screen titles (34), meal names (22), the hero number (64; 72 on Progress) and fact figures (28). Numbers use tabular lining figures.
- **Body: Inter**, 16 minimum everywhere (labels, captions, nav, chart labels). Body 16/1.5, intro body 17.
- Never all caps and never below 16.

### Layout (390 dp, gutter 20)
- **Today:** small date kicker (16, muted), then "Good afternoon" (Fraunces 34). Then the **thali hero, 350 dp, with no card**: the rim arc shows eaten/target, and the centre shows "1,211" (64) over "kcal left of 2,161" (16, ink). Four katoris sit along the top arc in this order: breakfast, lunch, dinner, snacks. A logged meal's katori is filled with food (breakfast kheer, lunch dal, dinner sabzi, snacks chole tones). An empty katori is bare steel with a dashed ring. Below that come the macros as three text columns with 6 dp bars (no box). Then the meals as a **list on the ground, not cards**: Fraunces 22 meal name, kcal on the right, items in Inter 16 with protein muted under each, and a hairline between meals. The list ends with one dashed capsule "+ Add {next empty meal}" (52 dp). Swipe-to-delete and undo stay as they work now.
- **Capsule nav** (from the Pill capsule look): a floating raised capsule, 64 dp tall, 16 dp from the sides and 18 dp from the bottom, radius 999, soft shadow plus a 1 px hairline ring. The active tab is a filled methi pill (flex 1.5) with icon and label; the other tabs show muted icon and label. A ground fade 120 dp tall sits behind the nav so scrolled content passes under it cleanly. Tabs: Today, Log, Progress, You (Settings).
- **Log:** kicker "Lunch, now", title "What's on your plate?". The thali (320 dp) sits inside four methi scan corners (radius 14). After a photo is read, each dish appears as a raised capsule tag pinned near its food ("Dal tadka 180"). Below it: the primary capsule "Snap your plate" (56 dp, full width), then a raised capsule text field "or type …". The review step keeps the list style from Today (no cards); a low-confidence item gets a methi-wash row background, not a border.
- **Progress:** title, then a capsule segmented 2W/1M/3M. Kicker "Today", then the weight in Fraunces 72 with "kg" at 28, and the "Log weight" capsule on the same line (it wraps under at large text). One muted sentence follows: "Goal 76.0 kg, 0.3 to go. Down 2.9 kg this week." The **chart is full bleed with no card**: methi line 3 dp, a methi gradient fill at 22% to 0, a dashed goal line labelled "Goal 76 kg" (16), and an end dot. Then two facts (Average intake, Goal date) in Fraunces 28. Then **one** methi-wash panel (radius 28) for the scale-vs-log insight. It is the only card on the screen, because it is a separate thought.
- **Intro (3 pages, first open):** the thali art (560 dp) bleeds off the top right and fills about 60% of the screen. The copy sits in the lower part: Fraunces 36 title, then Inter 17 muted body at most 32ch wide. Page dots: active 28×8 methi, others 8×8 hairline. Buttons: a primary capsule "Next" and a ghost capsule "Skip"; page 3 shows "Continue with Google". Pages 2 and 3 slide the same plate about 40 dp to the left as you swipe (no slide when reduced motion is on), and page 2 adds the scan corners and two tags from Log. Use `thali-dark.png` in dark mode.
- **Stepper (profile set-up) and Settings** (no mock needed): use the same rules. A Fraunces 34 question, choice options as capsule chips (selected = methi fill), and one primary capsule pinned at the bottom. Settings is a grouped list on the ground with hairline dividers and no boxes.
- **First open: no permission screens.** PlateWise needs no runtime permission that Android prompts for (the camera goes through the system picker).

### The ONE bold element
The steel thali. On Today it carries the day's data: the rim is the calorie arc and the katoris are the meals. Nothing else on any screen gets a shadow, gradient or illustration, apart from the nav capsule's soft shadow.

## 5. Build notes (Flutter)
- `ThaliPainter` (CustomPainter) ports `thali()`: radial steel gradients, rim highlight, two inner rings, katoris with food fill and specks from a **seeded** RNG (stable goldens), and the rim arc (stroke 7, round cap, starting at the top). Intro and Log can use the PNGs. Today must use the painter, because the katoris and arc are live data.
- Hero semantics: "1,211 kcal left of 2,161. Breakfast and lunch logged." The katoris themselves are excluded from semantics.
- Motion: the rim arc grows over 900 ms with `Curves.easeOutCubic` when the screen opens or data changes. A newly filled katori scales from 0.9 to 1 over 250 ms. Skip all motion when `MediaQuery.disableAnimations` is set. That is the only motion moment.
- Delete the `_disc()` icon circles in `intro_pages.dart`. Replace the `PwCard`/bordered containers on Today, Log and Progress with padding and dividers.

## 6. Accessibility gates
- All text is at least 16 sp. AA contrast holds for every pair above, in light and dark.
- **200% text** (see `after-*-light-200.png`): the hero number moves below a 280 dp plate, macros and facts stack vertically, rows wrap, and inactive nav tabs drop their label and keep the icon with a tooltip and semantics label.
- Touch targets are at least 48 dp. Focus is visible (a methi 2 dp outline on capsules). Reduced motion is respected as described above.

## 7. Done means (for the Engineer PR)
Regenerate the goldens (light, dark, 200%) for intro, Today, Log, Progress and the stepper. Rerun `flutter test tool/shots_test.dart --update-goldens` with the file renamed to `after-…`, and put the real before/after shots side by side on the PR next to these mocks. `flutter analyze` and all tests stay green. Itemise any differences from the mocks.
