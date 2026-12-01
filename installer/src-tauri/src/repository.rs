//! Cartouche's repository on GitHub, as app/repository.env gives it to the
//! build (docs/decisions/203.md): the project's, where the Installer and
//! cartouche-signer, Cartouche for Mac's, which takes this file by its path
//! (builder/mac/signer/src/release.rs), read Cartouche's source and
//! download its IPA, and the one it moved from (decision 111), which GitHub
//! redirects to it. The source gives the IPA under the former's address as
//! long as copies that take it from that address alone are out there: a
//! copy built since takes it from either, and downloads it from the
//! project's own. app/scripts/repository.py reads the file as this does.

/// app/repository.env, as the build found it.
const SETTINGS: &str = include_str!("../../../app/repository.env");

/// The project's repository and the one it moved from, owner/name.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Repositories {
    pub project: String,
    pub former: String,
}

/// The repositories TEXT gives, in app/repository.env's shape; a name left
/// out is empty, under which no address is GitHub's.
pub fn repositories_in(text: &str) -> Repositories {
    let mut found = Repositories { project: String::new(), former: String::new() };
    for line in text.lines().map(str::trim).filter(|line| !line.is_empty() && !line.starts_with('#')) {
        let (name, value) = line.split_once('=').unwrap_or((line, ""));
        match name.trim() {
            "CARTOUCHE_REPOSITORY" => found.project = value.trim().to_string(),
            "CARTOUCHE_FORMER_REPOSITORY" => found.former = value.trim().to_string(),
            _ => {}
        }
    }
    found
}

/// The repositories this build was made with.
pub fn repositories() -> Repositories {
    repositories_in(SETTINGS)
}

fn releases(repository: &str) -> String {
    format!("https://github.com/{repository}/releases/download/")
}

impl Repositories {
    /// Cartouche's source, on main of the project's repository.
    pub fn source_url(&self) -> String {
        format!("https://raw.githubusercontent.com/{}/main/app/sidestore-source.json", self.project)
    }

    /// URL among the project's releases, under either repository, at the
    /// project's own address; None outside them.
    pub fn release_download(&self, url: &str) -> Option<String> {
        [&self.project, &self.former]
            .into_iter()
            .filter(|repository| !repository.is_empty())
            .find_map(|repository| url.strip_prefix(&releases(repository)).filter(|rest| !rest.is_empty()))
            .map(|rest| releases(&self.project) + rest)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_build_knows_both_repositories() {
        let found = repositories();
        assert_eq!(found.project, "cartouche-app/Cartouche");
        assert_eq!(found.former, "clabeuhtegrite/Cartouche");
        assert_eq!(
            found.source_url(),
            "https://raw.githubusercontent.com/cartouche-app/Cartouche/main/app/sidestore-source.json"
        );
    }

    #[test]
    fn takes_a_release_under_either_repository_from_the_projects() {
        let found = repositories();
        let project = "https://github.com/cartouche-app/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0.ipa";
        assert_eq!(found.release_download(project).as_deref(), Some(project));
        assert_eq!(
            found
                .release_download(
                    "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0.ipa"
                )
                .as_deref(),
            Some(project)
        );
    }

    #[test]
    fn refuses_what_is_not_among_the_releases() {
        let found = repositories();
        for url in [
            "https://example.com/clabeuhtegrite/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0.ipa",
            "http://github.com/cartouche-app/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0.ipa",
            "https://github.com/someone/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0.ipa",
            "https://github.com/cartouche-app/Cartouche-Fork/releases/download/v0.19.0/Cartouche-0.19.0.ipa",
            "https://github.com/cartouche-app/Cartouche/archive/v0.19.0.zip",
            "https://github.com/cartouche-app/Cartouche/releases/download/",
        ] {
            assert_eq!(found.release_download(url), None, "{url}");
        }
        // A file that names neither repository takes nothing.
        let none = repositories_in("# nothing\n");
        assert_eq!(none.release_download("https://github.com//releases/download/v0.19.0/Cartouche-0.19.0.ipa"), None);
    }
}
