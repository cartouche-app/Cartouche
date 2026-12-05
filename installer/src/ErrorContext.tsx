import React, {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useState,
} from "react";
import { Modal } from "./components/Modal";
import "./ErrorContext.css";
import { toast } from "sonner";
import { openUrl } from "@tauri-apps/plugin-opener";
import { Trans, useTranslation } from "react-i18next";
import { useStore } from "./StoreContext";
import {
  AppError,
  asksForAnIssue,
  getErrorExplanation,
  getErrorSuggestions,
  parseLinkToken,
  ISSUES_URL,
} from "./errors";
import { usePlatform } from "./PlatformContext";

export const ErrorContext = createContext<{
  err: (msg: string, err: AppError) => string;
}>({ err: () => "" });

export const ErrorProvider: React.FC<{ children: React.ReactNode }> = ({
  children,
}) => {
  const { t } = useTranslation();
  const [msg, setMsg] = useState<string | null>(null);
  const [error, setError] = useState<AppError | null>(null);
  const [simpleError, setSimpleError] = useState<string | null>(null);
  const [moreDetailsOpen, setMoreDetailsOpen] = useState<boolean>(false);
  const [suggestions, setSuggestions] = useState<string[]>([]);
  const [anisetteServer] = useStore<string>(
    "anisetteServer3-1",
    "mac-ani.jkcoxson.com",
  );
  const { platform } = usePlatform();

  const getSuggestions = useCallback(
    (error: AppError): string[] => {
      return getErrorSuggestions(t, error, platform, anisetteServer);
    },
    [anisetteServer, t, platform],
  );
  const explanation = error ? getErrorExplanation(t, error) : null;

  useEffect(() => {
    if (!error) {
      setSimpleError(null);
      setSuggestions([]);
      return;
    }
    setSuggestions(getSuggestions(error));
    // a little bit gross but it gets the job done.
    let lines =
      error?.message.split("\n").filter((line) => line.includes("●")) ?? [];
    if (lines.length > 0) {
      setSimpleError(lines[lines.length - 1].replace(/●\s*/, "").trim());
    }
  }, [error, getSuggestions]);
  // What the window says first: its own sentence when it knows the cause,
  // or the report's last line; the whole report under More details.
  const shortError = explanation ?? simpleError;

  return (
    <ErrorContext.Provider
      value={{
        err: (msg: string, err: AppError) => {
          console.log(err);
          setMsg(msg);
          setError(err);
          setMoreDetailsOpen(false);
          return msg;
        },
      }}
    >
      <Modal
        zIndex={999999999}
        isOpen={error !== null || msg !== null}
        close={() => {
          setError(null);
          setMsg(null);
          setMoreDetailsOpen(false);
        }}
      >
        <div className="error-outer">
          <div className="error-header">
            <h2>{t("error.title", { msg: msg ?? t("error.unknown") })}</h2>
            <button
              onClick={() => {
                navigator.clipboard.writeText(
                  "```\n" +
                    (error?.message.replace(/^\n+/, "") ??
                      t("common.no_error")) +
                    "\n```",
                );
                toast.success(t("common.copied_success"));
              }}
            >
              {t("common.copy_to_clipboard")}
            </button>
          </div>
          {explanation ? (
            <p className="error-explanation">{explanation}</p>
          ) : (
            simpleError && <pre className="error-inner">{simpleError}</pre>
          )}
          {shortError && (
            <p
              className="error-more-details"
              role="button"
              tabIndex={0}
              onClick={() => setMoreDetailsOpen(!moreDetailsOpen)}
            >
              {t("common.more_details")} {moreDetailsOpen ? "▲" : "▼"}
            </p>
          )}
          {shortError && !moreDetailsOpen && (
            <pre className="error-inner error-details-measure">
              {error?.message.replace(/^\n+/, "")}
            </pre>
          )}
          {(moreDetailsOpen || !shortError) && (
            <pre
              className={`error-inner${shortError ? " error-details" : ""}`}
            >
              {error?.message.replace(/^\n+/, "")}
            </pre>
          )}
          <div className="suggestions">
            {suggestions.length > 0 && (
              <h3>{t("error.suggestions_heading")}</h3>
            )}
            {suggestions.length > 0 && (
              <ul>
                {suggestions.map((s) => (
                  <li key={s}>
                    {s
                      .split(/(\(\(link:[^)]+\)\)|\(\(link:[^)]+\)\))/g)
                      .map((part, index) => {
                        const parsed = parseLinkToken(part);
                        if (parsed) {
                          const { url, text } = parsed;
                          return (
                            <span
                              key={index}
                              onClick={() => openUrl(url)}
                              role="link"
                              className="error-link"
                            >
                              {text}
                            </span>
                          );
                        }
                        return <span key={index}>{part}</span>;
                      })}
                  </li>
                ))}
              </ul>
            )}
            {asksForAnIssue(error) && (
              <p>
                <Trans
                  i18nKey="error.support_message"
                  components={{
                    issues: (
                      <span
                        onClick={() => openUrl(ISSUES_URL)}
                        role="link"
                        className="error-link"
                      />
                    ),
                  }}
                />
              </p>
            )}
          </div>

          <button
            onClick={() => {
              setError(null);
              setMsg(null);
            }}
          >
            {t("common.dismiss")}
          </button>
        </div>
      </Modal>
      {children}
    </ErrorContext.Provider>
  );
};

export const useError = () => {
  return useContext(ErrorContext);
};
