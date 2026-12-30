import "./Licences.css";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import licences, { type Work } from "virtual:licences";
import { Modal } from "../components/Modal";
import { link } from "../pressable";

/** The installer's own licence, then each work it is built with, by name,
 * whose licence opens over the list: as Cartouche's page of them, on the
 * iPhone and the Mac (docs/decisions/271.md). */
export default function Licences() {
  const { t } = useTranslation();
  const [read, setRead] = useState<Work | null>(null);

  const nameOf = (work: Work) =>
    work === licences.app ? t("app.title") : work.name;
  const row = (work: Work) => (
    <button className="licence-row" onClick={() => setRead(work)}>
      <span className="licence-name">
        {nameOf(work)} <span className="text-muted">{work.version}</span>
      </span>
      <span className="text-muted">{work.licence}</span>
    </button>
  );

  return (
    <div className="licence-page">
      <div className="licence-list">{row(licences.app)}</div>
      <p className="licence-hint">
        {t("licences.footer")}{" "}
        <span className="link-button" {...link(licences.app.url)}>
          {t("licences.source")}
        </span>
      </p>
      <h3>{t("licences.works")}</h3>
      <ul className="licence-list">
        {licences.works.map((work) => (
          <li key={`${work.name} ${work.licence}`}>{row(work)}</li>
        ))}
      </ul>
      <Modal isOpen={read !== null} close={() => setRead(null)} zIndex={1001}>
        {read && (
          <div className="licence-page">
            <h2 style={{ marginTop: 0 }}>{nameOf(read)}</h2>
            <p className="licence-hint">
              {read.version && `${read.version} · `}
              {`${read.licence} · `}
              <span className="link-button" {...link(read.url)}>
                {t("licences.page")}
              </span>
            </p>
            {read.texts.map((text) => (
              <pre className="licence-text" key={text}>
                {licences.texts[text]}
              </pre>
            ))}
          </div>
        )}
      </Modal>
    </div>
  );
}
