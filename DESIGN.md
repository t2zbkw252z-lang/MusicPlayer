---
version: alpha
name: Fathom Veil
description: A quiet iOS style — white rounded type afloat on one dusk-blue ocean gradient, content held in translucent "sea glass" veils with a fading white keyline, no accent hue and no shadows, exactly one opaque white capsule per screen, and soft layered seascape vignettes drawn in code as the only pictures.

colors:
  ground-top: "#175E91"
  ground-mid: "#1B5290"
  ground-foot: "#234685"
  bloom: "#3C8FC4"        # top-left radial glow, 42% → clear
  undertow: "#1C3379"     # bottom-right radial shade, 55% → clear
  tab-bar: "#20427F"      # at 94%
  veil: "rgba(255,255,255,0.10)"
  veil-current: "rgba(255,255,255,0.17)"
  keyline-top: "rgba(255,255,255,0.30)"
  keyline-foot: "rgba(255,255,255,0.07)"
  chip-outline: "rgba(255,255,255,0.28)"
  hairline: "rgba(255,255,255,0.12)"
  text: "#FFFFFF"
  text-secondary: "rgba(255,255,255,0.76)"
  text-label: "rgba(255,255,255,0.62)"
  tab-idle: "rgba(255,255,255,0.58)"
  capsule: "#FFFFFF"
  on-capsule: "#12305F"
  ice: "#D7F0FF"
  picture-scrim: "#0B1F4C"  # clear → 62% over the lower half of a picture

typography:
  hero-figure:  { fontFamily: SF Pro Rounded, fontSize: 76px, fontWeight: 500, lineHeight: 1.0 }
  figure:       { fontFamily: SF Pro Rounded, fontSize: 38px, fontWeight: 500, lineHeight: 1.1 }
  screen-title: { fontFamily: SF Pro Rounded, fontSize: 35px, fontWeight: 500, lineHeight: 1.15 }
  hero-title:   { fontFamily: SF Pro Rounded, fontSize: 32px, fontWeight: 500, lineHeight: 1.1 }
  tile-figure:  { fontFamily: SF Pro Rounded, fontSize: 27px, fontWeight: 500, lineHeight: 1.15 }
  section:      { fontFamily: SF Pro Rounded, fontSize: 23px, fontWeight: 500, lineHeight: 1.2 }
  row-title:    { fontFamily: SF Pro Rounded, fontSize: 19px, fontWeight: 500, lineHeight: 1.25 }
  button:       { fontFamily: SF Pro Rounded, fontSize: 18px, fontWeight: 500, lineHeight: 1.0 }
  nav-title:    { fontFamily: SF Pro Rounded, fontSize: 17px, fontWeight: 500, lineHeight: 1.25 }
  body:         { fontFamily: SF Pro Rounded, fontSize: 15px, fontWeight: 400, lineHeight: 1.35 }
  chip:         { fontFamily: SF Pro Rounded, fontSize: 15px, fontWeight: 500, lineHeight: 1.0 }
  caption:      { fontFamily: SF Pro Rounded, fontSize: 14px, fontWeight: 400, lineHeight: 1.35 }
  kicker:       { fontFamily: SF Pro Rounded, fontSize: 12px, fontWeight: 500, lineHeight: 1.2, letterSpacing: 1.1px }
  tab-label:    { fontFamily: SF Pro Rounded, fontSize: 11px, fontWeight: 500, lineHeight: 1.2 }

rounded:
  thumb: 18px
  tile: 22px
  veil: 26px
  picture: 28px
  full: 9999px

spacing:
  xs: 4px
  sm: 8px
  gap: 10px
  md: 14px
  card-margin: 16px
  lg: 20px
  text-margin: 24px
---

# Fathom Veil — Design System (iOS)

## 1. Visual Theme & Atmosphere

Fathom Veil is the look of an app that wants to lower your pulse before it tells you anything. The whole screen is **one body of water**: a single vertical gradient from ocean blue (`#175E91`) at the top, through `#1B5290`, to a deeper indigo-blue (`#234685`) at the foot, running edge to edge under the status bar and the home indicator. A soft lighter bloom (`#3C8FC4` at 42 %) sits in the top-left corner like daylight coming through the surface, and a darker shade (`#1C3379` at 55 %) pools in the bottom-right. The ground is never flat, never black, never purple — it is always this saturated, mid-dark blue, bright enough that the screen feels like dusk rather than night.

Everything that holds content is a **veil**: a rounded pane of white at just 10 % opacity, outlined by a 1 pt keyline that fades from white 30 % at its top edge to white 7 % at its bottom edge. Veils have no shadow, no blur and no darker fill — they read as thin sea glass because the gradient shows straight through them and the keyline catches light only along the top. Corners are generous and continuous (22–28 pt); chips, buttons and bars are full capsules; icon buttons are 42 pt glass circles. Type is a rounded geometric sans (SF Rounded) in **Regular and Medium only**, always white, stepped down by opacity rather than by grey: 100 % for titles and figures, 76 % for supporting lines, 62 % for the small tracked capital labels ("kickers") that sit above almost every title and figure.

There is **no accent colour**. White is the accent. Each screen carries exactly **one opaque white capsule** with navy text (`#12305F`) — the selected filter chip on browsing screens, or the pinned main action on a detail screen — and that single solid shape is where the eye lands. Data emphasis follows the same logic: charts are drawn in white at 30 % with the one peak or current value in solid white. Colour other than blue appears only inside **pictures**: soft, flat-layered landscape vignettes drawn in code (a sky gradient, a sun or moon with a wide glow, two headlands, banded water with a ladder of reflected light), framed at 28 pt radius, where peach, rose and mist tones are allowed to glow against the blue. The second signature is a pair of **pale-ice laurel sprays** (`#D7F0FF`) bracketing one centred hero figure.

Screens are **full and composed, not sparse**: content fills the height from the title to the tab bar with 10–24 pt gaps, cards run nearly edge to edge (16 pt margins), and the last card ends just above the bar. Stillness comes from softness and sameness of material, not from emptiness.

**Key Characteristics:**
- One edge-to-edge vertical gradient `#175E91 → #1B5290 → #234685` with a top-left bloom and a bottom-right shade — the ground *is* the brand
- Veils: white 10 % fill + 1 pt keyline fading white 30 % → 7 % top to bottom; radius 22–26; no shadow, no blur, no opaque cards
- White-only type in SF Rounded, Regular (400) and Medium (500) only; hierarchy by size and by opacity 100 / 76 / 62 %
- Kicker labels everywhere: 12 pt Medium, UPPERCASE, tracking +1.1 pt, white 62 %, placed above the title or figure they introduce
- Exactly one opaque white capsule per screen, navy `#12305F` text — selected chip *or* main action, never both
- Outlined glass chips (36 pt capsules, white 10 % fill, white 28 % outline) in a row that runs off the right edge
- Figures set large in Medium with the unit smaller, Medium, at 76 %, on the same baseline (`2.0 m`, `48 min`)
- Charts in translucent white with a single solid-white peak / live segment; round caps everywhere
- Pictures are drawn seascape vignettes in 28 pt frames (18 pt thumbnails, or circles) — the only place warm colour lives
- Pale-ice laurel sprays bracket one centred 76 pt figure as the celebratory device
- Custom flat tab bar in the foot colour (`#20427F` at 94 %) with a white 12 % top hairline — no system glass bar
- Dense, fully-filled screens: cards stack with 10 pt gaps and stretch to fill the height

## 2. Color Palette & Roles

### Ground (always dark-blue; pin the app to dark appearance so the status bar is white)
- **Surface Blue** (`#175E91`): top stop of the screen gradient.
- **Mid Blue** (`#1B5290`): middle stop.
- **Fathom Blue** (`#234685`): foot stop — the deepest the ground ever gets.
- **Bloom** (`#3C8FC4` at 42 % → clear): radial glow centred at the top-left corner (x 12 %, y 0 %), radius ≈ 430 pt.
- **Undertow** (`#1C3379` at 55 % → clear): radial shade centred just past the bottom-right corner (x 92 %, y 104 %), radius ≈ 470 pt.
- **Tab Bar Blue** (`#20427F` at 94 %): the tab bar fill, extended under the home indicator.

### Veils & Lines (all white, by opacity)
- **Veil** (white 10 %): every card, row, tile, field, idle chip.
- **Veil Current** (white 17 %): the one row or card that is "now / today / next" — at most one per list.
- **Glass Button** (white 12 %): round icon buttons.
- **Keyline** (linear gradient white 30 % → white 7 %, top → bottom, 1 pt, drawn inside the edge): the outline of every veil.
- **Chip Outline** (white 28 %, 1 pt) · **Button Outline** (white 26 %) · **Picture Outline** (white 16–18 %) · **Avatar Outline** (white 30 %).
- **Hairline** (white 12 %, 1 pt): tab-bar top edge, dividers between lines inside one veil. Chart baseline white 20 %.

### Text
- **White** (`#FFFFFF`): titles, figures, row titles, selected tab, the kicker of the current item.
- **White 76 %**: subtitles, supporting lines, units beside figures, "See all" links.
- **White 62 %**: kickers, axis labels, the label of a completed item. Never used for live sentences.
- **White 58 %**: idle tab icons and labels. **White 90 %**: idle chip labels.
- **Navy Ink** (`#12305F`): text and icons on the white capsule — the only dark text in the system.

### Emphasis
- **Capsule White** (`#FFFFFF`, opaque): the one white capsule per screen. Also the solid peak bar, the live curve segment, value dots — small data marks may be solid white; large shapes may not.
- **Pale Ice** (`#D7F0FF` at 80–95 %): laurel sprays and other fine ornament only. Never text, never fills.

### Picture Palettes (inside rounded picture frames only)
Each picture picks one mood; sky is a three-stop vertical gradient from the top of the frame to the horizon.

| Mood | Sky (top → horizon) | Sun / Moon | Headland | Water bands (far → near) |
|------|--------------------|-----------|----------|--------------------------|
| Dusk | `#15306F` → `#3F66AE` → `#F0B49C` | `#FFF2D8` crescent | `#13265A` | `#5C73B4` `#2F539E` `#24428B` `#1B3479` `#152A67` |
| Dawn | `#4A78B9` → `#E8A7AC` → `#FBDABF` | `#FFEBC9` half-risen | `#3B548F` | `#B9A3C0` `#6E8EC6` `#5878B5` `#4564A3` `#375391` |
| Moonlit | `#0A1A44` → `#173A79` → `#2D5EA3` | `#F3F7FF` full | `#091537` | `#2A5697` `#173B7D` `#12306D` `#0E275D` `#0B1F4D` |
| Mist | `#2C7DA5` → `#7ABFD6` → `#D6EFF1` | `#FFFFFF` small | `#2A6B8E` | `#A5D6E2` `#4E9EBC` `#3B88AB` `#2C7399` `#215F87` |

- **Picture Scrim** (clear → `#0B1F4C` at 62 %, from 48 % of the height to the bottom): only when white text sits on a picture.

### Semantic
There are no red / green / amber status colours. State is carried by words in the kicker ("OVERDUE", "DONE", "FALLING"), by opacity (finished items drop to 62 %), and by solid-versus-translucent white. If a destructive action needs marking, use the word and a plain white 76 % text button — do not introduce red.

## 3. Typography Rules

### Font Family
- **Everything**: SF Rounded — `.system(size:weight:design: .rounded)`. One family for titles, figures, labels, buttons and tabs.
- **Weights**: Regular (400) and Medium (500). Nothing else exists: no Semibold, no Bold, no Light.
- **Chinese / CJK**: SF Rounded has no Chinese glyphs. Set Chinese text in **PingFang SC** Regular / Medium at the same sizes (digits and Latin inside Chinese lines stay SF Rounded); drop the kicker tracking to +0.5 pt and never fake-round or stretch CJK.
- **No monospace, no serif, no width variants.** Use `.monospacedDigit()` only for values that tick live.

### Hierarchy

| Role | Size | Weight | Line Height | Tracking | Colour | Notes |
|------|------|--------|-------------|----------|--------|-------|
| Hero Figure | 76pt | 500 | 1.0 | 0 | White | Centred, between laurel sprays; one per screen at most |
| Figure | 38pt | 500 | 1.1 | 0 | White | The live number in a summary card |
| Screen Title | 35pt | 500 | 1.15 | 0 | White | Left-aligned, first thing under the status bar |
| Hero Title | 31–32pt | 500 | 1.1 | 0 | White | Item name on a detail screen (centred) or over a picture (left, two short lines) |
| Tile Figure | 27pt | 500 | 1.15 | 0 | White | Numbers in small stat tiles and chart headers |
| Section Head | 23pt | 500 | 1.2 | 0 | White | "Featured" — with a 15pt Regular 76 % link on the right |
| Row Title / Row Value | 19pt | 500 | 1.25 | 0 | White | List-row name; trailing value in the same size |
| Hero Label | 19pt | 500 | 1.2 | 0 | White | The words under the hero figure ("sea swims") |
| Button | 18pt | 500 | 1.0 | 0 | Navy Ink | Text on the pinned white capsule |
| Nav Title / Name | 17pt | 500 | 1.25 | 0 | White | Centred title on pushed screens; name beside an avatar |
| Subtitle | 15–16pt | 400 | 1.35 | 0 | White 76 % | Under screen titles and hero titles; one line |
| Chip | 15pt | 500 | 1.0 | 0 | White 90 % / Navy Ink | Filter chips |
| Unit | 14–19pt | 500 | — | 0 | White 76 % | About half the figure's size, baseline-aligned, 3–5pt gap |
| Caption | 13–14pt | 400 | 1.35 | 0 | White 76 % | Third line of a row, notes under figures |
| Chart Note | 13pt | 500 / 400 | 1.3 | 0 | White / White 76 % | Right-aligned pair in a chart header |
| Kicker | 12pt | 500 | 1.2 | +1.1pt | White 62 % | UPPERCASE; parts joined with " · " |
| Axis Label | 12pt | 500 | 1.2 | 0 | White 62 % | White 100 % under the highlighted mark |
| Tab Label | 11pt | 500 | 1.2 | 0 | White / White 58 % | Under a 20pt icon |

### Principles
- **Medium is the loud voice.** Titles, names, figures, chips, buttons and kickers are all 500; sentences and captions are 400. Size does the rest — the scale jumps 76 / 38 / 35 / 27 / 23 / 19 / 15 / 12.
- **Kicker → title → caption** is the standard three-line stack (3–4 pt apart): a 12 pt tracked capital label, a Medium name or figure, a Regular 76 % line. Use it in rows, tiles, cards and over pictures.
- **Figures carry their unit beside them**, smaller and at 76 %: `2.0` 38 pt + `m` 19 pt; `48` 27 pt + `min` 15 pt. Compound values repeat the pattern (`24 h 35` + `min`).
- **Join facts with a middle dot**: "Thursday 18 June · Pebble Cove", "8:40 – 9:50 PM · Swim". En dashes with spaces for ranges.
- **Sentence case** for everything except kickers. Copy is short, plain and warm — one clause, a full stop for the single reflective line ("Nine more than last spring.").
- **One line each.** Titles, subtitles and captions do not wrap (hero titles over pictures break deliberately into two short lines). Shorten the words before shrinking the type.

## 4. Component Stylings

### Buttons

**Primary Capsule (pinned main action)**
- Shape: capsule, 56 pt tall, full width minus 24 pt side margins, pinned 8 pt above the bottom safe area
- Fill: opaque `#FFFFFF`; text Navy Ink `#12305F`, 18 pt Medium, centred; no icon, no shadow, no outline
- Only on screens without a tab bar (detail, edit, confirm). It is that screen's one white capsule — the screen then has no white chip.
- Pressed: opacity 0.85

**Glass Icon Button**
- 42 pt circle, white 12 % fill, 1 pt white 26 % outline
- SF Symbol 16 pt Medium, white (`chevron.left`, `square.and.arrow.up`, `location`, `plus`, `ellipsis`)
- Sits in the header row: trailing on root screens (vertically centred on the title block), leading + trailing on pushed screens

**Secondary Action (when a screen needs two)**
- An outlined glass capsule: same height as its neighbour, white 10 % fill, white 28 % outline, white 16–17 pt Medium text. Never a second white capsule.

**Text Link**
- "See all": 15 pt Regular, white 76 %, right end of a section-head row, baseline-aligned with the head. No chevron, no underline.

### Chips

**Filter Chip Row**
- Each chip: 36 pt tall capsule, 16 pt horizontal padding, 8 pt apart, label 15 pt Medium
- Idle: white 10 % fill, 1 pt white 28 % outline, label white 90 %
- Selected (first chip by default): opaque white fill, no outline, label Navy Ink — this is the screen's one white capsule
- The row starts at the 24 pt text margin and **runs off the right edge** (the last chip is cut by the screen edge); 16–18 pt below the title block
- Chips are text-only — no icons, no counts, no dots

### Cards & Rows (veils)

**Veil (base surface)**
- Fill white 10 %; 1 pt inside keyline, linear gradient white 30 % (top) → white 7 % (bottom); continuous corners
- Radius 26 for wide cards and list rows, 24 for a compact summary card, 22 for small tiles
- Padding 20 pt (wide cards), 14 pt (small tiles); no shadow, no blur, no inner dividers unless listed below

**List Row (one veil per item)**
- Full-width veil r26 at 16 pt screen margins, rows 10 pt apart, each ≈ 96–104 pt tall
- Leading picture thumbnail: 70 pt wide, as tall as the row minus 10 pt top and bottom, radius 18, 1 pt white 18 % outline; inset 10 pt from the row's left edge
- Text stack 14 pt to its right: Kicker / Row Title 19 pt Medium / Caption 14 pt Regular 76 %, 3 pt apart, single lines
- Trailing, right-aligned, 18 pt from the edge: Row Value 19 pt Medium over a 13 pt Regular 76 % word
- The current item (first, "tonight / today / next"): fill white 17 % and its kicker turns full white. Nothing else changes.
- Every row gets a thumbnail, even when the item has no image of its own: pick the mood from the item's time of day (dawn or mist for morning, dusk for evening, moonlit for night) so the column of thumbnails reads as a day passing
- When an item belongs to a person, the person's first name is the 13 pt word under the trailing value (time over name). No avatars, chevrons, checkboxes, separators or swipe hints inside these rows.

**Summary Card (the live number)**
- Veil r24, padding 20 × 16. Left: Kicker, then Figure 38 pt + Unit 19 pt, then Caption 14 pt — 4 pt apart. Right: a small line chart, 76 pt tall, filling the remaining width.

**Stat Tile Row**
- Three equal veils r22 in a row, 10 pt apart, 14 pt padding, left-aligned: Kicker / Tile Figure 27 pt + Unit 14–15 pt / optional Caption 13 pt
- Used directly under a wide card or the last list row with a 10 pt gap, so the veils read as one block
- A tile about a person may carry a 30 pt initials avatar in its top-right corner and a segmented progress line along its bottom

**Chart Card**
- Veil r26, padding 20. Header row: left Kicker + Tile Figure 27 pt with unit; right a right-aligned pair of 13 pt lines (Medium white over Regular 76 %). Chart below, 16 pt gap, stretching to fill the card. Axis labels 10 pt under the chart.

### Pictures

**Seascape Vignette (drawn in code — `Canvas`, never a photo, never an emoji or SF Symbol as art)**
- Horizon at 60 % of the height. Above: the mood's three-stop sky gradient; night moods add 20–50 tiny white stars (r 0.5–1.5 pt, 25–85 % opacity).
- Sun or moon: a disc in the upper-right third (centre ≈ 68 % across, 25 % down), with a wide radial glow 4.6× its radius (36 % → 9 % → 0 of the disc colour) that visibly lightens the sky around it. Radius as a share of the frame's **width**: dusk crescent 6 %, mist sun 7 %, full moon 10.5 %, dawn sun 12 % (the dawn sun sits on the horizon, half risen, at 60 % across). Thumbnails keep the same proportions, so their moon is only a few points wide.
- The dusk crescent is the disc with an equal disc cut out, offset up and to the left (−0.55 r, −0.25 r): the lit sliver is a fat "☽"-like curve hugging the lower-right.
- Two smooth headlands on the horizon: a far one entering from the right (headland colour at 62 %), a nearer, taller one from the left (solid), each a single soft Bézier hump falling to the waterline.
- Water: five flat bands, far → near, each a darker colour, each (except the first) with a slow sine-wave top edge traced by a 1 pt white 10–22 % line.
- Reflection: under the sun/moon, a ladder of 4–9 short rounded horizontal dashes in the disc colour, fading (56 % → 16 %) and narrowing slightly as they come down, jittered left and right.
- Vary mood per item (dusk, dawn, moonlit, mist) so a list of thumbnails reads as different times of day. Thumbnails use the same drawing with fewer stars and four dashes.

**Feature Tile (picture with title)**
- Vignette clipped to r28, 1 pt white 16 % outline, Picture Scrim over the lower half
- Bottom-left, 22 pt inset: Kicker in white 86 %, then Hero Title 31 pt Medium on two short lines, 6 pt apart
- In a horizontal carousel: tile width = screen width − 110 pt, tiles 14 pt apart, so **the next tile peeks ≈ 72 pt** past the right edge; the tile takes whatever height the screen has left (≈ 420 pt on a 874 pt screen)
- Under each tile, 12 pt below: a 44 pt circular thumbnail (white 30 % outline) + Name 17 pt Medium + Caption 14 pt Regular 76 %

**Hero Picture (detail screen)**
- Vignette r28, 16 pt margins, white 16 % outline, no text on it and no scrim; ≈ 30–35 % of the screen height (≈ 270–300 pt tall on an 874 pt screen)
- **Never a banner.** Width : height stays between 5 : 4 and 3 : 2 — the sky needs room above the horizon for the moon and its glow. When a detail or edit screen has more blocks than fit, do not squash the picture: tighten the blocks below it first, then let the page scroll (the first screenful shows header, picture, title block and as many veils as fit). Content fades out over the last 24 pt above the pinned capsule and never shows beside or below it.
- Below it, centred: Hero Title 32 pt Medium, then Subtitle 16 pt Regular 76 %, 6 pt apart, 20 pt above and below

**Avatar / Round Thumbnail**
- 44 pt circle (28–32 pt inside rows), 1 pt white 30 % outline; filled with a vignette, or for a person white 16 % with 1–2 initials in Medium white. People are never colour-coded.

### Charts

**Line Chart**
- Line: white 46 %, 1.6–1.8 pt, round caps and joins, smooth
- Area under it: vertical gradient white 16 % → clear
- Current point: 9 pt solid white dot inside an 18 pt white 22 % halo
- Highlighted span: that segment redrawn solid white at 4 pt, with a column beneath it filled white 34 % → 4 %
- Baseline: 1 pt white 20 %; tick labels 12 pt Medium white 62 % below it, first left-aligned, last right-aligned
- Point labels: 13 pt Medium white, 16 pt above a 7 pt white dot

**Bar Chart**
- Bars are capsules (fully rounded ends), 7 pt apart, filling the width; white 30 %
- Exactly one bar — the peak or the current period — is solid white; its axis label turns white too
- No grid, no y-axis, no value labels on bars; three axis labels at most (first, highlighted, last)

**Progress (same grammar)**
- Linear: 6–8 pt capsule track white 16 %, fill solid white, round ends
- Ring: 4–6 pt stroke, track white 16 %, progress solid white, round cap; the figure in Medium inside or beside it
- Segmented (n of m): a row of capsules, done = solid white, remaining = white 30 %

### Laurel Hero (celebratory device)
- Centred block: left spray, 14 pt gap, the figure column, 14 pt gap, mirrored right spray
- Each spray: 62 × 118 pt, Pale Ice `#D7F0FF` at 80–95 %. It is half of a round wreath, not an upright twig:
  - Stem: a 1.3 pt **circular arc** — the outer ~115° of a circle whose radius is half the spray's height (≈ 59 pt) and whose centre lies toward the figure. The left spray is a true "(": it starts low, under the figure's outer edge, bulges outward at mid-height and curls back in toward the figure at the top. No straight section, no bare tail at either end.
  - Leaves: nine nodes evenly spaced along the whole arc, starting at the very first point. Each node carries two **filled, plump almond leaves** (pointed both ends, widest in the middle, width ≈ 35–40 % of length): an outer leaf 22 pt long angled 40° outward from the stem's direction of travel, and an inner leaf 78 % as long angled 30° inward. Leaves shrink evenly to about 65 % at the top node, which also gets one terminal leaf continuing the stem.
  - Leaves are big enough to nearly touch their neighbours — the spray reads as solid foliage with a hairline stem, never as a thin branch with sparse ticks.
- For a ratio ("5 of 8") the figure is the first number alone; the rest goes in the hero label ("of 8 done")
- Between them: Hero Figure 76 pt Medium, Hero Label 19 pt Medium tucked close beneath (−6 pt)
- 8 pt below the block, centred: one 15 pt Regular 76 % sentence
- One per screen, for the single number the screen is about. It floats on the bare ground — never inside a veil.

### Navigation

**Root Header**
- No navigation bar. 6 pt below the safe area, at the 24 pt margin: Screen Title 35 pt Medium, then Subtitle 15 pt Regular 76 % 3 pt beneath. Optional Glass Icon Button at the trailing margin.

**Pushed Header**
- One row at 16 pt margins: Glass Icon Button (back) · centred Nav Title 17 pt Medium · Glass Icon Button (share / more). Transparent over the ground.

**Tab Bar (custom, not the system bar)**
- Flat fill `#20427F` at 94 %, extended under the home indicator; 1 pt white 12 % hairline along the top; no blur, no floating pill, no shadow
- 3–5 equal items: SF Symbol 20 pt Medium in a 24 pt box, 5 pt gap, label 11 pt Medium; 11 pt above the icon, 2 pt between the label and the bottom safe area
- Selected: white. Idle: white 58 %. No pill, dot or underline behind the selected tab.

### Forms & Editing (same material, extended)

**Field**
- A veil r22, 16 pt padding: Kicker as the field label, then the value in 17 pt Medium white on the next line (placeholder in white 62 % Regular). Multi-line notes use 15 pt Regular 76 %, line height 1.4.
- Related short fields sit side by side as a Stat Tile Row (two or three veils r22 of equal height, 10 pt apart) — e.g. date / time / owner. This is the default for showing who and when; an owner value is a 28 pt initials avatar + the name in 17 pt Medium. Use a chip row only while the user is actively choosing.
- Focus: keyline brightens to solid white 60 %. No coloured focus ring.

**Grouped Lines (several items in one veil)**
- Veil r26, 20 pt horizontal padding; each line 48–52 pt tall, separated by a 1 pt white 12 % hairline inset 20 pt on both sides
- Optional header inside the veil: a Kicker ("SUBTASKS · 2 OF 3") 18 pt from the top, with a segmented progress line (three or more 22 × 6 pt capsules) at the trailing end
- Line: leading control (check circle / avatar) · 17 pt Medium white label · trailing 14 pt Regular 76 % value

**Check Circle**
- 24 pt circle. Open: transparent with a 1.5 pt white 62 % outline. Done: solid white disc with a 12 pt Navy Ink checkmark (weight Semibold glyph is fine — it is an icon).
- A done line's label drops to white 62 %; no strikethrough needed, optional 1 pt white 62 % strike.

**Toggle / Stepper / Picker**
- Toggle: capsule track white 16 % (off) / white 34 % (on) with a solid white knob. Never the system green.
- Choices (who, when, repeat): a Filter Chip Row using outlined glass chips; mark the chosen one with white 22 % fill + solid white 1 pt outline + white label — **not** a second white capsule when the screen already has its Primary Capsule.

## 5. Layout Principles

### Spacing System
- Base unit 2 pt; working scale: 3, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24
- **Text margin 24 pt**: screen title, subtitle, chip row, section heads, primary capsule
- **Card margin 16 pt**: veils and pictures sit 8 pt wider than the text column on each side (a carousel's first tile may start at 24)
- Inside a stack: 3–4 pt between kicker / title / caption; 14 pt between a thumbnail and its text; 16 pt between a card header and its chart
- Between blocks: title block → chips 16–18; chips → first card 20; section head → its content 14; card → card 10; unrelated groups 20–24
- Padding: wide veils 20; small tiles 14; rows 10 vertical with 10 leading / 18 trailing

### Grid & Container
- Single column. Wide veils span the full width minus 16 pt margins; small tiles split it in three (or two) with 10 pt gutters.
- The vertical order of a root screen: title block → chip row → hero (laurel figure, or section head + feature carousel) → wide card(s) → stat tile row → tab bar.
- The vertical order of a pushed screen: header row → hero picture → centred title + subtitle → wide card → stat tile row → pinned primary capsule. On an edit screen the field tiles (when / who) come straight after the title block, then notes, then grouped lines.
- When a root screen carries both a laurel hero and list rows, the rows give way: three rows of ≈ 90 pt are fine.
- **Fill the height.** Let the picture, the chart card or the rows stretch (`maxHeight: .infinity`) so the last veil ends 14–16 pt above the tab bar or the pinned capsule. A half-empty screen is off-style; so is a floating card in the middle of bare gradient.

### Whitespace Philosophy
- **Soft, not sparse**: stillness comes from one material and one colour, so the layout can be dense — six 100 pt rows on a screen is normal.
- **The ground shows only in the gaps and around the title**: 10 pt seams of pure gradient between veils, and the open header area where the bloom is visible.
- **Left by default, centred for the hero**: lists, cards and headers are left-aligned; only the laurel figure and a detail screen's title block are centred.

### Border Radius Scale
- Thumbnail (18 pt): row thumbnails
- Tile (22 pt): stat tiles, fields
- Card (24–26 pt): summary card 24; wide cards and list rows 26
- Picture (28 pt): feature tiles, hero pictures
- Capsule (full): chips, primary capsule, bars, progress tracks, reflection dashes
- Circle: glass icon buttons, avatars, check circles, dots
- All corners use the continuous (squircle) style. Nothing is square — not even chart bars or line caps.

## 6. Depth & Elevation

Fathom Veil has no shadows at all. Depth is three sheets of the same water.

| Level | Treatment | Use |
|-------|-----------|-----|
| Ground (0) | Gradient + bloom + undertow | The screen itself; titles, chips and the laurel hero sit directly on it |
| Veil (1) | White 10 % + fading keyline | Cards, rows, tiles, fields, idle chips, glass buttons (12 %) |
| Lifted Veil (2) | White 17 % + same keyline | The current row/card only |
| Picture | Opaque drawing + white 16 % outline | Feature tiles, hero pictures, thumbnails |
| Solid (top) | Opaque white, navy text | The one capsule; chart peaks and dots |
| Bar | `#20427F` 94 % + white 12 % top hairline | Tab bar |

**Shadow philosophy**: none. No drop shadows, no glows around cards, no background blur or system materials — translucency over the gradient and the top-lit keyline do all the work. The only glow in the system is painted *inside* pictures (the halo round the sun or moon) and the 18 pt halo of a chart's current point.

### Motion
- Slow and tidal: 300–450 ms ease-in-out for everything; nothing bounces, nothing overshoots
- Chip selection: the white fill cross-fades from the old chip to the new one over 250 ms
- Lists and cards enter with a 12 pt rise + fade, staggered 40 ms
- Charts draw once: the line traces left → right in 600 ms; bars grow from the baseline, the peak turning solid last
- Pictures may drift: water bands shifting ±2 pt on an 8 s loop, stars twinkling by opacity. Respect Reduce Motion.
- Haptics: soft impact on chip change and on the primary capsule only

## 7. Do's and Don'ts

### Do
- Paint the whole screen with the three-stop blue gradient plus the top-left bloom and bottom-right shade, under the status bar and home indicator
- Build every container as a veil: white 10 %, 1 pt keyline fading white 30 % → 7 %, radius 22–26
- Keep exactly one opaque white capsule per screen, with Navy Ink `#12305F` text
- Set all type in SF Rounded Regular / Medium, white, at 100 / 76 / 62 %
- Put a 12 pt tracked uppercase kicker above titles and figures
- Show numbers big in Medium with a smaller 76 % unit beside them
- Draw pictures in code as layered seascape vignettes with a mood palette, framed at r28 / r18 / circle
- Highlight one thing per chart in solid white; leave the rest at white 30–46 %
- Lift the single current item to white 17 %
- Let a chip row or carousel run off the right edge
- Fill the screen height; stack veils 10 pt apart
- Use PingFang SC for Chinese at the same sizes and weights

### Don't
- Don't use a flat, black, grey or violet background — and don't put a second gradient hue in the ground
- Don't make cards opaque, dark, blurred or shadowed; don't use system materials or the system tab bar / navigation bar
- Don't add an accent colour: no teal, gold, green "done", red "overdue", coloured tags or coloured avatars
- Don't put two white capsules on one screen, and don't fill large panels with solid white
- Don't use Semibold, Bold, Light, condensed, serif or monospaced type
- Don't use grey text — step white down by opacity instead
- Don't use square corners, sharp line caps, rectangular bars or hairline-thin 0.5 pt borders
- Don't use photographs, emoji, stock illustrations or oversized SF Symbols as pictures
- Don't let warm colour (peach, rose) escape the picture frames
- Don't scatter icons through rows and chips — icons live in the tab bar and the glass buttons
- Don't add chevrons, separators or badges to veil rows
- Don't leave a screen half empty or centre a lone card in the gradient

## 8. Responsive Behavior

### Device Sizes
| Device | Width | Key Changes |
|--------|-------|-------------|
| iPhone SE | 375pt | Text margin 20, card margin 14; hero figure 68; rows ≈ 88pt; feature tile peeks 64pt |
| iPhone 16/17 | 393pt | Standard values |
| iPhone 17 Pro | 402pt | Standard values (reference) |
| iPhone 17 Pro Max | 440pt | Same sizes; pictures, charts and rows take the extra height |
| iPad | 768pt+ | Content column capped at 560pt and centred on the same full-bleed gradient; stat tiles stay three-up |

### Dynamic Type
- Titles, subtitles, row text and captions scale; kickers, chips, tab labels, axis labels and figures inside tiles stay fixed
- When a line would wrap, tighten with `minimumScaleFactor(0.85)` before truncating

### Flexible Heights
- Fixed: header, chip row (36), summary card, stat tiles, tab bar, primary capsule (56)
- Flexible: feature tiles, hero picture, chart card, list rows — they share out the remaining height

### Touch Targets
- Chips 36 pt tall with ≥ 44 pt hit height; glass buttons 42 pt (44 pt hit); rows are full-veil taps; tab items split the width equally; primary capsule 56 pt

### Safe Area Handling
- Ground: ignores all safe areas
- Top: content starts 4–6 pt under the safe area; no bar background
- Bottom: tab bar fill extends under the home indicator; on pushed screens the primary capsule is pinned with `safeAreaInset(edge: .bottom)`, 8 pt above the safe area, and content ends 16 pt above it
- Appearance: one appearance only. Pin `.preferredColorScheme(.dark)` so status-bar glyphs are white.

## 9. Agent Prompt Guide

### Quick Color Reference
- Ground gradient: `#175E91` → `#1B5290` → `#234685` (top → bottom)
- Bloom: `#3C8FC4` 42 % radial, top-left · Undertow: `#1C3379` 55 % radial, bottom-right
- Veil: white 10 % (current item 17 %) · Keyline: white 30 % → 7 % · Hairline: white 12 %
- Chip idle: white 10 % fill + white 28 % outline · Glass button: white 12 % + white 26 % outline
- Text: white · white 76 % · white 62 % (kickers) · white 58 % (idle tabs)
- Capsule: `#FFFFFF` with text `#12305F`
- Ornament: Pale Ice `#D7F0FF`
- Tab bar: `#20427F` 94 % + white 12 % top hairline
- Picture scrim: clear → `#0B1F4C` 62 %
- Charts: white 30 % bars / white 46 % line / solid white highlight

### Reference Implementation (SwiftUI)
```swift
func rf(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    .system(size: size, weight: weight, design: .rounded)   // .regular and .medium only
}

struct Ground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x175E91), Color(hex: 0x1B5290), Color(hex: 0x234685)],
                           startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Color(hex: 0x3C8FC4).opacity(0.42), .clear],
                           center: UnitPoint(x: 0.12, y: 0.0), startRadius: 0, endRadius: 430)
            RadialGradient(colors: [Color(hex: 0x1C3379).opacity(0.55), .clear],
                           center: UnitPoint(x: 0.92, y: 1.04), startRadius: 0, endRadius: 470)
        }.ignoresSafeArea()
    }
}

extension View {
    func veil(_ radius: CGFloat = 26, _ opacity: Double = 0.10) -> some View {
        background(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Color.white.opacity(opacity))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [.white.opacity(0.30), .white.opacity(0.07)],
                                                 startPoint: .top, endPoint: .bottom), lineWidth: 1)))
    }
}

// Kicker
Text("RIGHT NOW · FALLING").font(rf(12, .medium)).tracking(1.1).foregroundStyle(.white.opacity(0.62))
```

### Example Component Prompts
- "Build a Fathom Veil root screen in SwiftUI. Background: full-bleed vertical gradient `#175E91 → #1B5290 → #234685` plus a `#3C8FC4` 42 % radial bloom at the top-left and a `#1C3379` 55 % radial shade at the bottom-right. 6 pt under the safe area at 24 pt margin: title in SF Rounded 35 pt Medium white, subtitle 15 pt Regular white 76 %, a 42 pt glass circle button (white 12 %, white 26 % outline, 16 pt symbol) at the trailing edge. 18 pt below: a row of 36 pt capsule chips, 8 pt apart, running off the right edge — first chip solid white with `#12305F` text, the rest white 10 % with a white 28 % outline and white 90 % text. Custom tab bar `#20427F` 94 % with a white 12 % top hairline, 20 pt symbols over 11 pt Medium labels, selected white, idle white 58 %."

- "Create a Fathom Veil list row: a full-width veil (white 10 %, 1 pt keyline gradient white 30 % → 7 %, radius 26) at 16 pt screen margins, ≈ 100 pt tall, padding 10 leading / 18 trailing / 10 vertical. Leading: a 70 pt-wide drawn seascape thumbnail, radius 18, white 18 % outline. Then a stack 3 pt apart: kicker 12 pt Medium uppercase tracking 1.1 white 62 %, title 19 pt Medium white, caption 14 pt Regular white 76 %. Trailing right-aligned: value 19 pt Medium white over a 13 pt Regular 76 % word. Rows 10 pt apart; the first (current) row uses white 17 % fill and a full-white kicker."

- "Draw a Fathom Veil seascape vignette in a SwiftUI `Canvas`: horizon at 60 % height; sky gradient `#15306F → #3F66AE → #F0B49C`; ~22 small white stars; a cream `#FFF2D8` crescent moon at (70 %, 24 %) with a radial glow 4.6× its radius; a far headland from the right in `#13265A` at 62 % and a taller near headland from the left in solid `#13265A`; five water bands `#5C73B4, #2F539E, #24428B, #1B3479, #152A67` with gentle sine top edges stroked 1 pt white 10–22 %; a ladder of nine rounded cream dashes under the moon fading downward. Clip to radius 28 with a 1 pt white 16 % outline."

- "Build a Fathom Veil stat block: a wide veil (radius 26, padding 20) with a header — kicker left over a 27 pt Medium figure with a 15 pt Medium 76 % unit; a right-aligned pair of 13 pt lines — and a bar chart of capsule bars 7 pt apart in white 30 % where only the tallest is solid white; three 12 pt Medium axis labels in white 62 % (the one under the peak in white). 10 pt below it, three equal veils (radius 22, padding 14, 10 pt apart), each: kicker, 27 pt Medium figure + small unit, 13 pt Regular 76 % note."

- "Create the Fathom Veil laurel hero: centred on the bare gradient, two mirrored laurel sprays (62 × 118 pt, Pale Ice `#D7F0FF`, 1.3 pt arc stem with nine pairs of almond leaves) bracketing a 76 pt Medium white number with a 19 pt Medium label tight beneath it; 8 pt below, one centred 15 pt Regular white 76 % sentence."

- "Build a Fathom Veil detail screen: header row with two 42 pt glass circle buttons and a centred 17 pt Medium title; a drawn seascape hero picture (radius 28, 16 pt margins, ≈ 1/3 of the height); centred 32 pt Medium name and 16 pt Regular 76 % subtitle; a wide veil with a kicker, a right-aligned 14 pt Medium note and a line chart (white 46 % 1.6 pt line, white 16 % → clear area, one segment in solid white 4 pt with a white 34 % column under it, 12 pt axis labels); a row of three radius-22 stat tiles; and, pinned 8 pt above the bottom safe area with 24 pt margins, a 56 pt solid white capsule with 18 pt Medium `#12305F` text. No tab bar, no white chip on this screen."

### Iteration Guide
1. Ground is the blue gradient `#175E91 → #234685` with a lighter top-left bloom — if the screen looks navy-black, flat or purple, it is wrong
2. Every container is a veil: white 10 %, fading 1 pt keyline, radius 22–26 — never opaque, never shadowed, never blurred
3. Count the white capsules: exactly one per screen (selected chip, or pinned action), text `#12305F`
4. Type is SF Rounded, Regular and Medium only, all white at 100 / 76 / 62 % — no bold, no grey, no colour
5. Kicker above, Medium title or figure, Regular 76 % line below — the three-line stack repeats everywhere
6. Figures are large Medium with a smaller 76 % unit on the same baseline
7. No accent hue and no status colours; one solid-white highlight per chart, the rest translucent
8. Pictures are drawn seascape vignettes in r28 / r18 / circular frames — the only home for warm colour
9. Cards sit at 16 pt margins, text at 24 pt; veils stack 10 pt apart and fill the screen down to the bar
10. Tab bar is a flat `#20427F` strip with a white hairline; pushed screens swap it for the pinned white capsule

### Known Gaps
- Only the dusk-blue appearance is defined; there is no light / daytime variant.
- Sheets, alerts, keyboards, empty and error states are not specified — build them from veils on the same ground (a sheet is the ground gradient with r28 top corners and a white 12 % hairline).
- The Forms & Editing components are extensions in the same material rather than observed screens.
