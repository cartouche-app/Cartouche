import { useEffect, useId, useLayoutEffect, useRef } from "react";
import { useTranslation } from "react-i18next";
import "./Modal.css";

/** The dialogs open now, the one opened last at the end. */
const opened: object[] = [];

export const Modal = ({
  isOpen,
  close,
  sizeFit,
  children,
  hideClose,
  zIndex,
}: {
  children: React.ReactNode;
  isOpen: boolean;
  close?: () => void;
  sizeFit?: boolean;
  hideClose?: boolean;
  zIndex?: number;
}) => {
  const { t } = useTranslation();
  const dialog = useRef<HTMLDivElement>(null);
  const closing = useRef(close);
  closing.current = close;

  // Where the keyboard is as the dialog opens, before a field in it takes it.
  const before = useRef<Element | null>(null);
  useLayoutEffect(() => {
    if (isOpen) before.current = document.activeElement;
  }, [isOpen]);

  // A screen reader calls the dialog by its title, the first in it.
  const titleId = useId();
  useLayoutEffect(() => {
    const title = dialog.current?.querySelector("h2");
    if (!title) return;
    title.id = titleId;
    dialog.current?.setAttribute("aria-labelledby", titleId);
  });

  // The keyboard goes on in the dialog, not in the page behind it: in its
  // field, if it has one to fill in, as Apple's code. It goes back to where it
  // was once the dialog closes. Escape closes the dialog opened last, not the
  // ones under it.
  useEffect(() => {
    if (!isOpen) {
      return;
    }

    if (!dialog.current?.contains(document.activeElement)) {
      const field = dialog.current?.querySelector<HTMLElement>(
        "input:not([type=checkbox])",
      );
      (field ?? dialog.current)?.focus({ preventScroll: true });
    }
    const place = {};
    opened.push(place);

    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key !== "Escape" || event.defaultPrevented) return;
      if (opened[opened.length - 1] !== place || !closing.current) return;
      event.preventDefault();
      closing.current();
    };

    window.addEventListener("keydown", onKeyDown);
    return () => {
      window.removeEventListener("keydown", onKeyDown);
      opened.splice(opened.indexOf(place), 1);
      if (before.current instanceof HTMLElement) {
        before.current.focus({ preventScroll: true });
      }
    };
  }, [isOpen]);

  return (
    <>
      {isOpen && (
        <div
          className={`modal-container`}
          style={
            zIndex
              ? {
                  zIndex: zIndex.toString(),
                }
              : {}
          }
        >
          <div
            className={`modal${sizeFit ? " size-fit" : ""}`}
            role="dialog"
            aria-modal="true"
            tabIndex={-1}
            ref={dialog}
          >
            {!hideClose && close && (
              <button
                className="modal-close"
                aria-label={t("common.dismiss")}
                onClick={() => {
                  close();
                }}
              >
                &#x2715;
              </button>
            )}
            <div className="modal-content">{children}</div>
          </div>
        </div>
      )}
    </>
  );
};
