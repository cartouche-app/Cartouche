import type { TFunction } from "i18next";

/// Where players report what goes wrong: Cartouche's issues.
export const ISSUES_URL = "https://github.com/cartouche-app/Cartouche/issues";

export const errorSuggestionKeys = {
  underage: ["error.suggestions.underage"],
  account_locked: ["error.suggestions.account_locked"],
  machine_refused: ["error.suggestions.machine_refused"],
  no_code: ["error.suggestions.no_code"],
  developer: [],
  auth: ["error.suggestions.auth"],
  download: ["error.suggestions.download"],
  house_arrest: [
    "error.suggestions.house_arrest",
    "error.suggestions.trust",
    "error.suggestions.device_coms",
  ],
  remote_pairing: ["error.suggestions.trust", "error.suggestions.pairing"],
  lockdown_pairing: ["error.suggestions.trust", "error.suggestions.pairing"],
  canceled: [],
  operation_update: [],
  device_coms: ["error.suggestions.device_coms", "error.suggestions.trust"],
  device_coms_with_message: [
    "error.suggestions.device_coms",
    "error.suggestions.trust",
  ],
  usbmuxd: [
    "error.suggestions.usbmuxd",
    "error.suggestions.device_coms",
    "error.suggestions.trust",
  ],
  not_logged_in: ["error.suggestions.not_logged_in"],
  no_device_selected: ["error.suggestions.no_device_selected"],
  anisette: ["error.suggestions.anisette"],
  keyring: ["error.suggestions.keyring", "error.suggestions.admin"],
  keyring_with_message: [
    "error.suggestions.keyring",
    "error.suggestions.admin",
  ],
  storage: [
    "error.suggestions.keyring",
    "error.suggestions.admin",
    "error.suggestions.filesystem",
  ],
  misc: ["error.suggestions.misc"],
  filesystem: ["error.suggestions.filesystem", "error.suggestions.admin"],
  not_enough_app_ids: ["error.suggestions.not_enough_app_ids"],
  max_apps: ["error.suggestions.max_apps"],
  max_devices: ["error.suggestions.max_devices"],
  not_cartouche: ["error.suggestions.not_cartouche"],
  cartouche_missing: ["error.suggestions.cartouche_missing"],
  profile_for_another_app: ["error.suggestions.profile_for_another_app"],
  profile_app_installed: ["error.suggestions.profile_app_installed"],
} as const;

export type ErrorVariant = keyof typeof errorSuggestionKeys;

export type AppError = {
  type: ErrorVariant;
  message: string;
  /// What its texts fill in, as {{name}}: max_devices' device, "iPhone"
  /// or "iPad", when Apple's message names one.
  values?: Record<string, string>;
};

export const isErrorVariant = (value: string): value is ErrorVariant => {
  return value in errorSuggestionKeys;
};

/// What a command was refused with, as the window shows an error: the
/// installer's own error, or else Tauri's words (a command it refused
/// before the installer ran it, its arguments refused…).
export const asAppError = (error: unknown): AppError => {
  const known = error as Partial<AppError> | null | undefined;
  if (
    typeof known?.type === "string" &&
    isErrorVariant(known.type) &&
    typeof known.message === "string"
  ) {
    return known as AppError;
  }
  return {
    type: "misc",
    message:
      typeof known?.message === "string" ? known.message : String(error),
  };
};

/// What the window says, in the player's language, in place of the last
/// line of the report, for an error whose cause it knows: the report stays
/// under More details, in the words Apple or the iPhone gave.
export const errorExplanationKeys: Partial<Record<ErrorVariant, string>> = {
  max_devices: "error.explanations.max_devices",
  machine_refused: "error.explanations.machine_refused",
  no_code: "error.explanations.no_code",
};

/// Errors only Apple decides on, which no issue of Cartouche's changes:
/// the window does not ask for one.
const applesDecisions: ErrorVariant[] = ["underage", "max_devices"];

/// Whether the window asks the player to send the error to Cartouche's
/// issues if it keeps failing.
export const asksForAnIssue = (error: AppError | null | undefined): boolean => {
  return !error || !applesDecisions.includes(error.type);
};

/// The values ERROR's texts fill in: those the installer gave, and a
/// device Apple's message does not name called a device.
const errorValues = (t: TFunction, error: AppError) => {
  return { device: t("error.explanations.device"), ...error.values };
};

/// The sentence the window says for ERROR, when it knows its cause.
export const getErrorExplanation = (
  t: TFunction,
  error: AppError,
): string | null => {
  const key = errorExplanationKeys[error.type];
  return key ? t(key, errorValues(t, error)) : null;
};

const normalizeAnisetteServer = (anisetteServer: string) => {
  return anisetteServer.startsWith("http://") ||
    anisetteServer.startsWith("https://")
    ? anisetteServer
    : `https://${anisetteServer}`;
};

const dedupeSuggestions = (suggestions: string[]) => {
  return [...new Set(suggestions)];
};

const getSuggestionBlock = (
  t: TFunction,
  key: string,
  platform: "mac" | "windows" | "linux",
  anisetteServer: string,
  values: Record<string, string>,
) => {
  const rawSuggestions = t(key, {
    ...values,
    returnObjects: true,
    defaultValue: [],
    anisetteServerUrl: normalizeAnisetteServer(anisetteServer),
  }) as unknown;

  if (!Array.isArray(rawSuggestions)) {
    return [];
  }

  return rawSuggestions
    .filter((suggestion): suggestion is string => {
      if (typeof suggestion !== "string") {
        return false;
      }
      if (suggestion.startsWith("[platform::")) {
        const platformEnd = suggestion.indexOf("]");
        if (platformEnd !== -1) {
          const suggestionPlatform = suggestion.substring(11, platformEnd);
          console.log(
            "suggestion platform:",
            suggestionPlatform,
            "current platform:",
            platform,
          );
          if (suggestionPlatform === platform) {
            return true;
          }
        }
        return false;
      }
      return true;
    })
    .map((s) =>
      s
        .replace(/^\[platform::.*?\]/, "")
        // TODO: actually check ios version
        .replace(/\[ios::.*?\]/g, "")
        .trim(),
    );
};

export const getErrorSuggestions = (
  t: TFunction,
  error: AppError,
  platform: "mac" | "windows" | "linux",
  anisetteServer: string,
): string[] => {
  return dedupeSuggestions(
    errorSuggestionKeys[error.type].flatMap((key) =>
      getSuggestionBlock(t, key, platform, anisetteServer, errorValues(t, error)),
    ),
  );
};

export const parseLinkToken = (
  token: string,
): { url: string; text: string } | null => {
  const doubleColonMatch = token.match(/^\(\(link::([^)]+)\)\)$/);
  if (doubleColonMatch) {
    const url = doubleColonMatch[1].trim();
    return url ? { url, text: url } : null;
  }

  const singleColonMatch = token.match(/^\(\(link:([^)]+)\)\)$/);
  if (!singleColonMatch) {
    return null;
  }

  const payload = singleColonMatch[1].trim();
  if (!payload) {
    return null;
  }

  const lastColon = payload.lastIndexOf(":");
  if (lastColon > 0) {
    const possibleUrl = payload.slice(0, lastColon).trim();
    const possibleText = payload.slice(lastColon + 1).trim();
    if (possibleText && /^[a-z][a-z0-9+.-]*:\/\//i.test(possibleUrl)) {
      return { url: possibleUrl, text: possibleText };
    }
  }

  return { url: payload, text: payload };
};
