# UI controls: dropdowns, selects, menus, popovers

Detail for the UI rules in `AGENTS.md`. Read it before building or reviewing any trigger with a chevron or any panel that opens from a trigger: select, dropdown, combobox, menu, popover, date picker, tooltip.

These controls are where generated UI goes wrong most often: the chevron sits off-centre or on top of the text, and the panel opens in the wrong place. Both are geometry problems, so both are checked by measuring, never by looking at a screenshot.

## First choice: do not hand-roll it

1. The project already has a dropdown, select, or popover component: use it. Never build a second one beside it.
2. No such component: use the positioning the stack provides (the UI primitive library already installed, the native `<select>`, the Popover API with CSS anchor positioning, or a positioning library such as Floating UI). Ask before adding a dependency.
3. Hand-written `position: absolute` for a panel is the last resort, and then every rule below applies.

## The trigger and its chevron

| Rule | Why it breaks |
|---|---|
| The chevron is vertically centred on the trigger: its centre matches the trigger's centre within 1px | `top: 50%` without `transform: translateY(-50%)`, or an icon with its own line-height |
| The chevron's distance from the trigger's edge equals the text's distance from the opposite edge (same horizontal padding) | A hardcoded `right: 4px` next to `padding-left: 12px` |
| Text never runs under the chevron: the trigger reserves space for it (padding on the chevron side = inset + icon width + gap), and long text truncates before it | `appearance: none` on a native `<select>` with a background-image chevron and no padding for it |
| In a flex trigger the chevron does not shrink or wrap: `flex-shrink: 0`, pushed to the end with `margin-inline-start: auto` | The icon squeezes or drops to a second line with a long label |
| The chevron does not swallow clicks: the whole trigger opens the panel | An absolutely positioned icon without `pointer-events: none` over a native control |
| One chevron only | A native arrow and a custom one both showing |
| The chevron reflects state (rotates or swaps when open) and uses the same icon set, size, and stroke as other icons | Mixed icon sets, or a chevron that never changes |
| Right-to-left layouts mirror it: use logical properties (`inset-inline-end`, `padding-inline-end`) | Physical `left`/`right` |

## The panel

| Rule | Why it breaks |
|---|---|
| **The panel is anchored to the trigger, not to the chevron, the icon wrapper, or the page.** Its start edge lines up with the trigger's start edge (or end with end, when the design says so) | The panel is a child of the chevron's wrapper, or the wrapper lacks `position: relative`, so it anchors to a distant ancestor |
| It opens directly below the trigger with one consistent gap (the project's spacing token, usually 4 to 8px), never overlapping the trigger and never floating far from it | `top: 100%` on the wrong element, or margins added twice |
| For a select or combobox, the panel is at least as wide as the trigger | A panel sized to its content, narrower than the field |
| It is not clipped: no ancestor with `overflow: hidden` or `overflow: auto` cuts it. If one exists, render the panel in a portal or the top layer | A panel inside a card, table cell, modal body, or scroll container |
| It stays inside the viewport: flips above when there is no room below, shifts inward at the screen edge, including at 375px | Fixed placement near the bottom or right edge |
| It stays attached to the trigger when the page or a container scrolls, and when the window resizes | Position calculated once on open |
| It sits above neighbouring content, and above a modal when opened inside one | An arbitrary `z-index`, or a stacking context created by `transform` on an ancestor |
| It scales or fades in from the trigger's side, not from its own centre | Default `transform-origin: center` |
| Keyboard works: opens with Enter, Space, or Arrow Down; arrows move; Escape closes and returns focus to the trigger; clicking outside closes | Mouse-only handlers |

## Measure it: the check that settles it

Open the page, open the control, and read the rectangles. Run it once on desktop and once at 375px, with the control placed near the bottom and the right edge of the screen as well.

```js
(trigger, chevron, panel) => {
  const t = trigger.getBoundingClientRect(), c = chevron.getBoundingClientRect(), p = panel.getBoundingClientRect();
  const style = getComputedStyle(trigger);
  return {
    chevronCentreOffsetY: +((c.top + c.height / 2) - (t.top + t.height / 2)).toFixed(1),   // expect 0, tolerance 1
    chevronInsetEnd: +(t.right - c.right).toFixed(1),                                       // expect = text inset start
    textInsetStart: parseFloat(style.paddingLeft),
    panelAlignStart: +(p.left - t.left).toFixed(1),                                         // expect 0
    panelGap: +(p.top - t.bottom).toFixed(1),                                               // expect the spacing token; negative = overlap or flipped above
    panelNarrowerThanTrigger: p.width < t.width,                                            // expect false for a select
    panelOutsideViewport: p.left < 0 || p.right > innerWidth || p.top < 0 || p.bottom > innerHeight,  // expect false
  };
}
```

Swap `left` and `right` for a right-to-left layout or an end-aligned panel. Report the numbers, not "looks aligned".

Then check by use: long option text, a long selected value, many options (the panel scrolls, the page does not), zero options, scroll the page while it is open, open it inside a modal and inside a scrolling table.
