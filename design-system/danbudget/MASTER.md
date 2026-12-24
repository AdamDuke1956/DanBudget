# DanBudget Design System (Warm Clarity — Senior-Friendly Edition)

Generated and curated with `ui-ux-pro-max` (**Accessible & Ethical** + **Minimalism & Swiss Style** + **Soft Bento Cards**).

## Design Principles
1. **Warm Clarity over Translucent Glass:** Replace low-contrast translucent dark glass and glowing neon blobs with warm alabaster surfaces (`#F6F3EC` Light / `#10151C` Dark) and crisp, solid bordered cards.
2. **WCAG AAA Contrast:** Primary text >= 14:1, secondary text >= 7:1, interactive controls and borders >= 3.5:1 in both Light and Dark themes.
3. **Senior-Friendly Readability:** Larger default type scale (15.5px body, 14px supporting text, 20px section headings, tabular RM amounts) plus a built-in **Text Size** toggle (`Standard`, `Large`, `Extra large`) that composes cleanly with OS Dynamic Type.
4. **Generous Touch Targets:** Primary CTAs 54dp+ tall, filter pills 44dp+ tall, stepper controls 44x44dp, bottom navigation 64dp+ tall with clear active pills and readable labels.
5. **Calm, Purposeful Motion:** Gentle spring entrances, tactile press confirmation, smooth counter interpolation, and celebratory save feedback — strictly honoring `MediaQuery.disableAnimationsOf(context)` for reduced-motion users.

## Color Tokens
### Light Mode (Warm Paper — Default)
- Background: `#F6F3EC` (Warm Alabaster — avoids harsh pure-white glare)
- Card Surface: `#FFFFFF` with `#D5CDC0` crisp border
- Inset Surface: `#EDE8DF`
- Primary: `#0E6251` (Deep Trust Emerald, 7.6:1 contrast with `#FFFFFF`)
- Accent: `#1D4ED8` (Clear Cobalt, 6.7:1 contrast with `#FFFFFF`)
- Text Primary: `#161B22` (16.4:1 contrast)
- Text Secondary: `#4A5568` (7.3:1 contrast)
- Success / Warning / Danger: `#157347` / `#9A5500` / `#B91C1C`

### Dark Mode (High-Contrast Slate)
- Background: `#10151C`
- Card Surface: `#19222C` with `#364556` visible border
- Inset Surface: `#23303E`
- Primary: `#5EEAD4` (11.4:1 contrast on card)
- On Primary: `#042622` (12.8:1 contrast)
- Accent: `#7CC4FA` (8.8:1 contrast on card)
- Text Primary: `#F8FAFC` (15.6:1 contrast)
- Text Secondary: `#C2CCD8` (9.8:1 contrast)
- Success / Warning / Danger: `#6EE7A8` / `#FCD34D` / `#FCA5A5`

## Typography
- Font Family: `Plus Jakarta Sans` (bundled offline for instant crisp rendering)
- Tabular figures enabled on all currency and numeric counters.
- Generous line heights (`1.45`–`1.50`) and open letter spacing.
