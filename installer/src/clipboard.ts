import { invoke } from "@tauri-apps/api/core";

/// Which installer, on which system (src-tauri/src/about.rs): the first line
/// of all the window copies for a report. Asked as the window opens, as the
/// system lets the window copy only at the player's click, not once an
/// answer has come.
let about = "";
invoke<string>("about").then(
  (line) => {
    about = `${line}\n`;
  },
  (error) => console.error("no version for the reports", error),
);

/// Copies TEXT for a report: in a block, as an issue and Discord show it.
export const copyForReport = (text: string): Promise<void> => {
  return navigator.clipboard.writeText("```\n" + about + text + "\n```");
};
