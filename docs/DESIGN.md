# Design

Product: a menu bar app that maps trackpad gestures to actions. Audience and setting: Mac users at their desk, opening the settings window rarely, the first time to explore what is possible, later to change one gesture. Mode: operate.
Character: calm, precise, tactile. Boldness is spent in one place: the trackpad drawings, which move the way fingers do.

## Colour (by role, light / dark)

System colours only, so the user's accent colour, Increase Contrast and both appearances come for free.

- canvas: window background (system) / same
- surface: grouped form rows (system `.background` in a grouped Form) / same
- text, text-secondary, text-tertiary: `.primary`, `.secondary`, `.tertiary`
- accent: the user's accent colour (`.tint`), for selection, switches and the active step of the editor sentence only
- trackpad: `.quaternary` fill with a `.tertiary` hairline; fingers `.primary`; finger trails `.primary` at 18 % opacity; the corner or edge zone and the title bar in the drawings use the accent at 20 %
- warning: `.orange` with the triangle symbol, for clashes with macOS gestures and approval waits
- danger: `.red` with the octagon symbol, for an invalid config file only

## Type

System font. Roles: window title (system), sidebar (system list style), row title 13 pt regular, row subtitle 11 pt `.secondary` (`.subheadline`), editor sentence 15 pt (`.title3`), section header `.headline`, captions `.caption` only for the drawing's live caption. Tabular figures where finger counts line up.

## Space and shape

Spacing scale 4 8 12 16 24. Inside a row 8, between rows the Form's own spacing, between sections the Form's own spacing. Drawing sizes: row 44 x 30 pt, menu 28 x 19 pt, editor stage 300 x 190 pt. Radii follow size: drawing small 5, large 16; chips 4. No custom shadows; the sheet and menus use the system's.

## Motion

- Drawings loop one gesture every 2.2 s, decelerating (ease-out cubic). Rows animate only while the window is key and the row is visible; with Reduce Motion each drawing shows one still frame at the gesture's key moment (fingers mid-swipe, pressed ring for force clicks).
- Live fingers in the editor follow the trackpad at frame rate with no smoothing, because they are data.
- State changes (switches, sentence tokens) use the system default animation; nothing bounces.
- The feedback label near the pointer fades in over 120 ms, stays 900 ms, fades out over 200 ms.

## Do / Don't

- Do describe a gesture in words a person says ("Swipe right with 5 fingers, then down"), never with ids.
- Do show where a gesture works (title bar, Dock icon, menu bar) in the drawing and the subtitle.
- Do keep beginner surfaces short: the sentence editor, the main switches in General. Everything else sits behind Show Details or an Advanced section, never removed.
- Do mark ideas (presets switched off) by their off switch and dimmed drawing only, not with badges.
- Don't put a card inside a card, or a border around a drawing in a row.
- Don't use colour alone: a clash has the triangle and words, an off row has its switch.
- Don't animate anything that is not a gesture.
- Don't name a menu or button by the system concept ("Binding"); say gesture and action.
