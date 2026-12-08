# 🟩 FLIGHT//OS — Torn Flight & Reminder Console (iOS)

A native SwiftUI iPhone app for **Torn City**, styled like a **Matrix terminal**:
pure black, phosphor green, monospaced everything. It reads your **full Torn
profile** (bars, networth, education, cooldowns, points), ranks every travel
destination by **profit per hour** with live market prices, draws **local
history graphs**, and runs an all-in-one **reminder system** — trips, restocks,
drug/medical/booster cooldowns, education, and custom reminders.

Everything — key, data, history — is stored **only on your phone** (iOS
Keychain + local files). No cloud, no accounts, no telemetry. Optional
**Face ID app lock** seals the console from prying eyes, and the screen blanks
in the app switcher.

## Screens

| Tab | What it does |
|---|---|
| **STATUS** | Terminal dashboard: live flight progress bar + landing countdown, energy/nerve/happy/life gauges, networth & points, next 4 alerts, top profit pick, hint of the hour |
| **PLANNER** | Profit-per-hour **bar chart** + every country ranked; tap a country for its item table, suggested load, price-history graphs, and trip scheduling with reminders |
| **ALERTS** | The reminder hub: trips, drug/medical/booster cooldown watchers, education watcher, restock watchers, and fully custom reminders (with daily/weekly repeat) |
| **PROFILE** | Your complete operator file: identity, activity, job/faction/spouse, finance, **networth history graph**, **networth breakdown chart**, education, cooldowns |
| **TIPS** | 18 field-tested Torn strategies (best lanes, museum set math, fee traps, Tourism Day, mugger defense…) |
| **CONFIG** | API key, travel class (airstrip/WLT/business), carry capacity, market fee, reminder lead time, app lock, data controls |

## What you need

| Requirement | Notes |
|---|---|
| iPhone on iOS 16+ | Swift Charts & the UI need 16 |
| GitHub account (free) | Builds the app on a macOS cloud runner |
| AltStore (or Sideloadly) | Signs & installs the `.ipa` with your Apple ID |
| Torn API key (**Full Access**) | The console reads your whole profile |
| A computer on your Wi-Fi | Only for AltStore's weekly auto-refresh |

No Mac. No paid Apple Developer account. All reminders are **local
notifications**, which sideload perfectly with a free Apple ID.

---

## Step 1 — Get your Torn API key

1. On torn.com go to **Preferences → API**
   (`https://www.torn.com/preferences.php#tab=api`).
2. Create a **Full Access** key (the console reads profile, travel, bars,
   networth, education, cooldowns and points).
3. Copy the 16-character key — you'll paste it into CONFIG later.

## Step 2 — Build the .ipa (cloud build, no Mac)

1. Create a new **public** repository on GitHub (public = free unlimited macOS
   build minutes; private repos burn 10× your quota).
2. Upload the **contents of this folder** to the repo root (drag-and-drop in
   the GitHub web UI works). You should see `project.yml`, `app/`, and
   `.github/workflows/build.yml` at the top level.
3. **Actions** tab → **Build IPA** → **Run workflow** (also runs on every push
   to `main`).
4. ~5 minutes later: open the run → **Artifacts** → download
   **TornFlightPlanner-ipa** → unzip → `TornFlightPlanner.ipa`.

The workflow produces an **unsigned** release `.ipa`; AltStore signs it.

## Step 3 — Sideload with AltStore

1. Install **AltServer** (Windows/Mac) from [altstore.io](https://altstore.io)
   and use it to install **AltStore** on your iPhone (same Wi-Fi).
2. Get the `.ipa` onto your phone (AirDrop / iCloud Drive / email).
3. Open it with AltStore (share sheet → AltStore). It signs with your Apple ID.
4. If iOS complains: **Settings → General → VPN & Device Management** → trust
   your Apple ID.

Free builds expire after **7 days** — AltStore re-signs automatically while
your phone and computer share Wi-Fi with AltServer running. (TrollStore or a
paid developer account remove the expiry.)

## Step 4 — Boot the console

1. **CONFIG** → paste API key → **SAVE & TEST KEY**.
2. Set your travel class, book ownership, carry capacity, market fee.
3. Enable **notifications** and **APP LOCK** (Face ID).
4. Let STATUS sync — the graphs start building immediately.

---

## The graphs (all local)

- **Profit/hour bar chart** — every destination compared at your settings.
- **Item price history** — logged locally on every refresh (up to 150 samples);
  tap any item in PLANNER to see its curve. Sell into strength.
- **Networth history + breakdown** — every sync logs your total networth; the
  breakdown chart shows where the money sits (wallet, bank, inventory, stocks…).

## Reminder system

| Reminder | Where to arm it |
|---|---|
| Trip: depart / land abroad / land home | PLANNER → country → PLAN TRIP |
| Restock ticks (15-min cycle, daily repeat) | PLANNER item toggles / ALERTS |
| Drug / medical / booster cooldown end | ALERTS → cooldown watchers |
| Education course completion | ALERTS → education watcher |
| Custom (title, note, time, daily/weekly) | ALERTS → + button |

Everything fires as **local notifications** — they work even fully offline —
and all of them also show live countdowns inside the ALERTS tab.

## Privacy & security

- API key: iPhone **Keychain** (`kSecAttrAccessibleAfterFirstUnlock`).
- All data (catalog, trips, reminders, price/networth history): **local files**
  on the phone, wiped with one button in CONFIG.
- Network: direct calls to `api.torn.com` only, `comment=FlightPlanner` on
  every request so you can audit your key log. Requests paced ~1.2 s apart,
  prices cached 30 min — well inside Torn's 100 calls/min limit.
- **Face ID is the standard way in** — the scan fires automatically on every
  launch and every return from the background (device-passcode fallback), and
  the app switcher shows only a black "DATA SEALED" cover.

## Numbers & mechanics (verified Nov 2026)

- Standard one-way times: Mexico 24 min → Cayman 33 → Canada 39 → Hawaii 2h07
  → UK 2h31 → Argentina 2h38 → Switzerland 2h46 → Japan 3h33 → China 3h49 →
  UAE 4h17 → South Africa 4h42 (±3% in-game variance).
- Speed: airstrip ×0.7 · WLT ×0.5 · Business Class ×0.3 · book ×0.75 (stacks).
- Profit = live market value × (1 − fee%) − abroad buy price.
- Restocks: quarter-hour ticks — 1,000 units in the city, ~2,500 abroad.
- Catalog ships with the full plushie & flower sets per country; every price is
  editable and any item can be added (market value looked up live by name).
  Xanax ships with no buy price — set the one you see in-game.

## Troubleshooting

| Problem | Fix |
|---|---|
| "Can't read X" (error 16) | Use a **Full Access** key. |
| "Key rejected" (1/2) | Re-copy the 16-char key. |
| "Too many requests" (5) | Wait a minute — shared rate limit. |
| No notifications | Enable in iOS Settings → FlightOS; also check the reminder toggles in ALERTS. |
| App won't open after 7 days | Re-sign via AltStore (same Wi-Fi) or reinstall the `.ipa`. |
| Graphs say "collecting data" | They populate on refresh — check back after a few syncs. |
| Workflow fails on GitHub | Open the Actions log — usually toolchain drift; paste the log to your assistant. |

---

*FLIGHT//OS 2.0 — unofficial fan tool for Torn. Not affiliated with Torn City.
Flight data from the Torn wiki (Nov 2026); restock mechanics per current game
behaviour. Tips are community wisdom — prices move, trust the live data.*
