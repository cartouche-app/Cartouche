import type { KeyboardEvent } from "react";
import { openUrl } from "@tauri-apps/plugin-opener";

/** What makes a text act as a button or a link: the mouse, and the KEYS that
 * press a real one, for a person without a mouse or who listens to the
 * screen. */
const acting = (role: "button" | "link", keys: string[], act: () => void) => ({
  role,
  tabIndex: 0,
  onClick: () => act(),
  onKeyDown: (event: KeyboardEvent) => {
    if (!keys.includes(event.key)) return;
    // Space also scrolls the page.
    event.preventDefault();
    act();
  },
});

/** A text that acts as a button. */
export const pressable = (press: () => void) =>
  acting("button", ["Enter", " "], press);

/** A text that opens URL in the computer's browser. */
export const link = (url: string) =>
  acting("link", ["Enter"], () => void openUrl(url));
