# DaoMaiVM UI design system

DaoMaiVM uses a native DaoMaiUI dashboard, with a visual language inspired by
well-established desktop design systems while keeping the product's own labels,
icons and behavior. No external product name is used in the application UI.

## Design decisions

| Concern | DaoMaiVM rule | DaoMaiUI primitive |
|---|---|---|
| Window anatomy | fixed header/menu/tab chrome; scroll only the active content region | rows, tabs, scroll |
| Main navigation | Manager is always first; VM tabs remain the working set | tab bar with add/close/move/menu |
| VM discovery | Navigator search filters VM names case-insensitively and shows an empty state | `dk_search_field` + filtered selectable rows |
| Dense workspace | VM navigator and VM detail are separate responsive panes | `dct_splitter_begin` / `dct_splitter_next` |
| Rhythm | use a 4 px base rhythm; common gaps 8/12/16/24 px | DSS padding/margin, grid gap |
| Surfaces | one page surface, one raised card surface, one selected surface | DSS `app-window`, `card`, `:checked` |
| State | running/paused/stopped/error must be visible through text plus color | chip/badge and accessible label; navigator summary |
| Actions | primary action is singular per pane; destructive actions live in context menu | button kinds and context menu |
| Typography | proportional TrueType on Windows, bundled permissive fallback for other hosts | `UiStyle.set_fonts_px`, font family follow-up |
| Icons | use the bundled Lucide-compatible icon mapping, never Unicode substitutes | `DK_ICON_*`, icon font |
| Accessibility | every icon-only action gets a tooltip and every state has text | tooltip, label, focus ring |
| Performance | virtualize long VM lists and bound logs; no per-frame image duplication | `dvw_list`, bounded log ring |

## Required dashboard shape

```text
┌──────────────────────────────────────────────────────────────┐
│ brand · workspace                         search · settings  │
│ status chips                                                   │
│ File  VM  View  Help                                           │
│ Manager · VM A · VM B                         +               │
├───────────────────────┬──────────────────────────────────────┤
│ VM navigator           │ selected VM                          │
│ search/filter          │ overview · console · logs            │
│ status + network       │ storage / runtime / access cards     │
│ right-click actions    │ primary lifecycle actions            │
└───────────────────────┴──────────────────────────────────────┘
```

The split is responsive and user-resizable; it must not be implemented with
hard-coded screen coordinates. At narrow widths the navigator may collapse to
a rail or drawer, while the selected VM remains usable.

## Reference principles

The implementation follows the same broad principles documented by major
platform design systems: fluid layouts with a consistent spacing grid, a
navigation region separated from content, and sidebars that can collapse when
space is constrained. These are design references, not runtime dependencies:

- [Fluent 2 layout](https://fluent2.microsoft.design/layout)
- [Apple Human Interface Guidelines: sidebars](https://developer.apple.com/design/human-interface-guidelines/sidebars)
- [Material layout guidance](https://m2.material.io/guidelines/layout/units-measurements.html)
- [Carbon spacing](https://v10.carbondesignsystem.com/guidelines/spacing/code/)

## Port gates

The design-system wave is not complete until the native Windows build has
runtime screenshots for Manager, VM detail, Console, Logs, and context menu;
each screenshot must show the intended pane hierarchy and all visible controls.
Linux has a source-level X11 adapter and a DaoMaiVM Manager shell, but remains
an integration gate until a real X-server smoke and a published package are
available. macOS remains a framework-capability gap until DaoMaiUI publishes a
native Cocoa adapter.
