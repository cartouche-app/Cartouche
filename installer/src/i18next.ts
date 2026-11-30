import i18n from "i18next";
import { initReactI18next } from "react-i18next";
import LanguageDetector from "i18next-browser-languagedetector";
import catalog from "./Installer.xcstrings";
import { textsOf } from "./catalog";

const languages = [
  ["en", "English"],
  ["fr", "Français"],
  ["es", "Español"],
  ["de", "Deutsch"],
] as const;

export const sortedLanguages = [...languages].sort((a, b) =>
  a[0].localeCompare(b[0]),
);

/// Each language's texts, from the window's catalog (catalog.ts).
const resources = Object.fromEntries(
  languages.map(([code]) => [code, { translation: textsOf(catalog, code) }]),
);

i18n
  .use(LanguageDetector)
  .use(initReactI18next)
  .init({
    fallbackLng: "en",
    interpolation: {
      escapeValue: false,
    },
    resources,
  });

/// The language the installer starts in: the system's, when it has it.
export const defaultLanguage = (): string => {
  const detected = (i18n.resolvedLanguage ?? i18n.language ?? "en").toLowerCase();
  return languages.some(([code]) => detected.startsWith(code))
    ? detected.slice(0, 2)
    : "en";
};

export default i18n;
