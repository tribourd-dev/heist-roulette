# Grand Bank walkthrough (optional dev tool)

A single HTML file anyone can open in a desktop browser to walk round the Grand
Bank without the game: the real level mesh (layout seed 0, with the texture
pack's finishes) and its box colliders, a simple walking controller, a floor
plan, and shortcuts to each storey. Gates are left open for looking round.
It is for sharing the architecture (reviews, the owner, artists); it is never
shipped and nothing in the game depends on it.

Two steps:

1. **Export** (Godot only, no npm): a GLB of the level plus `bank.json` (colliders,
   rooms, signs, lights).

   ```sh
   source tools/lib.sh
   mkdir -p /tmp/grand-bank-tour
   "$(godot_bin)" --headless --path . --script tools/export_grand_bank_tour.gd -- /tmp/grand-bank-tour
   ```

2. **Pack** (Node.js + npm): bundle `tour.js` with three.js and inline the GLB.
   Install **outside the repo**, without install scripts:

   ```sh
   cp -r tools/grand_bank_tour /tmp/gb-tour-pack
   cd /tmp/gb-tour-pack
   npm install --ignore-scripts
   node pack.mjs /tmp/grand-bank-tour /tmp/grand-bank-tour/Grand-Bank-Walkthrough.html
   ```

Dependencies (`package.json`, pinned exactly): `three` 0.186.0 (MIT; its licence
is appended to the HTML) and `rolldown` 1.2.10 (MIT). See `docs/DEPENDENCIES.md`.
The result is large (about 25-30 MB: the mesh is base64 inside the page).
