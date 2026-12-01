# Two-person gold cart in the vault (#339): design

**Why.** The goofy bank direction: a co-op moment. The vault's best loot is too heavy for one, and two people have to steer it out together, on a route without stairs.

## Rules

- **The loot:**
  - A heavy gold cart stands in the bank vault, mid-room between the bags, on the way to the door.
  - It's loot (`gold_cart.gd`, a loot bag like the Founder's Statue), worth `CART_VALUE` = $4,000. Its money counts towards the score line, but it doesn't raise the line (bonus loot, like the statue): a reward, not a new requirement.
  - It can't be thrown, and it never lies in someone's arms: it rolls in front of whoever pushes it.
- **Pushing:**
  - Hold E on the cart (0.6 s) to push it. You become its carrier, so securing it at the van works as for any loot.
  - Alone, you crawl at `CRAWL_SPEED` = 1.1 m/s.
- **The helper:**
  - A second player holds E on the cart while it's pushed: "Grab the other side". They become the `helper` (synced).
  - With a helper, both move at `PAIR_SPEED` = 3.6 m/s (walking is 4.5). Neither can sprint or jump.
  - The helper lets go with G, or when they can't act (caught, tied, held, knocked out). The carrier's G parks the cart and the helper lets go too.
- **The lurch:**
  - If the two drift more than `LURCH_DIST` = 2.2 m apart, they're steering apart and the cart lurches.
  - A lurch: a gold clatter (noise 6 m), and both are held to `LURCH_SPEED` = 0.6 m/s for `LURCH_TIME` = 0.8 s.
  - At more than `BREAK_DIST` = 3.2 m the helper loses their grip.
- **Through doors:** the vault door is 2 m wide, so a pair takes the cart out in line (the helper behind), not side by side. Found in the two-machine run.
- **No stairs:** if the carrier ends up more than 0.45 m above or below the floor the cart was grabbed on, it parks there, as the hand truck does. The bank vault's way to the van is all on the ground floor.
- **Where it's drawn:**
  - Ahead of the carrier, between the two when there's a helper.
  - It has no collision of its own, so it can't wedge in a doorway. That's the hand truck's approach; the statue's door-frame fit is its own encounter and isn't reused.
  - Every peer draws it from the pushers' synced positions.

## Shape

- `scripts/gameplay/gold_cart.gd` (`GoldCart`):
  - pure rules: `speed_for(pair, lurching)`, `lurches(dist)`, `breaks(dist)`, `place(carrier, helper)`;
  - host: `join`, `release_helper`, and the step (lurch, break, stairs);
  - an interaction provider for "Grab the other side".
- Small hooks:
  - `heist.carry_speed` and `carrying_heavy` for the helper;
  - G for the helper;
  - the bank level adds the cart.
- Events `cart_joined` and `cart_lurched` get sounds and blooper-reel lines.

## Tests

- GUT:
  - the speeds;
  - the lurch and the break;
  - joining;
  - the helper's speed and no sprinting;
  - stairs;
  - securing at the van;
  - Play again.
- `--dev-cart-run`, host plus one client, real input on both:
  - the host pushes it alone (crawl), the client joins (pair speed), and they steer apart (a lurch);
  - both print the cart's position each second to compare, and the run ends in the van.
