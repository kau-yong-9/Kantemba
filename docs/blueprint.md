# Kantemba — Product Blueprint (v1)

## 1. Vision

Kantemba is a shop-management app for Zambian SMEs — a cash book, point-of-sale, and inventory tracker in one, built for traders who currently run their business on paper, memory, or nothing at all.

It replaces the mental load of pricing, change-calculation, and stock tracking, without requiring accounting knowledge, a data connection, or any extra hardware.

## 2. Target user

A shop owner or small trader in Zambia — retail, wholesale-adjacent, or informal trade — who:
- Handles cash and mobile money transactions daily
- Extends informal credit to regular customers
- Has a smartphone but unreliable or costly data
- Has no formal bookkeeping training

## 3. Core principles (non-negotiable for v1)

- **Offline-first.** The app must be fully usable with zero connectivity. No feature should require live internet to function. *(One deliberate exception, opt-in only: on an unrecognized barcode, if a connection happens to be available, Kantemba may silently try an online product-lookup to pre-fill the item name in the "New item" sheet. It never blocks or waits on this — with no connection, the sheet just opens blank as normal. Price and quantity are always entered manually regardless, since those are shop-specific.)*
- **No extra hardware.** Barcode scanning uses the phone's own camera. This is a deliberate moat — competitors assuming a paid barcode scanner unit exclude the majority of the target market.
- **ZMW only, English only.** No multi-currency, no localization, for v1.
- **Single shop per account.** No multi-location support in v1 — deliberately deferred to avoid overbuilding the data model before the core flows are proven.
- **Mobile money is a label, not a processor.** Kantemba never moves money. It only tags a transaction's payment method (Cash / Airtel Money / MTN MoMo) for record-keeping.
- **Built entirely from mobile, no PC.** The founder has no laptop. Every phase of this build — sandbox, coding, and deployment — must work from a phone. This shapes tooling choices in section 8.

## 4. Feature scope (v1)

### In scope
| Feature | Notes |
|---|---|
| Cash Book | Chronological ledger of every sale, purchase, and expense — dedicated Date, Details, Dr, Cr, and running Balance columns, filterable by time period and transaction type |
| New Sale | Camera barcode scan or manual item search → cart → change calculator → payment method tag. Unrecognized barcode → inline new-item creation. **Frequents** shortcut below Confirm for repeat non-barcoded items |
| Inventory | Barcoded and non-barcoded items, stock levels, cost/sell price, low-stock flagging. New items can also be created inline from New Sale or Outgoings when a scanned barcode isn't recognized |
| Outgoings | Tabbed screen — **Purchases** (scan/search → bulk-quantity entry → cost price → logs stock in; unrecognized barcode → inline new-item creation) and **Expenses** (category, amount, note). **Frequents** shortcut below Confirm on the Purchases tab |
| Creditors | Running-tab customer credit accounts. Credit sales log against a creditor (items, stock reduction, revenue recognized immediately) without touching the Cash Book. Payments and write-offs settle the balance; payments hit the Cash Book, write-offs hit Profit as a bad-debt expense |
| Charts & Reports | Weekly / monthly / annual views: revenue, product performance, profit |
| Dashboard | At-a-glance snapshot: today's sales, outstanding credit, low stock, recent transactions |
| Notifications | Low-stock alerts (extensible later) |
| Profile & Settings | Business info, data export/backup |

### Explicitly out of scope for v1 (revisit later)
- Multi-user staff accounts / permission levels
- Multi-shop support under one account
- Actual mobile money payment processing
- Local language support (Bemba, Nyanja, etc.)
- Cloud sync / multi-device access

## 5. Information architecture

**Top bar** (persistent): Profile · Creditors · Notifications
**Bottom nav** (persistent, 4 items): Charts · Cash Book · Inventory · Outgoings (Purchases + Expenses, tabbed)
**Floating action**: New Sale (always one tap away, sits above the bottom nav)

```
Dashboard (home)
├── Snapshot cards (scrollable): Today's Sales | Outstanding Credit | Low Stock
├── Recent Transactions (list) → See more → Cash Book
│
├── New Sale (floating button)
│   └── Opens directly into camera view (barcode targeting frame + scan line) → item auto-adds
│       to cart on scan with a toast + Undo (no per-scan confirm step, to keep continuous
│       scanning fast) → "Search instead" link toggles to a manual item list for non-barcoded
│       items or misreads → cart shown below with qty (+/-/manual) → payment method chip
│       (Cash / Airtel Money / MTN MoMo) → Cash shows amount-received + change; mobile money
│       hides both and shows a "paid in full, no change" note instead → confirm.
│       Unrecognized barcode → inline "New item" sheet (name, sell price, qty) instead of
│       an error → saves to Inventory and adds to cart in one step. Below Confirm: a
│       Frequents shortcut (top 10 by usage, qty stepper + Log per row) for fast repeat
│       entry of non-barcoded items.
│
├── Bottom nav
│   ├── Charts (weekly/monthly/annual, revenue, product performance, profit)
│   ├── Cash Book (full chronological ledger — Date/Details/Dr/Cr/Balance columns,
│   │   single filter button for time period + transaction type, filterable)
│   ├── Inventory (list, add/edit item, barcode or manual, low-stock flags)
│   └── Outgoings
│       ├── Purchases (scan/search → bulk-quantity entry → cost price → logs stock + cost.
│       │   Unrecognized barcode → inline "New item" sheet (name, cost, sell price, qty).
│       │   Below Confirm: Frequents shortcut, same pattern as New Sale, cost pre-filled
│       │   from last price paid and editable)
│       └── Expenses (category, amount, note, date)
│
├── Top bar
│   ├── Creditors
│   │   ├── List (zebra rows, name + phone, balance red if owing / green if settled,
│   │   │   filter: All / Owing / Paid / Written off)
│   │   ├── Search-or-create customer → scan/search item(s) → qty → Confirm logs a
│   │   │   credit Sale against that creditor's running tab (stock reduces, revenue
│   │   │   books immediately, appears in Recent Transactions — never in Cash Book)
│   │   └── Creditor detail (tap a row): contact info + balance up top, then a
│   │       chronological mini-statement of credit sales / payments / write-offs.
│   │       Two actions: Log Payment, Write Off — each a bottom sheet with
│   │       "Full remaining balance" or "Custom amount" → Confirm
│   ├── Notifications (low stock alerts)
│   └── Profile (business info → Settings → data export/backup)
```

## 6. Data model (draft)

**Item**
`id, name, barcode (nullable), cost_price, sell_price, stock_qty, low_stock_threshold, usage_count, created_at`

*`usage_count` increments each time the item is added to a sale or purchase (via scan, search, or Frequents) — it's what ranks the Frequents shortcut, and needs no manual input from the owner.*

**Sale**
`id, timestamp, total_amount, amount_received, change_given, payment_method [cash|airtel_money|mtn_momo|credit], creditor_id (nullable)`

*A credit sale is a normal `Sale` (payment_method: `credit`, `creditor_id` set) — it reuses the same `SaleLineItem` rows, so stock reduces and revenue books to Charts exactly like a cash sale, and it surfaces in Recent Transactions the same way. The only thing that changes is the Cash Book, which excludes any `Sale` with `payment_method: credit` since no cash or cash-equivalent moved.*

**SaleLineItem**
`id, sale_id, item_id, quantity, unit_price_at_sale`

**Purchase**
`id, timestamp, total_amount, supplier (nullable), payment_method [cash|mobile_money]`

**PurchaseLineItem**
`id, purchase_id, item_id, quantity, unit_cost_at_purchase`

**Expense**
`id, timestamp, category [transport|zesco|rent|wages|food|airtime|other], amount, note, payment_method [cash|mobile_money]`

*`payment_method` on Purchase and Expense arrived with database version 2 (`onUpgrade` adds the column with default `'cash'`, so existing installs keep every row; the old app only ever paid from the drawer). In the app it reads as "Shop cash" / "Mobile money". Category is stored as text, so new categories need no schema change; `airtime` is kept for older entries but no longer offered.*

**Creditor**
`id, name, phone (nullable), amount_owed, status [open|partial|paid|written_off], created_at`

*A running tab: `amount_owed` accumulates across every credit `Sale` linked to this creditor, and decreases with each `CreditorPayment` or `CreditorWriteOff` against it. `status` is `written_off` only when `amount_owed` reaches zero specifically because a write-off (full or the last partial write-off) closed out the remaining balance — if any balance remains after a partial write-off, the creditor stays `open`/`partial` and the card remains active, not archived.*

**CreditorPayment**
`id, creditor_id, amount, timestamp`

*Reduces `amount_owed`. Recorded as a Cash Book receipt (cash in) — its own type bucket, separate from Sales, so debt collection never gets counted as new revenue.*

**CreditorWriteOff**
`id, creditor_id, amount, timestamp, note (optional)`

*Reduces `amount_owed` like a payment, but no cash moved — excluded from the Cash Book, same rule as a credit sale. Recognized as a bad-debt expense in Charts' Profit calculation (Profit = Revenue − Cost of goods − Expenses − Write-offs), since the revenue was already booked at the time of the credit sale and is now being accepted as uncollectible. Can be partial or full, same "custom amount" mechanism as a payment.*

**Business** (single record for v1)
`id, business_name, owner_name`

*Note: the Cash Book's per-row Date/Time and running Balance columns are computed from each record's existing `timestamp` field — no schema changes were needed to support the redesign.*

## 7. Design system

> **Redesign in progress (Dec 2026).** The app is moving to a light "Market green and gold" look with big, plain-language task tiles for traders who are not tech-savvy. Built step by step: 1) theme, font, icons ✅ · 2) Home + Sell ✅ · 3) Buy stock + Expenses ✅ · 4) Who owes me ✅ · 5) Money in and out ✅ · 6) My stock ✅ · 7) First-time setup + Settings ✅ · 8) How's business. The interaction patterns further below describe the *old* screens and are replaced as each step lands.

**Color tokens** (`lib/theme.dart` → `KColors`)
| Token | Hex | Use |
|---|---|---|
| `header` | `#0E5A3A` | Header band and app bars |
| `headerText` / `headerMuted` | `#F4FBF6` / `#A9D8BE` | Text on the header (main / secondary) |
| `gold` / `onGold` | `#F2B705` / `#2B2100` | The one primary button on a screen, and its text |
| `background` | `#F5F8F2` | App background |
| `tile` | `#E3EFDF` | Big task tiles |
| `surface` | `#FFFFFF` | Lists, sheets, input fields |
| `hairline` | `#D6E4D2` | Dividers only (decorative — too faint for field edges) |
| `ink` | `#13261C` | Main text |
| `muted` | `#5C7366` | Secondary text and input borders — on background/white only, never on tiles (4.3:1) |
| `icon` | `#0E7A4C` | Icons, links, focus ring |
| `moneyIn` | `#2F7D3A` | Money in — always green |
| `moneyOut` | `#C0392B` | Money out — always red |

The old dark-theme names (`bg`, `card`, `green`, `greenBright`, `red`, `blue`, `textPrimary`, `textSecondary`, `rowAlt`) are kept as aliases onto the new palette so not-yet-replaced screens stay readable; new code must not use them.

**Contrast** (WCAG 2.1 AA): every text pair passes 4.5:1 except muted on tile (4.31) and money-in on tile (4.30). Rule: no muted text on tiles, and amounts use `KText.money` (20sp extra-bold = "large text", needs 3:1). Primary buttons are gold with dark text (8.75:1).

**Type**: Bricolage Grotesque, bundled as TTFs in `assets/fonts/` (Regular 400 → ExtraBold 800; OFL licence alongside) — no `google_fonts` package, the app must work offline. Body 16sp, button labels 18sp extra-bold, screen questions 24sp (`KText.title`), big figures 40sp (`KText.hero`). Tabular figures app-wide so amounts line up. Do not clamp the system font scale.

**Icons**: Phosphor duotone via the `phosphoricons_flutter` package (the original `phosphor_flutter` 2.1.0 no longer compiles since Flutter made `IconData` a final class), always drawn through `KIcon` in `lib/widgets/kit.dart` using only the `const` `PhosphorIconsDuotone.*` constants (keeps release icon tree-shaking working). Tiny symbols with no shape to fill (plus, minus, caret arrows) use `PhosphorIconsBold.*` instead — their duotone fill draws an odd square. Default size 26, colour `icon` green, 25% duotone fill. Icon-only buttons always carry a tooltip so TalkBack can name them. Material icons are being removed screen by screen.

**Buttons and targets**: primary buttons 56dp tall, 16dp radius; text buttons at least 48dp; tap targets padded. One gold button per screen.

**Screen readers**: a tile or row that speaks one combined label uses `Semantics(excludeSemantics: true)` — that also drops the InkWell's tap action, so the same `Semantics` must carry `onTap` (and `enabled`), or TalkBack reads the button but can't press it (found and fixed in step 3 for `KTile`, Sell item tiles, cash note buttons, the low-stock banner and Buy stock rows). Input boxes whose question is a separate text above them get their own `Semantics(label: …)`; totals that change as you type are a `liveRegion`. A card made of a small line plus a big figure ("2 people owe you" / "K205") gets one spoken sentence, or the parts run together.

**Money format**: `fmtZMW` shows whole amounts as `K1,250` and amounts with ngwee as `K2.50` (it used to round everything to whole kwacha, which showed a K2.50 egg as K3).

**Shared building blocks** (`lib/widgets/kit.dart`): `KIcon`, `KTile` (big labelled tile; gold when it is the screen's main action; with `selected` it is a pick-one choice — gold, check mark, announced as selected), `KCountBadge`, `KPrimaryButton` (full-width gold, 60dp), `KBottomBar` (pins the main button above the system bar), `KCard` (white row with a hairline border, for lists), `KSectionLabel` (small heading inside a screen), `kConfirm` (plain-words confirm dialog with named buttons, red for destructive).

**Interaction pattern (Home)** — replaces the Dashboard, the bottom tabs, the New Sale button and the notification bell:
- Green header: shop name, a Settings gear, and **"Sold today"** as a big figure (credit sales included). Light status-bar icons on the green.
- A **"N items running low"** banner (white, gold border) appears only when something is at or below its low-stock level; tapping it opens My stock.
- Task tiles: **Sell** is the largest and the only gold one ("Someone is buying"), then **Buy stock**, **Expenses**, **Who owes me** (shows "K… owed" when anyone owes), **My stock**. Below them two plain rows: **Money in and out** and **How's business**.
- Pull down to refresh; Home also refreshes whenever you come back to it.
- Until its own step lands, How's business opens the old screen inside a plain app bar.

**Interaction pattern (Sell)** — one screen, four steps, replaces New Sale and the separate New Credit Sale screen (removed in step 4 — Pay later is now the only way to give credit):
1. **"What are they buying?"** — big tiles of the usual items (most-sold first by `usage_count`, then the rest by name, up to 12). Each tap adds one; a count badge and green outline show what is in the basket, and a minus button takes one off. "Find another item" searches by name or barcode; the barcode icon opens the scanner; an unknown barcode or a name that finds nothing offers **Add a new item** (same new-item sheet as before), which also adds it to the basket. The basket line ("3 things in the basket · See all") and the gold **Next · K75** button are pinned at the bottom so the tiles never move while someone taps quickly. See all opens a sheet with + / − per line.
2. **"How did they pay?"** — Cash · Airtel Money · MTN MoMo · Pay later. Mobile money saves straight away (paid in full, no change). Pay later opens **"Who will pay later?"**: search people who already owe you (biggest balance first) or **Add someone new** (name, phone optional); choosing a person saves a credit sale on their tab. A tab that was paid off or forgiven reopens when they take new credit.
3. **"They gave you"** (cash only) — **Exact amount**, then the four smallest likely notes above the total (the total rounded up to the next K5, K10, K20, K50, K100…, e.g. K75 → K80, K100, K200, K500), then **Other amount** (must be at least the total).
4. **"Sale saved"** — a huge **"Give change K25"** (or "No change to give", "Paid with Airtel Money", or "Bwalya now owes you K155"), the items sold, then **Next customer** (gold), **Back to home**, and a red **Undo this sale**.
- **Undo** asks first ("Undo this sale?" · "Give them back their K75." · **Undo sale** / **Keep the sale**), then puts the stock back, takes back the usage count, takes the amount off the customer's tab for a pay-later sale, and deletes the sale (`DatabaseHelper.deleteSale`).
- Back (app bar or Android back) steps back one step; leaving with something in the basket asks "Stop this sale?" first. Nothing is saved until a payment is chosen.
- Selling more than the recorded stock is allowed (stock can go below zero) — shops often sell before recording a delivery.

**Interaction pattern (Money in and out)** — the cash book, kept in the usual five columns (the owner chose this over a simplified day-by-day view, step 5):
- **Header** (green): one gold filter button ("This week · Everything") and three figures — **Cash in**, **Cash out**, **Balance** (the closing balance). With one kind of money chosen, only its own figure shows.
- **Filter** sheet, "What do you want to see?": **When** — Today · This week (last 7 days) · This month (from the 1st) · This year · All time; **Show** — Everything · Sales · People paying back · Stock bought · Expenses. Big plain buttons, then **Show**.
- **Table**: Date · Details · In · Out · Balance, oldest first (newest at the bottom, where it opens), striped rows, money in green, money out red, a dash in the empty column. Amounts have no "K" in the cells; the headings say kwacha. Upright, the date is "19 Dec" with the time under it; turned sideways the same table uses full words ("Sat 19 Dec, 07:40", "Cash in (K)") and keeps clear of the camera cut-out.
- **Details** in plain words: "Cash sale · Bread ×3", "Airtel Money sale · 5 things", "Stock · Rice 2kg ×10 · mobile money", "ZESCO · units for fridge", "Mutale Banda paid you".
- **Opening balance** row on top: everything before the period (sales and customer payments in, minus stock and expenses), so a week no longer starts from K0. **Totals** row at the bottom: total in, total out, closing balance. With one kind chosen there is no opening row and the last column is a plain running total ("Total").
- What counts is unchanged: pay-later sales are left out until the person pays; customer payments are money in but not sales; forgiven debts never appear. Mobile money is included, like before — the book is all the shop's money, not just the drawer.
- No undo here: each line is undone where it was made (Sell, Buy stock, Expenses, Who owes me).

**Interaction pattern (Buy stock)** — replaces Outgoings › Purchases:
- **"What did you buy?"** — "Find an item" searches by name; the barcode icon scans. Below it, **Your items** (most-used first, then by name, up to 10), each row showing "Last time K12 each · you have 40". Tap a row → a sheet: **"How many did you buy?"** (− / number / +) and **"What did one cost?"** (pre-filled with last time's cost), with the total worked out live → **Add**. Restocking is bulk, so it asks for a number rather than adding one per tap.
- An unknown barcode or a search that finds nothing offers **Add a new item** (the new-item sheet with cost). The item is saved with no stock and the purchase adds the quantity — the old screen counted a new item's stock twice.
- What's added shows under **You bought** ("20 × K12 … K240"; tap to change, × to take off), then **Paid with: Shop cash / Mobile money** (pick-one tiles, Shop cash by default). Gold **Save · K…** is pinned at the bottom ("Add what you bought" while empty). Saving adds the stock, updates each item's cost to what was paid, and clears the screen.
- **Bought today** lists today's purchases (what, time, how paid, amount in red) with an **Undo** each: asks first ("Use this if it was saved by mistake…"), then takes the stock back off (never below zero), takes back the usage count, sets the cost back to the previous purchase price, and deletes the purchase (`DatabaseHelper.deletePurchase`).
- Leaving with unsaved items asks "Leave without saving?". The optional supplier field is gone from the screen (old entries keep theirs).

**Interaction pattern (Expenses)** — replaces Outgoings › Expenses. (The owner chose the word "Expenses" over "Spent money".)
- **"What did you pay for?"** — picture tiles, two per row: Transport, ZESCO, Rent, Wages, Food, Other. Picking one turns it gold with a check and jumps to **"How much?"** (a big K amount). Optional **"Note, if you want"**. **Paid with: Shop cash / Mobile money**.
- Gold button pinned at the bottom says what's missing — "Pick what you paid for", "Type how much" — then **Save · K50**.
- **Paid today** lists today's expenses with an **Undo** each (asks first, then deletes — `DatabaseHelper.deleteExpense`). Leaving with a half-filled expense asks "Leave without saving?".

**Interaction pattern (Who owes me)** — replaces Creditors, Creditor detail and New Credit Sale (step 4). Same `creditors` / `creditor_payments` / `creditor_write_offs` tables, no schema change. Debt is only ever created by Sell › Pay later.
- **List**: a total card ("2 people owe you · K205"), then everyone who owes, biggest first, each with "since 11 Dec". *Since* is the oldest pay-later sale not yet covered by their payments and forgiven amounts (oldest debts are paid first), so it moves forward as they pay; a balance with no sale behind it uses the day the person was added. People who owe nothing are tucked behind "People who have paid (n)". A name search appears once there are more than 6 people.
- **Customer page**: "Owes you K85 / since 11 Dec" (or "Owes you nothing" with "All paid", or "Debt forgiven" when forgiving cleared it), their phone number with **Copy number** (a real Call button needs the `url_launcher` package — waiting for the owner's OK), then **What happened**, newest first, in plain words: "Took Sugar 1kg, Bread ×2  +K40", "Paid you  −K60", "You forgave  −K25". The gold **They paid** button is pinned at the bottom; **Forgive debt** is a quiet grey text button under the history.
- **They paid / Forgive**: a sheet with an **All of it · K85** tile or a typed amount (never more than they owe: "That's more than they owe (K85)."). Forgive explains "Only do this if you will never get this money back." and its button is red.
- **Undo**: the saved message has Undo (no question asked), and every payment or forgiven amount in the history has an Undo button that asks first ("The K60 goes back on what Mutale owes you."). Undo deletes the row and adds the amount back; the tab becomes `partial` if other payments remain, otherwise `open`. Pay-later sales are undone from the Sell flow, not here.
- Payments still land in the money book as money in (not as sales); forgiven amounts still count against profit.

**Interaction pattern (My stock)** — replaces Inventory (step 6). No schema change.
- **List**: "Find an item" (name or barcode number; the barcode icon scans), then **Running low (n)** — fewest left first, with a warning sign so it never relies on colour, at most 5 until "Show all" is tapped — then **All items (n)** by name. Each row: name, "Sells for K30", "3 left" or "None left". Low items also stay in the full list.
- Tap a row to **change** it: what it's called, what you sell one for, what one cost, **How many do you have?** (− / number / +, for a fresh count), "Warn me when this many are left", barcode. Changing the count here only corrects the number: it is not a purchase and adds nothing to Money in and out.
- Gold **Add new item** is pinned at the bottom; if a search found nothing, the typed name is carried over. Scanning a known barcode opens that item; an unknown one opens New item with the barcode filled in.
- **One item sheet** (`lib/widgets/new_item_sheet.dart`) serves My stock, Sell and Buy stock. Sell leaves out the cost. Buy stock asks "How many did you buy?", requires the cost, and saves the item with no stock because the purchase adds it. Elsewhere the cost can be left empty (saved as 0, so profit on that item looks too high until it is bought or changed). Wrong or empty boxes say what to type; a barcode another item already has is refused by name. **Add / Save** stays in view above the keyboard.
- The product name is still looked up online from the barcode (Open Food Facts, 3 seconds at most) and never replaces a name already typed.
- New items take the shop's own low-stock level from Settings (before, they always got 5).
- Items can't be deleted yet: past sales point at them.
- "Saved … Undo" messages (Buy stock, Expenses, Who owes me) set `persist: false`: current Flutter otherwise keeps a message with a button on screen for good.

**Interaction pattern (Charts)**:
- Top bar is minimal — back chevron, "Charts" title with a trending-up icon in bright green, no clutter — since the screen's own headline number is the focal point, not the chrome.
- A single **headline metric** sits at the top (Revenue by default, or the selected type) labeled with the active period, e.g. "Revenue · This Month." For the "All" type view it shows a period-over-period **delta** (▲/▼ percentage vs. the immediately preceding period of equal length) in green or red — omitted for single-type views (Sales/Purchases/Expenses) where a direct comparison figure isn't the headline's job.
- **Period tabs** (Today / This Week / This Month / This Year / All time) are a horizontally scrollable pill row, consistent with the tab pattern used elsewhere in the app rather than a dropdown — Charts is a browsing screen, so period switching should be one tap, not two.
- The **trend chart** is a smooth area chart with a color-matched gradient fill (fading to transparent) rather than a hard-edged bar chart — reinforces the "flowing ledger" feel established in Cash Book. Y-axis is minimal (no axis line, small muted tick labels); X-axis is unlabeled except for three date markers (start / mid / end) below the chart, keeping the plot area uncluttered on a small screen. Dense periods (e.g. "All time" across a year of daily data) are downsampled for legibility rather than rendering every point.
- **Stat callouts** — Best Day, Profit, Avg Sale Value — sit directly beneath the chart as three equal-width columns, giving an at-a-glance read before the person even scrolls to the breakdowns. Profit renders in red if negative for the period, otherwise in standard text-primary (not green) — matches the app's existing pattern of only using green for explicit "good/sales" semantics, not every positive number.
- **Type filter** is a segmented control (All / Sales / Purchases / Expenses) with the same color-coded dots used in the Cash Book filter — green/blue/red — reusing that semantic mapping rather than introducing a new one. Switching type re-colors the chart's line/fill and re-scopes the headline metric and trend data to that type only.
- **Product performance** is a 2×2 stat grid (Items sold, Transactions, Top product, Profit margin) followed by a **full ranked list "By revenue"** — same card + zebra-row treatment as Cash Book and Outgoings — so product-level detail is available without a separate screen.
- All monetary values use the same `K` + tabular-nums formatting as the rest of the app, so figures line up and read consistently between Charts, Cash Book, and Outgoings.
- *Note: Charts is derived from Sale/SaleLineItem/Purchase/Expense records, plus `CreditorWriteOff` for Profit only (Profit = Revenue − Cost of goods − Expenses − Write-offs) — credit sales already count as Revenue via their underlying `Sale` record, so write-offs are the one additional input Profit needs to stay accurate when a debt goes bad.*

**Interaction pattern (First-time setup)** — step 7, shown once on a new phone:
- **"Welcome to Kantemba"**: "What is your shop called?" (needed) and "What is your name?" (can be empty) → **Next**, or **Skip for now** (the shop stays "My Shop").
- **Add the things you sell**: "Type an item" or "Scan a barcode" (the usual New item sheet); what's added is listed underneath. The gold button says **Do this later** until something is added, then **Open my shop**. Skipped for anyone who already has items (updating from the older app).
- No schema change: setup shows only while the shop still has the untouched starting values ("My Shop" / "Owner"). The name is saved on Next, so closing the app half-way never asks again. If the check fails, Home opens.

**Interaction pattern (Settings)** — the gear on Home opens it directly; the old Profile screen is gone (its all-time figures are in How's business, its recent list in Money in and out).
- **Your shop**: one row with the shop name, owner and phone; tap to change all three.
- **Running low**: "Warn me at 5" (− / +), used for new items; and a switch, "Tell me on the first screen", that shows or hides the running-low banner on Home (before, this switch did nothing).
- **Start again**: **Delete everything** asks first and says it can't be undone. The shop name and settings stay.
- Removed: "Export / backup" only said "coming soon" — it comes back when a real backup is built (section 11 still has the format question). The fixed currency and language rows are gone too.

## 8. Tech stack

**Phase 0 — Sandbox (this chat)**: React, in-browser, persisted via a simple key-value store, used to validate flows and UI before any native commitment.

**Phase 1 — Production app**: Flutter.
- Single codebase for Android + iOS (Android is the priority market)
- Strong offline-first support via local database (e.g. `sqflite` or `hive`)
- Mature camera-based barcode scanning packages (e.g. `mobile_scanner`) — no external hardware
- Compiles to an installable APK for informal distribution, ahead of or alongside a Play Store listing

**Tooling for a PC-less workflow**: all development happens in a cloud environment, accessed entirely from a phone.
- Primary: **Claude Code via the Claude mobile app** — cloud-based coding environment; handles writing the Flutter code, installing the SDK, building the APK, and pushing to GitHub, with no local machine involved
- Fallback: **GitHub Codespaces** — full cloud dev environment accessible from a mobile browser, tied directly to a GitHub repo
- End result either way: source code lives on **GitHub**, and the built APK is delivered as a downloadable file — no compiling ever happens on the founder's own device

## 9. Build phases

1. **Sandbox prototype** — validate Dashboard, New Sale, Inventory, Cash Book flows end-to-end with realistic sample data, built and reviewed entirely in chat
2. **Iterate** — incorporate new ideas/changes cheaply while still in the sandbox
3. **Move to Claude Code (mobile app)** — set up a cloud coding environment and GitHub repo, still no PC required
4. **Flutter build** — port validated flows and data model into the real, deployable app
5. **Internal testing** — real shop, real data, real edge cases (till float mismatches, partial payments, damaged/returned stock)
6. **Deployment** — APK distribution first, Play Store listing once stable

## 10. Sandbox progress

Tracks what's been built and approved in the Phase 0 sandbox, so this stays a living reference rather than drifting from the actual prototype.

| Screen | Status |
|---|---|
| Dashboard | Built — snapshots, recent transactions, live updates |
| New Sale | Built & approved — camera-first scan, undo-on-add, payment-aware checkout, inline new-item creation on unrecognized barcode, Frequents shortcut below Confirm |
| Inventory | Built — search, low-stock flagging, add item |
| Cash Book | Built & approved — true ledger layout (Date/Time, Details, Dr, Cr, running Balance columns), single filter button (time period + transaction type dropdown), zebra-striped rows |
| Charts | Built & approved — headline metric with period-over-period delta, 5-way period tabs (Today/Week/Month/Year/All time), area chart with type-colored gradient fill, segmented Sales/Purchases/Expenses filter reusing Cash Book color semantics, Best Day / Profit / Avg Sale Value callouts, product performance stat grid, full by-revenue product list |
| Outgoings (Purchases + Expenses) | Built & approved — bulk-quantity entry on Purchases (qty + cost prompt before cart add), inline new-item creation on unrecognized barcode, Frequents shortcut (cost pre-filled from last price) below Confirm, category-chip Expenses form, no redundant in-screen list on either tab |
| Creditors | Spec locked, not yet built — running-tab credit accounts (data model + interaction pattern in sections 6–7), reachable from top bar |
| Profile / Settings | Built & approved — Profile: business identity block, Edit sheet, Stats cards (Total Sales/Items Tracked/Outstanding Credit), Recent Activity feed. Settings: business info, low-stock threshold default, low-stock alert toggle, export/backup + reset-data (with confirm sheet), fixed currency/language, version |

## 11. Open questions for later phases

- Backup format: CSV export, PDF summary, or both?
- At what point (if any) does multi-shop support get prioritized?
