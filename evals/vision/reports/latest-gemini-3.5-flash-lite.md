# Vision eval: gemini-3.5-flash-lite

21/23 photos passed · median 5841 ms · 2026-11-28T19:02:20+00:00

| Scanner | Correct |
|---|---|
| Equipment | 11/12 (near misses: 0) |
| Meal | 10/11 |

| Photo | Result | Answer | Failed checks |
|---|---|---|---|
| eq-leg-press | ✅ | leg_press (high) |  |
| eq-lat-pulldown-modern | ✅ | lat_pulldown (high) |  |
| eq-lat-pulldown-classic | ✅ | lat_pulldown (high) |  |
| eq-pec-deck | ✅ | pec_deck (high) |  |
| eq-power-rack | ✅ | power_rack (high) |  |
| eq-treadmill | ✅ | treadmill (high) |  |
| eq-rowing-machine | ✅ | rowing_machine (high) |  |
| eq-dumbbells | ❌ | barbell (high) | identified: expected dumbbells, got barbell (high) |
| eq-kettlebell | ✅ | kettlebell (high) |  |
| eq-not-equipment-cat | ✅ | unknown (high) |  |
| eq-not-equipment-pizza | ✅ | unknown (high) |  |
| eq-not-equipment-mountain | ✅ | unknown (high) |  |
| meal-injera-eight-stews | ❌ | Beyaynetu ×1 (650 kcal, catalog) | must: missing Injera |
| meal-ethiopian-sampler | ✅ | Beyaynetu ×1 (650 kcal, catalog) |  |
| meal-fasting-platter | ✅ | Beyaynetu ×1.5 (975 kcal, catalog) |  |
| meal-sambusa | ✅ | Sambusa ×3 (450 kcal, catalog) |  |
| meal-banana | ✅ | Banana ×1 (105 kcal, catalog) |  |
| meal-pizza | ✅ | Pizza ×4 (1140 kcal, catalog) |  |
| meal-fried-egg | ✅ | Egg ×1 (72 kcal, catalog) |  |
| meal-spaghetti | ✅ | Spaghetti bolognese ×1 (450 kcal, catalog) |  |
| meal-no-food-cat | ✅ | no food |  |
| meal-no-food-mountain | ✅ | no food |  |
| meal-no-food-dumbbells | ✅ | no food |  |

## What the model said it saw

- **eq-leg-press**: A person is using a red and black plate-loaded leg press machine.
- **eq-lat-pulldown-modern**: A diverging lat pulldown selectorized machine with a weight stack tower.
- **eq-lat-pulldown-classic**: A white lat pulldown machine with a pull-down bar and an attached padded seat with knee holds.
- **eq-pec-deck**: A pec deck machine with a seat, vertical back pad, and dual arm levers with handles for chest flyes.
- **eq-power-rack**: A grey power rack with an integrated pull-up bar, barbell, and weight plates.
- **eq-treadmill**: A row of treadmills lined up in a gym.
- **eq-rowing-machine**: A row of indoor rowing machines lined up in a gym.
- **eq-dumbbells**: Close-up of a loaded barbell loaded with black weight plates.
- **eq-kettlebell**: A rusty yellow and black 12 kg kettlebell resting on a shelf.
- **eq-not-equipment-cat**: an orange cat
- **eq-not-equipment-pizza**: The image shows a pizza on a plate, not gym equipment.
- **eq-not-equipment-mountain**: A large snowy mountain peak against a blue sky.
