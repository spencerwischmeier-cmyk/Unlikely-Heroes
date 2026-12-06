One file per Skyharbor area. See ../areas.gd for the hooks (`build(L)`, `traversal_cases(moves)`).

Build order: the area files (and the area builders in level_skyharbor.gd) build at their ORIGINAL coordinates;
then `layout/spread.gd` moves each area out from the Dock Plaza (Junkyard south, Terrace + Gardens west, Docks
east, Mast north-east, Crane Yard + causeway north). Files whose names start with a "late" prefix run after that,
in final coordinates:

- `w_routes.gd`  the transition routes between areas (tram viaduct + Scrapline Halt + Sorting Works in the
  Junkyard, lantern bridge, freight gangway, freight approach, cableway, balloon line, dish rail)
- `w_junk_opening.gd` the first minutes polished: the yard fight's waves and teaching cards, Lucky Clank and the tram-roof
  stash at Scrapline Halt, the plaza reveal over the Scrapline gap (live parts in `junkyard/junk_opening.gd`);
  `--no-junk-polish`, `--no-junk-fight-polish`, `--no-junk-discoveries`, `--no-plaza-reveal`
- `w_plaza_polish.gd` the Dock Plaza and Cargo Docks polished for a first-time player: fight waves that wait for
  the arrival lines, "Clear the bots off ..." objectives, no plaza banter over the drum chase, and four finds (the
  Tootle Cart, the clock-gallery lookout, the sky-fish weigh-in scale, the stowaway's shelf on Pier A; live parts in
  `plaza/plaza_polish.gd`); `--no-plaza-polish`, `--no-plaza-fight-polish`, `--no-plaza-discoveries`
- `w_terrace_polish.gd` the Market Terrace and Roof Gardens polished for a first-time player: a terrace objective that
  no longer repeats the lift ride, waves that wait for the arrival lines, "Clear the bots ..." objectives, the
  double-jump / glide / hook-swing tips moved to where they are needed, and four finds (Auntie Cog's steamer, the
  pepper sack, the topiary roller, the koi feeder; live parts in `terrace/terrace_polish.gd`); `--no-terrace-polish`,
  `--no-terrace-fight-polish`, `--no-terrace-discoveries`
- `w_yard_polish.gd` the Relay Pylon (Crew Chief), Hold the Gate and Container Row polished for a first-time player:
  waves that wait for the arrival lines and Grudd's PA, "what to do here" objectives, the gate's lines in order, a
  mid-point breather in Container Row (story.gd `breather_wave`), rebalanced waves, and five finds (the lineman's
  test phone, the storm-perch lookout, the gate punch clock, Unit Forty-Two, the suggestion box; live parts in
  `yard/yard_polish.gd`); `--no-yard-polish`, `--no-yard-fight-polish`, `--no-yard-discoveries`
- `x_sky_polish.gd` Dodger's launch, the Wind Turbines and the Signal Mast polished for a first-time player: the
  turbines banner no longer replaces the docks' clear banner, no "ride the rail" before the first breaker, squads that
  wait for the cast to finish (`systems/sky_zones.gd`), dish-deck guards that wait for the arrival lines (story.gd
  `guards_wait_cue`), step-by-step objectives (`progress_texts`, `progress_last`), far breakers' and the spire crank's
  beacons on the way in (`systems/wayfinding.gd`, a switch's `via`), three finds (the crash board, the turbine crew's
  card game, the request-line radio) and gulls by the breakers (live parts in `sky/sky_polish.gd`); `--no-sky-polish`,
  `--no-sky-fight-polish`, `--no-sky-discoveries`
- `x_encounters.gd` the mid-game encounter mix (Pier A's lane rush past the hanging crate, the first turbine's ground
  jammers, the terrace's welder opener, the gardens' last wave split in two beats, volt drums on Pier C; story.gd `at`
  drop marks, hazards.gd `hazard_extra`); `--no-encounter-mix`, `--no-mix-docks|turbines|terrace|gardens|drums`
- `y_late_flow.gd` the late-game encounter flow (Container Row: a Plated Roller opener round the magnet crane, waves
  that drop further down the Row each time and end at the arena catwalk with a bigger last wave, the Crane Bot's roar as the final wave lands,
  a pit stop by the arena gate before the boss; story.gd `at` drop marks); `--no-late20`,
  `--no-l20-row-open|row-push|row-final|row-roar|pitstop`
- `y_mast_flow.gd` the Signal Mast fights and touches (mast22): the Relay Pylon opener lands round the cable junction with a
  Plated Roller, the dish deck's cranks each bring a different squad (a Plated Roller under two hornets, then two hornets on
  the spire climb), the mast loudspeaker's "shift two" call on the pylon top, Dodger's voiced Container Row pit stop
  line, and the yard's ambient PA held back until the dish is aligned; `--no-mast22`,
  `--no-m22-pylon|dish|mastpa|pitline|yardpa`
- `w_locks36.gd` the gadget locks (scripts/level/gadget_locks.gd, systems/gadget_locks.gd): the Savings & Loan vault on the
  Dock Plaza, padlocked for the Pulse Key, with a barred window onto its Pink Slip Page and Chrome Nibs; `--no-locks36`,
  `--lock-test`, `--at=vault|vault_window`
- `w_secrets.gd` optional traversal secrets (wall-kick flue, slide-under sign, twin-line rail hop, pop line),
  each with a cache and a washer; `--no-secrets` leaves them out
- `x_react44.gd` reactive props (react44): cans, buckets, scrap and cones that tumble when Vesk dashes or lands, lanterns, bells
  and banners that swing, grass and shrubs that bend, puddles that splash, drums and sheets that ring when shot, a vending
  machine that drops a can; placed on the real floor in the Junkyard, Market Terrace, Roof Gardens and turbine piers (live parts
  in `react/react44*.gd`); `--no-react44`, `--react-test`, `--react-log`, `--react-shots=<prefix>`
- `x_chaos.gd`   panic leftovers scattered inside the areas (`layout/scatter.gd` checks each against the geometry)
- `y_ground.gd`  per-area floors and clutter
- `y_terrace_look.gd` the Market Terrace look (tile mosaics, light pools, Parasol Lane, lantern crown, planters,
  flower cart) and the Rooftop Run (spring awning, ladder ledge grab, Lantern Line), `--no-terrace-look`,
  `--no-rooftop-run`
- `x_geo23.gd` collision and fall QA fixes found with `systems/zz_geo_probe.gd` (`--geo-probe` sweep, `--geo-log`,
  `--gp-gates`): Signal Mast dish deck (bridge rails at the spiral catwalk corner, a boom bar over the locked dish
  rail, the fourth-ledge catch), Roof Gardens edge hedges and a boom bar on the Gardens Express mouth, Pier A's rail
  mouth and dead west gap, the Dock Plaza lift gate and arch edges (`level/rail_bar.gd` is the boom bar); `--no-geo23`
- `x_geo26.gd` collision and fall QA, second pass (the probe now steps physics at the real rate and pre-screens clear
  runs, so `--gp-islands` covers every island, route deck and sky-route station): Dock Plaza north slots beside the
  approach walkway railed and the clock balcony plinths made one round collider each, Market Terrace edge stalls backed,
  Pier B and Pier C railed (gaps where rails, hooks, the lift, a pickup or a neighbouring deck meet the edge), raised
  guard sections behind climbable props at railed drops, lift gates on the Relay Pylon's lift gap and the Crane Yard
  gate island's pallet gap, the Signal Mast fourth-ledge catch rails shown at their collider height, lift gates in step
  with their lift; `--no-geo26`
- `x_geo_edges28.gd` fight-area edges, third pass (edges28): Signal Mast gallery railed (open at the catch-ledge hop
  and the landing's top step) with a rail on the control hut roof, Scrap Heap and Hull Dock rope rails (the plank
  bridges' look; open at the bridges, the walk to the Sorting Works and the junk raft's long jump), Pier B/C grind-rail
  mouths cut to 2.8 m, and the Crane Yard pallet and Relay Pylon lift wait at their stops so their gates stay up
  longer; `--no-edges28`
- `x_phone29.gd` phones only: the railing pieces of the geo23/geo26/edges28 passes merged into one mesh per material per
  32 m cell per root (junkyard rope rails before the kitbash retrofit, with a world-mapped fibre texture), so they
  neither sit in memory as ~780 nodes nor cost a draw each; `--no-rail-merge`, master `--no-phone29`
- `y_life43.gd`  ambient life for the Dock Plaza and Cargo Docks (life43): chatting pairs, a bun cart, a sweeper, ladder workers,
  a kid and pet at play, an angler, a cargo hoist, a sky ferry that moors and swaps passengers, flags in the wind, gulls; calm
  routines return when the area is liberated; data per level in `level/life/life_data.gd`; `--no-life43`
- `zz_panic.gd`  citizens, air traffic, evacuation, sirens
- `zz_wayfind.gd` wayfinding route cues: painted chevrons, bunting, amber glints on hooks/rail starts (no colliders;
  the beacons and Dodger's glance live in `systems/wayfinding.gd`), `--no-wayfinding`
- `zzz_perf.gd`  draw distances for small pieces

Code that keeps its own world positions written for the old layout converts them with `Spread.at(pos)`.
- `w_side_jobs.gd` five optional side jobs (layout + still dressing; logic in `systems/side_jobs.gd`), `--no-challenges`
Flags: `--no-spread`, `--no-chaos`, `--no-cull`, `--layout-map=<png> [--map-box=x0,z0,x1,z1] [--map-px=2]`.
- `w_zlook47.gd` look47: Mast fascias/braces/guy wires, aviation lamps, turbine paint and idle spin, pier support legs, route blink lamps and service lines (scripts/level/look47/), `--no-look47`.
