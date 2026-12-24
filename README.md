# nxnative's games on players' iPhones and Macs

What the players of [Cartouche](https://github.com/cartouche-app/Cartouche) measured of nxnative's games from 2026-11-26 to 2026-12-23, on their iPhones and on their Macs, summed up for nxnative's developers each Thursday. How, and what is left out: [telemetry/README.md](https://github.com/cartouche-app/Cartouche/blob/main/telemetry/README.md#nxnatives-page).

7055 game sessions on iPhones and iPads from 318 installs, 1,952.1 hours of play. 2898 of the 5745 sessions that count name their nxnative commit. Every line, and every figure, sums up at least 3 installs, or 3 Macs: a smaller group is left out, and a figure fewer of them gave shows –. The games played on players' Macs, and the builds there, follow the devices.

Set apart: 633 sessions on iPhones whose GPU reads no BC texture (A16 and older), which nxnative refuses, from 21 installs; 8 sessions whose game process ran without Increased Memory Limit, which is Cartouche's doing, from 3 installs; 610 sessions of builds with changes of their own, from 53 installs.

## By game

| Game | nxnative | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `39f77b6966eb` (+73) | 68 | 706 | 278.9 | 30 | 30.0 | 25.0 | 46.6 | 32 | 3% | 6 | 13.1 | 6,057 | 205 of 706 | 39 | 0 | 0 | 5 | 152 |
| Mario Kart 8 Deluxe `0100152000022000` | `0dfd81e44fbd` (+21) | 49 | 252 | 29.6 | 60 | 60.0 | 57.4 | 19.0 | 9 | 23% | 94 | 2.1 | 3,445 | 26 of 252 | 0 | 0 | 0 | 2 | 27 |
| Mario Kart World `0400C3F00006E000` | 33 commits | 44 | 197 | 40.6 | 60 | 44.9 | 31.8 | 36.1 | 46 | 6% | 269 | 2.6 | 5,724 | 64 of 197 | 1 | 0 | 0 | 0 | 31 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | 27 commits | 34 | 260 | 67.5 | 60 | 30.0 | 29.9 | 34.3 | 24 | 2% | 21 | 3.4 | 3,820 | 70 of 260 | 27 | 0 | 0 | 0 | 23 |
| Donkey Kong Bananza `040074A01BF12000` | 20 commits | 30 | 193 | 64.9 | 60 | 38.7 | 26.6 | 33.9 | 30 | 3% | 12 | 1.8 | 2,593 | 51 of 193 | 22 | 0 | 0 | 0 | 27 |
| Super Mario Odyssey `0100000000010000` | `87100a3e3b52` (+18) | 29 | 125 | 22.7 | 60 | 60.0 | 58.1 | 17.8 | 8 | 23% | 11 | 3.6 | 4,080 | 43 of 125 | 0 | 0 | 0 | 3 | 29 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | 17 commits | 28 | 142 | 21.6 | 30 | 30.0 | 29.6 | 35.5 | 20 | 6% | 33 | 17.4 | 4,478 | 73 of 142 | 15 | 0 | 0 | 0 | 23 |
| Super Mario Bros. Wonder `010015100B514000` | 19 commits | 25 | 129 | 14.6 | 60 | 60.0 | 59.1 | 20.6 | 10 | 10% | 0 | 3.8 | 3,121 | 14 of 129 | 0 | 0 | 0 | 0 | 21 |
| Pokemon Pokopia `0400A3A01EE4C000` | 22 commits | 21 | 122 | 86.8 | 60 | 59.5 | 55.7 | 22.1 | 53 | 0% | 0 | 20.5 | 1,505 | 60 of 122 | 3 | 0 | 0 | 0 | 12 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `39f77b6966eb` (+18) | 19 | 91 | 18.7 | 60 | 59.8 | 54.4 | 20.3 | 42 | 1% | 0 | 2.6 | 1,845 | 17 of 91 | 7 | 0 | 0 | 0 | 3 |
| Pokémon Legends: Z-A `0100F43008C44000` | 11 commits | 15 | 53 | 9.3 | 30 | 54.4 | 48.0 | 25.5 | 7 | 10% | 107 | 2.2 | 2,874 | 14 of 53 | 2 | 0 | 0 | 0 | 5 |
| Animal Crossing: New Horizons `01006F8002326000` | 13 commits | 13 | 85 | 29.3 | 30 | 30.0 | 29.9 | 35.4 | 17 | 6% | 17 | 4.0 | 2,018 | 8 of 85 | 1 | 0 | 0 | 0 | 6 |
| Hades II `0100A00019DE0000` | 11 commits | 13 | 48 | 18.9 | 60 | 59.8 | 58.0 | 25.3 | 17 | 1% | 1 | 0.1 | 2,527 | 18 of 48 | 5 | 0 | 0 | 0 | 7 |
| Super Smash Bros. Ultimate `01006A800016E000` | 6 commits | 12 | 98 | 34.1 | 60 | 60.0 | 58.4 | 21.4 | 18 | 10% | 126 | 1.9 | 3,147 | 14 of 98 | 0 | 0 | 0 | 0 | 5 |
| Star Fox `0400E88025B1A000` | 9 commits | 12 | 26 | 3.9 | 60 | 58.4 | 29.9 | 21.8 | 16 | 1% | 0 | 46.2 | 3,512 | 6 of 26 | 0 | 0 | 0 | 0 | 2 |
| Super Mario 3D World + Bowser's Fury `010028600EBDA000` | 6 commits | 12 | 17 | 2.5 | 60 | 60.0 | 59.8 | 18.8 | 10 | 43% | 1 | 55.6 | 2,054 | 0 of 17 | 0 | 0 | 0 | 0 | 0 |
| FINAL FANTASY RESONANCE `0100606026F12000` | 14 commits | 11 | 84 | 52.2 | 60 | 59.8 | 57.8 | 20.6 | 38 | 1% | 1 | 1.3 | 4,583 | 35 of 84 | 1 | 0 | 0 | 0 | 8 |
| Castlevania: Belmont's Curse `0100BA4026E94000` | 7 commits | 11 | 24 | 3.4 | 60 | 60.0 | 55.0 | 19.4 | 22 | 2% | 0 | 1.7 | 2,178 | 3 of 24 | 0 | 0 | 0 | 0 | 1 |
| Metroid Dread `010093801237C000` | 9 commits | 11 | 22 | 2.9 | 60 | 59.8 | 36.1 | 19.2 | 11 | 1% | 0 | 4.7 | 2,855 | 2 of 22 | 0 | 0 | 0 | 0 | 2 |
| Fire Emblem Fortune's Weave `04007EF01F8AE000` | 7 commits | 10 | 232 | 127.4 | 60 | 60.0 | 58.0 | 23.1 | 80 | 0% | 8 | 69.8 | 3,010 | 112 of 232 | 8 | 7 | 0 | 0 | 4 |
| The Legend of Zelda: Echoes of Wisdom `01008CF01BAAC000` | 10 commits | 10 | 48 | 22.9 | 60 | 60.0 | 58.1 | 18.6 | 20 | 4% | 20 | 2.6 | 1,967 | 7 of 48 | 0 | 0 | 0 | 0 | 3 |
| ANIMAL WELL `010020D01AD24000` | 6 commits | 10 | 35 | 1.3 | 60 | 60.0 | 60.0 | 19.3 | 6 | 1% | 0 | 0.1 | 846 | 1 of 35 | 0 | 0 | 0 | 0 | 3 |
| Hollow Knight: Silksong `010013C00E930000` | 7 commits | 10 | 32 | 14.0 | 60 | 60.0 | 58.2 | 17.2 | 8 | 1% | 0 | 0.2 | 2,238 | 4 of 32 | 0 | 0 | 0 | 0 | 4 |
| Mario Tennis Fever `0400D4201C6EA000` | 10 commits | 10 | 28 | 10.5 | 60 | 60.0 | 56.5 | 20.6 | 20 | 3% | 3 | 3.1 | 3,502 | 5 of 28 | 3 | 0 | 0 | 1 | 2 |
| Hogwarts Legacy `0100F7E00C70E000` | 6 commits | 9 | 253 | 32.5 | 60 | 60.0 | 52.9 | 22.6 | 35 | 1% | 48 | 1.4 | 3,498 | 87 of 253 | 40 | 0 | 18 | 0 | 34 |
| Balatro `0100CD801CE5E000` | 4 commits | 8 | 27 | 7.1 | – | – | – | – | – | – | – | – | – | 2 of 27 | 0 | 0 | 0 | 0 | no summary line |
| Metroid Prime Remastered `010012101468C000` | 3 commits | 8 | 13 | 2.6 | 60 | 60.0 | 59.0 | 18.1 | 5 | 18% | 5 | 19.1 | 3,623 | 4 of 13 | 0 | 0 | 0 | 0 | 2 |
| EA SPORTS FC 27 `0100C49025D3E000` | 4 commits | 7 | 220 | 57.8 | 60 | 60.0 | 54.7 | 25.4 | 50 | 0% | 1 | 0.7 | 3,868 | 159 of 220 | 0 | 0 | 0 | 0 | 18 |
| DARK SOULS: REMASTERED `01004AB00A260000` | 3 commits | 7 | 45 | 13.1 | 60 | 59.6 | 49.8 | 19.9 | 12 | 1% | 6 | 0.2 | 1,784 | 13 of 45 | 0 | 0 | 0 | 0 | 3 |
| Paper Mario: The Thousand-Year Door `0100ECD018EBE000` | 3 commits | 7 | 40 | 26.6 | 30 | 45.0 | 29.9 | 26.2 | 14 | 7% | 0 | 1.1 | 2,981 | 19 of 40 | 0 | 0 | 0 | 0 | 8 |
| Captain Toad: Treasure Tracker `01009BF0072D4000` | 6 commits | 7 | 37 | 3.6 | 60 | 60.0 | 59.6 | 18.4 | 7 | 2% | 0 | 0.2 | 1,403 | 2 of 37 | 0 | 0 | 0 | 0 | 12 |
| Pokémon Brilliant Diamond `0100000011D90000` | 5 commits | 7 | 33 | 4.3 | 60 | 60.0 | 58.2 | 18.1 | 10 | 8% | 20 | 0.8 | 2,668 | 0 of 33 | 0 | 0 | 0 | 0 | 5 |
| Cuphead `0100A5C00D162000` | 4 commits | 7 | 30 | 5.7 | 60 | 60.0 | 59.2 | 18.1 | 6 | 2% | 0 | 0.1 | 2,741 | 2 of 30 | 0 | 0 | 0 | 0 | 2 |
| Luigi's Mansion 3 `0100DCA0064A6000` | 5 commits | 7 | 30 | 9.2 | 60 | 30.0 | 29.8 | 36.8 | 23 | 3% | 33 | 0.3 | 3,522 | 12 of 30 | 0 | 0 | 0 | 1 | 4 |
| Super Mario Galaxy `010099C022B96000` | 6 commits | 7 | 20 | 2.5 | – | – | – | – | – | – | – | – | 1,871 | 4 of 20 | 0 | 0 | 0 | 0 | 6 |
| Mario vs. Donkey Kong `0100B99019412000` | 4 commits | 7 | 18 | 2.7 | 60 | 60.0 | 58.8 | 18.8 | 8 | 11% | 51 | 1.0 | 1,156 | 0 of 18 | 0 | 0 | 0 | 0 | 2 |
| Fire Emblem: Three Houses `010055D009F78000` | 6 commits | 7 | 15 | 69.7 | 60 | 59.8 | 58.7 | 24.2 | 9 | 2% | 0 | 4.8 | 3,716 | 0 of 15 | 0 | 0 | 0 | 0 | 3 |
| Burnout Paradise Remastered `0100DBF01000A000` | 3 commits | 7 | 13 | 11.4 | 60 | 60.0 | 59.5 | 17.1 | 8 | 0% | 0 | 0.5 | 2,270 | 1 of 13 | 0 | 0 | 0 | 0 | 1 |
| Pokémon Legends: Arceus `01001F5010DFA000` | 6 commits | 7 | 12 | 1.9 | 30 | 30.0 | 29.8 | 34.5 | 7 | 12% | 10 | 44.4 | 2,445 | 2 of 12 | 0 | 0 | 0 | 0 | 4 |
| OCTOPATH TRAVELER 0 `01005270232F2000` | 2 commits | 6 | 45 | 6.0 | 60 | 59.8 | 58.1 | 22.2 | 39 | 5% | 0 | 6.8 | 2,408 | 17 of 45 | 3 | 0 | 0 | 0 | 5 |
| Hollow Knight `0100633007D48000` | 6 commits | 6 | 44 | 8.3 | 60 | 60.0 | 58.8 | 17.2 | 4 | 0% | 0 | 0.3 | – | 0 of 44 | 24 | 0 | 0 | 0 | 1 |
| Kirby and the Forgotten Land `01004D300C5AE000` | 5 commits | 6 | 33 | 2.5 | 60 | 59.5 | 52.8 | 25.7 | 9 | 17% | 6 | 1.7 | 3,744 | 14 of 33 | 11 | 0 | 0 | 0 | 6 |
| Donkey Kong Country Returns HD `01009D901BC56000` | 4 commits | 6 | 28 | 0.6 | 60 | 60.0 | 59.4 | 21.8 | 8 | 15% | 68 | 0.1 | 2,279 | 2 of 28 | 11 | 0 | 0 | 0 | 4 |
| Splatoon Raiders `0400380020056000` | 4 commits | 6 | 27 | 2.0 | 60 | 43.9 | 31.2 | 39.9 | 39 | 5% | 0 | 1.8 | 7,680 | 8 of 27 | 0 | 0 | 0 | 1 | 1 |
| Donkey Kong Country: Tropical Freeze `0100C1F0051B6000` | 3 commits | 6 | 18 | 1.3 | 60 | 59.1 | 57.9 | 27.7 | 12 | 40% | 197 | 0.7 | 2,278 | 2 of 18 | 1 | 0 | 0 | 0 | 3 |
| Hades `0100535012974000` | 5 commits | 6 | 13 | 3.9 | – | – | – | – | – | – | – | – | 2,243 | 1 of 13 | 0 | 0 | 0 | 0 | 1 |
| Resident Evil Requiem `0400A58024718000` | 2 commits | 5 | 36 | 8.3 | 60 | 48.0 | 38.1 | 36.5 | 74 | 2% | 101 | 76.2 | 5,236 | 8 of 36 | 24 | 14 | 0 | 0 | 2 |
| Need For Speed™ Hot Pursuit Remastered `010029B0118E8000` | 4 commits | 5 | 18 | 1.0 | 60 | 30.0 | 30.0 | 34.2 | 10 | 20% | 132 | 0.1 | 2,792 | 5 of 18 | 0 | 0 | 0 | 0 | 1 |
| DRAGON BALL: Sparking! ZERO `010035F022078000` | 2 commits | 5 | 17 | 2.0 | 60 | 59.1 | 54.1 | 29.8 | 55 | 3% | 284 | 0.7 | 2,598 | 1 of 17 | 0 | 0 | 0 | 0 | 2 |
| Kirby Air Riders `040077201BE50000` | 2 commits | 5 | 17 | 1.2 | 60 | 58.6 | 52.3 | 52.4 | 19 | 19% | 3,268 | 2.8 | 2,162 | 2 of 17 | 3 | 3 | 0 | 0 | 9 |
| Kirby Star Allies `01007E3006DDA000` | 3 commits | 5 | 11 | 1.5 | 60 | 59.8 | 46.4 | 25.1 | 16 | 32% | 101 | 1.3 | 3,794 | 2 of 11 | 0 | 0 | 0 | 0 | 0 |
| Kirby’s Return to Dream Land Deluxe `01006B601380E000` | 1 commit | 4 | 24 | 1.2 | 60 | 60.0 | 59.8 | 17.5 | 7 | 52% | 0 | 1.9 | 4,092 | 5 of 24 | 0 | 0 | 0 | 0 | 8 |
| The Elder Scrolls V: Skyrim `01000A10041EA000` | 6 commits | 4 | 16 | 2.4 | 60 | 59.9 | 53.3 | 19.8 | 15 | 8% | 40 | 3.0 | 3,049 | 3 of 16 | 1 | 0 | 0 | 0 | 0 |
| Super Mario Galaxy 2 `0100FD8022DAA000` | 1 commit | 4 | 16 | 4.9 | – | – | – | – | – | – | – | – | 1,584 | 2 of 16 | 7 | 0 | 0 | 0 | 2 |
| Hyrule Warriors: Age of Calamity `01002B00111A2000` | 3 commits | 4 | 14 | 3.3 | 60 | 35.5 | 27.1 | 34.5 | 74 | 1% | 10 | 12.1 | 4,642 | 2 of 14 | 0 | 0 | 0 | 0 | 2 |
| Well Dweller `0100217023F6C000` | 3 commits | 4 | 10 | 0.8 | – | – | – | – | – | – | – | – | – | 0 of 10 | 0 | 0 | 0 | 0 | no summary line |
| DRAGON BALL FighterZ `0100A250097F0000` | 1 commit | 4 | 10 | 0.7 | 60 | 59.5 | 56.2 | 19.8 | 25 | 8% | 15 | 1.0 | 2,834 | 0 of 10 | 0 | 0 | 0 | 0 | 0 |
| Yoshi and the Mysterious Book `0400245021D2C000` | 3 commits | 4 | 10 | 27.4 | 60 | 59.8 | 45.3 | 21.4 | 23 | 2% | 17 | 29.3 | 3,965 | 2 of 10 | 0 | 0 | 0 | 0 | 0 |
| ASTRAL CHAIN `01007300020FA000` | 3 commits | 4 | 9 | 3.0 | 30 | 45.0 | 29.8 | 26.3 | 9 | 1% | 0 | 3.4 | 2,708 | 7 of 9 | 0 | 0 | 0 | 0 | 1 |
| Fast Fusion `040041E0212AE000` | 4 commits | 4 | 7 | 0.4 | 60 | 59.0 | 53.5 | 22.2 | 34 | 1% | 0 | 2.2 | 4,236 | 3 of 7 | 2 | 2 | 0 | 0 | 0 |
| Cyberpunk 2077 `0400DDB020648000` | 5 commits | 3 | 41 | 19.4 | 60 | – | – | – | – | – | – | – | – | 4 of 41 | 40 | 0 | 0 | 0 | 0 |
| Pokémon Sword `0100ABF008968000` | 4 commits | 3 | 39 | 4.0 | 30 | 60.0 | 33.5 | 22.2 | 31 | 0% | 0 | 1.9 | – | 10 of 39 | 0 | 0 | 0 | 0 | 2 |
| ELDEN RING Tarnished Edition `0400F5802371E000` | 1 commit | 3 | 26 | 2.7 | 30 | 26.4 | 26.0 | 84.1 | 71 | 3% | 38 | 0.5 | 4,178 | 9 of 26 | 0 | 0 | 0 | 0 | 0 |
| NieR:Automata The End of YoRHa Edition `010056B015FE8000` | 3 commits | 3 | 19 | 5.4 | 60 | 60.0 | 55.8 | 17.5 | 65 | 1% | 8 | 0.6 | 2,969 | 9 of 19 | 0 | 0 | 0 | 0 | 1 |
| JUMP FORCE Deluxe Edition `0100183010F12000` | 1 commit | 3 | 18 | 0.0 | – | – | – | – | – | – | – | – | – | 0 of 18 | 18 | 0 | 0 | 0 | 0 |
| Persona 5 Royal `01005CA01580E000` | 2 commits | 3 | 16 | 33.8 | 60 | 60.0 | 59.8 | 19.0 | 2 | 0% | 0 | – | 2,704 | 5 of 16 | 0 | 0 | 0 | 0 | 0 |
| Trails in the Sky 1st Chapter `01002C9022770000` | 3 commits | 3 | 15 | 1.7 | 60 | – | – | – | – | – | – | – | – | 0 of 15 | 6 | 0 | 0 | 0 | 0 |
| Pokémon Scarlet `0100A3D008C5C000` | 2 commits | 3 | 13 | 1.0 | 30 | 30.0 | 29.6 | 51.1 | 49 | 12% | 24 | 3.3 | 2,700 | 1 of 13 | 0 | 0 | 0 | 0 | 2 |
| Super Mario 3D All-Stars `010049900F546000` | 2 commits | 3 | 12 | 0.4 | 60 | 60.0 | 59.8 | 20.4 | – | 16% | – | 0.0 | – | 0 of 12 | 0 | 0 | 0 | 0 | 0 |
| BioShock Remastered `0100AD10102B2000` | 1 commit | 3 | 9 | 0.7 | 60 | 48.0 | 36.0 | 37.8 | 16 | 2% | 19 | 8.1 | – | 0 of 9 | 0 | 0 | 0 | 0 | 1 |
| Celeste `01002B30028F6000` | 1 commit | 3 | 8 | 0.9 | 60 | 59.9 | 59.7 | 17.5 | 9 | 1% | 0 | 0.0 | 1,570 | 0 of 8 | 0 | 0 | 0 | 0 | 2 |
| Red Dead Redemption `01007820196A6000` | 3 commits | 3 | 8 | 0.8 | 60 | 59.0 | 57.0 | 19.3 | 18 | 1% | 0 | 1.1 | – | 1 of 8 | 1 | 0 | 0 | 0 | 1 |
| Metroid Prime 4: Beyond `010019A01E2F2000` | 2 commits | 3 | 7 | 1.6 | 60 | 60.0 | 59.6 | 18.4 | 3 | 3% | 28 | 11.1 | – | 0 of 7 | 0 | 0 | 0 | 0 | 1 |
| Super Mario Party Jamboree `0100965017338000` | 2 commits | 3 | 7 | 3.5 | 60 | 60.0 | 59.5 | 18.0 | 4 | 14% | 44 | 8.6 | – | 0 of 7 | 0 | 0 | 0 | 0 | 1 |
| `010097000BC10000` | 1 commit | 3 | 7 | 0.2 | 60 | 30.0 | 30.0 | 34.9 | 22 | 21% | 0 | 0.2 | 1,523 | 0 of 7 | 0 | 0 | 0 | 0 | 1 |
| Portal 2 `0100ABD01785C000` | 1 commit | 3 | 7 | 1.3 | 60 | 60.0 | 58.4 | 20.0 | 19 | 4% | 39 | 1.7 | – | 0 of 7 | 0 | 0 | 0 | 0 | 2 |
| Mario Party Superstars `01006FE013472000` | 2 commits | 3 | 5 | 0.3 | 60 | 60.0 | 59.4 | 17.9 | 7 | 24% | 16 | 41.8 | 1,982 | 0 of 5 | 0 | 0 | 0 | 0 | 1 |
| OCTOPATH TRAVELER II `0100A3501946E000` | 2 commits | 3 | 5 | 0.6 | 60 | 59.8 | 55.5 | 23.4 | 67 | 0% | 9 | 7.3 | 2,487 | 2 of 5 | 0 | 0 | 0 | 0 | 0 |
| Unicorn Overlord `010069401ADB8000` | 1 commit | 3 | 4 | 0.2 | 60 | – | – | – | – | 0% | – | 0.7 | – | 0 of 4 | 0 | 0 | 0 | 0 | 1 |
| Diablo II: Resurrected `0100726014352000` | 1 commit | 3 | 4 | 1.2 | 60 | 60.0 | 59.8 | 17.9 | 8 | 7% | 18 | 8.0 | – | 1 of 4 | 0 | 0 | 0 | 0 | 0 |
| Stardew Valley `0100E65002BB8000` | 3 commits | 3 | 4 | 0.7 | 60 | 60.0 | 59.8 | 17.1 | 2 | 1% | 0 | 0.0 | 849 | 1 of 4 | 0 | 0 | 0 | 0 | 0 |

## By game and model

| Game | Model | nxnative | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Mario Kart World `0400C3F00006E000` | `iPhone19,4` | 13 commits | 17 | 71 | 7.7 | 60 | 42.6 | 32.0 | 36.0 | 38 | 7% | 326 | 2.0 | 5,980 | 23 of 71 | 0 | 0 | 0 | 0 | 11 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone19,4` | 30 commits | 15 | 155 | 41.8 | 60 | 29.8 | 24.6 | 53.1 | 33 | 6% | 138 | 6.0 | 6,000 | 73 of 155 | 1 | 0 | 0 | 2 | 54 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone19,4` | `0dfd81e44fbd` (+5) | 14 | 68 | 6.0 | 60 | 60.0 | 58.8 | 18.4 | 6 | 34% | 83 | 1.6 | 2,936 | 8 of 68 | 0 | 0 | 0 | 0 | 10 |
| Super Mario Bros. Wonder `010015100B514000` | `iPhone19,4` | 8 commits | 9 | 34 | 2.4 | 60 | 60.0 | 59.5 | 20.4 | 8 | 4% | 0 | 2.2 | 2,620 | 6 of 34 | 0 | 0 | 0 | 0 | 4 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone18,2` | 7 commits | 8 | 221 | 41.0 | 30 | 29.1 | 24.2 | 55.1 | 67 | 5% | 130 | 6.1 | 5,335 | 57 of 221 | 29 | 0 | 0 | 0 | 27 |
| Pokemon Pokopia `0400A3A01EE4C000` | `iPhone19,4` | 13 commits | 8 | 78 | 41.5 | 60 | 59.4 | 53.1 | 25.8 | 76 | 0% | 14 | 29.0 | 1,459 | 49 of 78 | 3 | 0 | 0 | 0 | 8 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone18,3` | 4 commits | 8 | 35 | 2.8 | 60 | 59.9 | 45.8 | 19.5 | 8 | 19% | 6 | 19.1 | 4,680 | 2 of 35 | 0 | 0 | 0 | 1 | 4 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | `iPhone19,4` | 5 commits | 7 | 39 | 11.9 | 60 | 30.0 | 30.0 | 34.3 | 17 | 5% | 0 | 12.5 | 3,871 | 11 of 39 | 4 | 0 | 0 | 0 | 1 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone18,2` | 2 commits | 7 | 24 | 1.8 | 60 | 60.0 | 56.6 | 18.3 | 7 | 35% | 140 | 1.2 | 2,667 | 4 of 24 | 0 | 0 | 0 | 0 | 4 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `iPhone19,4` | 7 commits | 7 | 14 | 3.9 | 60 | 60.0 | 58.8 | 18.4 | 7 | 8% | 0 | 5.2 | 1,775 | 2 of 14 | 0 | 0 | 0 | 0 | 0 |
| Mario Kart 8 Deluxe `0100152000022000` | `iPhone17,2` | 4 commits | 6 | 46 | 8.9 | 60 | 55.4 | 42.0 | 22.3 | 15 | 12% | 68 | 9.7 | 4,946 | 8 of 46 | 0 | 0 | 0 | 1 | 3 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `iPhone17,2` | 8 commits | 6 | 43 | 11.1 | 60 | 57.8 | 35.2 | 33.5 | 88 | 0% | 0 | 1.6 | 1,956 | 6 of 43 | 0 | 0 | 0 | 0 | 1 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone19,4` | 4 commits | 6 | 36 | 6.3 | 60 | 55.6 | 31.8 | 33.8 | 31 | 1% | 7 | 1.4 | 2,288 | 8 of 36 | 0 | 0 | 0 | 0 | 7 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | `iPhone19,4` | 3 commits | 6 | 26 | 3.7 | 30 | 30.5 | 29.6 | 34.9 | 11 | 13% | 66 | 51.2 | – | 5 of 26 | 14 | 0 | 0 | 0 | 3 |
| Pokémon Legends: Z-A `0100F43008C44000` | `iPhone19,4` | 4 commits | 6 | 14 | 3.2 | 60 | 45.0 | 44.3 | 27.2 | 5 | 38% | 137 | 1.4 | 2,956 | 1 of 14 | 0 | 0 | 0 | 0 | 2 |
| Star Fox `0400E88025B1A000` | `iPhone19,4` | 6 commits | 6 | 8 | 2.1 | 60 | 55.9 | 28.8 | 21.9 | 11 | 4% | 2 | 45.1 | 3,350 | 3 of 8 | 0 | 0 | 0 | 0 | 0 |
| The Legend of Zelda: Echoes of Wisdom `01008CF01BAAC000` | `iPhone19,4` | 5 commits | 6 | 6 | 0.8 | 60 | 59.8 | 59.0 | 18.5 | 23 | 17% | 112 | 105.7 | 1,657 | 1 of 6 | 0 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | `iPhone18,3` | 4 commits | 5 | 72 | 10.6 | 60 | 59.3 | 31.1 | 21.5 | 35 | 3% | 35 | 0.8 | 3,579 | 22 of 72 | 0 | 0 | 0 | 0 | 7 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | `iPhone18,3` | 3 commits | 5 | 39 | 5.4 | 30 | 29.9 | 28.6 | 40.6 | 28 | 2% | 16 | 4.2 | 5,176 | 26 of 39 | 0 | 0 | 0 | 0 | 5 |
| Mario Kart World `0400C3F00006E000` | `iPhone18,2` | 6 commits | 5 | 37 | 22.1 | 60 | 46.8 | 29.9 | 35.3 | 62 | 3% | 2 | 3.0 | 5,765 | 13 of 37 | 0 | 0 | 0 | 0 | 8 |
| FINAL FANTASY RESONANCE `0100606026F12000` | `iPhone19,4` | 7 commits | 5 | 27 | 16.2 | 60 | 59.8 | 58.6 | 20.0 | 25 | 1% | 1 | 1.1 | 4,583 | 2 of 27 | 0 | 0 | 0 | 0 | 1 |
| Super Mario Odyssey `0100000000010000` | `iPhone19,4` | 2 commits | 5 | 11 | 0.9 | 60 | 60.0 | 58.9 | 18.6 | 4 | 59% | 0 | 104.7 | 4,227 | 6 of 11 | 0 | 0 | 0 | 0 | 5 |
| Castlevania: Belmont's Curse `0100BA4026E94000` | `iPhone18,2` | 2 commits | 5 | 11 | 1.7 | 60 | 59.9 | 53.8 | 20.3 | 23 | 2% | 21 | 1.7 | 2,272 | 2 of 11 | 0 | 0 | 0 | 0 | 1 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone17,2` | 3 commits | 4 | 38 | 2.3 | 60 | 28.4 | 21.4 | 51.9 | 21 | 20% | 654 | 0.9 | 1,618 | 7 of 38 | 20 | 0 | 0 | 0 | 6 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPad19,1` | 12 commits | 4 | 30 | 39.3 | 60 | 30.3 | 28.0 | 35.0 | 14 | 4% | 21 | 281.2 | 7,952 | 0 of 30 | 0 | 0 | 0 | 0 | 4 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone18,1` | 4 commits | 4 | 28 | 6.7 | 60 | 26.7 | 26.4 | 55.5 | 6 | 1% | 0 | 5.6 | 6,584 | 12 of 28 | 0 | 0 | 0 | 0 | 5 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone19,3` | 3 commits | 4 | 26 | 9.1 | 60 | 50.2 | 30.0 | 29.0 | 29 | 2% | 89 | 1.8 | 2,595 | 10 of 26 | 0 | 0 | 0 | 0 | 2 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone18,1` | 4 commits | 4 | 18 | 3.9 | 60 | 40.1 | 25.1 | 35.2 | 21 | 5% | 67 | 36.1 | 2,238 | 6 of 18 | 0 | 0 | 0 | 0 | 2 |
| Super Smash Bros. Ultimate `01006A800016E000` | `iPhone18,2` | 2 commits | 4 | 15 | 2.0 | 60 | 59.0 | 53.0 | 32.8 | 75 | 39% | 3,266 | 1.2 | 2,477 | 3 of 15 | 0 | 0 | 0 | 0 | 3 |
| Donkey Kong Bananza `040074A01BF12000` | `iPhone18,2` | 1 commit | 4 | 14 | 4.5 | 60 | 41.0 | 33.7 | 34.0 | 45 | 4% | 6 | 3.6 | 3,082 | 6 of 14 | 0 | 0 | 0 | 0 | 3 |
| Metroid Dread `010093801237C000` | `iPhone19,4` | 2 commits | 4 | 10 | 1.4 | 60 | 60.0 | 49.3 | 18.1 | 10 | 1% | 0 | 4.4 | 3,077 | 1 of 10 | 0 | 0 | 0 | 0 | 1 |
| Fire Emblem Fortune's Weave `04007EF01F8AE000` | `iPhone19,4` | 3 commits | 4 | 8 | 8.8 | 60 | 59.8 | 56.9 | 23.5 | 228 | 2% | 72 | 109.5 | 2,689 | 5 of 8 | 1 | 0 | 0 | 0 | 0 |
| Super Mario 3D World + Bowser's Fury `010028600EBDA000` | `iPhone19,4` | 3 commits | 4 | 4 | 1.6 | 60 | 60.0 | 59.9 | 17.8 | 2 | 59% | 3 | 56.0 | 2,464 | 0 of 4 | 0 | 0 | 0 | 0 | 0 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone18,3` | 2 commits | 3 | 40 | 6.0 | 30 | 27.8 | 20.7 | 62.5 | 59 | 4% | 96 | 3.4 | 4,403 | 19 of 40 | 0 | 0 | 0 | 0 | 9 |
| Hades II `0100A00019DE0000` | `iPhone17,2` | 5 commits | 3 | 33 | 18.7 | 60 | – | – | – | – | – | – | – | – | 13 of 33 | 5 | 0 | 0 | 0 | 3 |
| Animal Crossing: New Horizons `01006F8002326000` | `iPhone18,3` | 2 commits | 3 | 25 | 6.9 | 30 | 30.0 | 29.5 | 34.7 | 17 | 1% | 0 | 0.5 | 2,622 | 2 of 25 | 1 | 0 | 0 | 0 | 0 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | `iPhone18,2` | 1 commit | 3 | 25 | 8.2 | 30 | 30.0 | 29.9 | 34.3 | 26 | 0% | 0 | 2.2 | – | 4 of 25 | 0 | 0 | 0 | 0 | 2 |
| Cuphead `0100A5C00D162000` | `iPhone17,2` | 2 commits | 3 | 25 | 5.1 | 60 | 60.0 | 59.5 | 18.1 | 7 | 2% | 0 | 0.0 | – | 2 of 25 | 0 | 0 | 0 | 0 | 2 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone19,3` | 2 commits | 3 | 24 | 2.7 | 60 | – | – | – | – | – | – | 2.4 | – | 6 of 24 | 0 | 0 | 0 | 0 | 10 |
| Super Mario Odyssey `0100000000010000` | `iPhone16,1` | 6 commits | 3 | 21 | 4.5 | 60 | 60.0 | 54.6 | 19.1 | 9 | 8% | 11 | 3.6 | 5,886 | 17 of 21 | 0 | 0 | 0 | 2 | 2 |
| Super Mario Bros. Wonder `010015100B514000` | `iPhone18,3` | 4 commits | 3 | 21 | 4.0 | 60 | 59.8 | 55.2 | 19.7 | 9 | 0% | 0 | 50.5 | – | 6 of 21 | 0 | 0 | 0 | 0 | 8 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPhone19,2` | 2 commits | 3 | 19 | 7.1 | 60 | 37.7 | 27.9 | 26.7 | 21 | 1% | 1 | 4.4 | 5,550 | 10 of 19 | 0 | 0 | 0 | 0 | 9 |
| Super Mario Odyssey `0100000000010000` | `iPhone16,2` | 1 commit | 3 | 17 | 1.2 | 60 | 59.6 | 50.5 | 20.4 | 46 | 12% | 36 | 3.2 | 3,221 | 6 of 17 | 0 | 0 | 0 | 0 | 8 |
| Super Mario Odyssey `0100000000010000` | `iPhone18,2` | 2 commits | 3 | 16 | 3.5 | 60 | 60.0 | 59.3 | 17.5 | 6 | 35% | 0 | 1.6 | – | 4 of 16 | 0 | 0 | 0 | 0 | 1 |
| Super Smash Bros. Ultimate `01006A800016E000` | `iPhone19,4` | 1 commit | 3 | 14 | 1.1 | 60 | 60.0 | 58.4 | 21.4 | 21 | 4% | 0 | – | 3,334 | 2 of 14 | 0 | 0 | 0 | 0 | 2 |
| Hollow Knight: Silksong `010013C00E930000` | `iPhone19,4` | 2 commits | 3 | 12 | 0.6 | 120 | 60.0 | 56.4 | 17.6 | 10 | 1% | 0 | 0.1 | – | 1 of 12 | 0 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPad16,6` | 4 commits | 3 | 12 | 4.9 | 60 | – | – | – | – | – | – | 1,073.2 | – | 0 of 12 | 0 | 0 | 0 | 0 | 4 |
| Kirby Air Riders `040077201BE50000` | `iPhone19,4` | 1 commit | 3 | 11 | 1.2 | 60 | 58.4 | 48.1 | 63.1 | 3 | 17% | 824 | 1.5 | 2,638 | 2 of 11 | 2 | 2 | 0 | 0 | 4 |
| Super Mario Odyssey `0100000000010000` | `iPhone18,3` | 3 commits | 3 | 9 | 1.8 | 60 | 60.0 | 58.0 | 17.7 | 8 | 0% | 0 | 59.7 | – | 2 of 9 | 0 | 0 | 0 | 0 | 2 |
| Mario Tennis Fever `0400D4201C6EA000` | `iPhone19,4` | 3 commits | 3 | 9 | 4.9 | 60 | 59.9 | 59.4 | 21.1 | 18 | 26% | 0 | 0.1 | 2,156 | 0 of 9 | 2 | 0 | 0 | 0 | 1 |
| Mario vs. Donkey Kong `0100B99019412000` | `iPhone18,2` | 1 commit | 3 | 8 | 2.4 | 60 | 60.0 | 59.7 | 18.3 | – | 8% | – | 1.0 | 1,102 | 0 of 8 | 0 | 0 | 0 | 0 | 0 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `iPad16,10` | 1 commit | 3 | 5 | 1.0 | 60 | – | – | – | – | – | – | – | – | 0 of 5 | 1 | 0 | 0 | 1 | 1 |
| Hades II `0100A00019DE0000` | `iPhone19,4` | 1 commit | 3 | 3 | 0.0 | 60 | – | – | – | – | 0% | – | 0.2 | – | 1 of 3 | 0 | 0 | 0 | 0 | 1 |

## By game and nxnative commit

| Game | nxnative | Shader chain | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `39f77b6966eb` | `de489f269296` | 5 | 27 | 32.3 | 60 | 25.1 | 23.5 | 46.0 | 20 | 1% | 12 | 128.5 | 7,250 | 10 of 27 | 0 | 0 | 0 | 0 | 2 |
| Mario Kart 8 Deluxe `0100152000022000` | `0dfd81e44fbd` | `ccb0087380a9` | 5 | 24 | 1.8 | 60 | 60.0 | 57.7 | 18.3 | 5 | 3% | 1 | 39.2 | 3,715 | 0 of 24 | 0 | 0 | 0 | 0 | 2 |
| Mario Kart 8 Deluxe `0100152000022000` | `b3fe77702add` | `d5cd712acdf5` | 4 | 8 | 0.6 | 60 | 59.9 | 57.5 | 19.1 | 19 | 67% | 859 | 2.6 | 3,077 | 1 of 8 | 0 | 0 | 0 | 0 | 0 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | `deeec402621a` | `00ac103c4aaf` | 3 | 31 | 43.5 | 60 | – | – | – | 38 | 1% | – | 153.7 | – | 11 of 31 | 0 | 0 | 0 | 0 | 5 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `39f77b6966eb` | `de489f269296` | 3 | 22 | 3.3 | 60 | 58.4 | 43.5 | 33.2 | 67 | 0% | 0 | 7.7 | 2,211 | 1 of 22 | 3 | 0 | 0 | 0 | 0 |
| Super Mario Odyssey `0100000000010000` | `87100a3e3b52` | `61b12039b76a` | 3 | 13 | 1.7 | 60 | 60.0 | 58.5 | 18.6 | 6 | 13% | 74 | 1.5 | – | 9 of 13 | 0 | 0 | 0 | 0 | 7 |

## Crashes

| Game | Signal or exit | Cause | Installs | Sessions | Models | nxnative | Minutes in |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Donkey Kong Country Returns HD `01009D901BC56000` | SIGSEGV | – | 3 | 11 | 3 models | 1 commit | 0.0 |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | SIGABRT | – | 3 | 8 | 3 models | 2 commits | 0.1 |
| Cyberpunk 2077 `0400DDB020648000` | SIGSEGV | – | 3 | 30 | 3 models | 4 commits | 0.0 |

## Devices

The installs that started Cartouche, as each last did: 766 installs.

- Models: `iPhone19,4` 124, `iPhone18,2` 66, `iPhone18,3` 48, `iPhone18,1` 45, `iPhone17,2` 38, `iPhone16,2` 30, `iPhone19,3` 25, `iPhone14,5` 21, `iPhone16,1` 19, `iPhone19,2` 18, `iPhone19,7` 18, `iPad15,7` 17, `iPhone18,4` 17, `iPad13,8` 15, `iPhone14,3` 15, `iPad16,3` 14, `iPhone12,1` 13, `iPhone13,4` 12, `iPhone15,3` 12, `iPhone14,7` 11, `iPhone17,1` 11, `iPhone15,4` 10, `iPhone17,3` 10, `iPad16,5` 9, `iPad19,1` 9, `iPhone15,2` 9, `iPhone17,5` 9, `iPad13,4` 7, `iPad16,6` 7, `iPad16,8` 7, `iPad14,3` 6, `iPad17,1` 6, `iPhone13,2` 6, `iPad14,8` 5, `iPad15,3` 5, `iPad16,10` 5, `iPad17,2` 5, `iPad19,2` 5, `iPad13,16` 4, `iPad14,1` 4, `iPad15,5` 4, `iPhone14,2` 4, `iPhone17,4` 4, `iPad13,17` 3, `iPad13,18` 3, `iPad16,1` 3, `iPad16,4` 3, `iPad17,3` 3; 22 installs on 14 other models.
- iOS: 26.1 6, 26.2 5, 26.5 6, 26.6 14, 26.7 8, 27.0 127, 27.1 3, 27.2 378, 27.3 202, 27.4 12.
- The memory limit iOS sets for Cartouche: 6,144 MiB on 242, 8,192 MiB on 221, 4,096 MiB on 65, 3,376 MiB without Increased Memory Limit on 51, 6,656 MiB on 45, 12,288 MiB on 38, 2,348 MiB on 32, 3,072 MiB without Increased Memory Limit on 25, 2,098 MiB without Increased Memory Limit on 11, 16,384 MiB on 10, 5,120 MiB without Increased Memory Limit on 10, 2,867 MiB on 8.
- iPhones whose GPU reads no BC texture (A16 and older): 120 installs.

## Played on players' Macs

Cartouche Builder builds each game's app for the Mac too, from the same commit, and follows each game played on the Mac, started from its Play button or from the Finder: how each play ended, as nxnative's launcher says it in its log. A Mac counts as an install does.

573 plays of 84 games on 83 Macs, 452.8 hours.

| Game | Macs | Plays | Hours | Median minutes | Quit | GPU revoked | Crashed | Stopped | Unknown |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | 27 | 108 | 282.8 | 10.4 | 86 | 0 | 2 | 0 | 20 |
| Mario Kart World `0400C3F00006E000` | 9 | 23 | 27.6 | 11.9 | 18 | 0 | 1 | 0 | 4 |
| Donkey Kong Bananza `040074A01BF12000` | 8 | 31 | 6.0 | 11.1 | 30 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Breath of the Wild `01007EF00011E000` | 8 | 29 | 7.6 | 3.1 | 15 | 0 | 0 | 0 | 14 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | 7 | 11 | 6.0 | 12.3 | 6 | 0 | 2 | 0 | 3 |
| Super Mario Bros. Wonder `010015100B514000` | 5 | 16 | 0.6 | 1.1 | 15 | 0 | 0 | 0 | 1 |
| Mario Kart 8 Deluxe `0100152000022000` | 4 | 32 | 6.5 | 4.3 | 18 | 0 | 0 | 0 | 14 |
| Mario Tennis Fever `0400D4201C6EA000` | 3 | 8 | 1.8 | 0.7 | 5 | 0 | 0 | 0 | 3 |
| Fast Fusion `040041E0212AE000` | 3 | 7 | 0.3 | 3.6 | 3 | 0 | 0 | 0 | 4 |
| Star Fox `0400E88025B1A000` | 3 | 6 | 11.3 | 1.7 | 6 | 0 | 0 | 0 | 0 |
| Kirby and the Forgotten Land `01004D300C5AE000` | 3 | 4 | 0.2 | 2.5 | 4 | 0 | 0 | 0 | 0 |
| Animal Crossing: New Horizons `01006F8002326000` | 3 | 3 | 24.2 | 43.7 | 2 | 0 | 0 | 0 | 1 |

## Measured on players' Macs

What Cartouche's console on the Mac read of each game played there, in the log nxnative's app for the Mac writes, as Cartouche reads an iPhone's: each Mac counts once, as an install does.

| Game | nxnative | Macs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Ocarina of Time `0400486024DEC000` | 26 commits | 19 | 75 | 244.6 | 60 | 48.2 | 30.0 | 34.1 | 22 | 4% | 159 | 30.9 | – | 3 | 0 | 0 | 0 | 3 |
| Donkey Kong Bananza `040074A01BF12000` | 11 commits | 8 | 29 | 4.2 | 60 | 57.8 | 39.4 | 20.9 | 65 | 3% | 73 | 4.4 | – | 0 | 0 | 0 | 0 | 5 |
| Mario Kart World `0400C3F00006E000` | 10 commits | 7 | 17 | 26.9 | 60 | 59.8 | 55.3 | 23.1 | 39 | 2% | 247 | 6.7 | – | 1 | 0 | 0 | 0 | 1 |
| The Legend of Zelda: Tears of the Kingdom `0100F2C0115B6000` | 6 commits | 6 | 6 | 2.0 | 60 | 57.5 | 53.6 | 33.0 | 39 | 0% | 13 | 20.9 | – | 0 | 0 | 0 | 0 | 0 |
| Super Mario Bros. Wonder `010015100B514000` | 6 commits | 5 | 16 | 0.6 | 60 | 59.7 | 59.4 | 23.0 | 52 | 2% | 49 | 4.3 | – | 0 | 0 | 0 | 0 | 2 |
| Mario Kart 8 Deluxe `0100152000022000` | 8 commits | 4 | 20 | 5.9 | 60 | 60.0 | 58.5 | 17.4 | 10 | 10% | 14 | 1.5 | – | 0 | 0 | 0 | 0 | 1 |
| Star Fox `0400E88025B1A000` | 3 commits | 3 | 6 | 11.2 | 60 | 60.0 | 44.4 | 23.3 | 2 | 10% | 0 | 0.9 | – | 0 | 0 | 0 | 0 | 1 |
| Kirby and the Forgotten Land `01004D300C5AE000` | 3 commits | 3 | 4 | 0.1 | 60 | 60.0 | 59.3 | 19.5 | 14 | 13% | 115 | 6.4 | – | 0 | 0 | 0 | 0 | 0 |
| Fast Fusion `040041E0212AE000` | 3 commits | 3 | 4 | 0.3 | 60 | 60.0 | 59.6 | 17.2 | 7 | 2% | 0 | 0.2 | – | 0 | 0 | 0 | 0 | 0 |

## IPAs built on players' Macs, by nxnative commit

Cartouche Builder builds players' games with nxnative's build script, on their Macs. A game of a Mac counts once for a commit, as its last try with it ended, however often its player tried it again. Regressions are the games that fail with the commit and had built on their Mac before, and on how many Macs: a commit that broke a build makes them on several.

In all, from 444 nxnative commits: 2,395 IPAs of 225 games built on 134 Macs, in a median of 17 minutes; 449 failed on 75 Macs.

The steps 3 Macs or more failed at: shader split, 52 on 18 Macs; check v0 files, 25 on 10 Macs; iOS shaders, 20 on 14 Macs; rewrite, 19 on 5 Macs; app build, 16 on 10 Macs; decompress NSZ, 14 on 5 Macs; check v1245184 files, 7 on 5 Macs; extract v65536, 7 on 4 Macs; survey: code modules, 7 on 4 Macs; extract v0, 6 on 4 Macs; check v131072 files, 5 on 4 Macs; deliver, 4 on 3 Macs; pack v655360, 4 on 3 Macs; a step not said, 166 on 36 Macs; other steps, 97.

| nxnative | Macs | Built | Failed | Regressions | Where they failed |
| --- | --- | --- | --- | --- | --- |
| `39f77b6966eb` | 12 | 46 | 11 | 0 | other steps 11 |
| `72bec7ba4452` | 11 | 21 | 1 | 0 | other steps 1 |
| `c0c465fae981` | 11 | 45 | 3 | 1 on fewer than 3 Macs | other steps 3 |
| `5b42b6d369ac` | 10 | 25 | 3 | 0 | other steps 3 |
| `be3c24bff131` | 10 | 24 | 4 | 2 on fewer than 3 Macs | other steps 4 |
| `b8b5b5f3282b` | 9 | 71 | 14 | 5 on 4 Macs | other steps 14 |
| `deeec402621a` | 9 | 21 | 2 | 0 | other steps 2 |
| `26f4b039faad` | 8 | 27 | 4 | 2 on fewer than 3 Macs | other steps 4 |
| `924c55ab992f` | 8 | 11 | 8 | 3 on 3 Macs | other steps 8 |
| `220141257ced` | 7 | 40 | 4 | 0 | other steps 4 |
| `0dfd81e44fbd` | 6 | 20 | 13 | 0 | other steps 13 |
| `34b3341786e1` | 6 | 8 | 5 | 3 on fewer than 3 Macs | other steps 5 |
| `6304ee3c50f9` | 6 | 22 | 0 | 0 | – |
| `6870c56f0c2e` | 6 | 12 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `87100a3e3b52` | 6 | 23 | 2 | 0 | other steps 2 |
| `b9191435240c` | 6 | 21 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `f1cc3fddc2e9` | 6 | 12 | 3 | 0 | other steps 3 |
| `2b6a7e70e775` | 5 | 14 | 5 | 0 | other steps 5 |
| `2caac44f409f` | 5 | 31 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `47c77bc99c31` | 5 | 33 | 2 | 0 | other steps 2 |
| `505ab9536228` | 5 | 17 | 0 | 0 | – |
| `6feb1d3f0e28` | 5 | 25 | 14 | 1 on fewer than 3 Macs | other steps 14 |
| `a1584d4c69b0` | 5 | 26 | 2 | 0 | other steps 2 |
| `e237dca70272` | 5 | 33 | 3 | 0 | other steps 3 |
| `e8d2567d3dd7` | 5 | 18 | 3 | 0 | other steps 3 |
| `efdac60a0a3c` | 5 | 23 | 0 | 0 | – |
| `f7e37e30ad2c` | 5 | 27 | 3 | 1 on fewer than 3 Macs | other steps 3 |
| `08a5a9f694c5` | 4 | 13 | 5 | 1 on fewer than 3 Macs | other steps 5 |
| `133490941e1a` | 4 | 4 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `17ec7e55ba41` | 4 | 17 | 4 | 0 | other steps 4 |
| `2f959ede5f1e` | 4 | 8 | 1 | 0 | other steps 1 |
| `3886f9fb13ee` | 4 | 13 | 1 | 0 | other steps 1 |
| `47b82b104812` | 4 | 12 | 7 | 7 on fewer than 3 Macs | other steps 7 |
| `4d4db158233d` | 4 | 28 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `55d32282b6b2` | 4 | 18 | 1 | 0 | other steps 1 |
| `6b2e79823397` | 4 | 6 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `70d0d9000070` | 4 | 27 | 11 | 8 on 3 Macs | other steps 11 |
| `77c6b875b1cc` | 4 | 10 | 3 | 0 | other steps 3 |
| `944ee84a4ffa` | 4 | 6 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `94730dc58bde` | 4 | 12 | 1 | 0 | other steps 1 |
| `c027dcd1e1e1` | 4 | 13 | 0 | 0 | – |
| `d70a4b723c05` | 4 | 21 | 0 | 0 | – |
| `e693bb8993ba` | 4 | 38 | 1 | 0 | other steps 1 |
| `f456b581b184` | 4 | 5 | 1 | 0 | other steps 1 |
| `01e621b0124e` | 3 | 2 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `0efbf272022b` | 3 | 16 | 2 | 2 on fewer than 3 Macs | other steps 2 |
| `12809b7d0fa1` | 3 | 8 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `214c9ccbe0e0` | 3 | 4 | 0 | 0 | – |
| `2e75daecce86` | 3 | 3 | 3 | 0 | other steps 3 |
| `3422128501e4` | 3 | 9 | 1 | 0 | other steps 1 |
| `39162f35c998` | 3 | 3 | 0 | 0 | – |
| `43ff3b7906a5` | 3 | 9 | 1 | 0 | other steps 1 |
| `442acc3773cc` | 3 | 13 | 1 | 0 | other steps 1 |
| `44a88f4c5219` | 3 | 4 | 3 | 1 on fewer than 3 Macs | other steps 3 |
| `4c65ddee2120` | 3 | 23 | 0 | 0 | – |
| `54f7b9011924` | 3 | 11 | 3 | 0 | other steps 3 |
| `56d340099b65` | 3 | 8 | 1 | 0 | other steps 1 |
| `64e919d5e382` | 3 | 7 | 12 | 3 on fewer than 3 Macs | other steps 12 |
| `70c57abae071` | 3 | 3 | 1 | 1 on fewer than 3 Macs | other steps 1 |
| `799c0493fa9e` | 3 | 11 | 1 | 0 | other steps 1 |
| `80f970a1a1bf` | 3 | 10 | 2 | 0 | other steps 2 |
| `8b185af37f2b` | 3 | 10 | 1 | 0 | other steps 1 |
| `8b9db21b1d91` | 3 | 4 | 0 | 0 | – |
| `9b1d34a8098a` | 3 | 3 | 0 | 0 | – |
| `ab8ba46ffbd9` | 3 | 6 | 0 | 0 | – |
| `d2f9ddea91fa` | 3 | 6 | 10 | 1 on fewer than 3 Macs | other steps 10 |
| `d6731cbe02f3` | 3 | 9 | 1 | 0 | other steps 1 |
| `dc670d354c14` | 3 | 6 | 0 | 0 | – |
| `e1a80b656c83` | 3 | 31 | 2 | 1 on fewer than 3 Macs | other steps 2 |
| `e32990aeacbc` | 3 | 13 | 1 | 0 | other steps 1 |
| `f36fa59becd8` | 3 | 3 | 2 | 0 | other steps 2 |
| `f6a8b4f79417` | 3 | 9 | 2 | 0 | other steps 2 |

## Mac apps built on players' Macs, by nxnative commit

Cartouche Builder also builds each game's app for the Mac it builds on, from the same commit and files, after its IPA or alone. A game of a Mac counts once for a commit, as its last try with it ended, however often its player tried it again. Regressions are the games that fail with the commit and had built on their Mac before, and on how many Macs: a commit that broke a build makes them on several.

In all, from 259 nxnative commits: 1,001 Mac apps of 171 games built on 98 Macs, in a median of 23 minutes; 23 failed on 15 Macs.

The steps 3 Macs or more failed at: Mac app, 6 on 4 Macs; a step not said, 4 on 4 Macs; other steps, 13.

| nxnative | Macs | Built | Failed | Regressions | Where they failed |
| --- | --- | --- | --- | --- | --- |
| `c0c465fae981` | 7 | 25 | 0 | 0 | – |
| `39f77b6966eb` | 6 | 20 | 1 | 0 | other steps 1 |
| `f1cc3fddc2e9` | 6 | 16 | 1 | 0 | other steps 1 |
| `220141257ced` | 5 | 7 | 1 | 0 | other steps 1 |
| `26f4b039faad` | 5 | 5 | 0 | 0 | – |
| `72bec7ba4452` | 5 | 5 | 0 | 0 | – |
| `39162f35c998` | 4 | 4 | 0 | 0 | – |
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
| `6feb1d3f0e28` | 3 | 18 | 0 | 0 | – |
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
- Builds, of IPAs and of Mac apps: the Macs whose Cartouche Builder follows a fork of nxnative are left out, and so are the builds the player stopped and the errors of Cartouche Builder's own code. A game of a Mac counts once for a commit, as its last try with it ended, however often its player tried it again. A regression is such a game that failed and had built on that Mac on an earlier try, from any commit of the 28 days. Where they failed is nxnative's stage of each failed game's last try; before its first stage, from the Cartouche Builder after 0.14.0 on, the step it was at, as Cartouche Builder reads it from what nxnative said last: read game files (its packages and their keys, a NUP or a dump folder, then the game's profile), check tools (the Mac's tools), pick versions (the base game and the updates it takes), check room (the room the build needs), options (it refused Cartouche Builder's options); before nxnative ran, Cartouche Builder's own: room, keys, unpack (a zipped dump), prepare. A step not said: a build that ended before nxnative's first stage, from a Cartouche Builder before these. Minutes: the median of each Mac's own median build, from its builds that built.
