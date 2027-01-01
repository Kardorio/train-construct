# Construction Train

**Place your railway blueprint. Let the construction train build it.**

Construction Train adds a dedicated railway workshop and a bidirectional construction train. It follows your planned network, clears its way, lays real rails from the end of the existing track, installs signals and stops, resupplies at its depot and returns there when the job is done.

Designed for expanding large railway networks and city blocks.

![A construction train builds a railway blueprint, installs signals and returns to its depot](https://raw.githubusercontent.com/Kardorio/train-construct/master/portal/gallery/construction-block-captioned-v3.gif)

## A complete workshop and train

Place the workshop on clear ground and rotate it with **R before placement**. It lays its own through track and creates its complete machine: **locomotive — materials wagon — locomotive**. Connect both ends to your railway network.

The workshop has a **100-slot inventory**, accessible manually or with inserters along its outer side. The materials wagon has 100 slots by default (**Construction wagon size** startup setting). Supply construction materials and compatible fuel through the workshop; at the depot, it loads the wagon and fuels both locomotives.

**Only one construction train per planet.** The train belongs to its workshop and works in both directions.

## Build while moving

The train travels on real track and lays the next planned rail when its active nose reaches the construction joint. It slows down for construction instead of stopping for every rail. The working head's grabber animates after a successful placement.

Rails take priority. Signals and stops are installed along compatible journeys or on a later pass. A signal that would prevent the train from leaving or returning is deferred. When materials run low, the train returns to resupply and continues the job.

## Clear the way

Before building a blocked rail, ramp or support, the train clears its footprint itself:

- it **places the planned landfill** under the track (the game plans it automatically when a blueprint crosses water);
- it **destroys cliffs** with cliff explosives carried aboard;
- it **cuts down trees and rocks**, and removes fish, items on the ground and plants marked for deconstruction. Wood, stone and other products (such as Pyanodon moss) go to the wagon and are unloaded into the workshop back home. Nothing is voided: when the wagon is full, the train goes back to empty it.

None of this is reserved: your robots can still do the same work, on the track or anywhere else. Buildings and vehicles remain obstacles: the blocked rail is set aside while the train builds elsewhere, and retried after 30 seconds twice, then every ten minutes. **Start** retries at once.

## Robots aboard the wagon

The materials wagon has an **equipment grid**, the same as the power armor's; a grid that another mod gives to the vanilla cargo wagon takes its place. Fit it with a power source and personal roboports, carry construction robots and the items they need, and they build the rest of your blueprint around the track: poles, lamps, walls…

- At the workshop, track materials are loaded first. Buildable items from the workshop stock (poles, lamps, robots…) then fill the remaining room and stay aboard between trips. They go back to the stock only when the track materials need the room.
- Rolling stock only sends its robots while stopped. The map setting **Stop for the wagon's robots every N rails** makes the train stop after that many rails and wait for its robots to come back (one minute at most). The smaller the value, the more is built along the way, and the slower the site goes.
- At **0**, the default, the train never stops for them: its robots only work during its other stops (signals, clearing, end of the job).

## See around the train

Like Pyanodon caravans, the construction train sees around itself: the area around it (about 160 × 160 tiles) stays visible live, even far from your radars. Watch the site and drive the train in remote view anywhere on the network.

## Choose what it builds

Independent filters control construction:

- Rails, on the ground or elevated.
- Ramps and supports, with the Space Age Elevated Rails mod.
- Rail signals.
- Rail chain signals.
- Train stops.
- Landfill and cliff explosives, shown once researched.

Only need rails and regular signals for your blocks? Enable those two categories. Excluded categories stay available to construction robots. You can also send the train to install only signals or stops on an existing connected network.

Each category has a separate loading target. Disabling a category keeps its target and the items already aboard. Landfill and explosives are loaded up to their target without delaying departure; when the site runs short, the train comes back for more.

## Reserve railway work for the train

An optional workshop setting reserves selected railway categories for the construction train **across the entire surface, for your force**. It is enabled by default when the workshop is placed. Robots already on their way may finish their work.

Disable this setting to let robots build those categories again. Categories excluded by the filters remain available to robots throughout. Reserved ghosts can still be removed with the **deconstruction planner**, filters included, even in remote view.

## Fuel, unloading and circuit networks

- Compatible locomotive fuels are supported, including modded fuels and item qualities. Fuel targets are measured in energy for each locomotive.
- When docked, the locomotives unload their burnt-fuel results, including **Pyanodon ash**, and the wagon unloads its site products (wood, stone…). Buildable items stay aboard for the wagon's robots. Remove them from the workshop with inserters. If storage is full, departure waits until unloading can finish.
- The panel's **Circuit** block sends, each on the red and/or green wire of your choice:
  - the workshop **stock contents**, including qualities, kept in sync with the building's native setting;
  - the **missing items**: for each active category, what is still needed to reach its target (stock and wagon counted), plus departure fuel and any shortage found on site. Handy to drive a supply train.
- Incoming circuit signals do not control the train.

## Research and recipe

Research **Railway construction machinery**, after **Automated rail transportation**.

The vanilla workshop recipe includes its train and internal track:

- 2 locomotives, 1 cargo wagon and 4 steel chests.
- 40 steel plates, 40 iron gear wheels, 30 electronic circuits and 15 rails.

With **Pyanodon Coal Processing or Industry**, research follows the pack's automated railway technology. The recipe uses 15 circuits; with **Petroleum Handling**, the 40 gear wheels become 40 small parts, tier 1. The vehicles retain their normal recipe costs from the installed pack.

## Settings and recovery

Workshop blueprints preserve construction filters, loading targets, fuel reserve, robot reservation and Circuit block settings. Copying settings and cloning are supported. A workshop rebuilt from these settings waits in pause until you start it. Mining and placing an ordinary workshop item does not preserve settings.

Use the workshop panel to start, pause or recall the machine. To recover it, mine the workshop or mark it for deconstruction by robots. Recovery also handles its train away from the depot and drops stored items near their respective components. Occupants, moving vehicles or another train on the workshop's track delay recovery.

Before uninstalling, disable robot reservation or recover the workshop, then let the reserved ghosts finish returning to your force.

## Compatibility and scope

**Factorio 2.1.24 or later.** English and French interface. No required content mod.

Supports vanilla ground and elevated rails, ramps and supports, ordinary and chain signals, train stops, landfill, cliffs, trees and rocks, item qualities and dedicated Pyanodon recipe/research integration. The train uses native pathfinding and railway signals. Planned track must connect to an accessible real railway; isolated ghosts are not reachable jobs.

Before each elevated rail, the train builds the planned supports around it; rails, ramps and supports come before signals and stops. Only the track footprint is cleared; other terrain work and construction of other buildings are outside the current scope. Traffic with production trains still needs a suitable railway layout and signalling. Very large existing plans can take time to reserve for the train.

## Thanks

Thanks to **Rammster**, author of the LTN and Pyanodon fork, who contributed many of the fixes of version 0.7.2.
