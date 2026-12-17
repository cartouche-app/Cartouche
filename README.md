# nxnative's games on players' iPhones and Macs

What the players of [Cartouche](https://github.com/cartouche-app/Cartouche) measured of nxnative's games from 2026-11-19 to 2026-12-16, on their iPhones and on their Macs, summed up for nxnative's developers each Thursday. How, and what is left out: [telemetry/README.md](https://github.com/cartouche-app/Cartouche/blob/main/telemetry/README.md#nxnatives-page).

6526 game sessions on iPhones and iPads from 303 installs, 1,487.6 hours of play. 2639 of the 5309 sessions that count name their nxnative commit. Every line, and every figure, sums up at least 3 installs, or 3 Macs: a smaller group is left out, and a figure fewer of them gave shows –. The games played on players' Macs, and the builds there, follow the devices.

Set apart: 570 sessions on iPhones whose GPU reads no BC texture (A16 and older), which nxnative refuses, from 22 installs; 13 sessions whose game process ran without Increased Memory Limit, which is Cartouche's doing, from 8 installs; 583 sessions of builds with changes of their own, from 54 installs.

## By game

| Game | nxnative | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `39f77b6966eb` (+85) | 74 | 918 | 251.3 | 30 | 30.0 | 24.9 | 44.4 | 35 | 4% | 2 | 8.1 | 6,154 | 289 of 918 | 35 | 2 | 0 | 5 | 172 |
| Mario Kart World `0400C3F00006E000` | 36 commits | 45 | 206 | 39.8 | 60 | 45.0 | 32.2 | 38.6 | 49 | 8% | 225 | 4.2 | 5,724 | 64 of 206 | 2 | 0 | 0 | 9 | 35 |
| Mario Kart 8 Deluxe `0100152000022000` | `0dfd81e44fbd` (+16) | 41 | 226 | 32.8 | 60 | 60.0 | 57.2 | 19.1 | 11 | 25% | 119 | 2.0 | 3,216 | 23 of 226 | 0 | 0 | 0 | 2 | 26 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | 27 commits | 30 | 245 | 63.1 | 60 | 30.0 | 29.9 | 34.4 | 21 | 2% | 3 | 2.2 | 3,791 | 57 of 245 | 38 | 0 | 0 | 0 | 25 |
| Donkey Kong Bananza `040074A01BF12000` | 19 commits | 29 | 180 | 21.7 | 60 | 39.0 | 26.6 | 34.0 | 30 | 5% | 19 | 3.0 | 2,314 | 36 of 180 | 25 | 0 | 0 | 0 | 28 |
| Super Mario Bros. Wonder `010015100B514000` | 20 commits | 29 | 125 | 14.6 | 60 | 60.0 | 59.0 | 20.7 | 10 | 13% | 0 | 6.7 | 3,172 | 13 of 125 | 0 | 0 | 0 | 0 | 22 |
| Super Mario Odyssey `0100000000010000` | 20 commits | 25 | 125 | 20.3 | 60 | 60.0 | 57.8 | 17.8 | 8 | 22% | 0 | 8.5 | 4,168 | 50 of 125 | 15 | 0 | 0 | 4 | 22 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | 15 commits | 22 | 105 | 14.5 | 60 | 30.0 | 29.8 | 35.3 | 20 | 6% | 25 | 22.5 | 4,420 | 49 of 105 | 12 | 0 | 0 | 0 | 14 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `39f77b6966eb` (+16) | 17 | 87 | 22.4 | 60 | 59.0 | 47.1 | 23.6 | 43 | 2% | 0 | 0.5 | 2,211 | 15 of 87 | 9 | 0 | 0 | 0 | 5 |
| Pokemon Pokopia `0400A3A01EE4C000` | 23 commits | 16 | 146 | 40.5 | 60 | 59.4 | 55.2 | 24.5 | 47 | 0% | 0 | 1.1 | 1,378 | 65 of 146 | 6 | 0 | 0 | 0 | 19 |
| Pokémon Legends: Z-A `0100F43008C44000` | 15 commits | 15 | 74 | 13.7 | 30 | 30.0 | 29.9 | 34.2 | 9 | 13% | 120 | 1.4 | 3,099 | 14 of 74 | 2 | 0 | 0 | 0 | 8 |
| Super Mario 3D World + Bowser's Fury `010028600EBDA000` | 6 commits | 13 | 23 | 2.4 | 60 | 60.0 | 59.6 | 20.3 | 28 | 53% | 530 | 35.0 | 1,860 | 1 of 23 | 0 | 0 | 0 | 0 | 1 |
| FINAL FANTASY RESONANCE `0100606026F12000` | 13 commits | 12 | 90 | 53.0 | 60 | 59.8 | 58.2 | 20.6 | 41 | 1% | 1 | 1.2 | 4,548 | 36 of 90 | 1 | 0 | 0 | 0 | 8 |
| Fire Emblem Fortune's Weave `04007EF01F8AE000` | 6 commits | 11 | 226 | 102.3 | 60 | 60.0 | 57.7 | 23.0 | 74 | 0% | 4 | 5.0 | 2,775 | 110 of 226 | 8 | 7 | 0 | 0 | 5 |
| Mario Tennis Fever `0400D4201C6EA000` | 10 commits | 10 | 30 | 10.6 | 60 | 60.0 | 58.0 | 20.6 | 20 | 4% | 3 | 3.0 | 3,502 | 5 of 30 | 3 | 0 | 0 | 1 | 2 |
| Hades II `0100A00019DE0000` | 6 commits | 10 | 25 | 9.7 | 60 | 59.8 | 58.0 | 24.4 | 16 | 0% | 0 | 0.1 | 2,315 | 8 of 25 | 5 | 0 | 0 | 0 | 3 |
| Star Fox `0400E88025B1A000` | 7 commits | 9 | 21 | 2.2 | 60 | 57.5 | 34.6 | 22.4 | 14 | 1% | 0 | 40.9 | 3,269 | 6 of 21 | 0 | 0 | 0 | 0 | 2 |
| Castlevania: Belmont's Curse `0100BA4026E94000` | 6 commits | 9 | 19 | 2.9 | 60 | 60.0 | 57.5 | 19.9 | 22 | 6% | 0 | 1.8 | 1,776 | 2 of 19 | 0 | 0 | 0 | 0 | 0 |
| Kirby and the Forgotten Land `01004D300C5AE000` | 4 commits | 9 | 18 | 1.4 | 60 | 37.5 | 29.8 | 31.2 | 10 | 42% | 1,125 | 0.3 | 3,640 | 4 of 18 | 0 | 0 | 0 | 0 | 2 |
| Super Smash Bros. Ultimate `01006A800016E000` | 4 commits | 8 | 78 | 12.3 | 60 | 60.0 | 58.5 | 21.1 | 18 | 36% | 55 | 1.9 | 3,076 | 9 of 78 | 0 | 0 | 0 | 0 | 6 |
| Animal Crossing: New Horizons `01006F8002326000` | 9 commits | 8 | 66 | 22.9 | 30 | 30.0 | 29.9 | 34.8 | 13 | 5% | 5 | 7.1 | 2,076 | 3 of 66 | 1 | 0 | 0 | 0 | 2 |
| The Legend of Zelda: Echoes of Wisdom `01008CF01BAAC000` | 9 commits | 8 | 47 | 21.7 | 60 | 60.0 | 57.6 | 18.8 | 23 | 6% | 0 | 2.1 | 1,812 | 7 of 47 | 0 | 0 | 0 | 0 | 3 |
| DARK SOULS: REMASTERED `01004AB00A260000` | 3 commits | 8 | 44 | 12.8 | 60 | 59.4 | 49.6 | 19.9 | 12 | 2% | 6 | 0.3 | 1,720 | 12 of 44 | 0 | 0 | 0 | 0 | 3 |
| Captain Toad: Treasure Tracker `01009BF0072D4000` | 5 commits | 8 | 28 | 1.3 | 60 | 60.0 | 60.0 | 19.6 | 8 | 0% | 0 | 0.2 | 1,330 | 2 of 28 | 0 | 0 | 0 | 0 | 7 |
| Luigi's Mansion 3 `0100DCA0064A6000` | 6 commits | 8 | 28 | 5.8 | 60 | 38.6 | 35.3 | 32.1 | 23 | 4% | 49 | 0.3 | 3,476 | 11 of 28 | 0 | 0 | 0 | 1 | 5 |
| Hollow Knight: Silksong `010013C00E930000` | 5 commits | 8 | 23 | 2.3 | 60 | 60.0 | 57.7 | 17.3 | 6 | 1% | 0 | 0.1 | 2,198 | 3 of 23 | 0 | 0 | 0 | 0 | 3 |
| Metroid Dread `010093801237C000` | 5 commits | 8 | 18 | 2.0 | 60 | 59.8 | 49.3 | 19.3 | 10 | 1% | 0 | 4.5 | 2,664 | 1 of 18 | 0 | 0 | 0 | 0 | 2 |
| Mario vs. Donkey Kong `0100B99019412000` | 4 commits | 8 | 18 | 0.9 | 60 | 60.0 | 58.6 | 19.7 | 11 | 15% | 102 | 0.9 | 1,102 | 0 of 18 | 0 | 0 | 0 | 0 | 2 |
| EA SPORTS FC 27 `0100C49025D3E000` | 5 commits | 7 | 218 | 56.5 | 60 | 58.8 | 43.8 | 35.4 | 57 | 0% | 252 | 0.2 | 3,858 | 150 of 218 | 0 | 0 | 0 | 0 | 10 |
| Hogwarts Legacy `0100F7E00C70E000` | 2 commits | 7 | 176 | 16.4 | 60 | 60.0 | 52.9 | 22.6 | 35 | 2% | 48 | 0.8 | 4,162 | 48 of 176 | 15 | 0 | 12 | 0 | 29 |
| OCTOPATH TRAVELER 0 `01005270232F2000` | 3 commits | 7 | 46 | 6.1 | 60 | 59.8 | 57.8 | 21.2 | 38 | 5% | 0 | 0.2 | 2,369 | 16 of 46 | 3 | 0 | 0 | 0 | 5 |
| Pokémon Brilliant Diamond `0100000011D90000` | 5 commits | 7 | 30 | 3.4 | 60 | 60.0 | 58.4 | 18.1 | 17 | 8% | 20 | 0.7 | 2,714 | 1 of 30 | 0 | 0 | 0 | 0 | 5 |
| Cuphead `0100A5C00D162000` | 3 commits | 7 | 29 | 5.5 | 60 | 60.0 | 59.2 | 18.1 | 7 | 2% | 0 | 0.1 | 2,824 | 2 of 29 | 0 | 0 | 0 | 0 | 2 |
| Splatoon Raiders `0400380020056000` | 5 commits | 7 | 29 | 2.0 | 60 | 43.9 | 31.2 | 39.9 | 39 | 5% | 0 | 1.8 | 7,680 | 8 of 29 | 0 | 0 | 0 | 1 | 3 |
| Balatro `0100CD801CE5E000` | 4 commits | 7 | 17 | 3.6 | – | – | – | – | – | – | – | – | – | 0 of 17 | 0 | 0 | 0 | 0 | no summary line |
| Pokémon Legends: Arceus `01001F5010DFA000` | 6 commits | 7 | 11 | 1.3 | 30 | 29.9 | 29.4 | 36.6 | 14 | 14% | 205 | 44.4 | 2,378 | 2 of 11 | 0 | 0 | 0 | 0 | 3 |
| Hollow Knight `0100633007D48000` | 6 commits | 6 | 44 | 8.3 | 60 | 60.0 | 58.8 | 17.2 | 4 | 0% | 0 | 0.3 | – | 0 of 44 | 24 | 0 | 0 | 0 | 1 |
| Paper Mario: The Thousand-Year Door `0100ECD018EBE000` | 3 commits | 6 | 42 | 16.9 | 60 | 45.0 | 29.9 | 26.6 | 14 | 9% | 14 | 1.0 | 2,982 | 18 of 42 | 0 | 0 | 0 | 0 | 8 |
| Pokémon Sword `0100ABF008968000` | 6 commits | 6 | 32 | 3.0 | 30 | 30.0 | 29.9 | 35.7 | 40 | 1% | 0 | 3.1 | 3,179 | 11 of 32 | 0 | 0 | 0 | 0 | 2 |
| ANIMAL WELL `010020D01AD24000` | 4 commits | 6 | 11 | 0.3 | 60 | 60.0 | 60.0 | 19.2 | 3 | 9% | 2 | 0.2 | 855 | 0 of 11 | 0 | 0 | 0 | 0 | 1 |
| Hades `0100535012974000` | 5 commits | 6 | 10 | 2.3 | – | – | – | – | – | – | – | – | 2,099 | 0 of 10 | 0 | 0 | 0 | 0 | 2 |
| Hyrule Warriors: Age of Calamity `01002B00111A2000` | 3 commits | 5 | 14 | 2.9 | 60 | 43.6 | 30.0 | 32.6 | 79 | 2% | 1,555 | 10.1 | 4,278 | 2 of 14 | 0 | 0 | 0 | 0 | 1 |
| Metroid Prime Remastered `010012101468C000` | 2 commits | 5 | 13 | 0.9 | 60 | 60.0 | 59.0 | 18.0 | 15 | 21% | 3 | 2.8 | 2,152 | 1 of 13 | 0 | 0 | 0 | 0 | 0 |
| Super Mario Galaxy `010099C022B96000` | 5 commits | 5 | 12 | 1.5 | – | – | – | – | – | – | – | – | 1,869 | 4 of 12 | 0 | 0 | 0 | 0 | 2 |
| Burnout Paradise Remastered `0100DBF01000A000` | 3 commits | 5 | 10 | 11.3 | 60 | 60.0 | 59.6 | 17.1 | 4 | 0% | 0 | 0.5 | 2,270 | 1 of 10 | 0 | 0 | 0 | 0 | 0 |
| Fast Fusion `040041E0212AE000` | 5 commits | 5 | 8 | 0.4 | 60 | 59.4 | 53.6 | 19.6 | 28 | 1% | 0 | 2.1 | 4,700 | 3 of 8 | 2 | 2 | 0 | 0 | 0 |
| Donkey Kong Country Returns HD `01009D901BC56000` | 3 commits | 4 | 31 | 0.5 | 60 | 60.0 | 59.8 | 23.9 | 8 | 15% | 110 | 0.0 | – | 1 of 31 | 16 | 0 | 0 | 0 | 3 |
| Kirby Air Riders `040077201BE50000` | 2 commits | 4 | 16 | 1.2 | 60 | 58.4 | 48.1 | 63.1 | 3 | 17% | 824 | 2.8 | 2,638 | 2 of 16 | 2 | 2 | 0 | 0 | 9 |
| DRAGON BALL: Sparking! ZERO `010035F022078000` | 2 commits | 4 | 14 | 0.8 | 60 | 59.0 | 54.5 | 27.5 | 62 | 9% | 163 | 4.8 | 3,004 | 1 of 14 | 0 | 0 | 0 | 0 | 0 |
| Donkey Kong Country: Tropical Freeze `0100C1F0051B6000` | 2 commits | 4 | 12 | 0.7 | 60 | 59.1 | 57.9 | 27.7 | 13 | 42% | 197 | 0.1 | 2,278 | 1 of 12 | 1 | 0 | 0 | 0 | 0 |
| Kirby Star Allies `01007E3006DDA000` | 2 commits | 4 | 10 | 0.8 | 60 | 59.9 | 51.7 | 27.4 | – | 44% | – | – | 3,756 | 1 of 10 | 0 | 0 | 0 | 0 | 0 |
| Celeste `01002B30028F6000` | 2 commits | 4 | 9 | 0.9 | 60 | 59.9 | 59.7 | 17.5 | 9 | 1% | 0 | 0.1 | 1,570 | 0 of 9 | 0 | 0 | 0 | 0 | 3 |
| Fire Emblem: Three Houses `010055D009F78000` | 3 commits | 4 | 9 | 7.2 | 60 | 59.9 | 59.5 | 19.5 | 6 | 8% | 0 | 0.1 | 3,764 | 0 of 9 | 1 | 1 | 0 | 0 | 1 |
| ASTRAL CHAIN `01007300020FA000` | 3 commits | 4 | 9 | 3.0 | 30 | 45.0 | 29.8 | 26.3 | 9 | 1% | 0 | 3.4 | 2,708 | 7 of 9 | 0 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Skyward Sword HD `01002DA013484000` | 2 commits | 4 | 7 | 0.4 | 60 | 60.0 | 59.8 | 17.4 | 15 | 43% | 225 | 4.8 | 1,494 | 2 of 7 | 0 | 0 | 0 | 0 | 1 |
| Super Mario Galaxy 2 `0100FD8022DAA000` | 2 commits | 4 | 5 | 3.2 | – | – | – | – | – | – | – | – | – | 1 of 5 | 0 | 0 | 0 | 0 | 3 |
| JUMP FORCE Deluxe Edition `0100183010F12000` | 1 commit | 3 | 18 | 0.0 | – | – | – | – | – | – | – | – | – | 0 of 18 | 18 | 0 | 0 | 0 | 0 |
| NieR:Automata The End of YoRHa Edition `010056B015FE8000` | 3 commits | 3 | 17 | 5.3 | 60 | 60.0 | 55.8 | 19.1 | 59 | 1% | 8 | 0.6 | 2,969 | 9 of 17 | 0 | 0 | 0 | 0 | 1 |
| Trails in the Sky 1st Chapter `01002C9022770000` | 3 commits | 3 | 15 | 1.7 | 60 | – | – | – | – | – | – | – | – | 0 of 15 | 6 | 0 | 0 | 0 | 0 |
| Pokémon Scarlet `0100A3D008C5C000` | 2 commits | 3 | 14 | 0.6 | 30 | 29.8 | 29.6 | 51.1 | 49 | 13% | 532 | 0.5 | 2,445 | 0 of 14 | 0 | 0 | 0 | 0 | 2 |
| DRAGON BALL FighterZ `0100A250097F0000` | not said | 3 | 13 | 1.1 | 60 | 59.5 | 55.3 | 18.7 | 18 | 17% | 62 | 0.1 | 3,186 | 0 of 13 | 0 | 0 | 0 | 0 | 0 |
| Need For Speed™ Hot Pursuit Remastered `010029B0118E8000` | 2 commits | 3 | 8 | 0.5 | 60 | 59.9 | 59.2 | 18.7 | 10 | 29% | 132 | 1.0 | – | 1 of 8 | 0 | 0 | 0 | 0 | 1 |
| Persona 5 Royal `01005CA01580E000` | 2 commits | 3 | 8 | 25.4 | 60 | 60.0 | 59.8 | 18.8 | 2 | 0% | 0 | – | 2,367 | 1 of 8 | 0 | 0 | 0 | 0 | 0 |
| Red Dead Redemption `01007820196A6000` | 3 commits | 3 | 8 | 0.8 | 60 | 59.0 | 57.0 | 19.3 | 18 | 1% | 0 | 1.1 | – | 1 of 8 | 1 | 0 | 0 | 0 | 1 |
| Metroid Prime 4: Beyond `010019A01E2F2000` | 2 commits | 3 | 7 | 1.6 | 60 | 60.0 | 59.6 | 18.4 | 3 | 3% | 28 | 11.1 | – | 0 of 7 | 0 | 0 | 0 | 0 | 1 |
| Portal 2 `0100ABD01785C000` | 1 commit | 3 | 6 | 0.8 | 60 | 60.0 | 59.6 | 20.0 | 6 | 14% | 78 | 0.0 | – | 0 of 6 | 0 | 0 | 0 | 0 | 2 |
| Mario Party Superstars `01006FE013472000` | 2 commits | 3 | 5 | 0.3 | 60 | 60.0 | 59.4 | 17.9 | 7 | 24% | 16 | 41.8 | 1,982 | 0 of 5 | 0 | 0 | 0 | 0 | 1 |
| Yoshi and the Mysterious Book `0400245021D2C000` | 2 commits | 3 | 5 | 25.8 | 60 | 59.7 | 39.6 | 23.9 | 20 | 1% | 8 | 58.4 | 3,893 | 1 of 5 | 0 | 0 | 0 | 0 | 0 |
| Unicorn Overlord `010069401ADB8000` | 1 commit | 3 | 4 | 0.2 | 60 | – | – | – | – | 0% | – | 0.7 | – | 0 of 4 | 0 | 0 | 0 | 0 | 1 |
| OCTOPATH TRAVELER II `0100A3501946E000` | 2 commits | 3 | 4 | 0.1 | 60 | 59.8 | 55.5 | 23.4 | 67 | 2% | 9 | 7.3 | 2,487 | 2 of 4 | 0 | 0 | 0 | 0 | 0 |

## By game and model

| Game | Model | nxnative | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone19,4` | 38 commits | 18 | 197 | 40.6 | 60 | 29.7 | 24.0 | 49.8 | 40 | 4% | 17 | 6.3 | 6,000 | 93 of 197 | 1 | 0 | 0 | 2 | 48 |
| Mario Kart World `0400C3F00006E000` | `iPhone19,4` | 15 commits | 17 | 81 | 6.2 | 60 | 47.0 | 33.5 | 37.9 | 40 | 10% | 225 | 3.5 | 5,816 | 20 of 81 | 1 | 0 | 0 | 9 | 12 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone18,2` | 14 commits | 12 | 307 | 41.5 | 30 | 29.0 | 23.4 | 54.5 | 41 | 5% | 50 | 38.6 | 5,929 | 88 of 307 | 29 | 0 | 0 | 0 | 45 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone19,4` | `0dfd81e44fbd` (+3) | 11 | 53 | 5.1 | 60 | 60.0 | 57.2 | 18.9 | 10 | 33% | 130 | 1.6 | 2,946 | 6 of 53 | 0 | 0 | 0 | 0 | 7 |
| Super Mario Bros. Wonder `010015100B514000` | `iPhone19,4` | 9 commits | 10 | 32 | 2.2 | 60 | 60.0 | 58.8 | 20.5 | 14 | 17% | 0 | 19.5 | 2,730 | 6 of 32 | 0 | 0 | 0 | 0 | 4 |
| Mario Kart World `0400C3F00006E000` | `iPhone18,2` | 8 commits | 8 | 35 | 22.7 | 60 | 42.5 | 29.8 | 43.7 | 66 | 7% | 299 | 8.8 | 5,694 | 15 of 35 | 0 | 0 | 0 | 0 | 8 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | `iPhone19,4` | 7 commits | 7 | 39 | 6.0 | 60 | 30.0 | 29.8 | 34.7 | 17 | 9% | 0 | 4.7 | 3,811 | 11 of 39 | 4 | 0 | 0 | 0 | 5 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone19,4` | 5 commits | 7 | 38 | 1.8 | 60 | 56.1 | 36.0 | 27.7 | 35 | 7% | 7 | 0.7 | 2,250 | 8 of 38 | 5 | 0 | 0 | 0 | 6 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone17,2` | 4 commits | 6 | 45 | 8.6 | 60 | 55.4 | 42.5 | 22.7 | 15 | 14% | 24 | 10.0 | 5,358 | 10 of 45 | 0 | 0 | 0 | 1 | 3 |
| Pokémon Legends: Z-A `0100F43008C44000` | `iPhone19,4` | 7 commits | 6 | 37 | 7.9 | 30 | 30.0 | 29.8 | 34.5 | 8 | 32% | 171 | 1.2 | 3,514 | 1 of 37 | 0 | 0 | 0 | 0 | 5 |
| FINAL FANTASY RESONANCE `0100606026F12000` | `iPhone19,4` | 7 commits | 6 | 35 | 17.8 | 60 | 59.8 | 58.5 | 20.4 | 35 | 2% | 1 | 0.7 | 3,663 | 4 of 35 | 0 | 0 | 0 | 0 | 1 |
| Pokemon Pokopia `0400A3A01EE4C000` | `iPhone19,4` | 16 commits | 5 | 104 | 33.1 | 60 | 59.0 | 50.5 | 28.4 | 118 | 0% | 23 | 1.0 | 1,516 | 53 of 104 | 6 | 0 | 0 | 0 | 14 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | `iPhone18,3` | 5 commits | 5 | 57 | 14.8 | 60 | 59.3 | 31.1 | 21.5 | 28 | 5% | 59 | 0.8 | 3,579 | 17 of 57 | 0 | 0 | 0 | 0 | 6 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `iPhone17,2` | 7 commits | 5 | 39 | 10.5 | 60 | 51.6 | 33.1 | 33.6 | 82 | 1% | 0 | 0.5 | 2,211 | 5 of 39 | 0 | 0 | 0 | 0 | 2 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone18,3` | 3 commits | 5 | 26 | 2.4 | 60 | 60.0 | 46.7 | 19.7 | 8 | 15% | 7 | 2.2 | 4,720 | 1 of 26 | 0 | 0 | 0 | 1 | 3 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | `iPhone19,4` | 3 commits | 5 | 24 | 2.2 | 30 | 39.5 | 29.7 | 31.4 | 20 | 17% | 609 | 12.1 | – | 4 of 24 | 12 | 0 | 0 | 0 | 3 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone18,2` | 1 commit | 5 | 18 | 1.1 | 60 | 59.6 | 57.4 | 19.3 | 22 | 44% | 997 | 1.3 | 2,898 | 1 of 18 | 0 | 0 | 0 | 0 | 2 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `iPhone19,4` | 6 commits | 5 | 15 | 8.6 | 60 | 60.0 | 55.2 | 19.2 | 22 | 10% | 0 | 0.5 | 2,281 | 1 of 15 | 0 | 0 | 0 | 0 | 1 |
| Fire Emblem Fortune's Weave `04007EF01F8AE000` | `iPhone19,4` | 3 commits | 5 | 9 | 8.8 | 60 | 59.9 | 55.9 | 23.2 | 85 | 2% | 143 | 5.0 | 2,623 | 5 of 9 | 1 | 0 | 0 | 0 | 0 |
| Super Mario Odyssey `0100000000010000` | `iPhone19,4` | 2 commits | 5 | 6 | 0.5 | 60 | 60.0 | 60.0 | 18.3 | 3 | 69% | 0 | 129.9 | 2,770 | 2 of 6 | 0 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone19,2` | 5 commits | 4 | 87 | 26.1 | 60 | 32.0 | 27.2 | 36.4 | 31 | 5% | 5 | 4.0 | 6,814 | 35 of 87 | 0 | 0 | 0 | 0 | 18 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone19,3` | 3 commits | 4 | 71 | 6.5 | 60 | 30.0 | 27.6 | 39.7 | 29 | 6% | 453 | 10.0 | 5,970 | 19 of 71 | 2 | 0 | 0 | 1 | 14 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone17,2` | 3 commits | 4 | 38 | 2.3 | 60 | 28.4 | 21.4 | 51.9 | 21 | 20% | 654 | 0.9 | 1,618 | 7 of 38 | 20 | 0 | 0 | 0 | 6 |
| Cuphead `0100A5C00D162000` | `iPhone17,2` | 2 commits | 4 | 25 | 5.0 | 60 | 60.0 | 59.3 | 18.1 | 14 | 2% | 0 | 0.1 | – | 2 of 25 | 0 | 0 | 0 | 0 | 2 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPad19,1` | 8 commits | 4 | 21 | 14.2 | 60 | 30.3 | 28.1 | 34.9 | 17 | 4% | 25 | 345.9 | 7,952 | 0 of 21 | 0 | 0 | 0 | 0 | 0 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | `iPhone18,3` | 3 commits | 4 | 19 | 4.4 | 30 | 29.9 | 25.3 | 40.3 | 26 | 3% | 24 | 44.8 | 5,118 | 12 of 19 | 0 | 0 | 0 | 0 | 2 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone18,2` | 1 commit | 4 | 19 | 5.3 | 60 | 39.9 | 22.6 | 32.1 | 49 | 6% | 252 | 4.9 | 2,910 | 6 of 19 | 0 | 0 | 0 | 0 | 2 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone19,3` | 3 commits | 4 | 19 | 4.1 | 60 | 51.5 | 30.0 | 24.6 | 28 | 2% | 22 | 4.2 | 2,595 | 4 of 19 | 0 | 0 | 0 | 0 | 4 |
| Star Fox `0400E88025B1A000` | `iPhone19,4` | 4 commits | 4 | 6 | 0.9 | 60 | 55.9 | 29.2 | 21.9 | 14 | 2% | 0 | 42.8 | 3,350 | 2 of 6 | 0 | 0 | 0 | 0 | 0 |
| The Legend of Zelda: Echoes of Wisdom `01008CF01BAAC000` | `iPhone19,4` | 4 commits | 4 | 4 | 0.3 | 60 | 59.8 | 56.2 | 18.6 | 23 | 14% | 596 | 53.7 | 1,543 | 0 of 4 | 0 | 0 | 0 | 0 | 0 |
| Super Mario Odyssey `0100000000010000` | `iPhone16,1` | 9 commits | 3 | 50 | 6.3 | 60 | 60.0 | 55.0 | 19.1 | 11 | 7% | 11 | 4.6 | 5,886 | 41 of 50 | 15 | 0 | 0 | 3 | 5 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone19,2` | 1 commit | 3 | 40 | 1.8 | 60 | – | – | – | – | 37% | – | 0.3 | – | 1 of 40 | 0 | 0 | 0 | 0 | 8 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPad16,3` | 3 commits | 3 | 30 | 4.6 | 60 | 31.4 | 28.3 | 40.0 | 41 | 6% | 0 | 3.4 | 5,288 | 0 of 30 | 0 | 0 | 0 | 0 | 3 |
| Pokémon Sword `0100ABF008968000` | `iPhone18,2` | 4 commits | 3 | 28 | 2.9 | 30 | 30.0 | 29.9 | 35.5 | 40 | 1% | 0 | 1.6 | 3,651 | 11 of 28 | 0 | 0 | 0 | 0 | 1 |
| Animal Crossing: New Horizons `01006F8002326000` | `iPhone18,3` | 2 commits | 3 | 25 | 6.9 | 30 | 30.0 | 29.5 | 34.7 | 17 | 1% | 0 | 0.5 | 2,622 | 2 of 25 | 1 | 0 | 0 | 0 | 0 |
| Super Mario Bros. Wonder `010015100B514000` | `iPhone18,3` | 4 commits | 3 | 21 | 4.0 | 60 | 59.8 | 55.2 | 19.7 | 9 | 0% | 0 | 50.5 | – | 6 of 21 | 0 | 0 | 0 | 0 | 8 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `iPhone18,2` | 2 commits | 3 | 17 | 1.6 | 60 | 59.0 | 58.3 | 25.6 | 34 | 10% | 0 | 0.4 | – | 4 of 17 | 6 | 0 | 0 | 0 | 2 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone18,1` | 1 commit | 3 | 16 | 2.0 | 60 | 28.8 | 19.9 | 40.6 | 26 | 10% | 35 | 0.8 | 2,601 | 3 of 16 | 0 | 0 | 0 | 0 | 4 |
| Super Mario Bros. Wonder `010015100B514000` | `iPhone18,2` | 2 commits | 3 | 13 | 0.9 | 60 | 60.0 | 59.4 | 20.6 | 18 | 17% | 0 | – | 3,426 | 0 of 13 | 0 | 0 | 0 | 0 | 0 |
| Hollow Knight: Silksong `010013C00E930000` | `iPhone19,4` | 2 commits | 3 | 12 | 0.6 | 120 | 60.0 | 56.4 | 17.6 | 10 | 1% | 0 | 0.1 | – | 1 of 12 | 0 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPad16,6` | 4 commits | 3 | 12 | 4.9 | 60 | – | – | – | – | – | – | 1,073.2 | – | 0 of 12 | 0 | 0 | 0 | 0 | 4 |
| Kirby Air Riders `040077201BE50000` | `iPhone19,4` | 1 commit | 3 | 11 | 1.2 | 60 | 58.4 | 48.1 | 63.1 | 3 | 17% | 824 | 1.5 | 2,638 | 2 of 11 | 2 | 2 | 0 | 0 | 4 |
| Super Mario Odyssey `0100000000010000` | `iPhone18,3` | 3 commits | 3 | 9 | 1.8 | 60 | 60.0 | 58.0 | 17.7 | 8 | 0% | 0 | 59.7 | – | 2 of 9 | 0 | 0 | 0 | 0 | 2 |
| Metroid Dread `010093801237C000` | `iPhone19,4` | 1 commit | 3 | 9 | 1.2 | 60 | – | – | – | – | 0% | – | 4.3 | – | 0 of 9 | 0 | 0 | 0 | 0 | 1 |
| Mario Tennis Fever `0400D4201C6EA000` | `iPhone19,4` | 3 commits | 3 | 9 | 4.9 | 60 | 59.9 | 59.4 | 21.1 | 18 | 26% | 0 | 0.1 | 2,156 | 0 of 9 | 2 | 0 | 0 | 0 | 1 |
| Castlevania: Belmont's Curse `0100BA4026E94000` | `iPhone18,2` | 1 commit | 3 | 7 | 1.6 | 60 | 59.8 | 57.5 | 22.4 | 28 | 3% | 0 | 1.8 | 1,975 | 2 of 7 | 0 | 0 | 0 | 0 | 0 |
| Luigi's Mansion 3 `0100DCA0064A6000` | `iPhone19,4` | 2 commits | 3 | 7 | 0.3 | 60 | 53.0 | 49.5 | 26.5 | 23 | 6% | 65 | 0.4 | 3,080 | 3 of 7 | 0 | 0 | 0 | 0 | 1 |
| Kirby and the Forgotten Land `01004D300C5AE000` | `iPhone18,1` | 1 commit | 3 | 6 | 0.7 | 60 | 59.6 | 30.0 | 28.9 | – | 26% | – | – | 3,264 | 1 of 6 | 0 | 0 | 0 | 0 | 1 |
| Mario vs. Donkey Kong `0100B99019412000` | `iPhone18,2` | 1 commit | 3 | 6 | 0.6 | 60 | 60.0 | 58.8 | 18.3 | – | 15% | – | 1.0 | 1,102 | 0 of 6 | 0 | 0 | 0 | 0 | 0 |
| Castlevania: Belmont's Curse `0100BA4026E94000` | `iPhone19,4` | 2 commits | 3 | 6 | 0.9 | 60 | 60.0 | 57.9 | 19.9 | 16 | 24% | 0 | 0.7 | 2,293 | 0 of 6 | 0 | 0 | 0 | 0 | 0 |
| Super Mario 3D World + Bowser's Fury `010028600EBDA000` | `iPhone18,2` | 1 commit | 3 | 5 | 0.0 | 60 | 59.8 | 59.5 | 74.8 | – | 81% | – | – | 1,663 | 0 of 5 | 0 | 0 | 0 | 0 | 0 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPad16,10` | 1 commit | 3 | 5 | 1.0 | 60 | – | – | – | – | – | – | – | – | 0 of 5 | 1 | 0 | 0 | 1 | 1 |
| Kirby and the Forgotten Land `01004D300C5AE000` | `iPhone19,4` | 2 commits | 3 | 4 | 0.5 | 60 | – | – | – | – | – | – | – | – | 2 of 4 | 0 | 0 | 0 | 0 | 1 |
| OCTOPATH TRAVELER 0 `01005270232F2000` | `iPhone19,4` | 2 commits | 3 | 4 | 0.1 | 60 | 59.8 | 57.9 | 20.8 | 35 | 27% | 738 | – | 2,096 | 0 of 4 | 0 | 0 | 0 | 0 | 0 |
| Super Mario 3D World + Bowser's Fury `010028600EBDA000` | `iPhone19,4` | 2 commits | 3 | 3 | 1.4 | 60 | 60.0 | 60.0 | 18.1 | 2 | 64% | 0 | – | – | 0 of 3 | 0 | 0 | 0 | 0 | 0 |
| Super Mario Galaxy 2 `0100FD8022DAA000` | `iPhone19,4` | 2 commits | 3 | 3 | 3.2 | – | – | – | – | – | – | – | – | – | 1 of 3 | 0 | 0 | 0 | 0 | 2 |

## By game and nxnative commit

| Game | nxnative | Shader chain | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `39f77b6966eb` | `de489f269296` | 5 | 25 | 31.9 | 60 | 25.1 | 23.5 | 46.0 | 20 | 1% | 12 | 128.5 | 7,250 | 9 of 25 | 0 | 0 | 0 | 0 | 2 |
| Mario Kart 8 Deluxe `0100152000022000` | `0dfd81e44fbd` | `ccb0087380a9` | 4 | 20 | 1.7 | 60 | 60.0 | 57.4 | 18.4 | 4 | 3% | 1 | 57.7 | 3,715 | 0 of 20 | 0 | 0 | 0 | 0 | 2 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `184847c51117` | not said | 4 | 8 | 1.9 | 60 | 28.6 | 24.1 | 45.2 | 54 | 5% | 44 | 4.4 | – | 0 of 8 | 0 | 0 | 0 | 0 | 3 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `deeec402621a` | `00ac103c4aaf` | 3 | 28 | 39.3 | 60 | – | – | – | 38 | 1% | – | 153.7 | – | 11 of 28 | 0 | 0 | 0 | 0 | 5 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `39f77b6966eb` | `de489f269296` | 3 | 20 | 3.3 | 60 | 58.4 | 43.5 | 27.7 | 67 | 0% | 0 | 16.8 | 2,211 | 1 of 20 | 1 | 0 | 0 | 0 | 0 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `d2fd78b402f9` | 1 chain | 3 | 8 | 2.0 | 60 | 43.5 | 28.5 | 55.7 | 69 | 1% | 1 | 3.5 | 6,902 | 3 of 8 | 2 | 2 | 0 | 0 | 0 |

## Crashes

| Game | Signal or exit | Cause | Installs | Sessions | Models | nxnative | Minutes in |
| --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | SIGSEGV | – | 3 | 9 | 2 models | 3 commits | 3.0 |
| Donkey Kong Country Returns HD `01009D901BC56000` | SIGSEGV | – | 3 | 16 | 3 models | 1 commit | 0.0 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | SIGABRT | – | 3 | 3 | 3 models | 1 commit | 0.4 |

## Devices

The installs that started Cartouche, as each last did: 745 installs.

- Models: `iPhone19,4` 125, `iPhone18,2` 69, `iPhone18,3` 46, `iPhone18,1` 43, `iPhone17,2` 41, `iPhone19,3` 31, `iPhone16,2` 27, `iPhone14,5` 21, `iPhone16,1` 19, `iPhone14,3` 16, `iPhone18,4` 16, `iPhone19,7` 16, `iPad13,8` 14, `iPad16,3` 14, `iPhone19,2` 14, `iPhone12,1` 13, `iPhone15,4` 13, `iPhone13,4` 12, `iPhone15,3` 12, `iPad15,7` 11, `iPad16,5` 11, `iPhone15,2` 11, `iPhone17,1` 10, `iPhone17,5` 9, `iPad14,3` 8, `iPhone17,3` 8, `iPad19,1` 7, `iPhone14,7` 7, `iPad16,8` 6, `iPad17,1` 6, `iPad15,3` 5, `iPad16,10` 5, `iPad17,2` 5, `iPad19,2` 5, `iPhone13,2` 5, `iPad13,16` 4, `iPad15,5` 4, `iPad16,6` 4, `iPad17,3` 4, `iPad13,11` 3, `iPad13,4` 3, `iPad14,1` 3, `iPad16,4` 3, `iPhone12,5` 3, `iPhone14,2` 3, `iPhone15,5` 3, `iPhone17,4` 3; 24 installs on 17 other models.
- iOS: 26.0 3, 26.1 6, 26.2 5, 26.5 9, 26.6 18, 26.7 10, 27.0 128, 27.1 4, 27.2 389, 27.3 170.
- The memory limit iOS sets for Cartouche: 6,144 MiB on 230, 8,192 MiB on 218, 4,096 MiB on 70, 3,376 MiB without Increased Memory Limit on 53, 6,656 MiB on 44, 12,288 MiB on 33, 2,348 MiB on 31, 3,072 MiB without Increased Memory Limit on 20, 16,384 MiB on 14, 2,098 MiB without Increased Memory Limit on 12, 5,120 MiB without Increased Memory Limit on 10, 2,867 MiB on 7.
- iPhones whose GPU reads no BC texture (A16 and older): 122 installs.

## Played on players' Macs

Cartouche Builder builds each game's app for the Mac too, from the same commit, and follows each game played on the Mac, started from its Play button or from the Finder: how each play ended, as nxnative's launcher says it in its log. A Mac counts as an install does.

398 plays of 63 games on 70 Macs, 248.1 hours.

| Game | Macs | Plays | Hours | Median minutes | Quit | GPU revoked | Crashed | Stopped | Unknown |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | 26 | 115 | 183.5 | 8.9 | 95 | 3 | 2 | 0 | 15 |
| Mario Kart World `0400C3F00006E000` | 9 | 22 | 26.6 | 8.9 | 16 | 0 | 1 | 0 | 5 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | 6 | 27 | 7.5 | 2.3 | 13 | 0 | 0 | 0 | 14 |
| Donkey Kong Bananza `040074A01BF12000` | 6 | 14 | 2.6 | 11.9 | 12 | 1 | 0 | 0 | 1 |
| Super Mario Bros. Wonder `010015100B514000` | 4 | 25 | 1.0 | 2.1 | 22 | 0 | 0 | 0 | 3 |
| Mario Kart 8 Deluxe `0100152000022000` | 4 | 25 | 5.2 | 4.3 | 12 | 0 | 0 | 0 | 13 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | 4 | 6 | 5.4 | 46.0 | 4 | 0 | 0 | 0 | 2 |
| Fast Fusion `040041E0212AE000` | 3 | 7 | 0.3 | 3.6 | 3 | 0 | 0 | 0 | 4 |
| Kirby and the Forgotten Land `01004D300C5AE000` | 3 | 4 | 0.2 | 2.5 | 4 | 0 | 0 | 0 | 0 |

## Measured on players' Macs

What Cartouche's console on the Mac read of each game played there, in the log nxnative's app for the Mac writes, as Cartouche reads an iPhone's: each Mac counts once, as an install does.

| Game | nxnative | Macs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | 27 commits | 20 | 88 | 171.4 | 60 | 58.4 | 41.1 | 30.1 | 25 | 3% | 33 | 22.8 | 15,376 | 4 | 1 | 0 | 0 | 3 |
| Mario Kart World `0400C3F00006E000` | 9 commits | 6 | 15 | 25.8 | 60 | 59.6 | 54.2 | 24.2 | 43 | 2% | 362 | 7.1 | – | 1 | 0 | 0 | 0 | 1 |
| Donkey Kong Bananza `040074A01BF12000` | 8 commits | 6 | 14 | 2.6 | 60 | 58.5 | 41.8 | 20.4 | 38 | 4% | 49 | 5.1 | – | 1 | 1 | 0 | 0 | 0 |
| Mario Kart 8 Deluxe `0100152000022000` | 6 commits | 4 | 14 | 4.7 | 60 | 60.0 | 58.5 | 17.4 | 7 | 11% | 14 | 1.5 | – | 0 | 0 | 0 | 0 | 0 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | 4 commits | 4 | 4 | 1.6 | 60 | 57.5 | 53.6 | 33.0 | 68 | 0% | 0 | 33.8 | – | 0 | 0 | 0 | 0 | 0 |
| Super Mario Bros. Wonder `010015100B514000` | 5 commits | 3 | 22 | 0.8 | 60 | 59.9 | 59.7 | 22.0 | – | 3% | – | 0.3 | – | 0 | 0 | 0 | 0 | 1 |
| Kirby and the Forgotten Land `01004D300C5AE000` | 3 commits | 3 | 4 | 0.1 | 60 | 60.0 | 59.3 | 19.5 | 14 | 13% | 115 | 6.4 | – | 0 | 0 | 0 | 0 | 0 |
| Fast Fusion `040041E0212AE000` | 3 commits | 3 | 4 | 0.3 | 60 | 60.0 | 59.6 | 17.2 | 7 | 2% | 0 | 0.2 | – | 0 | 0 | 0 | 0 | 0 |

## IPAs built on players' Macs, by nxnative commit

Cartouche Builder builds players' games with nxnative's build script, on their Macs. A game of a Mac counts once for a commit, as its last try with it ended, however often its player tried it again. Regressions are the games that fail with the commit and had built on their Mac before, and on how many Macs: a commit that broke a build makes them on several.

In all, from 427 nxnative commits: 2,066 IPAs of 200 games built on 119 Macs, in a median of 16 minutes; 413 failed on 66 Macs.

The steps 3 Macs or more failed at: shader split, 75 on 21 Macs; decompress NSZ, 23 on 3 Macs; iOS shaders, 19 on 13 Macs; check v0 files, 15 on 8 Macs; rewrite, 14 on 5 Macs; app build, 12 on 9 Macs; survey: code modules, 8 on 5 Macs; extract v1114112, 8 on 3 Macs; check v1245184 files, 7 on 5 Macs; check v327680 files, 7 on 3 Macs; extract v0, 6 on 4 Macs; extract v65536, 6 on 4 Macs; pack v655360, 4 on 3 Macs; GL shader capture, 3 on 3 Macs; check v131072 files, 3 on 3 Macs; a step not said, 133 on 29 Macs; other steps, 70.

| nxnative | Macs | Built | Failed | Regressions | Where they failed |
| --- | --- | --- | --- | --- | --- |
| `39f77b6966eb` | 13 | 47 | 11 | 0 | other steps 11 |
| `72bec7ba4452` | 11 | 21 | 1 | 0 | other steps 1 |
| `c0c465fae981` | 11 | 45 | 3 | 1 on fewer than 3 Macs | other steps 3 |
| `5b42b6d369ac` | 10 | 25 | 3 | 0 | other steps 3 |
| `be3c24bff131` | 10 | 24 | 4 | 2 on fewer than 3 Macs | other steps 4 |
| `deeec402621a` | 9 | 21 | 2 | 0 | other steps 2 |
| `0dfd81e44fbd` | 7 | 21 | 13 | 0 | other steps 13 |
| `924c55ab992f` | 7 | 11 | 6 | 2 on fewer than 3 Macs | other steps 6 |
| `b9191435240c` | 7 | 22 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `184847c51117` | 6 | 12 | 0 | 0 | – |
| `34b3341786e1` | 6 | 8 | 5 | 3 on fewer than 3 Macs | other steps 5 |
| `6304ee3c50f9` | 6 | 22 | 0 | 0 | – |
| `a67c884ff5f8` | 6 | 6 | 4 | 1 on fewer than 3 Macs | other steps 4 |
| `d14217007e76` | 6 | 8 | 2 | 0 | other steps 2 |
| `2b6a7e70e775` | 5 | 14 | 5 | 0 | other steps 5 |
| `2caac44f409f` | 5 | 31 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `47c77bc99c31` | 5 | 33 | 2 | 0 | other steps 2 |
| `505ab9536228` | 5 | 17 | 0 | 0 | – |
| `6feb1d3f0e28` | 5 | 25 | 14 | 8 on fewer than 3 Macs | other steps 14 |
| `8d44bd6ac34a` | 5 | 4 | 19 | 3 on 3 Macs | shader split 6, other steps 13 |
| `a1584d4c69b0` | 5 | 26 | 2 | 2 on fewer than 3 Macs | other steps 2 |
| `d70a4b723c05` | 5 | 22 | 0 | 0 | – |
| `e237dca70272` | 5 | 33 | 3 | 2 on fewer than 3 Macs | other steps 3 |
| `e8d2567d3dd7` | 5 | 18 | 3 | 0 | other steps 3 |
| `eed6ffc95a0f` | 5 | 3 | 3 | 1 on fewer than 3 Macs | other steps 3 |
| `efdac60a0a3c` | 5 | 23 | 0 | 0 | – |
| `0293739df4d9` | 4 | 8 | 0 | 0 | – |
| `130ef2936771` | 4 | 3 | 3 | 1 on fewer than 3 Macs | other steps 3 |
| `17ec7e55ba41` | 4 | 17 | 4 | 0 | other steps 4 |
| `2f959ede5f1e` | 4 | 8 | 1 | 0 | other steps 1 |
| `3886f9fb13ee` | 4 | 13 | 1 | 0 | other steps 1 |
| `43ff3b7906a5` | 4 | 10 | 1 | 0 | other steps 1 |
| `47b82b104812` | 4 | 12 | 7 | 7 on fewer than 3 Macs | other steps 7 |
| `4d4db158233d` | 4 | 28 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `55d32282b6b2` | 4 | 18 | 1 | 0 | other steps 1 |
| `70d0d9000070` | 4 | 27 | 11 | 8 on 3 Macs | other steps 11 |
| `7ebb76eda8ec` | 4 | 3 | 3 | 1 on fewer than 3 Macs | shader split 3 |
| `806fabe19829` | 4 | 9 | 0 | 0 | – |
| `944ee84a4ffa` | 4 | 6 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `9b1d34a8098a` | 4 | 4 | 0 | 0 | – |
| `c027dcd1e1e1` | 4 | 13 | 0 | 0 | – |
| `e693bb8993ba` | 4 | 38 | 1 | 0 | other steps 1 |
| `f456b581b184` | 4 | 5 | 1 | 0 | other steps 1 |
| `002724b8e6ae` | 3 | 5 | 0 | 0 | – |
| `01e621b0124e` | 3 | 2 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `087faba98da2` | 3 | 4 | 3 | 0 | other steps 3 |
| `0efbf272022b` | 3 | 16 | 2 | 2 on fewer than 3 Macs | other steps 2 |
| `12809b7d0fa1` | 3 | 8 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `214c9ccbe0e0` | 3 | 4 | 0 | 0 | – |
| `24e007bed7c2` | 3 | 6 | 0 | 0 | – |
| `2e75daecce86` | 3 | 3 | 3 | 0 | other steps 3 |
| `3422128501e4` | 3 | 9 | 1 | 0 | other steps 1 |
| `385079757d3a` | 3 | 8 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `442acc3773cc` | 3 | 13 | 1 | 0 | other steps 1 |
| `44a88f4c5219` | 3 | 4 | 3 | 1 on fewer than 3 Macs | other steps 3 |
| `4c65ddee2120` | 3 | 23 | 0 | 0 | – |
| `56d340099b65` | 3 | 8 | 1 | 0 | other steps 1 |
| `5dfc86ae80c5` | 3 | 5 | 0 | 0 | – |
| `64e919d5e382` | 3 | 7 | 12 | 3 on fewer than 3 Macs | other steps 12 |
| `6b2e79823397` | 3 | 4 | 0 | 0 | – |
| `70c57abae071` | 3 | 3 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `77c6b875b1cc` | 3 | 8 | 2 | 0 | other steps 2 |
| `80f970a1a1bf` | 3 | 10 | 2 | 0 | other steps 2 |
| `8b185af37f2b` | 3 | 10 | 1 | 0 | other steps 1 |
| `8b9db21b1d91` | 3 | 4 | 0 | 0 | – |
| `ab8ba46ffbd9` | 3 | 6 | 0 | 0 | – |
| `b989137a51d0` | 3 | 4 | 2 | 0 | other steps 2 |
| `cb126758411b` | 3 | 5 | 1 | 0 | other steps 1 |
| `d2f9ddea91fa` | 3 | 6 | 10 | 1 on fewer than 3 Macs | other steps 10 |
| `d2fd78b402f9` | 3 | 10 | 3 | 0 | other steps 3 |
| `d6731cbe02f3` | 3 | 9 | 1 | 0 | other steps 1 |
| `e1a80b656c83` | 3 | 31 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `e32990aeacbc` | 3 | 13 | 1 | 0 | other steps 1 |
| `e7dc2d9afdba` | 3 | 3 | 0 | 0 | – |
| `f36fa59becd8` | 3 | 3 | 2 | 1 on fewer than 3 Macs | other steps 2 |

## Mac apps built on players' Macs, by nxnative commit

Cartouche Builder also builds each game's app for the Mac it builds on, from the same commit and files, after its IPA or alone. A game of a Mac counts once for a commit, as its last try with it ended, however often its player tried it again. Regressions are the games that fail with the commit and had built on their Mac before, and on how many Macs: a commit that broke a build makes them on several.

In all, from 241 nxnative commits: 948 Mac apps of 158 games built on 83 Macs, in a median of 19 minutes; 21 failed on 16 Macs.

The steps 3 Macs or more failed at: shader split, 6 on 4 Macs; Mac app, 4 on 3 Macs; a step not said, 4 on 4 Macs; other steps, 7.

| nxnative | Macs | Built | Failed | Regressions | Where they failed |
| --- | --- | --- | --- | --- | --- |
| `c0c465fae981` | 7 | 25 | 0 | 0 | – |
| `39f77b6966eb` | 6 | 20 | 1 | 0 | other steps 1 |
| `72bec7ba4452` | 5 | 5 | 0 | 0 | – |
| `80f970a1a1bf` | 4 | 9 | 0 | 0 | – |
| `b9191435240c` | 4 | 13 | 0 | 0 | – |
| `be3c24bff131` | 4 | 8 | 0 | 0 | – |
| `184847c51117` | 3 | 8 | 0 | 0 | – |
| `24e007bed7c2` | 3 | 9 | 0 | 0 | – |
| `34b3341786e1` | 3 | 3 | 0 | 0 | – |
| `47c77bc99c31` | 3 | 29 | 0 | 0 | – |
| `4d4db158233d` | 3 | 27 | 0 | 0 | – |
| `505ab9536228` | 3 | 5 | 1 | 0 | other steps 1 |
| `5b42b6d369ac` | 3 | 4 | 0 | 0 | – |
| `6304ee3c50f9` | 3 | 4 | 0 | 0 | – |
| `6feb1d3f0e28` | 3 | 18 | 0 | 0 | – |
| `73150dd93e3d` | 3 | 7 | 0 | 0 | – |
| `d2fd78b402f9` | 3 | 19 | 1 | 0 | other steps 1 |
| `deeec402621a` | 3 | 6 | 0 | 0 | – |
| `e237dca70272` | 3 | 31 | 0 | 0 | – |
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
