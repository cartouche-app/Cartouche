import "./NewerInstaller.css";
import { openUrl } from "@tauri-apps/plugin-opener";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";

/// An Installer newer than this one, with its file for this computer
/// (src-tauri/src/newer.rs).
export type NewerInstaller = {
  version: string;
  url: string;
};

/// The line that says so, under the window's header, above the steps an old
/// Installer may fail at. The Installer does not update itself: its button
/// gives the file to the player's browser.
export const NewerInstallerLine = ({ version, url }: NewerInstaller) => {
  const { t } = useTranslation();

  const download = async () => {
    try {
      await openUrl(url);
    } catch (error) {
      console.error("Failed to open the newer Installer's address", error);
      toast.error(t("app.open_github_failed"));
    }
  };

  return (
    <div className="newer-installer" role="status">
      <p>{t("app.newer_installer", { version })}</p>
      <button onClick={download}>{t("app.newer_installer_download")}</button>
    </div>
  );
};
