# nxnative's games on players' iPhones and Macs

What the players of [Cartouche](https://github.com/cartouche-app/Cartouche) measured of nxnative's games from 2026-11-12 to 2026-12-09, on their iPhones and on their Macs, summed up for nxnative's developers each Thursday. How, and what is left out: [telemetry/README.md](https://github.com/cartouche-app/Cartouche/blob/main/telemetry/README.md#nxnatives-page).

5779 game sessions on iPhones and iPads from 273 installs, 1,159.5 hours of play. 1990 of the 4551 sessions that count name their nxnative commit. Every line, and every figure, sums up at least 3 installs, or 3 Macs: a smaller group is left out, and a figure fewer of them gave shows –. The games played on players' Macs, and the builds there, follow the devices.

Set apart: 416 sessions on iPhones whose GPU reads no BC texture (A16 and older), which nxnative refuses, from 21 installs; 61 sessions whose game process ran without Increased Memory Limit, which is Cartouche's doing, from 27 installs; 625 sessions of builds with changes of their own, from 50 installs.

## By game

| Game | nxnative | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `184847c51117` (+72) | 70 | 922 | 159.1 | 30 | 30.0 | 25.2 | 43.8 | 27 | 4% | 1 | 10.1 | 5,990 | 313 of 922 | 34 | 2 | 2 | 24 | 154 |
| Mario Kart World `0400C3F00006E000` | 34 commits | 49 | 269 | 21.9 | 60 | 34.4 | 29.5 | 48.6 | 68 | 19% | 1,514 | 2.3 | 5,632 | 67 of 269 | 2 | 0 | 1 | 25 | 61 |
| Mario Kart 8 Deluxe `0100152000022000` | `0dfd81e44fbd` (+15) | 37 | 178 | 39.3 | 60 | 59.9 | 57.2 | 19.7 | 13 | 31% | 395 | 1.6 | 3,109 | 14 of 178 | 0 | 0 | 0 | 3 | 19 |
| Super Mario Bros. Wonder `010015100B514000` | 19 commits | 32 | 140 | 26.4 | 60 | 59.6 | 57.1 | 22.8 | 27 | 33% | 546 | 0.8 | 3,180 | 12 of 140 | 0 | 0 | 0 | 1 | 23 |
| Donkey Kong Bananza `040074A01BF12000` | 12 commits | 26 | 187 | 20.3 | 60 | 55.8 | 28.6 | 33.7 | 41 | 7% | 52 | 0.9 | 2,324 | 29 of 187 | 28 | 0 | 0 | 0 | 27 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | `03094e0494bf` (+17) | 24 | 189 | 33.7 | 60 | 30.0 | 29.9 | 34.8 | 20 | 3% | 39 | 2.9 | 3,769 | 31 of 189 | 30 | 0 | 0 | 0 | 58 |
| Super Mario Odyssey `0100000000010000` | 17 commits | 23 | 111 | 16.8 | 60 | 59.9 | 57.0 | 18.8 | 9 | 28% | 412 | 5.9 | 4,227 | 45 of 111 | 17 | 0 | 0 | 4 | 19 |
| Pokémon Legends: Z-A `0100F43008C44000` | 17 commits | 14 | 116 | 47.6 | 30 | 30.0 | 29.1 | 37.7 | 14 | 15% | 268 | 1.0 | 3,099 | 18 of 116 | 10 | 0 | 0 | 0 | 12 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `39f77b6966eb` (+12) | 14 | 84 | 16.6 | 60 | 58.6 | 54.8 | 26.7 | 50 | 6% | 113 | 0.3 | 2,186 | 8 of 84 | 16 | 0 | 0 | 0 | 9 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | 10 commits | 13 | 44 | 12.6 | 60 | 30.0 | 29.6 | 35.5 | 25 | 7% | 125 | 4.2 | 3,965 | 11 of 44 | 0 | 0 | 0 | 0 | 2 |
| Pokemon Pokopia `0400A3A01EE4C000` | 19 commits | 11 | 123 | 30.1 | 60 | 59.4 | 53.1 | 27.2 | 46 | 0% | 14 | 0.4 | 1,487 | 45 of 123 | 6 | 0 | 0 | 0 | 16 |
| FINAL FANTASY RESONANCE `0100606026F12000` | 9 commits | 11 | 85 | 51.0 | 60 | 59.8 | 58.0 | 19.3 | 38 | 3% | 74 | 0.5 | 3,876 | 32 of 85 | 0 | 0 | 0 | 0 | 10 |
| The Legend of Zelda: Echoes of Wisdom `01008CF01BAAC000` | 11 commits | 11 | 41 | 15.4 | 60 | 60.0 | 56.5 | 18.5 | 20 | 10% | 328 | 1.3 | 1,800 | 4 of 41 | 0 | 0 | 0 | 0 | 2 |
| Super Mario Galaxy `010099C022B96000` | 6 commits | 11 | 24 | 12.2 | – | – | – | – | – | – | – | – | 1,893 | 2 of 24 | 0 | 0 | 0 | 0 | 17 |
| Mario Tennis Fever `0400D4201C6EA000` | 9 commits | 10 | 35 | 6.5 | 60 | 60.0 | 58.3 | 20.0 | 25 | 4% | 4 | 1.6 | 3,442 | 7 of 35 | 3 | 0 | 0 | 1 | 7 |
| Super Mario 3D World + Bowser's Fury `010028600EBDA000` | 3 commits | 10 | 21 | 1.8 | 60 | 60.0 | 59.5 | 22.2 | 34 | 68% | 1,876 | 0.7 | 1,822 | 1 of 21 | 0 | 0 | 0 | 0 | 5 |
| Fire Emblem Fortune's Weave `04007EF01F8AE000` | 2 commits | 9 | 188 | 75.3 | 60 | 59.9 | 55.0 | 23.6 | 122 | 1% | 218 | 0.8 | 3,389 | 92 of 188 | 2 | 0 | 0 | 0 | 5 |
| Luigi's Mansion 3 `0100DCA0064A6000` | 6 commits | 9 | 42 | 4.2 | 60 | 52.5 | 47.8 | 37.8 | 29 | 4% | 106 | 0.3 | 3,080 | 11 of 42 | 1 | 0 | 0 | 2 | 4 |
| Kirby and the Forgotten Land `01004D300C5AE000` | 3 commits | 9 | 35 | 3.4 | 60 | 35.0 | 29.4 | 33.5 | 30 | 52% | 1,333 | 0.3 | 3,640 | 5 of 35 | 0 | 0 | 0 | 0 | 8 |
| Mario vs. Donkey Kong `0100B99019412000` | 2 commits | 8 | 26 | 0.4 | 60 | 60.0 | 58.8 | 19.3 | 20 | 21% | 259 | 0.8 | 1,058 | 0 of 26 | 0 | 0 | 0 | 0 | 9 |
| Castlevania: Belmont's Curse `0100BA4026E94000` | 4 commits | 8 | 13 | 1.6 | 60 | 59.8 | 55.6 | 20.9 | 30 | 13% | 8 | 2.5 | 1,975 | 0 of 13 | 0 | 0 | 0 | 0 | 0 |
| Animal Crossing: New Horizons `01006F8002326000` | 5 commits | 7 | 35 | 7.8 | 30 | 30.0 | 29.9 | 37.4 | 25 | 4% | 11 | 7.1 | 1,812 | 2 of 35 | 1 | 0 | 0 | 0 | 2 |
| Captain Toad: Treasure Tracker `01009BF0072D4000` | 4 commits | 7 | 22 | 2.0 | 60 | 60.0 | 59.8 | 18.7 | 4 | 18% | 55 | 0.4 | 1,330 | 1 of 22 | 0 | 0 | 0 | 0 | 1 |
| Hollow Knight `0100633007D48000` | 4 commits | 7 | 17 | 0.8 | 60 | 60.0 | 57.8 | 17.3 | 8 | 12% | 0 | 0.3 | 1,537 | 0 of 17 | 10 | 0 | 0 | 0 | 2 |
| Hollow Knight: Silksong `010013C00E930000` | 3 commits | 7 | 16 | 1.9 | 60 | 60.0 | 56.9 | 17.6 | 7 | 3% | 2 | 0.1 | 2,102 | 3 of 16 | 0 | 0 | 0 | 0 | 4 |
| EA SPORTS FC 27 `0100C49025D3E000` | 4 commits | 6 | 192 | 47.4 | 60 | 44.4 | 37.0 | 33.5 | 63 | 0% | 794 | 0.2 | 3,750 | 130 of 192 | 0 | 0 | 0 | 0 | 7 |
| Balatro `0100CD801CE5E000` | 3 commits | 6 | 27 | 3.8 | – | – | – | – | – | – | – | – | – | 0 of 27 | 0 | 0 | 0 | 0 | no summary line |
| Star Fox `0400E88025B1A000` | 4 commits | 6 | 26 | 3.5 | 60 | 57.5 | 30.0 | 21.3 | 18 | 3% | 99 | 29.3 | 3,133 | 11 of 26 | 0 | 0 | 0 | 0 | 5 |
| Cuphead `0100A5C00D162000` | 2 commits | 6 | 23 | 3.1 | 60 | 59.9 | 59.1 | 18.9 | 7 | 2% | 0 | 0.1 | 2,666 | 1 of 23 | 0 | 0 | 0 | 0 | 2 |
| Hades II `0100A00019DE0000` | 3 commits | 6 | 13 | 5.8 | 60 | 59.9 | 55.5 | 21.9 | 21 | 1% | 92 | 0.1 | 2,886 | 5 of 13 | 0 | 0 | 0 | 0 | 0 |
| ANIMAL WELL `010020D01AD24000` | 4 commits | 6 | 7 | 0.2 | 60 | 60.0 | 60.0 | 18.9 | 1 | 12% | 2 | 0.4 | 846 | 0 of 7 | 0 | 0 | 0 | 0 | 1 |
| Hogwarts Legacy `0100F7E00C70E000` | 2 commits | 5 | 79 | 5.1 | 60 | 60.0 | 52.9 | 22.6 | 35 | 8% | 48 | 0.4 | 3,498 | 7 of 79 | 15 | 0 | 0 | 0 | 3 |
| DARK SOULS: REMASTERED `01004AB00A260000` | 2 commits | 5 | 28 | 8.9 | 60 | 59.2 | 45.1 | 19.9 | 34 | 4% | 103 | 0.2 | 1,795 | 4 of 28 | 0 | 0 | 0 | 0 | 3 |
| Metroid Prime Remastered `010012101468C000` | 2 commits | 5 | 11 | 0.4 | 60 | 60.0 | 59.0 | 18.2 | 18 | 16% | 3 | 2.8 | 1,619 | 1 of 11 | 0 | 0 | 0 | 0 | 0 |
| Hyrule Warriors: Age of Calamity `01002B00111A2000` | 3 commits | 5 | 11 | 2.5 | 60 | 45.8 | 30.0 | 32.6 | 79 | 2% | 1,555 | 26.6 | 4,278 | 1 of 11 | 0 | 0 | 0 | 0 | 1 |
| Pokémon Legends: Arceus `01001F5010DFA000` | 3 commits | 5 | 7 | 1.6 | 30 | 29.9 | 29.0 | 38.8 | 21 | 16% | 509 | – | 1,819 | 1 of 7 | 0 | 0 | 0 | 0 | 1 |
| Super Smash Bros. Ultimate `01006A800016E000` | 1 commit | 4 | 69 | 11.7 | 60 | 60.0 | 58.4 | 21.4 | 18 | 25% | 451 | 1.0 | 2,912 | 4 of 69 | 0 | 0 | 0 | 0 | 5 |
| Splatoon Raiders `0400380020056000` | 3 commits | 4 | 19 | 0.8 | 60 | 41.0 | 32.8 | 41.2 | 64 | 5% | 0 | 1.1 | – | 4 of 19 | 0 | 0 | 0 | 1 | 2 |
| Pokémon Scarlet `0100A3D008C5C000` | 1 commit | 4 | 17 | 1.1 | 30 | 29.9 | – | 53.5 | 26 | 14% | 532 | 0.3 | 2,541 | 0 of 17 | 0 | 0 | 0 | 0 | 2 |
| Hades `0100535012974000` | 4 commits | 4 | 15 | 3.2 | – | – | – | – | – | – | – | – | – | 3 of 15 | 0 | 0 | 0 | 0 | 14 |
| OCTOPATH TRAVELER `010057D006492000` | 2 commits | 4 | 14 | 8.2 | 60 | 59.5 | 58.8 | 18.3 | 15 | 3% | 9 | – | 2,601 | 2 of 14 | 1 | 0 | 0 | 0 | 1 |
| DRAGON BALL: Sparking! ZERO `010035F022078000` | 2 commits | 4 | 12 | 0.9 | 60 | 59.3 | 53.0 | 25.4 | 70 | 13% | 752 | 0.1 | 3,004 | 2 of 12 | 0 | 0 | 0 | 0 | 0 |
| ASTRAL CHAIN `01007300020FA000` | 2 commits | 4 | 12 | 2.8 | 60 | 37.5 | 29.9 | 30.1 | 9 | 10% | 48 | 0.1 | 2,684 | 5 of 12 | 0 | 0 | 0 | 0 | 2 |
| Kirby Star Allies `01007E3006DDA000` | 2 commits | 4 | 9 | 1.2 | 60 | 47.3 | 40.6 | 44.5 | 61 | 27% | 913 | – | 4,120 | 4 of 9 | 0 | 0 | 0 | 0 | 0 |
| The Legend of Zelda: Skyward Sword HD `01002DA013484000` | 2 commits | 4 | 8 | 0.9 | 60 | 60.0 | 59.5 | 17.6 | 15 | 39% | 314 | 0.2 | 1,511 | 1 of 8 | 0 | 0 | 0 | 0 | 1 |
| DRAGON QUEST XI S: Echoes of an Elusive Age – Definitive Edition `01006C300E9F0000` | 2 commits | 4 | 8 | 0.4 | 60 | 60.0 | 59.5 | 22.8 | 10 | 37% | 445 | – | 2,359 | 1 of 8 | 0 | 0 | 0 | 0 | 0 |
| Metroid Dread `010093801237C000` | 3 commits | 4 | 8 | 1.3 | 60 | 59.6 | 37.3 | 18.9 | 12 | 7% | 0 | 4.5 | 3,048 | 0 of 8 | 0 | 0 | 0 | 0 | 0 |
| Fast Fusion `040041E0212AE000` | 4 commits | 4 | 8 | 3.1 | 60 | 59.6 | 54.1 | 19.6 | 24 | 5% | 18 | 2.2 | 4,782 | 1 of 8 | 0 | 0 | 0 | 0 | 0 |
| Burnout Paradise Remastered `0100DBF01000A000` | 1 commit | 4 | 7 | 0.6 | 60 | 60.0 | 59.6 | 17.2 | 8 | 0% | 7 | 0.5 | 2,270 | 0 of 7 | 0 | 0 | 0 | 0 | 0 |
| Super Mario Galaxy 2 `0100FD8022DAA000` | 2 commits | 4 | 7 | 3.2 | – | – | – | – | – | – | – | – | – | 1 of 7 | 0 | 0 | 0 | 0 | 5 |
| DRAGON BALL FighterZ `0100A250097F0000` | not said | 3 | 20 | 1.2 | 60 | 59.5 | 55.2 | 18.7 | 17 | 22% | 131 | 0.1 | 3,402 | 0 of 20 | 0 | 0 | 0 | 0 | 0 |
| Tomodachi Life: Living the Dream `010051F0207B2000` | 2 commits | 3 | 19 | 3.0 | 60 | – | – | – | – | – | – | – | – | 0 of 19 | 8 | 0 | 0 | 0 | 0 |
| Donkey Kong Country Returns HD `01009D901BC56000` | 2 commits | 3 | 19 | 0.3 | 60 | – | – | – | – | 16% | – | 0.0 | – | 1 of 19 | 15 | 0 | 0 | 0 | 0 |
| Paper Mario: The Thousand-Year Door `0100ECD018EBE000` | not said | 3 | 19 | 7.0 | 60 | 60.0 | 51.8 | 17.5 | 10 | 14% | 109 | 0.9 | 2,982 | 9 of 19 | 0 | 0 | 0 | 0 | 2 |
| `0100183010F12000` | 1 commit | 3 | 18 | 0.0 | – | – | – | – | – | – | – | – | – | 0 of 18 | 18 | 0 | 0 | 0 | 0 |
| NieR:Automata The End of YoRHa Edition `010056B015FE8000` | 2 commits | 3 | 16 | 3.1 | 60 | 60.0 | 55.8 | 19.1 | – | 1% | – | 0.6 | 727 | 9 of 16 | 0 | 0 | 0 | 0 | 1 |
| `010099A00BC1E000` | not said | 3 | 12 | 1.3 | 60 | 59.9 | – | 18.2 | 9 | 20% | 15 | – | 2,872 | 4 of 12 | 0 | 0 | 0 | 0 | 0 |
| Minecraft Dungeons II `0100A7C01B792000` | 1 commit | 3 | 12 | 0.0 | – | – | – | – | – | – | – | – | – | 0 of 12 | 12 | – | 0 | 0 | 0 |
| Pokémon Sword `0100ABF008968000` | 2 commits | 3 | 10 | 2.6 | 30 | 29.9 | 29.9 | 36.2 | – | 2% | – | 4.3 | 1,485 | 1 of 10 | 0 | 0 | 0 | 0 | 1 |
| Pokémon Brilliant Diamond `0100000011D90000` | 3 commits | 3 | 9 | 1.5 | 60 | – | – | – | – | 6% | – | – | – | 1 of 9 | 0 | 0 | 0 | 0 | 3 |
| Kirby Air Riders `040077201BE50000` | 2 commits | 3 | 9 | 0.2 | 60 | – | – | – | – | – | – | – | – | 0 of 9 | 0 | 0 | 0 | 0 | 5 |
| Metroid Prime 4: Beyond `010019A01E2F2000` | 2 commits | 3 | 7 | 1.6 | 60 | 60.0 | 59.6 | 18.4 | 3 | 3% | 28 | 11.1 | – | 0 of 7 | 0 | 0 | 0 | 0 | 1 |
| Celeste `01002B30028F6000` | 2 commits | 3 | 5 | 0.8 | 60 | – | – | – | – | 1% | – | 0.1 | – | 0 of 5 | 0 | 0 | 0 | 0 | 3 |
| Yoshi and the Mysterious Book `0400245021D2C000` | 2 commits | 3 | 5 | 25.8 | 60 | 59.7 | 39.6 | 23.9 | 20 | 1% | 8 | 58.4 | 3,893 | 1 of 5 | 0 | 0 | 0 | 0 | 0 |
| OCTOPATH TRAVELER 0 `01005270232F2000` | 2 commits | 3 | 4 | 0.1 | 60 | 59.8 | 57.9 | 20.8 | 35 | 27% | 738 | – | 2,096 | 0 of 4 | 0 | 0 | 0 | 0 | 0 |
| Super Mario Party Jamboree `0100965017338000` | not said | 3 | 4 | 1.5 | 60 | 60.0 | – | 18.2 | 14 | 13% | 223 | 9.2 | 3,217 | 0 of 4 | 0 | 0 | 0 | 0 | 0 |

## By game and model

| Game | Model | nxnative | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone19,4` | `8d62601f375f` (+41) | 22 | 259 | 56.0 | 60 | 29.9 | 23.8 | 40.5 | 37 | 3% | 60 | 12.5 | 5,952 | 133 of 259 | 1 | 0 | 0 | 13 | 37 |
| Mario Kart World `0400C3F00006E000` | `iPhone19,4` | 17 commits | 20 | 98 | 6.2 | 60 | 37.8 | 29.5 | 45.7 | 70 | 21% | 1,596 | 1.9 | 5,724 | 18 of 98 | 2 | 0 | 0 | 25 | 12 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone18,2` | 12 commits | 15 | 312 | 32.2 | 30 | 28.3 | 24.0 | 54.2 | 34 | 5% | 6 | 9.6 | 5,914 | 83 of 312 | 26 | 0 | 1 | 7 | 47 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | `iPhone19,4` | 8 commits | 9 | 56 | 5.0 | 60 | 30.0 | 30.0 | 35.0 | 20 | 12% | 125 | 3.3 | 3,363 | 6 of 56 | 4 | 0 | 0 | 0 | 29 |
| Super Mario Bros. Wonder `010015100B514000` | `iPhone19,4` | 8 commits | 9 | 39 | 3.8 | 60 | 60.0 | 56.3 | 20.7 | 25 | 36% | 546 | 1.0 | 3,172 | 5 of 39 | 0 | 0 | 0 | 0 | 4 |
| Mario Kart World `0400C3F00006E000` | `iPhone18,2` | 8 commits | 9 | 30 | 3.6 | 60 | 33.3 | 29.2 | 74.9 | 70 | 22% | 2,495 | 2.3 | 5,612 | 10 of 30 | 0 | 0 | 1 | 0 | 9 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone19,4` | 4 commits | 9 | 26 | 2.9 | 60 | 60.0 | 57.1 | 19.1 | 13 | 45% | 576 | 2.0 | 3,001 | 2 of 26 | 0 | 0 | 0 | 0 | 2 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone19,4` | 5 commits | 8 | 49 | 2.0 | 60 | 56.5 | 32.6 | 29.9 | 46 | 6% | 19 | 0.8 | 2,324 | 10 of 49 | 5 | 0 | 0 | 0 | 3 |
| Pokémon Legends: Z-A `0100F43008C44000` | `iPhone19,4` | 13 commits | 7 | 83 | 42.4 | 30 | 30.0 | 29.6 | 35.5 | 9 | 28% | 268 | 1.1 | 3,624 | 8 of 83 | 9 | 0 | 0 | 0 | 9 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | `iPhone19,4` | 5 commits | 7 | 20 | 7.2 | 60 | 30.0 | 29.5 | 34.7 | 28 | 12% | 292 | 3.5 | 3,498 | 6 of 20 | 0 | 0 | 0 | 0 | 0 |
| Pokemon Pokopia `0400A3A01EE4C000` | `iPhone19,4` | 16 commits | 6 | 88 | 24.9 | 60 | 59.2 | 49.1 | 28.8 | 113 | 0% | 30 | 0.7 | 1,502 | 39 of 88 | 6 | 0 | 0 | 0 | 12 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `iPhone19,4` | 7 commits | 6 | 22 | 10.7 | 60 | 60.0 | 55.8 | 18.9 | 14 | 16% | 135 | 0.4 | 2,198 | 1 of 22 | 0 | 0 | 0 | 0 | 4 |
| Fire Emblem Fortune's Weave `04007EF01F8AE000` | `iPhone19,4` | 2 commits | 6 | 18 | 11.5 | 60 | 59.7 | 52.8 | 24.0 | 236 | 2% | 472 | 3.0 | 3,082 | 9 of 18 | 1 | 0 | 0 | 0 | 0 |
| Super Mario Odyssey `0100000000010000` | `iPhone19,4` | 2 commits | 6 | 8 | 2.1 | 60 | 60.0 | 58.4 | 18.2 | 14 | 68% | 1,271 | 40.3 | 3,530 | 0 of 8 | 0 | 0 | 0 | 0 | 0 |
| The Legend of Zelda: Echoes of Wisdom `01008CF01BAAC000` | `iPhone19,4` | 6 commits | 6 | 7 | 0.8 | 60 | 59.8 | 54.5 | 18.7 | 21 | 37% | 678 | 1.4 | 1,560 | 0 of 7 | 0 | 0 | 0 | 0 | 0 |
| FINAL FANTASY RESONANCE `0100606026F12000` | `iPhone19,4` | 5 commits | 5 | 59 | 25.8 | 60 | 59.8 | 58.5 | 19.3 | 35 | 3% | 49 | 0.3 | 4,583 | 14 of 59 | 0 | 0 | 0 | 0 | 7 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone17,2` | 4 commits | 5 | 34 | 5.3 | 60 | 58.3 | 44.3 | 21.3 | 15 | 19% | 119 | 0.7 | 5,767 | 6 of 34 | 0 | 0 | 0 | 2 | 2 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone18,3` | 4 commits | 5 | 24 | 2.5 | 60 | 60.0 | 57.7 | 19.4 | 8 | 17% | 133 | 2.1 | 4,720 | 1 of 24 | 0 | 0 | 0 | 1 | 3 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone19,2` | 5 commits | 4 | 145 | 33.5 | 60 | 32.0 | 27.2 | 36.7 | 24 | 4% | 5 | 3.7 | 7,152 | 45 of 145 | 0 | 0 | 1 | 3 | 27 |
| Mario Kart World `0400C3F00006E000` | `iPhone18,1` | not said | 4 | 44 | 1.6 | 60 | 30.0 | 25.8 | 199.7 | 118 | 20% | 12,834 | 0.4 | 5,048 | 9 of 44 | 0 | 0 | 0 | 0 | 22 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone18,1` | 1 commit | 4 | 30 | 2.2 | 60 | 30.5 | 22.1 | 38.2 | 35 | 10% | 231 | 0.7 | 2,342 | 3 of 30 | 0 | 0 | 0 | 0 | 13 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `iPhone17,2` | 5 commits | 4 | 28 | 4.3 | 60 | 51.2 | 31.9 | 33.5 | 79 | 1% | 16 | 0.3 | 2,142 | 3 of 28 | 0 | 0 | 0 | 0 | 1 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone18,2` | not said | 4 | 22 | 5.8 | 60 | 36.1 | 19.9 | 34.1 | 45 | 8% | 384 | 0.9 | 2,738 | 5 of 22 | 3 | 0 | 0 | 0 | 3 |
| Super Mario Bros. Wonder `010015100B514000` | `iPhone18,3` | 4 commits | 4 | 21 | 1.2 | 60 | 59.5 | 56.2 | 21.7 | 9 | 8% | 0 | 16.8 | 3,503 | 6 of 21 | 0 | 0 | 0 | 0 | 7 |
| FINAL FANTASY RESONANCE `0100606026F12000` | `iPhone18,2` | 4 commits | 4 | 21 | 24.7 | 60 | 59.8 | 54.0 | 18.7 | 62 | 3% | 98 | – | 3,684 | 14 of 21 | 0 | 0 | 0 | 0 | 3 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone19,3` | 2 commits | 4 | 16 | 3.8 | 60 | 56.8 | 30.5 | 21.3 | 23 | 10% | 65 | 2.4 | 2,378 | 4 of 16 | 0 | 0 | 0 | 0 | 3 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPad19,1` | 6 commits | 4 | 12 | 3.3 | 60 | 30.3 | 28.1 | 35.0 | 10 | 2% | 7 | 264.6 | 6,861 | 0 of 12 | 0 | 0 | 0 | 0 | 0 |
| Super Mario Bros. Wonder `010015100B514000` | `iPhone18,2` | 3 commits | 4 | 7 | 0.3 | 60 | 59.1 | 58.8 | 27.9 | 48 | 60% | 663 | – | 3,396 | 0 of 7 | 0 | 0 | 0 | 0 | 0 |
| Star Fox `0400E88025B1A000` | `iPhone19,4` | 3 commits | 4 | 6 | 1.6 | 60 | 57.5 | 29.7 | 21.3 | 14 | 2% | 0 | 35.7 | 3,430 | 2 of 6 | 0 | 0 | 0 | 0 | 1 |
| Mario vs. Donkey Kong `0100B99019412000` | `iPhone18,2` | 1 commit | 4 | 4 | 0.1 | 60 | 60.0 | 58.8 | 18.6 | 20 | 28% | 503 | 1.2 | 1,187 | 0 of 4 | 0 | 0 | 0 | 0 | 0 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone19,3` | 2 commits | 3 | 59 | 6.0 | 60 | 30.0 | 26.5 | 39.7 | 29 | 6% | 453 | 2.1 | 5,970 | 19 of 59 | 2 | 0 | 0 | 1 | 8 |
| Super Mario Odyssey `0100000000010000` | `iPhone16,1` | 9 commits | 3 | 50 | 6.3 | 60 | 60.0 | 55.0 | 19.1 | 11 | 7% | 11 | 4.6 | 5,886 | 41 of 50 | 15 | 0 | 0 | 3 | 5 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone19,2` | 1 commit | 3 | 41 | 1.8 | 60 | 60.0 | 59.5 | 18.7 | 15 | 38% | 575 | 0.3 | 3,109 | 1 of 41 | 0 | 0 | 0 | 0 | 8 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPad16,3` | 3 commits | 3 | 36 | 4.9 | 60 | 31.4 | 24.9 | 35.3 | 46 | 5% | 0 | 3.4 | 5,288 | 4 of 36 | 3 | 0 | 0 | 0 | 5 |
| Luigi's Mansion 3 `0100DCA0064A6000` | `iPhone19,4` | 3 commits | 3 | 27 | 1.5 | 60 | 59.0 | 50.0 | 26.0 | 23 | 6% | 58 | 0.5 | 3,080 | 5 of 27 | 1 | 0 | 0 | 2 | 3 |
| Super Mario Bros. Wonder `010015100B514000` | `iPhone18,1` | not said | 3 | 26 | 0.2 | 60 | 60.0 | 58.8 | 23.5 | – | 45% | – | – | 2,297 | 1 of 26 | 0 | 0 | 0 | 0 | 6 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone18,1` | 3 commits | 3 | 23 | 2.3 | 60 | 26.7 | 26.4 | 59.1 | 22 | 1% | 0 | 5.6 | 6,584 | 6 of 23 | 0 | 0 | 0 | 0 | 6 |
| Mario Kart World `0400C3F00006E000` | `iPhone19,2` | 2 commits | 3 | 22 | 3.5 | 30 | 40.5 | 29.5 | 39.5 | 29 | 21% | 1,438 | 1.1 | 6,236 | 12 of 22 | 0 | 0 | 0 | 0 | 3 |
| Cuphead `0100A5C00D162000` | `iPhone17,2` | 2 commits | 3 | 19 | 2.7 | 60 | 60.0 | 59.1 | 18.1 | 21 | 2% | 0 | 0.1 | – | 1 of 19 | 0 | 0 | 0 | 0 | 2 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | `iPhone18,3` | 3 commits | 3 | 17 | 7.5 | 30 | 59.4 | 31.1 | 21.5 | 19 | 3% | 15 | 8.2 | 3,771 | 5 of 17 | 0 | 0 | 0 | 0 | 3 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone18,1` | 1 commit | 3 | 16 | 8.0 | 60 | 60.0 | – | 21.1 | 12 | 53% | 585 | 0.3 | 3,651 | 2 of 16 | 0 | 0 | 0 | 0 | 0 |
| Mario Tennis Fever `0400D4201C6EA000` | `iPhone19,4` | 2 commits | 3 | 15 | 1.0 | 60 | – | – | – | – | – | – | 0.1 | – | 2 of 15 | 2 | 0 | 0 | 0 | 6 |
| Kirby and the Forgotten Land `01004D300C5AE000` | `iPhone18,1` | 1 commit | 3 | 10 | 0.8 | 60 | 45.0 | 29.9 | 33.6 | 45 | 45% | 2,860 | – | 3,394 | 1 of 10 | 0 | 0 | 0 | 0 | 0 |
| Super Mario Odyssey `0100000000010000` | `iPad15,7` | not said | 3 | 8 | 0.2 | 60 | 59.5 | 57.0 | 20.1 | – | 67% | – | – | 2,889 | 0 of 8 | 0 | 0 | 0 | 1 | 2 |
| Hollow Knight: Silksong `010013C00E930000` | `iPhone19,4` | 2 commits | 3 | 8 | 0.5 | 60 | 60.0 | 56.4 | 17.6 | 8 | 1% | 0 | 0.1 | – | 1 of 8 | 0 | 0 | 0 | 0 | 1 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone18,2` | not said | 3 | 7 | 0.4 | 60 | 59.4 | 55.7 | 24.4 | 25 | 59% | 1,634 | 1.3 | 3,129 | 1 of 7 | 0 | 0 | 0 | 0 | 0 |
| Super Mario Galaxy `010099C022B96000` | `iPhone18,3` | 4 commits | 3 | 7 | 2.4 | – | – | – | – | – | – | – | – | – | 0 of 7 | 0 | 0 | 0 | 0 | 4 |
| Super Mario Odyssey `0100000000010000` | `iPhone18,3` | 3 commits | 3 | 6 | 0.8 | 60 | 59.7 | 57.0 | 18.6 | 8 | 52% | 0 | – | – | 2 of 6 | 0 | 0 | 0 | 0 | 2 |
| Castlevania: Belmont's Curse `0100BA4026E94000` | `iPhone19,4` | 2 commits | 3 | 6 | 1.3 | 60 | 60.0 | 58.0 | 19.9 | 16 | 28% | 16 | 1.4 | 2,191 | 0 of 6 | 0 | 0 | 0 | 0 | 0 |
| Super Mario Galaxy 2 `0100FD8022DAA000` | `iPhone19,4` | 2 commits | 3 | 5 | 3.2 | – | – | – | – | – | – | – | – | – | 1 of 5 | 0 | 0 | 0 | 0 | 4 |
| Super Mario 3D World + Bowser's Fury `010028600EBDA000` | `iPhone18,2` | 1 commit | 3 | 4 | 0.0 | 60 | 59.8 | 59.5 | 74.8 | – | 78% | – | – | 1,663 | 0 of 4 | 0 | 0 | 0 | 0 | 0 |
| Kirby and the Forgotten Land `01004D300C5AE000` | `iPhone19,4` | 2 commits | 3 | 4 | 0.5 | 60 | – | – | – | – | – | – | – | – | 2 of 4 | 0 | 0 | 0 | 0 | 1 |
| OCTOPATH TRAVELER 0 `01005270232F2000` | `iPhone19,4` | 2 commits | 3 | 4 | 0.1 | 60 | 59.8 | 57.9 | 20.8 | 35 | 27% | 738 | – | 2,096 | 0 of 4 | 0 | 0 | 0 | 0 | 0 |
| ANIMAL WELL `010020D01AD24000` | `iPhone18,3` | 3 commits | 3 | 3 | 0.1 | 60 | 60.0 | 60.0 | 18.6 | – | 0% | – | 0.3 | – | 0 of 3 | 0 | 0 | 0 | 0 | 0 |

## By game and nxnative commit

| Game | nxnative | Shader chain | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `39f77b6966eb` | `de489f269296` | 4 | 13 | 4.3 | 60 | 24.6 | 23.5 | 46.0 | 15 | 1% | 11 | 140.8 | 7,250 | 3 of 13 | 0 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `184847c51117` | not said | 4 | 8 | 1.9 | 60 | 28.6 | 24.1 | 45.2 | 54 | 5% | 44 | 4.4 | – | 0 of 8 | 0 | 0 | 0 | 0 | 3 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `e7dc2d9afdba` | not said | 3 | 23 | 2.3 | 60 | 30.0 | 26.6 | 40.9 | 35 | 6% | 0 | 4.1 | 4,485 | 9 of 23 | 0 | 0 | 0 | 0 | 8 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `39f77b6966eb` | `de489f269296` | 3 | 20 | 3.3 | 60 | 58.4 | 43.5 | 27.7 | 67 | 0% | 0 | 16.8 | 2,211 | 1 of 20 | 1 | 0 | 0 | 0 | 0 |
| Mario Kart 8 Deluxe `0100152000022000` | `0dfd81e44fbd` | `ccb0087380a9` | 3 | 17 | 1.6 | 60 | 60.0 | 57.7 | 18.3 | 3 | 3% | 1 | 76.3 | 3,715 | 0 of 17 | 0 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `8d62601f375f` | not said | 3 | 14 | 5.7 | 30 | 28.4 | 21.1 | 51.6 | 48 | 1% | 58 | 134.5 | 5,955 | 11 of 14 | 0 | 0 | 0 | 1 | 1 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `bee218d97844` | not said | 3 | 14 | 2.6 | 30 | – | – | – | – | – | – | 370.3 | – | 8 of 14 | 0 | – | 0 | 4 | 1 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | `03094e0494bf` | 1 chain | 3 | 8 | 2.2 | 60 | 35.6 | 22.0 | 34.0 | 35 | 15% | 519 | 4.7 | 3,609 | 1 of 8 | 0 | 0 | 0 | 0 | 2 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `d2fd78b402f9` | 1 chain | 3 | 8 | 2.0 | 60 | 43.5 | 28.5 | 55.7 | 69 | 1% | 1 | 3.5 | 6,902 | 3 of 8 | 2 | 2 | 0 | 0 | 0 |

## Crashes

| Game | Signal or exit | Cause | Installs | Sessions | Models | nxnative | Minutes in |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Donkey Kong Country Returns HD `01009D901BC56000` | SIGSEGV | – | 3 | 15 | 3 models | 1 commit | 0.0 |
| Minecraft Dungeons II `0100A7C01B792000` | SIGABRT | – | 3 | 12 | 3 models | 1 commit | 0.0 |
| Pokémon Legends: Z-A `0100F43008C44000` | SIGABRT | – | 3 | 10 | 2 models | 3 commits | 1.2 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | SIGABRT | – | 3 | 5 | 3 models | 1 commit | 0.4 |

## Devices

The installs that started Cartouche, as each last did: 711 installs.

- Models: `iPhone19,4` 122, `iPhone18,2` 77, `iPhone18,3` 44, `iPhone18,1` 40, `iPhone17,2` 34, `iPhone16,2` 31, `iPhone19,3` 25, `iPhone19,2` 22, `iPad16,5` 19, `iPad16,3` 15, `iPhone18,4` 15, `iPad13,8` 14, `iPhone12,1` 14, `iPhone15,4` 14, `iPhone16,1` 14, `iPhone17,3` 13, `iPhone14,5` 12, `iPad15,7` 11, `iPad17,1` 11, `iPhone14,3` 11, `iPhone15,3` 11, `iPhone15,2` 10, `iPhone17,1` 10, `iPhone17,5` 10, `iPhone19,7` 10, `iPhone13,4` 9, `iPad14,3` 7, `iPhone14,7` 7, `iPad19,1` 6, `iPad15,3` 5, `iPhone13,2` 5, `iPad16,6` 4, `iPad16,8` 4, `iPad19,2` 4, `iPad13,11` 3, `iPad13,16` 3, `iPad14,1` 3, `iPad14,8` 3, `iPad17,3` 3, `iPhone12,5` 3, `iPhone17,4` 3; 30 installs on 21 other models.
- iOS: 26.1 5, 26.2 5, 26.5 10, 26.6 18, 26.7 8, 27.0 138, 27.1 5, 27.2 409, 27.3 110.
- The memory limit iOS sets for Cartouche: 8,192 MiB on 234, 6,144 MiB on 220, 4,096 MiB on 62, 3,376 MiB without Increased Memory Limit on 45, 6,656 MiB on 41, 12,288 MiB on 27, 2,348 MiB on 27, 3,072 MiB without Increased Memory Limit on 18, 5,120 MiB without Increased Memory Limit on 12, 16,384 MiB on 10, 2,098 MiB without Increased Memory Limit on 8, 2,867 MiB on 5.
- iPhones whose GPU reads no BC texture (A16 and older): 104 installs.

## Played on players' Macs

Cartouche Builder builds each game's app for the Mac too, from the same commit, and follows each game played on the Mac, started from its Play button or from the Finder: how each play ended, as nxnative's launcher says it in its log. A Mac counts as an install does.

277 plays of 39 games on 49 Macs, 98.5 hours.

| Game | Macs | Plays | Hours | Median minutes | Quit | GPU revoked | Crashed | Stopped | Unknown |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | 19 | 86 | 49.3 | 7.7 | 70 | 3 | 0 | 0 | 13 |
| Mario Kart World `0400C3F00006E000` | 6 | 12 | 25.2 | 11.1 | 8 | 0 | 0 | 0 | 4 |
| Mario Kart 8 Deluxe `0100152000022000` | 5 | 34 | 5.6 | 2.0 | 15 | 0 | 0 | 0 | 19 |
| Super Mario Bros. Wonder `010015100B514000` | 3 | 19 | 0.9 | 1.1 | 16 | 0 | 0 | 0 | 3 |

## Measured on players' Macs

What Cartouche's console on the Mac read of each game played there, in the log nxnative's app for the Mac writes, as Cartouche reads an iPhone's: each Mac counts once, as an install does.

| Game | nxnative | Macs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | 17 commits | 13 | 54 | 56.0 | 60 | 59.3 | 46.6 | 30.1 | 26 | 2% | 6 | 20.0 | 15,376 | 1 | 1 | 0 | 0 | 1 |
| Mario Kart 8 Deluxe `0100152000022000` | 6 commits | 4 | 15 | 4.6 | 60 | 60.0 | 58.5 | 17.8 | 8 | 11% | 0 | 0.9 | – | 0 | 0 | 0 | 0 | 1 |
| Super Mario Bros. Wonder `010015100B514000` | 4 commits | 3 | 17 | 0.8 | 60 | 59.9 | 59.6 | 19.7 | – | 3% | – | 0.3 | – | 0 | 0 | 0 | 0 | 1 |
| Mario Kart World `0400C3F00006E000` | 4 commits | 3 | 5 | 24.4 | 60 | 59.4 | 53.1 | 25.3 | 48 | 0% | 0 | 39.9 | – | 0 | 0 | 0 | 0 | 0 |

## IPAs built on players' Macs, by nxnative commit

Cartouche Builder builds players' games with nxnative's build script, on their Macs. A game of a Mac counts once for a commit, as its last try with it ended, however often its player tried it again. Regressions are the games that fail with the commit and had built on their Mac before, and on how many Macs: a commit that broke a build makes them on several.

In all, from 396 nxnative commits: 1,523 IPAs of 166 games built on 112 Macs, in a median of 18 minutes; 413 failed on 62 Macs.

The steps 3 Macs or more failed at: shader split, 86 on 22 Macs; iOS shaders, 30 on 18 Macs; check v0 files, 15 on 8 Macs; app build, 13 on 9 Macs; rewrite, 13 on 4 Macs; IPA pack, 11 on 5 Macs; extract v0, 8 on 6 Macs; check v327680 files, 7 on 3 Macs; extract v1114112, 7 on 3 Macs; check v1245184 files, 4 on 3 Macs; survey: code modules, 4 on 3 Macs; deliver, 3 on 3 Macs; pack v0, 3 on 3 Macs; a step not said, 121 on 24 Macs; other steps, 88.

| nxnative | Macs | Built | Failed | Regressions | Where they failed |
| --- | --- | --- | --- | --- | --- |
| `39f77b6966eb` | 13 | 47 | 11 | 0 | other steps 11 |
| `72bec7ba4452` | 11 | 21 | 1 | 0 | other steps 1 |
| `5b42b6d369ac` | 10 | 25 | 3 | 0 | other steps 3 |
| `be3c24bff131` | 10 | 24 | 4 | 2 on fewer than 3 Macs | other steps 4 |
| `0c078130f6db` | 8 | 15 | 5 | 0 | other steps 5 |
| `bee218d97844` | 8 | 14 | 4 | 0 | other steps 4 |
| `0dfd81e44fbd` | 7 | 21 | 13 | 0 | other steps 13 |
| `23790f8dcc3a` | 7 | 12 | 0 | 0 | – |
| `24e007bed7c2` | 7 | 9 | 1 | 0 | other steps 1 |
| `8d62601f375f` | 7 | 7 | 6 | 4 on fewer than 3 Macs | shader split 6 |
| `b06f4e0e4ac2` | 7 | 10 | 2 | 0 | other steps 2 |
| `b9191435240c` | 7 | 22 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `0b5fd6020093` | 6 | 5 | 3 | 1 on fewer than 3 Macs | other steps 3 |
| `184847c51117` | 6 | 12 | 0 | 0 | – |
| `a67c884ff5f8` | 6 | 6 | 4 | 3 on 3 Macs | other steps 4 |
| `d14217007e76` | 6 | 8 | 2 | 0 | other steps 2 |
| `2caac44f409f` | 5 | 31 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `33c734f61963` | 5 | 5 | 2 | 0 | other steps 2 |
| `6feb1d3f0e28` | 5 | 25 | 14 | 8 on fewer than 3 Macs | other steps 14 |
| `8d44bd6ac34a` | 5 | 4 | 19 | 4 on 4 Macs | shader split 6, other steps 13 |
| `e237dca70272` | 5 | 33 | 3 | 2 on fewer than 3 Macs | other steps 3 |
| `eed6ffc95a0f` | 5 | 3 | 3 | 3 on fewer than 3 Macs | other steps 3 |
| `efdac60a0a3c` | 5 | 23 | 0 | 0 | – |
| `0293739df4d9` | 4 | 8 | 0 | 0 | – |
| `130ef2936771` | 4 | 3 | 3 | 2 on fewer than 3 Macs | other steps 3 |
| `2dacca8d0031` | 4 | 26 | 5 | 0 | other steps 5 |
| `2f959ede5f1e` | 4 | 8 | 1 | 0 | other steps 1 |
| `547c5db647a2` | 4 | 12 | 3 | 0 | other steps 3 |
| `55d32282b6b2` | 4 | 18 | 1 | 0 | other steps 1 |
| `786715256f37` | 4 | 0 | 5 | 0 | app build 5 |
| `7ebb76eda8ec` | 4 | 3 | 3 | 3 on 3 Macs | shader split 3 |
| `806fabe19829` | 4 | 9 | 0 | 0 | – |
| `9b1d34a8098a` | 4 | 4 | 0 | 0 | – |
| `c027dcd1e1e1` | 4 | 13 | 0 | 0 | – |
| `e4b0d9b75d39` | 4 | 11 | 4 | 0 | other steps 4 |
| `e693bb8993ba` | 4 | 38 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `e7dc2d9afdba` | 4 | 4 | 0 | 0 | – |
| `002724b8e6ae` | 3 | 5 | 0 | 0 | – |
| `01e621b0124e` | 3 | 2 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `087faba98da2` | 3 | 4 | 3 | 0 | other steps 3 |
| `0efbf272022b` | 3 | 16 | 2 | 2 on fewer than 3 Macs | other steps 2 |
| `12809b7d0fa1` | 3 | 8 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `2e6edda4d334` | 3 | 3 | 2 | 0 | other steps 2 |
| `3084f7a205bc` | 3 | 4 | 2 | 0 | other steps 2 |
| `385079757d3a` | 3 | 8 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `3984f5aa3171` | 3 | 4 | 4 | 2 on fewer than 3 Macs | other steps 4 |
| `442acc3773cc` | 3 | 13 | 1 | 0 | other steps 1 |
| `4c65ddee2120` | 3 | 23 | 0 | 0 | – |
| `4cda80ea694a` | 3 | 1 | 5 | 3 on fewer than 3 Macs | other steps 5 |
| `56d340099b65` | 3 | 8 | 1 | 0 | other steps 1 |
| `5dfc86ae80c5` | 3 | 5 | 0 | 0 | – |
| `64e919d5e382` | 3 | 7 | 12 | 3 on fewer than 3 Macs | other steps 12 |
| `8b185af37f2b` | 3 | 10 | 1 | 0 | other steps 1 |
| `8b9db21b1d91` | 3 | 4 | 0 | 0 | – |
| `8d44aaf8f3a5` | 3 | 1 | 4 | 0 | other steps 4 |
| `ab8ba46ffbd9` | 3 | 6 | 0 | 0 | – |
| `b989137a51d0` | 3 | 4 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `cb126758411b` | 3 | 5 | 1 | 0 | other steps 1 |
| `d2f9ddea91fa` | 3 | 6 | 10 | 1 on fewer than 3 Macs | other steps 10 |
| `d2fd78b402f9` | 3 | 10 | 3 | 0 | other steps 3 |
| `d6585a2de864` | 3 | 1 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `d70a4b723c05` | 3 | 8 | 0 | 0 | – |
| `e32990aeacbc` | 3 | 13 | 1 | 0 | other steps 1 |
| `f36fa59becd8` | 3 | 3 | 2 | 1 on fewer than 3 Macs | other steps 2 |

## Mac apps built on players' Macs, by nxnative commit

Cartouche Builder also builds each game's app for the Mac it builds on, from the same commit and files, after its IPA or alone. A game of a Mac counts once for a commit, as its last try with it ended, however often its player tried it again. Regressions are the games that fail with the commit and had built on their Mac before, and on how many Macs: a commit that broke a build makes them on several.

In all, from 176 nxnative commits: 632 Mac apps of 123 games built on 62 Macs, in a median of 20 minutes; 15 failed on 10 Macs.

The steps 3 Macs or more failed at: shader split, 5 on 3 Macs; other steps, 10.

| nxnative | Macs | Built | Failed | Regressions | Where they failed |
| --- | --- | --- | --- | --- | --- |
| `39f77b6966eb` | 6 | 20 | 1 | 0 | other steps 1 |
| `24e007bed7c2` | 5 | 11 | 0 | 0 | – |
| `72bec7ba4452` | 5 | 5 | 0 | 0 | – |
| `b9191435240c` | 4 | 13 | 0 | 0 | – |
| `be3c24bff131` | 4 | 8 | 0 | 0 | – |
| `184847c51117` | 3 | 8 | 0 | 0 | – |
| `5b42b6d369ac` | 3 | 4 | 0 | 0 | – |
| `6feb1d3f0e28` | 3 | 18 | 0 | 0 | – |
| `73150dd93e3d` | 3 | 7 | 0 | 0 | – |
| `d2fd78b402f9` | 3 | 19 | 1 | 0 | other steps 1 |
| `e237dca70272` | 3 | 31 | 0 | 0 | – |
| `e4b0d9b75d39` | 3 | 4 | 0 | 0 | – |
| `e693bb8993ba` | 3 | 30 | 0 | 0 | – |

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
- Builds, of IPAs and of Mac apps: the Macs whose Cartouche Builder follows a fork of nxnative are left out, and so are the builds the player stopped and the errors of Cartouche Builder's own code. A game of a Mac counts once for a commit, as its last try with it ended, however often its player tried it again. A regression is such a game that failed and had built on that Mac on an earlier try, from any commit of the 28 days. Where they failed is nxnative's stage of each failed game's last try. Minutes: the median of each Mac's own median build, from its builds that built.
