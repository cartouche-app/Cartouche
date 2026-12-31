"""Checks that Cartouche shows nxnative's settings in the reader's language:
every text of nxnative's settings list (its dm/games/settings.tsv, which it
writes into each game as dm/launcher.json) is one CartoucheText.gameSettingText
knows (app/scripts/game_setting_texts.py), on the iPhone and in the console
of the Mac, which shows the iPhone's page.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import importlib.util
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "app" / "scripts" / "game_setting_texts.py"

spec = importlib.util.spec_from_file_location("game_setting_texts", SCRIPT)
texts_module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(texts_module)

# The texts of nxnative's settings list at its commit 2f959ede (27 November
# 2026), as game_setting_texts.texts reads them: up to 0.16.2, Rotation and
# its choices, Texture filtering, the Microphone and its gain, the newer note
# of Picture shape and two of its shapes showed in English.
NXNATIVE_2F959EDE = [
    "Game", "Frame rate", "30 fps", "40 fps", "60 fps", "120 fps", "Dynamic resolution",
    "Lets the game lower its resolution under load. Turn off to keep full resolution for the selected console mode.",
    "Render scale", "Console mode", "Docked", "Handheld", "Upscaling", "Uses more GPU time and can increase heat.",
    "Standard", "MetalFX", "Game's upscaler", "Game's own", "Texture filtering",
    "Sharper ground and walls seen at an angle. 16x costs little on a Mac.", "Game default", "2x", "4x", "8x", "16x",
    "Game language", "Display mode", "Window", "Fullscreen", "Picture",
    "Fill crops the game's 16:9 picture to cover the screen. Health bars, subtitles or maps near the edges can be cut off. "
    "A full-screen picture without cropping needs a patch for each game.",
    "Fit", "Fill", "Rotation", "Automatic", "Landscape", "Portrait", "Frame-rate counter", "Controls", "Touch feedback",
    "Game rumble", "Rumble strength", "Rumble cutoff", "Press a button to join", "Switch 2 controllers",
    "Plays Joy-Con 2 and Pro Controller 2 over Bluetooth: hold Sync on one during the game to pair it. "
    "macOS asks once for Bluetooth access.",
    "Microphone", "Lets the game hear your microphone. macOS asks for access when you launch with this enabled.",
    "Microphone gain", "Picture shape", "Taller shapes render more pixels and can increase GPU time and heat.",
    "Match screen", "MacBook (16:10)", "iPhone Duo screen (1.43:1)", "16:9 (Switch)", "Performance", "Frame buffering",
    "Up to one frame more display latency.", "Metal 4 pipelines", "Keeps a pipeline archive; uses more memory.",
    "Pipeline prebuild", "The first start waits a few minutes for it, once.", "Encode thread", "Hold frames when late",
    "Performance HUD",
]

# What its list at its commit 2caac44f (28 November 2026) adds: HDR, its
# line and its choices (b78f3da0), and the newer line of Switch 2
# controllers, offered on the iPhone and the iPad too (479e440b). Up to
# Cartouche 0.17.0, they showed in English.
NXNATIVE_2CAAC44F = [text for text in NXNATIVE_2F959EDE if not text.startswith("Plays Joy-Con 2")] + [
    "HDR", "Brighter picture on an HDR (EDR) screen. A brighter screen uses more power.", "Off", "BT.2446", "Game's HDR",
    "Plays Joy-Con 2 and Pro Controller 2 over Bluetooth: hold Sync on one during the game to pair it "
    "(on iPhone and iPad, after each start). The system asks once for Bluetooth access.",
]

# What its list at its commit b9191435 (3 December 2026) adds: Frame
# generation, offered with 30 fps (55d32282), and Variable frame rate, with
# 60, each with its line; TV resolution while docked, its line and its
# resolutions; the custom viewport's four rows and their lines; the menu
# button and its ways; LAN play and its line; and the startup shader limit,
# its line and its counts. Up to Cartouche 0.19.0, they showed in English.
# The list no longer has Picture and its two ways (82890e3a), which older
# games' lists keep.
# Picture, its two ways and its line, but Picture shape, which stays.
PICTURE = ("Picture", "Fit", "Fill")
NXNATIVE_B9191435 = [text for text in NXNATIVE_2CAAC44F
                     if text not in PICTURE and not text.startswith("Fill crops the game's 16:9 picture")] + [
    "Variable frame rate", "Advances the game by the time each frame took. Heavy scenes can run between 30 and 60 fps.",
    "Frame generation",
    "Shows 60 frames a second while the game draws 30 by synthesizing a frame between each two presents. "
    "Less work and heat than 60 fps, with more input delay than real 60; fast motion can smear.",
    "TV resolution", "Higher renders more pixels: slower and warmer.", "720p", "1080p", "1440p", "4K",
    "Custom viewport", "Sizes and moves the landscape picture while keeping its shape and the touch controls in place.",
    "Picture size", "Relative to Fit, in landscape.", "Horizontal position", "Negative moves left; positive moves right.",
    "Vertical position", "Negative moves up; positive moves down.", "Menu button", "Dimmed", "Auto-hide", "LAN play",
    "Finds other players on the same Wi-Fi. For Ethernet, enter peer addresses. The system asks for local network "
    "access when this is turned on. If a player does not appear, add their address.",
    "Startup shader limit",
    "Caps how many shaders prepare before the first frame, warming your device's list first and stopping early under "
    "memory pressure. Lower values save startup time and memory, with more shader compilation during play.",
    "No limit", "3000", "6000", "12000", "20000", "30000",
]

# What its list at its commit 5b42b6d3 (4 December 2026) adds: each
# stick's dead zone (06ae23e6), Default and its shares; and, on the Mac
# alone, Keyboard mode (91e6b3da), its ways and its line, and Controllers in
# the background and its line (fdeb84af). The line of the startup shader
# limit is new (3aa44508): No limit keeps the memory guard. Up to Cartouche
# 0.19.0, they showed in English, and the shares and counts as nxnative
# writes them, "15%" and "12000", in every language.
SHADER_LIMIT_BEFORE = NXNATIVE_B9191435[NXNATIVE_B9191435.index("Startup shader limit") + 1]
NXNATIVE_5B42B6D3 = [text for text in NXNATIVE_B9191435 if text != SHADER_LIMIT_BEFORE] + [
    "Keyboard mode",
    "Shared: All keyboards and the first controller play as one player. Separate: All keyboards share one separate "
    "player, joining on their first mapped key press. Per keyboard: Each physical keyboard joins as its own player on "
    "its first mapped key press. Combine with Press a button to join to choose player order across keyboards and "
    "controllers. Per keyboard requires macOS Input Monitoring (applied after restarting the app; uses Separate until "
    "granted).",
    "Shared", "Separate", "Per keyboard", "Controllers in the background",
    "Controllers keep playing the game while another window is in front. The keyboard and the mouse still stop.",
    "Left stick dead zone", "Default", "5%", "10%", "15%", "20%", "25%", "30%", "40%", "50%", "Right stick dead zone",
    "Caps how many shaders prepare before the first frame (your device's list warms first and memory limits still stop "
    "prewarm early even with No limit). Lower values save startup time and memory, with more shader compilation during "
    "play.",
]

# What its list at its commit 8b9db21b (8 December 2026) adds: on the Mac
# alone, Pause when the game window loses focus and its line (2a0dddc7);
# and Buttons by letter (ba97cd07), a controller lettered as an Xbox one
# pressing the game's button of the letter it shows. Up to Cartouche
# 0.20.0, they showed in English.
NXNATIVE_8B9DB21B = NXNATIVE_5B42B6D3 + [
    "Pause when the game window loses focus", "Suspends the game, graphics, and audio until its window is active again.",
    "Buttons by letter",
]

# What its list at its commit b6652858 (11 December 2026) adds: Mute sound
# (DM_AUDIO_MUTE), on every platform, which the in-game menu turns on and
# off too. Up to Cartouche 0.22.0, it showed in English.
NXNATIVE_B6652858 = NXNATIVE_8B9DB21B + ["Mute sound"]

# Its list at its commit 65ef5cb1 (27 December 2026): on the Mac alone, Keep
# the game window on top and its line (32bfd410, 17 December). Up to
# Cartouche 0.26.0, they showed in English. The list no longer has
# Picture shape and Variable frame rate, which older games' lists keep.
GONE_BY_65EF5CB1 = [
    "Picture shape", "Taller shapes render more pixels and can increase GPU time and heat.", "Match screen", "MacBook (16:10)",
    "iPhone Duo screen (1.43:1)", "16:9 (Switch)", "Variable frame rate",
    "Advances the game by the time each frame took. Heavy scenes can run between 30 and 60 fps.",
]
NXNATIVE_65EF5CB1 = [text for text in NXNATIVE_B6652858 if text not in GONE_BY_65EF5CB1] + [
    "Keep the game window on top", "Stays above other apps' windows. Fullscreen still works.",
]

# What its list at its commit 384f7c91 (27 December 2026) changes: the
# Microphone and its gain, offered on the iPhone and the iPad too, with a
# line that no longer names macOS. Up to Cartouche 0.26.0, it showed in
# English.
MAC_MICROPHONE = "Lets the game hear your microphone. macOS asks for access when you launch with this enabled."
NXNATIVE_384F7C91 = [text for text in NXNATIVE_65EF5CB1 if text != MAC_MICROPHONE] + [
    "Lets the game hear your microphone. The system asks for access when you launch with this enabled.",
]

# Texts of older games' lists, which their builds still show.
OLDER = [
    MAC_MICROPHONE,
    "Adjusts resolution between 70% and 100% under load. Turn off to keep full resolution for the selected console mode.",
    "Renders about a quarter more pixels: a little slower and warmer.",
    "This game's files do not list its languages, so some of these may not be in the game. It may then show another one.",
    SHADER_LIMIT_BEFORE,
]


class GameSettingTextsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.known = texts_module.known(texts_module.SWIFT.read_text(encoding="utf-8"))

    def test_every_text_of_nxnatives_list_is_translated(self):
        self.assertEqual(texts_module.untranslated(NXNATIVE_2F959EDE, self.known), [])

    def test_every_text_of_nxnatives_newer_list_is_translated(self):
        self.assertEqual(texts_module.untranslated(NXNATIVE_2CAAC44F, self.known), [])

    def test_every_text_of_nxnatives_list_of_3_december_is_translated(self):
        # Frame generation among them, which nxnative offers since 2 December.
        self.assertEqual(texts_module.untranslated(NXNATIVE_B9191435, self.known), [])

    def test_every_text_of_nxnatives_list_of_4_december_is_translated(self):
        # The sticks' dead zones, and the Mac's Keyboard mode and Controllers
        # in the background, which nxnative offers since 4 December.
        self.assertEqual(texts_module.untranslated(NXNATIVE_5B42B6D3, self.known), [])

    def test_every_text_of_nxnatives_list_of_8_december_is_translated(self):
        # Buttons by letter, and the Mac's Pause when the game window loses
        # focus, which nxnative offers since 5 and 7 December.
        self.assertEqual(texts_module.untranslated(NXNATIVE_8B9DB21B, self.known), [])

    def test_every_text_of_nxnatives_list_of_11_december_is_translated(self):
        # Mute sound, which nxnative offers since 11 December.
        self.assertEqual(texts_module.untranslated(NXNATIVE_B6652858, self.known), [])

    def test_every_text_of_nxnatives_list_of_27_december_is_translated(self):
        # The Mac's Keep the game window on top, which nxnative offers since
        # 17 December.
        self.assertEqual(texts_module.untranslated(NXNATIVE_65EF5CB1, self.known), [])

    def test_the_microphones_line_on_the_iphone_too_is_translated(self):
        self.assertEqual(texts_module.untranslated(NXNATIVE_384F7C91, self.known), [])

    def test_the_texts_of_older_lists_stay_translated(self):
        self.assertEqual(texts_module.untranslated(OLDER + GONE_BY_65EF5CB1, self.known), [])

    def test_a_text_cartouche_does_not_know_is_listed(self):
        self.assertEqual(texts_module.untranslated(["Rotation", "A setting of tomorrow", "60 fps", "8x", "MetalFX"],
                                                   self.known), ["A setting of tomorrow"])

    def test_resolutions_counts_and_shares_need_no_words(self):
        self.assertEqual(texts_module.untranslated(["720p", "1440p", "4K", "3000", "20000", "15%", "100%", "No limit", "8K",
                                                    "p", "%", "15 %", "1.5%"], self.known), ["8K", "p", "%", "15 %", "1.5%"])

    def test_counts_and_shares_are_written_in_the_readers_digits(self):
        # What gameSettingText does with a text it has no case for, past a
        # frame rate: a count or a share in the reader's digits and signs
        # (CartoucheSettingNumber.swift, its tests in CartoucheCoreTests),
        # else nxnative's English.
        swift = texts_module.SWIFT.read_text(encoding="utf-8")
        start = swift.index("static func gameSettingText(")
        default = swift[swift.index("default:", start):swift.index("\n    }\n", start)]
        self.assertIn("return CartoucheSettingNumber.text(text, locale: locale) ?? text", default)

    def test_the_texts_of_a_list_are_its_sections_labels_notes_and_options(self):
        tsv = "\n".join([
            "# variable\tkind\tdefault\tshown\tsection\tlabel\tnote\tmeta",
            "DM_FPS_TARGET\tchoice\t30=30 fps,40=40 fps?fixups:FRAME_STEP_120\tDM_GAME_FPS_TARGET\talways\tGame\tFrame rate\t\tlevel=basic",
            "DM_LANG\tchoice\tlanguages\tbuild:DM_LANG\tlanguages>1\tGame\tGame language\t\tlevel=basic",
            "DM_SCREEN_ASPECT\tchoice\tauto=Match screen?platform:ios,1.6=MacBook (16:10)?platform:mac,0=16:9 (Switch)\tauto|0"
            "\tfixups:SCREEN_ASPECT\tGame\tPicture shape\tTaller shapes render more pixels.",
            "DM_MIC_GAIN\trange\t1:8:0.5\t1\tmac-mic\tControls\tMicrophone gain\t\tneeds=DM_MIC=1",
            "DM_METAL_HUD\ttoggle\t-\t0\talways\tPerformance\tPerformance HUD",
            "",
        ])
        self.assertEqual(texts_module.texts(tsv), [
            "Game", "Frame rate", "30 fps", "40 fps", "Game language", "Picture shape", "Taller shapes render more pixels.",
            "Match screen", "MacBook (16:10)", "16:9 (Switch)", "Controls", "Microphone gain", "Performance", "Performance HUD",
        ])

    def test_the_cases_of_the_switch_are_read(self):
        self.assertIn("Game's upscaler", self.known)
        self.assertIn("Plays Joy-Con 2 and Pro Controller 2 over Bluetooth: hold Sync on one during the game to pair it. "
                      "macOS asks once for Bluetooth access.", self.known)
        self.assertNotIn("Polish", self.known)


if __name__ == "__main__":
    unittest.main()
