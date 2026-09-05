# XueTangJiLu V2 UI exports

This directory contains generated PNG exports from `../ui-v2-design-board.html`.

Expected overview exports:

- `design-system-overview.png`
- `iphone-core-flows.png`
- `iphone-settings-and-states.png`
- `ipad-flows.png`
- `widgets.png`
- `watch-and-intents.png`
- `all-surfaces-overview.png`

Each of the 37 elements carrying `data-screen-id` in the HTML design board is also exported as an individual PNG using the same ID as its filename. The overview images are cropped from the same 1920 x 1200 desktop render; individual exports preserve each card's measured layout dimensions.

The PNG files are generated artifacts. The HTML file and the three V2 Markdown documents are the editable sources of truth.
