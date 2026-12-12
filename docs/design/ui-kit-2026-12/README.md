# Homizi UI kit and screen designs (December 2026)

These are the approved phone designs from the "Homizi starting designs" artifact:
one UI kit board and 93 screens, covering every page and every question in the app.

- `UIKit.dc.html`: colours, type, buttons, fields, choice chips, Home header,
  categories, banner, listing card, rows, step bar and bottom navigation.
- `A*` start and sign in · `B*` browse · `C*` priorities · `D*` guided search ·
  `E*` interest, chat and visits · `F*` roommates · `G*` likes and saved ·
  `H*` profile and settings · `I*` rent tools · `J*` owners ·
  `K*` property partners · `L*` PG owners and shared rooms.
- `generator/`: the Python that writes these files (`kit.py` holds the shared styles).

Rules the designs follow:

- HomiziColors only. Filled orange uses `primary` (#D63E12) with white text.
  Logo orange (#F75620) is for accents and icons. Never text on yellow.
- Listing and roommate cards have no round icon buttons. Cards open on tap;
  roommates use swipe plus the Skip and I'm Interested text buttons.
- One Back button per page and a confirmation screen at the end of each flow.

Photos in these files point at the artifact's uploads (`/_blob/...`), so they
show only inside the artifact viewer.
