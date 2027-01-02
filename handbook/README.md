# The slick handbook

slick's documentation: one Svelte app, made into one HTML file that opens on its own.

| Folder | What it holds |
|---|---|
| `src/chapters` | The words, one Markdown file for each of the 44 chapters. `::figure Name` places a figure, `::why id` a reason, `[[term]]` opens the glossary |
| `src/figures` | One component for each figure |
| `src/ui` | What the figures are made of: steps, chips, the Construct, the channel, playing a run |
| `src/parts` | The stand-in components, each with its manifest. None of them is real |
| `src/lib` | The book's order, building and playing flows, the glossary, and `reasons.ts`: each choice with its reason and price, shown in its chapter and all together in "The choices, and their price" |
| `src/code` | The program of "slick in code" in three languages, with its flow and manifests |
| `kernel` | slick itself, built for the browser from `crusts/wasm`. Not committed: `bun run kernel` makes it |
| `tools` | `walk.js` presses every control, `show.js` puts figures side by side, `check.ts` runs the programs |

The figures run slick. Those that only draw say so underneath.

```bash
bun install --frozen-lockfile
bun run kernel       # needs wasm-pack and the wasm32-unknown-unknown target. Again after any change to slick
bun run dev          # look at it, on port 6330
bun run build        # dist/index.html, the whole book in one file
bun run check        # the types
bun tools/check.ts   # the three host programs; give it a folder to run printed ones too
```

`tools/check.ts` needs the Python binding built in `crusts/python/.venv` (`CONTRIBUTING.md`). After a change, walk the
book in a browser with `tools/walk.js`, whose first lines say how.
