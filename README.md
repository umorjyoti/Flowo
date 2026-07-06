# Flowo

A warm, tactile personal-finance app for iOS (SwiftUI + SwiftData). Log spending in
a tap, watch balances count up and down, keep budgets and streaks, stash money in
jars, and track loans/EMIs — with a home-screen widget and Face ID balance hiding.

**Features:** Onboarding · Home (hero balance, daily/monthly budgets) · Add Spend ·
Jars (savings goals) · Loans & credit cards · Goals · Insights (spending-over-time
charts) · Investments · Profile — plus a WidgetKit extension.

**Stack:** SwiftUI, SwiftData, WidgetKit, project generated with
[XcodeGen](https://github.com/yonaskolb/XcodeGen) (`project.yml`).

---

# Design & Implementation Brief

The pixel spec is [`docs/design/handoff.html`](docs/design/handoff.html) (open it in a
browser). It contains 8 flows (F1–F8) as full iPhone mockups with exact colors, sizes,
copy, and animation notes. **The handoff wins every disagreement.** This section is the
distilled contract for implementers (also kept at [`docs/DESIGN.md`](docs/DESIGN.md)).

## Non-negotiables (from the handoff footer)

- Entrances: 500–600ms springs (`.springy`), staggered **100ms per element** (`.riseIn(0.1 * n)`).
- Progress bars animate **on first appearance only** (`AnimatedBar` does this).
- Numbers count up/down over **600ms** whenever they change (`AmountText` / `.contentTransition(.numericText)`).
- Haptics: `Haptics.soft()` on save · `.medium()` on milestone · `.heavy()` on EMI celebration.
- All touch targets ≥ 44pt. Corner radii 20–32, continuous style.
- Currency: one global setting (`AppSettings.currencyCode`), formatted via `Money.*` everywhere.
- Streak counts **days logged**, not days under budget (`Ledger.streak`).
- Copy is lowercase, warm, never guilt-trippy ("no judgement, just a starting line").

## Taste rules (distilled from emilkowalski/skills, impeccable, taste-skill)

- Every tappable uses `.buttonStyle(.pressable)` (scale 0.97 press feedback).
- Entrances ease-out; exits **faster** than entrances. Never ease-in.
- Never scale in from 0 — `popIn` starts at 0.4 (design overshoot), lists rise from 14pt.
- High-frequency interactions (add-spend open/save) stay snappy; full delight is reserved
  for rare moments (EMI celebration, jar completion).
- Respect Reduce Motion: ambient loops (bobble/floaty/pulse) already no-op; keep it that way.
- Animate only transform + opacity; no layout-thrash animations in scrolling lists.

## Foundation API (already built — REUSE, do not reinvent)

| Need | Use |
|---|---|
| Colors | `Palette.*` (all light/dark adaptive; `Palette.category(colorKey)` for category sets) |
| Type | `.nunito(size, .weight)` — design uses 600/700/800/900 → `.semibold/.bold/.heavy/.black` |
| Springs | `.springy` `.springFast` `.popSpring`; modifiers `.riseIn(delay)` `.popIn(delay)` `.bobble()` `.pulseGlow()` `.floaty()` |
| Cards/chips | `SoftCard` `PillChip` `EmojiIcon` `AnimatedBar` `ProgressBars` `GradientCTA` `Blob` `KeypadView` `BlinkingCursor` `AmountText` |
| Toast | `ToastCenter.shared.show(emoji:message:accent:undo:)` (overlay already mounted at root) |
| Confetti | `ConfettiView()` (CAEmitter, bursts ~1.8s then trails off) |
| Money | `Money.format/signed/compact/symbol` |
| Derivations | `Ledger.stats(for:txns:)` `.currentBalance` `.spentToday` `.dailyAllowance` `.leftToday` `.streak` `.categoryTotals` `.roundUp` |
| Writes | `SpendService.logSpend/logIncome/delete/restore/topUpJar/withdrawJar/payEMI` — **never insert Txn/JarEntry/EmiPayment directly** |
| Settings | `@Environment(AppSettings.self)` (onboarded, currencyCode, openingBalance, roundUp*, themeOverride, userName…) |
| Models | `Txn` `SpendCategory` `Jar` `JarEntry` `Loan` `EmiPayment` — fetch with `@Query`, always filter `deletedAt == nil` |
| Haptics | `Haptics.soft/medium/heavy/selection` |

## Working agreement for flow agents

1. Only create/edit files inside **your** `Flowo/Features/<Flow>/` folder. Shared files
   (Support/, Models/, App/) are frozen — if something's missing, write a `private` local
   helper in your folder and note it in your final report.
2. After adding files: `xcodegen generate`, then
   `xcodebuild -project Flowo.xcodeproj -scheme Flowo -destination 'platform=iOS Simulator,id=51B5D6A0-5E25-466C-A5EE-D22692A6F551' -derivedDataPath build/<yourflow> build 2>&1 | grep -E "error:|BUILD"`
   and iterate until `BUILD SUCCEEDED`. (Per-agent derivedDataPath — other agents build in parallel.
   If the project file looks momentarily corrupt, re-run `xcodegen generate` and retry once.)
3. Match the handoff copy **verbatim** (lowercase microcopy, emoji included).
4. Empty states: every list screen needs a gentle empty state that re-prompts (F1 rationale).
5. Currency symbol comes from `Money.symbol()` — never hard-code ₹.

## Palette quick reference (already in code — for orientation only)

cream `#faf8f2` · ink `#3d3a34` · lavender `#9d8ce0` · mint `#5fae7d` · peach `#e88f5e`
tints: lavender `#e9e3f8` · mint `#dff0e4` · peach `#fdeadf` · pink `#fdeff4` · blue `#e9f3fb` · sand `#f0ecdc`
dark: bg `#17141f` · surface `#221d2e` · ink `#f2eefc` (hero gradient darkens, pastels keep hue)
