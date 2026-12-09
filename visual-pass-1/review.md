# Visual beta pass 1: Skyharbor review

This review looks at visuals only. It is based on the 80 stills in this folder; numbers are file prefixes.
Gameplay was not tested. Anything that looked like a gameplay problem is listed at the end for the manager or gameplay tester.

## Things that don't make sense, or look broken

1. **Patterned debris in the sky** (31-40, the overhead maps). Hundreds of small dark inverted-cone rocks float around every island. They sit in neat dotted lines and rectangles, which look like leftover placement grids, not natural debris. This is the biggest clutter in every wide view. Suggestion: thin them out a lot, scatter them randomly, and keep them away from walkways.
2. **Giant yellow spike on the viaduct path** (04, 51). A tall golden cone or lance stands in the middle of the walkway at the plaza entrance, and nothing explains what it is. Suggestion: remove it, or turn it into a readable landmark such as a lamp, a beacon, or a sign post.
3. **Cars parked on the Lantern Bridge** (48, 49, 50). Red hover-cars sit on a pedestrian bridge with their exhaust jets burning. Suggestion: move them to a pad or a road, or turn the jets off while they are parked.
4. **Too many fires and smoke columns in calm areas** (02, 05, 16, 42, 76, 79, 80). Burning barrels and fires sit inside shops and next to benches, and smoke plumes rise from almost every island. A busy, friendly harbour looks as if it is on fire. Suggestion: keep the fires in the junkyard and the Crane Yard, and cut the smoke plumes in the plaza, the terrace and the docks by about half.
5. **Signs blocked or cut off.**
   - The robot statue over the Gullwing Freight front covers "OFF-WORLD BOARDING" (56), and a white pillar and a lamp block the boarding steps (57).
   - The Crane Yard banner reads "...RIES // CRANE YARD" from the gate approach (25).
   - "BAY 2" is clipped at the edge of the Depot 7 wall (59).
6. **Balloon clusters at head height** (53, 54). Big pink and green balloon bunches fill the Spice Bazaar lane at eye level and block the view down the market.
7. **The cloud floor reflects like water** (41, 66, 79, 80). The cloud layer shows a mirror image of the islands and their undersides, so the sky looks like a lake. Suggestion: lower its reflectivity or roughen it.
8. **Litter on the plaza floor** (05, 06). Flat cardboard and paper squares, a lone stool, a traffic cone and grass tufts growing out of the cobbles make the main plaza look unfinished, not lived-in.
9. **Backs of billboards face the play space** (71). A large plain brown billboard back is the main thing you see when you look out from the terrace edge. Suggestion: put art on both faces, or turn it around.
10. **Distant skyline repeats** (70-75). The background towers are the same few striped cylinders copied many times, and the repetition is obvious in every sky view. Suggestion: vary their heights, colours and caps, or add 2-3 more tower shapes.
11. **Too many tutorial boards in story spaces** (16, 20, 48, 53, 79). "SWING: PRESS HOOK…", "POP LINE…", "DOUBLE JUMP…", "LONG JUMP…" and "UPDRAFT FANS…" boards stand all over. They are fine near their mechanics but pile up in shot. Suggestion: make them smaller, or merge them into one style of small post.
12. **Dark, cramped container canyon** (10, 58). Pier A's container corridor is very dark and the walls fill the frame. Suggestion: add a light, or open one wall so the player can see where to go.

## Things that work well
- The Rusty Kettle, Market Terrace gate, Skyline Cableway station and Dock Plaza signage read clearly (07, 48, 63, 51).
- The Crane Bot arena framing (29, 69) and the Roof Gardens greenery (18-20, 62) look strong and on-theme.
- The OUTBOUND pile with the Rusty Kettle sign (67) tells its story at a glance.

## For the manager / gameplay tester (not visual)
- Enemy bots still appear on the docks and in the Crane Yard arena when the game is run with `--no-bots` (09, 11, 12, 29, 30).
- The yellow spike on the viaduct (item 2) may also be a collision obstacle on the main route. It needs a walk-through check.
