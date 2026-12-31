# nxnative's games on players' iPhones and Macs

What the players of [Cartouche](https://github.com/cartouche-app/Cartouche) measured of nxnative's games from 2026-12-03 to 2026-12-30, on their iPhones and on their Macs, summed up for nxnative's developers each Thursday. How, and what is left out: [telemetry/README.md](https://github.com/cartouche-app/Cartouche/blob/main/telemetry/README.md#nxnatives-page).

7543 game sessions on iPhones and iPads from 339 installs, 2,396.7 hours of play. 3463 of the 6266 sessions that count name their nxnative commit. Every line, and every figure, sums up at least 3 installs, or 3 Macs: a smaller group is left out, and a figure fewer of them gave shows –. The games played on players' Macs, and the builds there, follow the devices.

Set apart: 576 sessions on iPhones whose GPU reads no BC texture (A16 and older), which nxnative refuses, from 23 installs; 10 sessions whose game process ran without Increased Memory Limit, which is Cartouche's doing, from 5 installs; 634 sessions of builds with changes of their own, from 48 installs.

## By game

| Game | nxnative | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `39f77b6966eb` (+69) | 65 | 655 | 323.9 | 30 | 30.0 | 25.9 | 42.3 | 28 | 5% | 22 | 9.2 | 6,057 | 216 of 655 | 20 | 0 | 0 | 3 | 156 |
| Mario Kart 8 Deluxe `0100152000022000` | `0dfd81e44fbd` (+22) | 53 | 310 | 41.0 | 60 | 60.0 | 57.9 | 19.0 | 10 | 17% | 104 | 2.0 | 3,384 | 32 of 310 | 0 | 0 | 0 | 2 | 40 |
| Mario Kart World `0400C3F00006E000` | `b1c5e4e53019` (+32) | 51 | 238 | 51.1 | 60 | 43.8 | 31.8 | 38.1 | 50 | 4% | 172 | 2.9 | 5,724 | 79 of 238 | 4 | 0 | 0 | 0 | 36 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | 29 commits | 38 | 285 | 69.0 | 60 | 30.0 | 29.9 | 34.3 | 21 | 3% | 34 | 2.3 | 3,769 | 75 of 285 | 27 | 0 | 0 | 0 | 31 |
| Donkey Kong Bananza `040074A01BF12000` | 22 commits | 32 | 185 | 66.1 | 60 | 37.7 | 25.9 | 33.7 | 31 | 3% | 19 | 2.0 | 2,606 | 54 of 185 | 22 | 0 | 0 | 0 | 26 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | 17 commits | 30 | 180 | 29.1 | 30 | 30.0 | 29.6 | 35.5 | 23 | 7% | 37 | 5.5 | 4,445 | 86 of 180 | 15 | 0 | 0 | 1 | 37 |
| Super Mario Bros. Wonder `010015100B514000` | 22 commits | 29 | 146 | 30.7 | 60 | 60.0 | 59.0 | 20.5 | 10 | 13% | 0 | 20.9 | 3,199 | 14 of 146 | 0 | 0 | 0 | 0 | 24 |
| Super Mario Odyssey `0100000000010000` | `87100a3e3b52` (+15) | 28 | 110 | 20.6 | 60 | 60.0 | 58.1 | 17.9 | 7 | 21% | 13 | 10.1 | 3,931 | 32 of 110 | 0 | 0 | 0 | 1 | 27 |
| Pokemon Pokopia `0400A3A01EE4C000` | 17 commits | 18 | 101 | 78.3 | 60 | 59.5 | 57.1 | 21.4 | 53 | 0% | 0 | 21.0 | 1,484 | 45 of 101 | 1 | 0 | 0 | 0 | 9 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `39f77b6966eb` (+15) | 16 | 85 | 18.9 | 60 | 59.9 | 56.4 | 19.2 | 31 | 1% | 0 | 9.9 | 2,212 | 15 of 85 | 7 | 0 | 0 | 0 | 3 |
| Pokémon Legends: Z-A `0100F43008C44000` | 13 commits | 16 | 69 | 14.9 | 60 | 59.6 | 58.7 | 21.3 | 6 | 9% | 55 | 14.1 | 3,062 | 21 of 69 | 2 | 0 | 0 | 0 | 6 |
| Hades II `0100A00019DE0000` | 12 commits | 15 | 63 | 19.6 | 60 | 59.9 | 58.3 | 24.2 | 12 | 1% | 1 | 0.1 | 2,739 | 18 of 63 | 5 | 0 | 0 | 0 | 14 |
| Super Smash Bros. Ultimate `01006A800016E000` | 7 commits | 14 | 117 | 112.9 | 60 | 60.0 | 58.9 | 21.6 | 16 | 10% | 164 | 1.9 | 3,090 | 17 of 117 | 0 | 0 | 0 | 0 | 7 |
| Hollow Knight: Silksong `010013C00E930000` | 16 commits | 14 | 66 | 16.5 | 60 | 60.0 | 59.3 | 17.1 | 5 | 2% | 0 | 0.2 | 2,214 | 4 of 66 | 23 | 0 | 0 | 0 | 5 |
| Metroid Dread `010093801237C000` | 10 commits | 14 | 27 | 3.5 | 60 | 59.8 | 49.3 | 19.2 | 12 | 1% | 0 | 4.4 | 2,674 | 2 of 27 | 0 | 0 | 0 | 0 | 2 |
| Super Mario 3D World + Bowser's Fury `010028600EBDA000` | 8 commits | 14 | 24 | 2.7 | 60 | 60.0 | 59.8 | 18.8 | 9 | 31% | 4 | 44.2 | 1,889 | 1 of 24 | 0 | 0 | 0 | 0 | 4 |
| Animal Crossing: New Horizons `01006F8002326000` | 14 commits | 13 | 95 | 34.0 | 30 | 30.0 | 29.9 | 35.8 | 17 | 7% | 15 | 4.0 | 2,214 | 8 of 95 | 0 | 0 | 0 | 0 | 6 |
| Fire Emblem Fortune's Weave `04007EF01F8AE000` | 9 commits | 12 | 249 | 132.4 | 60 | 60.0 | 57.9 | 23.2 | 73 | 0% | 0 | 150.4 | 2,777 | 115 of 249 | 9 | 8 | 0 | 0 | 5 |
| FINAL FANTASY RESONANCE `0100606026F12000` | 15 commits | 12 | 95 | 41.3 | 60 | 59.6 | 56.9 | 23.1 | 21 | 1% | 1 | 1.3 | 3,923 | 32 of 95 | 15 | 0 | 0 | 0 | 12 |
| Castlevania: Belmont's Curse `0100BA4026E94000` | 8 commits | 11 | 32 | 4.0 | 60 | 60.0 | 56.1 | 18.5 | 22 | 3% | 0 | 1.7 | 2,180 | 3 of 32 | 0 | 0 | 0 | 0 | 4 |
| Star Fox `0400E88025B1A000` | 8 commits | 11 | 18 | 3.1 | 60 | 59.3 | 29.8 | 22.0 | 14 | 3% | 0 | 46.2 | 3,595 | 3 of 18 | 0 | 0 | 0 | 0 | 0 |
| DARK SOULS: REMASTERED `01004AB00A260000` | 6 commits | 10 | 55 | 15.3 | 60 | 59.8 | 55.9 | 17.8 | 6 | 1% | 7 | 0.2 | 1,589 | 13 of 55 | 0 | 0 | 0 | 0 | 3 |
| The Legend of Zelda: Echoes of Wisdom `01008CF01BAAC000` | 11 commits | 10 | 44 | 19.1 | 60 | 60.0 | 58.5 | 18.5 | 15 | 2% | 0 | 105.7 | 2,358 | 10 of 44 | 0 | 0 | 0 | 0 | 3 |
| Hogwarts Legacy `0100F7E00C70E000` | 6 commits | 9 | 261 | 34.2 | 60 | 60.0 | 52.9 | 22.6 | 35 | 1% | 48 | 1.4 | 3,498 | 91 of 261 | 40 | 0 | 18 | 0 | 37 |
| Paper Mario: The Thousand-Year Door `0100ECD018EBE000` | 5 commits | 9 | 57 | 43.0 | 30 | 58.3 | 30.0 | 26.4 | 8 | 6% | 5 | 44.6 | 2,981 | 33 of 57 | 1 | 0 | 0 | 0 | 8 |
| Cuphead `0100A5C00D162000` | 5 commits | 9 | 39 | 6.5 | 60 | 60.0 | 59.1 | 18.1 | 7 | 2% | 3 | 0.1 | 2,832 | 5 of 39 | 0 | 0 | 0 | 0 | 4 |
| Fire Emblem: Three Houses `010055D009F78000` | 10 commits | 9 | 24 | 71.5 | 30 | 30.0 | 30.0 | 36.4 | 9 | 3% | 0 | 4.8 | 3,894 | 0 of 24 | 0 | 0 | 0 | 0 | 4 |
| Mario Tennis Fever `0400D4201C6EA000` | 9 commits | 9 | 21 | 9.9 | 60 | 60.0 | 56.8 | 20.5 | 18 | 2% | 2 | 5.3 | 3,499 | 3 of 21 | 2 | 0 | 0 | 1 | 2 |
| Super Mario Galaxy `010099C022B96000` | 6 commits | 8 | 23 | 3.1 | – | – | – | – | – | – | – | – | 1,893 | 5 of 23 | 0 | 0 | 0 | 0 | 6 |
| Pokémon Legends: Arceus `01001F5010DFA000` | 7 commits | 8 | 20 | 25.5 | 30 | 30.0 | 29.9 | 34.5 | 7 | 9% | 10 | 32.4 | 2,484 | 2 of 20 | 0 | 0 | 0 | 0 | 4 |
| Mario vs. Donkey Kong `0100B99019412000` | 5 commits | 8 | 15 | 2.8 | 60 | 60.0 | 58.8 | 18.6 | 5 | 4% | 0 | 1.2 | 1,184 | 1 of 15 | 0 | 0 | 0 | 0 | 2 |
| Metroid Prime Remastered `010012101468C000` | 3 commits | 8 | 12 | 2.5 | 60 | 60.0 | 59.4 | 18.1 | 5 | 19% | 3 | 25.3 | 2,152 | 4 of 12 | 0 | 0 | 0 | 0 | 2 |
| EA SPORTS FC 27 `0100C49025D3E000` | 5 commits | 7 | 188 | 49.8 | 60 | 60.0 | 55.9 | 24.4 | 68 | 0% | 26 | 1.5 | 3,998 | 142 of 188 | 5 | 0 | 0 | 0 | 12 |
| Pokémon Brilliant Diamond `0100000011D90000` | 5 commits | 7 | 77 | 23.8 | 30 | 60.0 | 58.2 | 23.8 | 9 | 6% | 30 | 0.7 | 2,716 | 9 of 77 | 0 | 0 | 0 | 0 | 3 |
| Luigi's Mansion 3 `0100DCA0064A6000` | 5 commits | 7 | 39 | 11.4 | 60 | 30.0 | 29.3 | 37.3 | 19 | 3% | 19 | 0.3 | 4,048 | 12 of 39 | 4 | 0 | 0 | 1 | 4 |
| ANIMAL WELL `010020D01AD24000` | `2944c8ef7189` (+2) | 7 | 37 | 1.3 | 60 | 60.0 | 59.9 | 20.9 | 7 | 0% | 0 | 0.0 | 834 | 1 of 37 | 0 | 0 | 0 | 0 | 5 |
| Captain Toad: Treasure Tracker `01009BF0072D4000` | 7 commits | 7 | 37 | 3.6 | 60 | 60.0 | 59.6 | 18.4 | 7 | 2% | 0 | 5.8 | 1,403 | 3 of 37 | 0 | 0 | 0 | 0 | 12 |
| Burnout Paradise Remastered `0100DBF01000A000` | 3 commits | 7 | 11 | 11.3 | 60 | 60.0 | 59.5 | 17.1 | 4 | 9% | 7 | 0.6 | 2,257 | 1 of 11 | 0 | 0 | 0 | 0 | 1 |
| Kirby and the Forgotten Land `01004D300C5AE000` | 5 commits | 6 | 35 | 5.7 | 60 | 59.8 | 57.6 | 19.8 | 8 | 8% | 0 | 81.5 | 4,128 | 18 of 35 | 11 | 0 | 0 | 0 | 6 |
| Donkey Kong Country Returns HD `01009D901BC56000` | 5 commits | 6 | 27 | 0.7 | 60 | 60.0 | 59.4 | 21.8 | 8 | 16% | 68 | 0.4 | 2,279 | 2 of 27 | 9 | 0 | 0 | 0 | 4 |
| Super Mario Galaxy 2 `0100FD8022DAA000` | 2 commits | 6 | 26 | 7.7 | – | – | – | – | – | – | – | – | 1,584 | 3 of 26 | 10 | 0 | 0 | 0 | 7 |
| Splatoon Raiders `0400380020056000` | 5 commits | 6 | 20 | 1.8 | 60 | 51.0 | 34.1 | 34.3 | 36 | 3% | 0 | 2.5 | 7,649 | 4 of 20 | 0 | 0 | 0 | 0 | 1 |
| Donkey Kong Country: Tropical Freeze `0100C1F0051B6000` | 3 commits | 6 | 18 | 1.3 | 60 | 59.1 | 57.9 | 27.7 | 12 | 40% | 197 | 0.7 | 2,278 | 2 of 18 | 1 | 0 | 0 | 0 | 3 |
| Resident Evil Requiem `0400A58024718000` | 3 commits | 5 | 50 | 12.8 | 60 | 46.2 | 29.9 | 36.5 | 77 | 1% | 102 | 77.2 | 5,300 | 11 of 50 | 25 | 14 | 0 | 0 | 3 |
| Hollow Knight `0100633007D48000` | 5 commits | 5 | 43 | 8.3 | 60 | – | – | – | – | – | – | – | – | 0 of 43 | 24 | 0 | 0 | 0 | 1 |
| NieR:Automata The End of YoRHa Edition `010056B015FE8000` | 3 commits | 5 | 27 | 7.8 | 60 | 60.0 | 57.1 | 17.4 | 21 | 1% | 8 | 0.6 | 2,969 | 10 of 27 | 0 | 0 | 0 | 0 | 2 |
| Kirby’s Return to Dream Land Deluxe `01006B601380E000` | 2 commits | 5 | 25 | 1.5 | 60 | 60.0 | 59.7 | 17.2 | 6 | 52% | 0 | 2.4 | 4,092 | 6 of 25 | 0 | 0 | 0 | 0 | 8 |
| Balatro `0100CD801CE5E000` | 3 commits | 5 | 25 | 9.6 | – | – | – | – | – | – | – | – | – | 2 of 25 | 0 | 0 | 0 | 0 | no summary line |
| The Elder Scrolls V: Skyrim `01000A10041EA000` | 7 commits | 5 | 20 | 2.7 | 60 | 60.0 | 52.4 | 19.6 | 19 | 8% | 42 | 0.5 | 2,804 | 3 of 20 | 1 | 0 | 0 | 0 | 0 |
| DRAGON BALL: Sparking! ZERO `010035F022078000` | 2 commits | 5 | 14 | 1.9 | 60 | 59.4 | 54.1 | 25.2 | 55 | 2% | 2 | 4.0 | 2,907 | 1 of 14 | 0 | 0 | 0 | 0 | 2 |
| Unicorn Overlord `010069401ADB8000` | 2 commits | 5 | 13 | 2.3 | 60 | 59.9 | 59.7 | 18.0 | 3 | 8% | 7 | 0.7 | 3,132 | 0 of 13 | 0 | 0 | 0 | 0 | 1 |
| Hades `0100535012974000` | 4 commits | 5 | 12 | 2.1 | – | – | – | – | – | – | – | – | 2,387 | 1 of 12 | 0 | 0 | 0 | 0 | 1 |
| OCTOPATH TRAVELER 0 `01005270232F2000` | 1 commit | 4 | 44 | 6.0 | 60 | 59.8 | 56.9 | 23.6 | 44 | 5% | 0 | 6.8 | 3,017 | 17 of 44 | 3 | 0 | 0 | 0 | 6 |
| Need For Speed™ Hot Pursuit Remastered `010029B0118E8000` | 6 commits | 4 | 18 | 1.4 | 60 | 44.9 | 44.8 | 26.0 | 9 | 5% | 65 | 0.4 | 2,798 | 6 of 18 | 0 | 0 | 0 | 0 | 1 |
| `010099A00BC1E000` | 1 commit | 4 | 17 | 0.7 | 60 | 60.0 | 58.9 | 17.4 | 7 | 9% | 5 | 0.3 | 2,961 | 4 of 17 | 0 | 0 | 0 | 0 | 2 |
| Kirby Air Riders `040077201BE50000` | 1 commit | 4 | 14 | 1.1 | 60 | 58.4 | 48.1 | 41.7 | 35 | 17% | 5,712 | 4.1 | 2,638 | 2 of 14 | 3 | 3 | 0 | 0 | 9 |
| Yoshi and the Mysterious Book `0400245021D2C000` | 4 commits | 4 | 13 | 6.5 | 60 | 59.8 | 40.4 | 18.7 | 33 | 2% | 76 | 57.1 | 4,236 | 5 of 13 | 0 | 0 | 0 | 0 | 1 |
| Metroid Prime 4: Beyond `010019A01E2F2000` | 3 commits | 4 | 11 | 2.4 | 60 | 60.0 | 58.1 | 18.1 | 16 | 3% | 111 | 5.9 | 3,858 | 2 of 11 | 0 | 0 | 0 | 0 | 2 |
| Well Dweller `0100217023F6C000` | 3 commits | 4 | 10 | 0.8 | – | – | – | – | – | – | – | – | – | 0 of 10 | 0 | 0 | 0 | 0 | no summary line |
| Super Mario Party Jamboree `0100965017338000` | 3 commits | 4 | 9 | 6.1 | 60 | 60.0 | 58.8 | 18.1 | 4 | 16% | 62 | 10.4 | 3,714 | 0 of 9 | 0 | 0 | 0 | 0 | 1 |
| Kirby Star Allies `01007E3006DDA000` | 2 commits | 4 | 7 | 0.8 | 60 | 52.5 | 51.0 | 26.4 | – | 13% | – | – | 3,538 | 1 of 7 | 0 | 0 | 0 | 0 | 0 |
| Mario Party Superstars `01006FE013472000` | 3 commits | 4 | 6 | 9.2 | 60 | 60.0 | 56.5 | 17.5 | 5 | 22% | 9 | 45.8 | 2,022 | 1 of 6 | 0 | 0 | 0 | 0 | 1 |
| DRAGON BALL FighterZ `0100A250097F0000` | 2 commits | 4 | 6 | 0.2 | 60 | 59.5 | 56.4 | 19.1 | 25 | 8% | 26 | 5.0 | – | 0 of 6 | 0 | 0 | 0 | 0 | 0 |
| DOOM `0100416004C00000` | 1 commit | 3 | 59 | 21.7 | 60 | 49.6 | 30.0 | 32.0 | 45 | 0% | 18 | 0.1 | – | 16 of 59 | 0 | 0 | 0 | 0 | 1 |
| Pokémon Sword `0100ABF008968000` | 4 commits | 3 | 44 | 4.9 | 30 | 60.0 | 33.5 | 22.2 | 36 | 0% | 0 | 1.9 | – | 10 of 44 | 0 | 0 | 0 | 0 | 2 |
| Cyberpunk 2077 `0400DDB020648000` | 5 commits | 3 | 41 | 19.4 | 60 | – | – | – | – | – | – | – | – | 4 of 41 | 40 | 0 | 0 | 0 | 0 |
| Persona 5 Royal `01005CA01580E000` | 2 commits | 3 | 27 | 34.3 | 60 | 60.0 | 59.8 | 19.0 | 12 | 1% | 0 | 1.2 | 2,367 | 6 of 27 | 0 | 0 | 0 | 0 | 0 |
| ELDEN RING Tarnished Edition `0400F5802371E000` | 1 commit | 3 | 26 | 2.7 | 30 | 26.4 | 26.0 | 84.1 | 71 | 3% | 38 | 0.5 | 4,178 | 9 of 26 | 0 | 0 | 0 | 0 | 0 |
| OCTOPATH TRAVELER `010057D006492000` | 2 commits | 3 | 22 | 3.5 | 60 | 59.5 | 59.0 | 20.4 | 54 | 0% | 1 | 0.1 | 2,140 | 5 of 22 | 1 | 0 | 0 | 0 | 1 |
| Diablo III: Eternal Collection `01001B300B9BE000` | 2 commits | 3 | 19 | 4.3 | 60 | 60.0 | 60.0 | 17.2 | 4 | 2% | 0 | 0.2 | 2,162 | 1 of 19 | 5 | 0 | 0 | 0 | 2 |
| Pokémon Shining Pearl `010018E011D92000` | 2 commits | 3 | 16 | 3.8 | 60 | 60.0 | 58.4 | 18.1 | 8 | 2% | 0 | 0.8 | 2,717 | 0 of 16 | 0 | 0 | 0 | 0 | 0 |
| Super Mario 3D All-Stars `010049900F546000` | 2 commits | 3 | 12 | 0.4 | 60 | 60.0 | 59.8 | 20.4 | – | 16% | – | 0.0 | – | 0 of 12 | 0 | 0 | 0 | 0 | 0 |
| Hyrule Warriors: Age of Calamity `01002B00111A2000` | 3 commits | 3 | 11 | 2.9 | 60 | 31.6 | 24.3 | 36.4 | 74 | 0% | 2 | 14.1 | 4,558 | 1 of 11 | 0 | 0 | 0 | 0 | 2 |
| TRIANGLE STRATEGY `0100CC80140F8000` | 4 commits | 3 | 11 | 1.5 | 60 | 60.0 | 59.7 | 18.4 | 33 | 12% | 73 | 15.2 | 2,917 | 0 of 11 | 0 | 0 | 0 | 0 | 1 |
| Trails in the Sky 1st Chapter `01002C9022770000` | 3 commits | 3 | 10 | 2.1 | 60 | 60.0 | 58.7 | 17.6 | 14 | 1% | 0 | 7.6 | 2,079 | 0 of 10 | 0 | 0 | 0 | 0 | 0 |
| BioShock Remastered `0100AD10102B2000` | 1 commit | 3 | 9 | 0.7 | 60 | 48.0 | 36.0 | 37.8 | 16 | 2% | 19 | 8.1 | – | 0 of 9 | 0 | 0 | 0 | 0 | 1 |
| Celeste `01002B30028F6000` | 1 commit | 3 | 8 | 0.9 | 60 | 59.9 | 59.7 | 17.5 | 9 | 1% | 0 | 0.0 | 1,570 | 0 of 8 | 0 | 0 | 0 | 0 | 2 |
| Diablo II: Resurrected `0100726014352000` | 4 commits | 3 | 8 | 1.6 | 60 | 60.0 | 59.8 | 18.6 | 5 | 3% | 18 | 8.0 | – | 1 of 8 | 0 | 0 | 0 | 0 | 0 |
| Red Dead Redemption `01007820196A6000` | 3 commits | 3 | 8 | 0.8 | 60 | 59.0 | 57.0 | 19.3 | 18 | 1% | 0 | 1.1 | – | 1 of 8 | 1 | 0 | 0 | 0 | 1 |
| Sonic Mania `01009AA000FAA000` | 1 commit | 3 | 8 | 1.6 | 60 | 60.0 | 59.8 | 19.2 | 2 | 0% | 0 | 0.0 | 418 | 1 of 8 | 0 | 0 | 0 | 0 | 0 |
| ASTRAL CHAIN `01007300020FA000` | 2 commits | 3 | 7 | 2.7 | 30 | 30.0 | 29.9 | 33.8 | 11 | 0% | 0 | 6.6 | 2,716 | 7 of 7 | 0 | 0 | 0 | 0 | 0 |
| Bayonetta 2 `01007960049A0000` | 2 commits | 3 | 7 | 1.7 | 60 | – | – | – | – | 0% | – | 5.4 | – | 2 of 7 | 0 | 0 | 0 | 0 | 2 |
| OCTOPATH TRAVELER II `0100A3501946E000` | 2 commits | 3 | 7 | 0.6 | 60 | 59.8 | 55.5 | 23.4 | 67 | 0% | 9 | 7.3 | 2,487 | 2 of 7 | 0 | 0 | 0 | 0 | 0 |
| Portal 2 `0100ABD01785C000` | 1 commit | 3 | 7 | 1.3 | 60 | 60.0 | 58.4 | 20.0 | 19 | 4% | 39 | 1.7 | – | 0 of 7 | 0 | 0 | 0 | 0 | 2 |
| New Super Mario Bros. U Deluxe `0100EA80032EA000` | 2 commits | 3 | 7 | 0.5 | 60 | – | – | – | – | – | – | 3.7 | – | 1 of 7 | 0 | 0 | 0 | 0 | 2 |
| `0400000000010000` | 2 commits | 3 | 7 | 1.2 | 60 | 60.0 | 57.5 | 18.2 | 6 | 12% | 0 | 14.9 | 4,874 | 1 of 7 | 0 | 0 | 0 | 0 | 1 |
| Fast Fusion `040041E0212AE000` | 3 commits | 3 | 6 | 0.3 | 60 | 58.7 | 53.1 | 24.9 | 28 | 0% | 0 | 2.3 | 3,771 | 3 of 6 | 2 | 2 | 0 | 0 | 0 |
| Pokémon Scarlet `0100A3D008C5C000` | 2 commits | 3 | 4 | 0.6 | 30 | 30.0 | 29.6 | 43.2 | – | 15% | – | 3.3 | 1,046 | 1 of 4 | 0 | 0 | 0 | 0 | 1 |
| Stardew Valley `0100E65002BB8000` | 3 commits | 3 | 4 | 0.9 | 60 | 60.0 | 59.8 | 17.1 | 4 | 1% | 0 | 0.0 | 857 | 1 of 4 | 0 | 0 | 0 | 0 | 0 |
| Super Mario Bros. Wonder – Nintendo Switch 2 Edition + Meetup in Bellabel Park `040015100B514001` | 2 commits | 3 | 4 | 1.0 | 60 | 58.3 | 45.8 | 25.1 | 38 | 0% | 0 | 114.1 | 4,680 | 1 of 4 | 0 | 0 | 0 | 0 | 0 |
| Into The Breach `010057D00B612000` | 2 commits | 3 | 3 | 0.1 | 60 | 59.4 | 59.4 | 24.6 | – | 2% | – | 0.0 | – | 0 of 3 | 0 | 0 | 0 | 0 | 0 |

## By game and model

| Game | Model | nxnative | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Mario Kart World `0400C3F00006E000` | `iPhone19,4` | 13 commits | 17 | 73 | 8.4 | 60 | 42.6 | 32.0 | 37.2 | 37 | 5% | 286 | 2.6 | 5,980 | 24 of 73 | 0 | 0 | 0 | 0 | 11 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone19,4` | 27 commits | 15 | 142 | 41.6 | 60 | 30.0 | 26.9 | 48.3 | 27 | 7% | 32 | 7.7 | 6,221 | 64 of 142 | 0 | 0 | 0 | 0 | 52 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone19,4` | `0dfd81e44fbd` (+4) | 13 | 80 | 11.7 | 60 | 60.0 | 58.8 | 18.0 | 5 | 33% | 2 | 1.6 | 2,993 | 6 of 80 | 0 | 0 | 0 | 0 | 11 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | `iPhone19,4` | 5 commits | 8 | 50 | 12.3 | 60 | 42.0 | 30.2 | 29.1 | 21 | 5% | 0 | 9.8 | 3,841 | 15 of 50 | 4 | 0 | 0 | 0 | 4 |
| Super Mario Bros. Wonder `010015100B514000` | `iPhone19,4` | 7 commits | 8 | 33 | 2.4 | 60 | 60.0 | 59.6 | 20.0 | 8 | 2% | 0 | 3.5 | 2,776 | 5 of 33 | 0 | 0 | 0 | 0 | 3 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone18,3` | 3 commits | 7 | 36 | 2.8 | 60 | 59.8 | 46.7 | 19.4 | 9 | 21% | 6 | 2.2 | 4,109 | 2 of 36 | 0 | 0 | 0 | 1 | 4 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone18,2` | 3 commits | 7 | 31 | 2.4 | 60 | 60.0 | 57.3 | 18.3 | 7 | 37% | 172 | 0.8 | 2,667 | 5 of 31 | 0 | 0 | 0 | 0 | 4 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone18,2` | 9 commits | 6 | 120 | 47.9 | 30 | 29.1 | 24.8 | 50.3 | 52 | 8% | 57 | 5.0 | 5,744 | 54 of 120 | 9 | 0 | 0 | 0 | 17 |
| Pokemon Pokopia `0400A3A01EE4C000` | `iPhone19,4` | 8 commits | 6 | 60 | 33.5 | 60 | 59.4 | 54.4 | 26.9 | 72 | 0% | 14 | 37.6 | 1,459 | 35 of 60 | 1 | 0 | 0 | 0 | 6 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | `iPhone18,3` | 3 commits | 6 | 45 | 7.3 | 30 | 29.9 | 28.5 | 40.2 | 27 | 4% | 24 | 3.8 | 4,972 | 27 of 45 | 0 | 0 | 0 | 0 | 5 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPad19,1` | 14 commits | 6 | 37 | 57.3 | 60 | 30.5 | 28.8 | 34.9 | 8 | 4% | 21 | 354.9 | 7,844 | 2 of 37 | 0 | 0 | 0 | 0 | 8 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone19,4` | 4 commits | 6 | 29 | 6.0 | 60 | 38.7 | 23.8 | 33.8 | 39 | 1% | 21 | 1.7 | 2,288 | 9 of 29 | 0 | 0 | 0 | 0 | 7 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | `iPhone19,4` | 3 commits | 6 | 25 | 3.4 | 30 | 30.5 | 29.6 | 34.9 | 11 | 6% | 66 | 50.3 | – | 4 of 25 | 14 | 0 | 0 | 0 | 3 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `iPhone19,4` | 6 commits | 6 | 14 | 4.3 | 60 | 60.0 | 59.1 | 18.1 | 6 | 6% | 0 | 13.3 | 1,948 | 2 of 14 | 0 | 0 | 0 | 0 | 0 |
| Star Fox `0400E88025B1A000` | `iPhone19,4` | 6 commits | 6 | 7 | 2.0 | 60 | 57.0 | 28.8 | 21.6 | 11 | 5% | 2 | 46.2 | 3,324 | 2 of 7 | 0 | 0 | 0 | 0 | 0 |
| Mario Kart World `0400C3F00006E000` | `iPhone18,2` | 6 commits | 5 | 39 | 22.2 | 60 | 46.8 | 29.9 | 35.3 | 62 | 3% | 2 | 3.0 | 5,765 | 13 of 39 | 0 | 0 | 0 | 0 | 8 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone18,1` | 5 commits | 5 | 35 | 19.9 | 30 | 24.4 | 21.6 | 53.4 | 26 | 2% | 36 | 22.8 | 5,719 | 16 of 35 | 0 | 0 | 0 | 0 | 9 |
| Castlevania: Belmont's Curse `0100BA4026E94000` | `iPhone18,2` | 3 commits | 5 | 19 | 2.3 | 60 | 60.0 | 53.8 | 18.5 | 23 | 3% | 36 | 1.7 | 2,293 | 2 of 19 | 0 | 0 | 0 | 0 | 4 |
| Pokémon Legends: Z-A `0100F43008C44000` | `iPhone19,4` | 3 commits | 5 | 15 | 3.7 | 60 | 60.0 | 59.2 | 19.4 | 3 | 30% | 2 | 34.4 | 3,318 | 3 of 15 | 0 | 0 | 0 | 0 | 0 |
| Super Mario Odyssey `0100000000010000` | `iPhone19,4` | 2 commits | 5 | 11 | 0.9 | 60 | 60.0 | 58.9 | 18.6 | 4 | 59% | 0 | 104.7 | 4,227 | 6 of 11 | 0 | 0 | 0 | 0 | 5 |
| Metroid Dread `010093801237C000` | `iPhone19,4` | 2 commits | 5 | 11 | 1.4 | 60 | 59.9 | 52.4 | 18.7 | 11 | 1% | 0 | 4.4 | 2,772 | 1 of 11 | 0 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | `iPhone18,3` | 3 commits | 4 | 72 | 11.3 | 60 | 44.6 | 39.1 | 28.0 | 34 | 3% | 27 | 0.7 | 3,653 | 23 of 72 | 0 | 0 | 0 | 0 | 7 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone17,2` | 2 commits | 4 | 41 | 8.2 | 60 | 55.5 | 39.7 | 22.6 | 14 | 13% | 78 | 0.6 | 4,938 | 7 of 41 | 0 | 0 | 0 | 0 | 3 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone17,2` | 3 commits | 4 | 38 | 2.3 | 60 | 28.4 | 21.4 | 51.9 | 21 | 20% | 654 | 0.9 | 1,618 | 7 of 38 | 20 | 0 | 0 | 0 | 6 |
| Hollow Knight: Silksong `010013C00E930000` | `iPhone19,4` | 4 commits | 4 | 26 | 0.5 | 120 | – | – | – | – | – | – | 0.2 | – | 1 of 26 | 15 | 0 | 0 | 0 | 2 |
| Super Smash Bros. Ultimate `01006A800016E000` | `iPhone18,2` | 2 commits | 4 | 23 | 4.7 | 60 | 60.0 | 57.7 | 26.3 | 46 | 29% | 690 | 0.9 | 2,826 | 4 of 23 | 0 | 0 | 0 | 0 | 5 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone19,3` | 3 commits | 4 | 23 | 8.4 | 60 | 51.5 | 30.4 | 32.8 | 22 | 1% | 89 | 1.8 | 2,390 | 10 of 23 | 0 | 0 | 0 | 0 | 2 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone18,2` | 1 commit | 4 | 12 | 4.4 | 60 | 41.0 | 33.7 | 33.7 | 45 | 4% | 6 | 3.6 | 3,082 | 6 of 12 | 0 | 0 | 0 | 0 | 2 |
| Fire Emblem Fortune's Weave `04007EF01F8AE000` | `iPhone19,4` | 3 commits | 4 | 7 | 0.6 | 60 | 59.8 | 58.7 | 23.2 | 73 | 2% | 0 | 236.4 | 2,755 | 4 of 7 | 1 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Echoes of Wisdom `01008CF01BAAC000` | `iPhone19,4` | 3 commits | 4 | 4 | 0.7 | 60 | 60.0 | 59.2 | 18.2 | 7 | 8% | 0 | 128.9 | 2,317 | 1 of 4 | 0 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone18,3` | 2 commits | 3 | 41 | 6.1 | 30 | 27.8 | 20.6 | 62.5 | 60 | 4% | 96 | 3.5 | 4,403 | 19 of 41 | 0 | 0 | 0 | 0 | 9 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `iPhone17,2` | 5 commits | 3 | 38 | 10.9 | 60 | 58.2 | 48.6 | 33.4 | 42 | 0% | 0 | 59.1 | 2,333 | 4 of 38 | 0 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPad17,1` | 1 commit | 3 | 35 | 26.4 | 60 | – | – | – | – | – | – | – | – | 0 of 35 | 0 | 0 | 0 | 0 | 6 |
| Hades II `0100A00019DE0000` | `iPhone17,2` | 5 commits | 3 | 33 | 18.7 | 60 | – | – | – | – | – | – | – | – | 13 of 33 | 5 | 0 | 0 | 0 | 3 |
| ANIMAL WELL `010020D01AD24000` | `iPad13,4` | `2944c8ef7189` | 3 | 28 | 1.0 | 60 | 60.0 | 60.0 | 5,011.4 | 10 | 0% | 0 | 0.0 | – | 1 of 28 | 0 | 0 | 0 | 0 | 5 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | `iPhone18,2` | 1 commit | 3 | 27 | 8.2 | 30 | 30.0 | 29.9 | 34.3 | 33 | 0% | 0 | 2.3 | – | 4 of 27 | 0 | 0 | 0 | 0 | 2 |
| Cuphead `0100A5C00D162000` | `iPhone17,2` | 2 commits | 3 | 26 | 5.6 | 60 | 60.0 | 59.5 | 18.1 | 7 | 2% | 0 | 0.0 | – | 2 of 26 | 0 | 0 | 0 | 0 | 2 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone19,3` | 2 commits | 3 | 23 | 2.6 | 60 | – | – | – | – | – | – | 2.3 | – | 6 of 23 | 0 | 0 | 0 | 0 | 10 |
| Super Mario Bros. Wonder `010015100B514000` | `iPhone18,3` | 4 commits | 3 | 22 | 4.3 | 60 | – | – | – | – | – | – | 1.3 | – | 5 of 22 | 0 | 0 | 0 | 0 | 9 |
| Super Mario Odyssey `0100000000010000` | `iPhone16,2` | 1 commit | 3 | 21 | 1.8 | 60 | 59.8 | 53.7 | 19.0 | 15 | 11% | 36 | 4.5 | 3,221 | 8 of 21 | 0 | 0 | 0 | 0 | 8 |
| Super Smash Bros. Ultimate `01006A800016E000` | `iPhone19,4` | 1 commit | 3 | 21 | 2.2 | 60 | 60.0 | 59.0 | 21.7 | 15 | 3% | 0 | – | 3,334 | 2 of 21 | 0 | 0 | 0 | 0 | 2 |
| Super Mario Odyssey `0100000000010000` | `iPhone18,2` | 2 commits | 3 | 16 | 4.3 | 60 | 60.0 | 59.3 | 17.4 | 5 | 23% | 0 | 1.6 | – | 5 of 16 | 0 | 0 | 0 | 0 | 1 |
| Pokémon Legends: Z-A `0100F43008C44000` | `iPhone19,7` | 2 commits | 3 | 15 | 3.1 | 60 | 59.6 | 59.6 | 21.6 | 6 | 25% | 72 | 1.0 | 2,768 | 2 of 15 | 0 | 0 | 0 | 0 | 2 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone16,2` | 2 commits | 3 | 14 | 0.9 | 60 | 60.0 | 59.1 | 22.4 | 15 | 30% | 182 | 0.2 | 3,156 | 2 of 14 | 0 | 0 | 0 | 0 | 3 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone18,1` | 4 commits | 3 | 14 | 3.9 | 60 | 30.0 | 24.4 | 35.4 | 24 | 5% | 112 | 1.6 | 2,601 | 6 of 14 | 0 | 0 | 0 | 0 | 1 |
| Mario Kart World `0400C3F00006E000` | `iPad13,8` | not said | 3 | 12 | 0.7 | 30 | – | – | – | – | – | – | – | – | 5 of 12 | 3 | 0 | 0 | 0 | 2 |
| FINAL FANTASY RESONANCE `0100606026F12000` | `iPhone19,4` | 5 commits | 3 | 10 | 3.8 | 60 | 59.8 | 57.9 | 20.6 | 15 | 1% | 0 | 1.5 | – | 2 of 10 | 0 | 0 | 0 | 0 | 0 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone17,1` | 4 commits | 3 | 9 | 0.9 | 60 | 60.0 | 56.5 | 19.0 | 10 | 50% | 315 | 1.6 | – | 2 of 9 | 0 | 0 | 0 | 0 | 1 |
| Mario vs. Donkey Kong `0100B99019412000` | `iPhone18,2` | 1 commit | 3 | 8 | 2.4 | 60 | 60.0 | 59.7 | 18.3 | – | 8% | – | 1.0 | 1,102 | 0 of 8 | 0 | 0 | 0 | 0 | 0 |
| Mario Kart World `0400C3F00006E000` | `iPad19,1` | 2 commits | 3 | 7 | 3.8 | 30 | 30.3 | 29.9 | 38.6 | 12 | 3% | 0 | 67.8 | 5,575 | 0 of 7 | 0 | 0 | 0 | 0 | 0 |
| Mario Tennis Fever `0400D4201C6EA000` | `iPhone19,4` | 3 commits | 3 | 7 | 4.8 | 60 | 59.9 | 59.4 | 21.1 | 18 | 39% | 0 | 0.1 | 955 | 0 of 7 | 2 | 0 | 0 | 0 | 1 |
| Super Mario 3D World + Bowser's Fury `010028600EBDA000` | `iPhone19,4` | 2 commits | 3 | 3 | 1.1 | 60 | 60.0 | 60.0 | 17.4 | 2 | 3% | 0 | 56.0 | – | 0 of 3 | 0 | 0 | 0 | 0 | 0 |
| Hades II `0100A00019DE0000` | `iPhone19,4` | 1 commit | 3 | 3 | 0.0 | 60 | – | – | – | – | 0% | – | 0.2 | – | 1 of 3 | 0 | 0 | 0 | 0 | 1 |
| Paper Mario: The Thousand-Year Door `0100ECD018EBE000` | `iPhone18,2` | 1 commit | 3 | 3 | 0.4 | 30 | – | – | – | 8 | 9% | – | 59.0 | – | 1 of 3 | 0 | 0 | 0 | 0 | 1 |

## By game and nxnative commit

| Game | nxnative | Shader chain | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Mario Kart 8 Deluxe `0100152000022000` | `0dfd81e44fbd` | `ccb0087380a9` | 7 | 28 | 4.4 | 60 | 60.0 | 57.7 | 18.0 | 6 | 0% | 1 | 66.6 | 3,961 | 0 of 28 | 0 | 0 | 0 | 0 | 3 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `39f77b6966eb` | `de489f269296` | 6 | 29 | 32.3 | 60 | 25.1 | 23.5 | 46.0 | 20 | 1% | 12 | 128.5 | 7,250 | 10 of 29 | 0 | 0 | 0 | 0 | 4 |
| Mario Kart 8 Deluxe `0100152000022000` | `b3fe77702add` | `d5cd712acdf5` | 6 | 22 | 1.5 | 60 | 59.9 | 53.1 | 19.6 | 23 | 22% | 776 | 1.7 | 3,672 | 5 of 22 | 0 | 0 | 0 | 1 | 3 |
| Mario Kart World `0400C3F00006E000` | `b1c5e4e53019` | `52a2b94f54e1` | 4 | 29 | 2.8 | 60 | 49.7 | 33.3 | 45.3 | 70 | 4% | 570 | 16.3 | 5,386 | 13 of 29 | 0 | 0 | 0 | 0 | 6 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `deeec402621a` | `00ac103c4aaf` | 3 | 31 | 43.5 | 60 | – | – | – | 38 | 1% | – | 153.7 | – | 11 of 31 | 0 | 0 | 0 | 0 | 5 |
| ANIMAL WELL `010020D01AD24000` | `2944c8ef7189` | `78da4208e6ca` | 3 | 28 | 1.0 | 60 | 60.0 | 60.0 | 5,011.4 | 10 | 0% | 0 | 0.0 | – | 1 of 28 | 0 | 0 | 0 | 0 | 5 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `39f77b6966eb` | `de489f269296` | 3 | 22 | 3.3 | 60 | 58.4 | 43.5 | 33.2 | 67 | 0% | 0 | 7.7 | 2,211 | 1 of 22 | 3 | 0 | 0 | 0 | 0 |
| Super Mario Odyssey `0100000000010000` | `87100a3e3b52` | `61b12039b76a` | 3 | 13 | 1.7 | 60 | 60.0 | 58.5 | 18.6 | 6 | 13% | 74 | 1.5 | – | 9 of 13 | 0 | 0 | 0 | 0 | 7 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `dc670d354c14` | `b8e43bbd5791` | 3 | 9 | 28.7 | 30 | 28.3 | 21.2 | 45.1 | 4 | 9% | 68 | 3,124.9 | – | 5 of 9 | 0 | 0 | 0 | 0 | 6 |
| Mario Kart World `0400C3F00006E000` | `72bec7ba4452` | `678ec29da40b` | 3 | 8 | 2.7 | 60 | 50.4 | 29.8 | 34.6 | 42 | 4% | 349 | 2.6 | 6,410 | 0 of 8 | 0 | 0 | 0 | 0 | 1 |

## Crashes

| Game | Signal or exit | Cause | Installs | Sessions | Models | nxnative | Minutes in |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Hollow Knight: Silksong `010013C00E930000` | SIGBUS | – | 3 | 23 | 2 models | 4 commits | 0.0 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | SIGABRT | – | 3 | 9 | 3 models | 1 commit | 0.1 |
| Fire Emblem Fortune's Weave `04007EF01F8AE000` | SIGABRT | GPU access revoked | 3 | 8 | 2 models | 1 commit | 5.3 |
| Cyberpunk 2077 `0400DDB020648000` | SIGSEGV | – | 3 | 30 | 3 models | 4 commits | 0.0 |

## Devices

The installs that started Cartouche, as each last did: 787 installs.

- Models: `iPhone19,4` 127, `iPhone18,2` 62, `iPhone18,3` 51, `iPhone18,1` 43, `iPhone17,2` 33, `iPhone16,2` 32, `iPhone14,5` 31, `iPhone19,3` 25, `iPad15,7` 23, `iPhone18,4` 19, `iPhone14,3` 17, `iPhone19,2` 17, `iPhone19,7` 17, `iPad13,8` 16, `iPhone16,1` 16, `iPhone12,1` 14, `iPhone17,1` 14, `iPhone17,3` 14, `iPad19,1` 12, `iPhone14,7` 12, `iPhone17,5` 12, `iPhone15,3` 11, `iPhone13,4` 10, `iPad16,6` 9, `iPad15,3` 8, `iPad16,3` 8, `iPad16,5` 8, `iPhone15,2` 8, `iPhone15,4` 8, `iPad13,4` 7, `iPhone17,4` 7, `iPad14,3` 6, `iPad16,8` 6, `iPad17,1` 6, `iPhone14,2` 6, `iPad14,8` 5, `iPad17,2` 5, `iPad19,2` 5, `iPhone13,2` 5, `iPad14,1` 4, `iPad15,5` 4, `iPad16,10` 4, `iPad17,4` 4, `iPad13,16` 3, `iPad13,17` 3, `iPad13,18` 3, `iPad16,1` 3, `iPad17,3` 3; 21 installs on 15 other models.
- iOS: 26.1 4, 26.2 5, 26.6 13, 26.7 6, 27.0 119, 27.1 3, 27.2 361, 27.3 236, 27.4 33.
- The memory limit iOS sets for Cartouche: 6,144 MiB on 243, 8,192 MiB on 220, 4,096 MiB on 71, 3,376 MiB without Increased Memory Limit on 52, 6,656 MiB on 47, 12,288 MiB on 42, 2,348 MiB on 35, 3,072 MiB without Increased Memory Limit on 25, 2,098 MiB without Increased Memory Limit on 16, 16,384 MiB on 11, 5,120 MiB without Increased Memory Limit on 8, 2,867 MiB on 8.
- iPhones whose GPU reads no BC texture (A16 and older): 128 installs.

## Played on players' Macs

Cartouche Builder builds each game's app for the Mac too, from the same commit, and follows each game played on the Mac, started from its Play button or from the Finder: how each play ended, as nxnative's launcher says it in its log. A Mac counts as an install does.

686 plays of 95 games on 82 Macs, 556.8 hours.

| Game | Macs | Plays | Hours | Median minutes | Quit | GPU revoked | Crashed | Stopped | Unknown |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | 26 | 128 | 351.1 | 12.1 | 100 | 0 | 2 | 1 | 25 |
| Mario Kart World `0400C3F00006E000` | 9 | 24 | 27.6 | 11.9 | 19 | 0 | 1 | 0 | 4 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | 9 | 13 | 6.1 | 7.9 | 7 | 0 | 2 | 0 | 4 |
| Donkey Kong Bananza `040074A01BF12000` | 8 | 34 | 6.0 | 11.1 | 33 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | 8 | 29 | 7.6 | 3.1 | 15 | 0 | 0 | 0 | 14 |
| Mario Kart 8 Deluxe `0100152000022000` | 5 | 34 | 7.1 | 1.6 | 19 | 0 | 0 | 0 | 15 |
| Super Mario Odyssey `0100000000010000` | 5 | 25 | 9.9 | 7.2 | 18 | 0 | 1 | 0 | 6 |
| Super Mario Bros. Wonder `010015100B514000` | 5 | 16 | 0.6 | 1.1 | 15 | 0 | 0 | 0 | 1 |
| Kirby and the Forgotten Land `01004D300C5AE000` | 4 | 6 | 0.4 | 2.8 | 6 | 0 | 0 | 0 | 0 |
| Splatoon Raiders `0400380020056000` | 3 | 12 | 1.4 | 2.9 | 8 | 0 | 0 | 0 | 4 |
| Pokémon Legends: Z-A `0100F43008C44000` | 3 | 11 | 0.8 | 4.6 | 5 | 0 | 0 | 0 | 6 |
| Mario Tennis Fever `0400D4201C6EA000` | 3 | 7 | 1.8 | 0.4 | 5 | 0 | 0 | 0 | 2 |
| Star Fox `0400E88025B1A000` | 3 | 6 | 11.3 | 1.7 | 6 | 0 | 0 | 0 | 0 |
| ASTRAL CHAIN `01007300020FA000` | 3 | 5 | 0.2 | 1.9 | 4 | 0 | 0 | 0 | 1 |
| Animal Crossing: New Horizons `01006F8002326000` | 3 | 3 | 23.5 | 2.6 | 1 | 0 | 0 | 0 | 2 |

## Measured on players' Macs

What Cartouche's console on the Mac read of each game played there, in the log nxnative's app for the Mac writes, as Cartouche reads an iPhone's: each Mac counts once, as an install does.

| Game | nxnative | Macs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | 31 commits | 20 | 93 | 313.6 | 60 | 46.6 | 29.9 | 34.1 | 23 | 6% | 134 | 32.0 | – | 3 | 0 | 0 | 0 | 4 |
| Donkey Kong Bananza `040074A01BF12000` | 11 commits | 8 | 32 | 4.2 | 60 | 57.8 | 39.4 | 20.9 | 48 | 3% | 73 | 4.1 | – | 0 | 0 | 0 | 0 | 7 |
| Mario Kart World `0400C3F00006E000` | 10 commits | 7 | 18 | 26.9 | 60 | 59.8 | 55.3 | 23.1 | 39 | 2% | 247 | 6.7 | – | 1 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | 7 commits | 7 | 7 | 2.1 | 60 | 56.2 | 51.4 | 35.7 | 33 | 0% | 26 | 17.2 | – | 0 | 0 | 0 | 0 | 0 |
| Super Mario Bros. Wonder `010015100B514000` | 6 commits | 5 | 16 | 0.6 | 60 | 59.7 | 59.4 | 23.0 | 52 | 2% | 49 | 4.3 | – | 0 | 0 | 0 | 0 | 2 |
| Super Mario Odyssey `0100000000010000` | 5 commits | 4 | 33 | 28.8 | 60 | 60.0 | 59.6 | 16.9 | 6 | 2% | – | 3.1 | – | 1 | 0 | 0 | 0 | 2 |
| Kirby and the Forgotten Land `01004D300C5AE000` | 4 commits | 4 | 8 | 0.5 | 60 | 60.0 | 59.2 | 26.4 | 20 | 10% | 137 | 6.0 | – | 0 | 0 | 0 | 0 | 1 |
| Mario Kart 8 Deluxe `0100152000022000` | 7 commits | 3 | 19 | 6.5 | 60 | 60.0 | 57.9 | 17.1 | 8 | 11% | 27 | 1.2 | – | 0 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | 3 commits | 3 | 11 | 1.5 | 60 | 60.0 | 50.6 | 19.5 | 25 | 0% | 0 | 2.8 | – | 0 | 0 | 0 | 0 | 0 |
| Star Fox `0400E88025B1A000` | 4 commits | 3 | 8 | 12.5 | 60 | 60.0 | 44.4 | 23.3 | 4 | 2% | 5 | 0.2 | – | 0 | 0 | 0 | 0 | 1 |

## IPAs built on players' Macs, by nxnative commit

Cartouche Builder builds players' games with nxnative's build script, on their Macs. A game of a Mac counts once for a commit, as its last try with it ended, however often its player tried it again. Regressions are the games that fail with the commit and had built on their Mac before, and on how many Macs: a commit that broke a build makes them on several.

In all, from 446 nxnative commits: 2,524 IPAs of 250 games built on 134 Macs, in a median of 16 minutes; 478 failed on 73 Macs.

The steps 3 Macs or more failed at: shader split, 52 on 18 Macs; read game files, 31 on 9 Macs; check v0 files, 26 on 9 Macs; app build, 24 on 11 Macs; rewrite, 20 on 4 Macs; iOS shaders, 19 on 12 Macs; survey: code modules, 9 on 5 Macs; extract v65536, 8 on 5 Macs; check v131072 files, 6 on 4 Macs; decompress NSZ, 6 on 4 Macs; extract v0, 6 on 4 Macs; extract DLC, 6 on 3 Macs; extract v720896, 6 on 3 Macs; check v1245184 files, 5 on 4 Macs; deliver, 4 on 3 Macs; a step not said, 153 on 30 Macs; other steps, 97.

| nxnative | Macs | Built | Failed | Regressions | Where they failed |
| --- | --- | --- | --- | --- | --- |
| `39f77b6966eb` | 12 | 46 | 11 | 0 | other steps 11 |
| `72bec7ba4452` | 11 | 21 | 1 | 0 | other steps 1 |
| `c0c465fae981` | 11 | 45 | 3 | 1 on fewer than 3 Macs | other steps 3 |
| `5b42b6d369ac` | 10 | 25 | 3 | 0 | other steps 3 |
| `be3c24bff131` | 10 | 24 | 4 | 2 on fewer than 3 Macs | other steps 4 |
| `b8b5b5f3282b` | 9 | 71 | 14 | 5 on 4 Macs | other steps 14 |
| `deeec402621a` | 9 | 21 | 2 | 0 | other steps 2 |
| `eeb4d2e2d506` | 9 | 26 | 2 | 0 | other steps 2 |
| `26f4b039faad` | 8 | 27 | 4 | 2 on fewer than 3 Macs | other steps 4 |
| `924c55ab992f` | 8 | 11 | 8 | 3 on 3 Macs | other steps 8 |
| `220141257ced` | 7 | 40 | 4 | 0 | other steps 4 |
| `d8470df7726b` | 7 | 39 | 2 | 0 | other steps 2 |
| `0dfd81e44fbd` | 6 | 20 | 13 | 0 | other steps 13 |
| `34b3341786e1` | 6 | 8 | 5 | 3 on fewer than 3 Macs | other steps 5 |
| `6304ee3c50f9` | 6 | 22 | 0 | 0 | – |
| `6870c56f0c2e` | 6 | 12 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `87100a3e3b52` | 6 | 23 | 2 | 0 | other steps 2 |
| `b9191435240c` | 6 | 21 | 1 | 0 | other steps 1 |
| `f1cc3fddc2e9` | 6 | 12 | 3 | 0 | other steps 3 |
| `2b6a7e70e775` | 5 | 14 | 5 | 0 | other steps 5 |
| `39162f35c998` | 5 | 10 | 1 | 0 | other steps 1 |
| `47c77bc99c31` | 5 | 33 | 2 | 0 | other steps 2 |
| `505ab9536228` | 5 | 17 | 0 | 0 | – |
| `a1584d4c69b0` | 5 | 26 | 2 | 0 | other steps 2 |
| `a8980282b96f` | 5 | 31 | 7 | 1 on fewer than 3 Macs | other steps 7 |
| `e8d2567d3dd7` | 5 | 18 | 3 | 0 | other steps 3 |
| `efdac60a0a3c` | 5 | 23 | 0 | 0 | – |
| `f7e37e30ad2c` | 5 | 27 | 3 | 1 on fewer than 3 Macs | other steps 3 |
| `08a5a9f694c5` | 4 | 13 | 5 | 1 on fewer than 3 Macs | other steps 5 |
| `133490941e1a` | 4 | 4 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `17ec7e55ba41` | 4 | 17 | 4 | 0 | other steps 4 |
| `3886f9fb13ee` | 4 | 13 | 1 | 0 | other steps 1 |
| `47b82b104812` | 4 | 12 | 7 | 7 on fewer than 3 Macs | other steps 7 |
| `4d4db158233d` | 4 | 28 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `54f7b9011924` | 4 | 14 | 3 | 0 | other steps 3 |
| `674f126a440b` | 4 | 9 | 3 | 2 on fewer than 3 Macs | other steps 3 |
| `67b5e6d21c21` | 4 | 27 | 5 | 2 on fewer than 3 Macs | other steps 5 |
| `6a16c02bae6e` | 4 | 12 | 7 | 0 | other steps 7 |
| `6b2e79823397` | 4 | 6 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `6e2501af09f0` | 4 | 15 | 2 | 0 | other steps 2 |
| `70d0d9000070` | 4 | 27 | 11 | 8 on 3 Macs | other steps 11 |
| `77c6b875b1cc` | 4 | 10 | 3 | 0 | other steps 3 |
| `7f51c81e5159` | 4 | 11 | 1 | 0 | other steps 1 |
| `944ee84a4ffa` | 4 | 6 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `94730dc58bde` | 4 | 12 | 1 | 0 | other steps 1 |
| `c027dcd1e1e1` | 4 | 13 | 0 | 0 | – |
| `d70a4b723c05` | 4 | 21 | 0 | 0 | – |
| `f456b581b184` | 4 | 5 | 1 | 0 | other steps 1 |
| `01e621b0124e` | 3 | 2 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `12809b7d0fa1` | 3 | 8 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `1c623e9c0174` | 3 | 23 | 3 | 0 | other steps 3 |
| `209da1545690` | 3 | 4 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `214c9ccbe0e0` | 3 | 4 | 0 | 0 | – |
| `2e75daecce86` | 3 | 3 | 3 | 0 | other steps 3 |
| `3422128501e4` | 3 | 9 | 1 | 0 | other steps 1 |
| `43ff3b7906a5` | 3 | 9 | 1 | 0 | other steps 1 |
| `44a88f4c5219` | 3 | 4 | 3 | 1 on fewer than 3 Macs | other steps 3 |
| `4c65ddee2120` | 3 | 23 | 0 | 0 | – |
| `532970aab714` | 3 | 10 | 0 | 0 | – |
| `64e919d5e382` | 3 | 7 | 12 | 3 on fewer than 3 Macs | other steps 12 |
| `65ef5cb16aa5` | 3 | 4 | 4 | 4 on fewer than 3 Macs | other steps 4 |
| `70c57abae071` | 3 | 3 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `799c0493fa9e` | 3 | 11 | 1 | 0 | other steps 1 |
| `80f970a1a1bf` | 3 | 10 | 2 | 0 | other steps 2 |
| `8b185af37f2b` | 3 | 10 | 1 | 0 | other steps 1 |
| `8b9db21b1d91` | 3 | 4 | 0 | 0 | – |
| `9b1d34a8098a` | 3 | 3 | 0 | 0 | – |
| `d2f9ddea91fa` | 3 | 6 | 10 | 1 on fewer than 3 Macs | other steps 10 |
| `d6731cbe02f3` | 3 | 9 | 1 | 0 | other steps 1 |
| `dc670d354c14` | 3 | 6 | 0 | 0 | – |
| `e1a80b656c83` | 3 | 31 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `e32990aeacbc` | 3 | 13 | 1 | 0 | other steps 1 |
| `f2eca650fd87` | 3 | 2 | 2 | 0 | other steps 2 |
| `f6a8b4f79417` | 3 | 9 | 2 | 0 | other steps 2 |
| `fa8687a39bce` | 3 | 12 | 1 | 1 on fewer than 3 Macs | other steps 1 |

## Mac apps built on players' Macs, by nxnative commit

Cartouche Builder also builds each game's app for the Mac it builds on, from the same commit and files, after its IPA or alone. A game of a Mac counts once for a commit, as its last try with it ended, however often its player tried it again. Regressions are the games that fail with the commit and had built on their Mac before, and on how many Macs: a commit that broke a build makes them on several.

In all, from 281 nxnative commits: 1,080 Mac apps of 190 games built on 100 Macs, in a median of 19 minutes; 39 failed on 18 Macs.

The steps 3 Macs or more failed at: Mac app, 16 on 6 Macs; a step not said, 4 on 4 Macs; other steps, 19.

| nxnative | Macs | Built | Failed | Regressions | Where they failed |
| --- | --- | --- | --- | --- | --- |
| `a8980282b96f` | 7 | 35 | 0 | 0 | – |
| `c0c465fae981` | 7 | 25 | 0 | 0 | – |
| `39f77b6966eb` | 6 | 20 | 1 | 0 | other steps 1 |
| `f1cc3fddc2e9` | 6 | 16 | 1 | 0 | other steps 1 |
| `220141257ced` | 5 | 7 | 1 | 0 | other steps 1 |
| `26f4b039faad` | 5 | 5 | 0 | 0 | – |
| `39162f35c998` | 5 | 7 | 0 | 0 | – |
| `72bec7ba4452` | 5 | 5 | 0 | 0 | – |
| `fa8687a39bce` | 5 | 12 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `80f970a1a1bf` | 4 | 9 | 0 | 0 | – |
| `b8b5b5f3282b` | 4 | 27 | 0 | 0 | – |
| `b9191435240c` | 4 | 13 | 0 | 0 | – |
| `be3c24bff131` | 4 | 8 | 0 | 0 | – |
| `dc670d354c14` | 4 | 4 | 0 | 0 | – |
| `08a5a9f694c5` | 3 | 12 | 0 | 0 | – |
| `34b3341786e1` | 3 | 3 | 0 | 0 | – |
| `47c77bc99c31` | 3 | 29 | 0 | 0 | – |
| `4d4db158233d` | 3 | 27 | 0 | 0 | – |
| `505ab9536228` | 3 | 5 | 1 | 0 | other steps 1 |
| `5b42b6d369ac` | 3 | 4 | 0 | 0 | – |
| `6304ee3c50f9` | 3 | 4 | 0 | 0 | – |
| `67b5e6d21c21` | 3 | 3 | 0 | 0 | – |
| `6a16c02bae6e` | 3 | 11 | 1 | 0 | other steps 1 |
| `82e088e95b27` | 3 | 28 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `deeec402621a` | 3 | 6 | 0 | 0 | – |
| `eeb4d2e2d506` | 3 | 16 | 1 | 0 | other steps 1 |

## How it is summed up

- An install is one copy of Cartouche on one iPhone or iPad, under a random number it changes every 13 months or when its player erases what it sent: a player who installs Cartouche again is a new install. A Mac is one copy of Cartouche Builder. Neither number is ever written here.
- Each figure is the median of each install's own median, so that each install counts once however much it played; the peak is each install's highest, of its sessions that drew a frame. Stutters waiting for shaders are a share of all the stutters of the line.
- FPS slowest 5% is the rate of the slowest 5% of a session's time: the frame rate of each `[nvn] power` line, over its 300 frames, weighted by how long they lasted. nxnative times them by the clock, so a stretch that held a pause, the game left behind Cartouche's console or Cartouche in the background counts at the rate that pause brought it to: it counts only from the sessions Cartouche read with its reading 2 of the log or a later one, which leaves such a stretch out, and shows – before. Stutters and the shader stall are per minute of the whole session.
- The figures come from the lines nxnative writes in `log.txt`, which Cartouche reads after each session ([CartoucheGameLog.swift](https://github.com/cartouche-app/Cartouche/blob/main/launcher/Sources/CartoucheGameLog.swift)): the `[nvn]` timing, on-screen and power lines, `[longframe]`, `pipeline prepare`, the memory and thermal lines, `CRASH sig=`, `GPU access revoked` and `[RED] boot:`; for a game drawn with Vulkan, which writes no `[nvn]` line, its `[vk] frame` lines that drew, from Cartouche's reading 5 of the log on, which tell how far it drew and time nothing: its frame figures and stutters show –. A session's commit is the first 12 digits of `DMCommit` in the game's `Info.plist`; Cartouche 0.11.2 and before did not send it. Its shader chain is the first 12 digits of `DMChain` beside it; Cartouche 0.16.1 and before did not send it. Target fps is the rate most of the line's sessions asked for.
- Reached serious heat: the sessions iOS put in its serious thermal state. Drew no frame: the session ended before nxnative's first summary line, or `[vk] frame` line that drew, whatever its end. A line none of whose sessions wrote one, though they lasted 30 minutes or more in all, says no summary line instead: the game may run while Cartouche reads none of these lines for it, as a game drawn with Vulkan before its reading 5, as much as stay on a black screen, and its frame figures show –.
- GPU lost: the crashes nxnative ended once the system took the GPU away from the game for the GPU errors it caused (`[RED] GPU access revoked`), as the crashes' cause says too. Cartouche tells them from its reading 4 of the log on: before it, such a session is a crash like any other abort, and a line with no session read so shows –. On a Mac, nxnative quits the game itself, and its crash has no signal.
- How a session ended, from the Cartouche after 0.18.0 on, for a game built from nxnative's commit 40cb5847 or a later one: as nxnative wrote it in its session events (`DM_EVENTS`), which Cartouche names for each game it starts, on an iPhone and on a Mac; the exit code of a stop nxnative made itself, such as 42, svcBreak, or 86, its memory watchdog, is a crash's in place of a signal. Otherwise, as the log says.
- A session counts once, as last sent; a copy of another region counts for its game.
- nxnative, Shader chain, Models: the commit, the shader chain or the model most installs of the line ran, when at least 3 did, and how many others; else only how many, or not said when none sent it. A Mac counts as an install does: a step of a build shows when at least 3 Macs failed at it.
- On players' Macs: a play is a game Cartouche Builder started, from its Play button, the Finder, the Dock or Launchpad, counted once it ended, as the last line of nxnative's launcher in its log says: Quit, `launcher: the host exited with 0`; GPU revoked, with 70, macOS having stopped the game's GPU work; Crashed, another exit code or a signal; Stopped, SIGHUP, SIGINT, SIGKILL or SIGTERM, from outside; Unknown, no such line, as when nxnative's window was closed without playing. Median minutes: the median of each Mac's own median play. Measured: Cartouche's console on the Mac reads the log of each game played there as Cartouche reads an iPhone's, its minutes from the start of nxnative's launcher, its settings window too; nxnative reads no thermal state on the Mac. The Macs whose Cartouche Builder follows a fork of nxnative are left out, and so are the builds with changes of their own.
- Builds, of IPAs and of Mac apps: the Macs whose Cartouche Builder follows a fork of nxnative are left out, and so are the builds the player stopped and the errors of Cartouche Builder's own code. A game of a Mac counts once for a commit, as its last try with it ended, however often its player tried it again. A regression is such a game that failed and had built on that Mac on an earlier try, from any commit of the 28 days. Where they failed is nxnative's stage of each failed game's last try; before its first stage, from the Cartouche Builder after 0.14.0 on, the step it was at, as Cartouche Builder reads it from what nxnative said last: read game files (its packages and their keys, a NUP or a dump folder, then the game's profile), check tools (the Mac's tools), pick versions (the base game and the updates it takes), check room (the room the build needs), options (it refused Cartouche Builder's options); before nxnative ran, Cartouche Builder's own: room, keys, unpack (a zipped dump), prepare. A step not said: a build that ended before nxnative's first stage, from a Cartouche Builder before these. Minutes: the median of each Mac's own median build, from its builds that built.
