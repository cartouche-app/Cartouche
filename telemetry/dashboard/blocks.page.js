// The page's words and building blocks: how a number, a share, a day, a
// game or a model reads, and the cards, tables and charts each section of
// the view (view.page.js) is drawn with.
(function () {
    "use strict";
    const M = window.CartoucheModel;
    const SVG = "http://www.w3.org/2000/svg";
    const IGDB = "https://images.igdb.com/igdb/image/upload/t_cover_small/";
    const root = document.documentElement;
    const isDemo = root.dataset.demo === "1" || new URLSearchParams(location.search).has("demo");
    let catalog = {};
    try {
        catalog = JSON.parse(document.getElementById("catalog").textContent || "{}") || {};
    } catch (error) {
        catalog = {};
    }

    // MARK: Words and numbers

    const n0 = new Intl.NumberFormat("fr-FR", { maximumFractionDigits: 0 });
    const n1 = new Intl.NumberFormat("fr-FR", { maximumFractionDigits: 1 });
    const n2 = new Intl.NumberFormat("fr-FR", { maximumFractionDigits: 2 });
    const short = new Intl.DateTimeFormat("fr-FR", { day: "numeric", month: "short", timeZone: "UTC" });
    const long = new Intl.DateTimeFormat("fr-FR", { day: "numeric", month: "long", year: "numeric", timeZone: "UTC" });
    const clock = new Intl.DateTimeFormat("fr-FR", { hour: "2-digit", minute: "2-digit" });
    let languageNames = null;
    try {
        languageNames = new Intl.DisplayNames(["fr"], { type: "language" });
    } catch (error) {
        languageNames = null;
    }
    const DASH = "—";
    const capital = (text) => String(text).charAt(0).toUpperCase() + String(text).slice(1);
    const has = (value) => value !== null && value !== undefined && !(typeof value === "number" && !Number.isFinite(value));
    const count = (value) => (has(value) ? n0.format(value) : DASH);
    const one = (value) => (has(value) ? n1.format(value) : DASH);
    const two = (value) => (has(value) ? n2.format(value) : DASH);
    const percent = (value, digits = 0) => (has(value) ? new Intl.NumberFormat("fr-FR", { style: "percent", maximumFractionDigits: digits }).format(value) : DASH);
    const shareText = (found, digits = 0) => M.shareWords(found, digits) ?? DASH;
    const ms = (value) => (has(value) ? (value >= 100 ? n0 : value >= 10 ? n1 : n2).format(value) + " ms" : DASH);
    function duration(minutes) {
        if (!has(minutes)) return DASH;
        if (minutes < 90) return n0.format(minutes) + " min";
        const hours = minutes / 60;
        return (hours < 100 ? n1 : n0).format(hours) + " h";
    }
    function mib(value) {
        if (!has(value)) return DASH;
        return value >= 1024 ? n1.format(value / 1024) + " Gio" : n0.format(value) + " Mio";
    }
    function bytesText(value) {
        if (!has(value)) return DASH;
        if (value < 1024 * 1024) return n0.format(value / 1024) + " Kio";
        return n1.format(value / 1024 / 1024) + " Mio";
    }
    const dayText = (day) => (day ? short.format(new Date(day + "T00:00:00Z")) : DASH);
    const plural = (value, singular, several) => count(value) + " " + (value === 1 ? singular : several);

    const ENDS = { ok: "Sans incident", unknown: "Fin inconnue", boot: "N'a pas démarré", memory: "Mémoire (probable)", crash: "Plantage" };
    const END_TONES = { ok: "var(--good)", unknown: "var(--other)", boot: "var(--warning)", memory: "var(--serious)", crash: "var(--critical)" };
    const THERMAL = { nominal: "Normale", fair: "Tiède", serious: "Chaude", critical: "Critique" };
    const THERMAL_TONES = { nominal: "var(--good)", fair: "var(--warning)", serious: "var(--serious)", critical: "var(--critical)" };
    // The model's tones; lasting, a signature of more than a week, of the player's own certificate or a paid account.
    const TONES = { good: "var(--good)", warning: "var(--warning)", serious: "var(--serious)", critical: "var(--critical)", lasting: "var(--s1)" };
    const DARK_INK = new Set(["var(--warning)"]);
    const STORAGE = { smb: "Partage SMB", sftp: "SFTP", ftp: "FTP", s3: "S3", webdav: "WebDAV", drive: "Google Drive", folder: "Dossier (Fichiers)", mac: "Mac (Cartouche Builder)", bridge: "Cartouche Builder", none: "Aucun" };
    // A game's status (the model's verdict), by the game sheets' rules.
    const STATUS = { playable: "Jouable", issues: "Avec soucis", boots: "Instable", none: "Ne tourne pas" };
    const STATUS_TONES = { playable: "var(--good)", issues: "var(--warning)", boots: "var(--serious)", none: "var(--critical)" };
    const STATUS_NOTES = {
        playable: "Tient sa cadence, et moins d'une partie sur dix finit mal.",
        issues: "Une partie sur dix ou plus finit mal, ou la cadence passe sous 90 % de celle visée (sous 75 % pour les 5 % les plus lents).",
        boots: "La moitié des parties ou plus finissent mal.",
        none: "Aucune partie n'a affiché d'image.",
    };
    const JOURNEY = {
        opened: ["Ont ouvert Cartouche", "chaque copie de la période"],
        signedIn: ["Connectées à Apple", "ou installées avec leur propre certificat"],
        setUp: ["Configuration terminée", "certificat, jumelage et compte en place"],
        installed: ["Ont installé un jeu", null],
        played: ["Ont joué", "une partie qui a affiché une image"],
        returned: ["Revenues jouer un autre jour", null],
    };
    // How a new copy was signed (app.opened's signing), the steps it got to,
    // where its first game came from, the steps the app measures on the way
    // to a first game with their buttons, and the links of Check my
    // installation, in the app's French words (the model's arrivals and
    // installChecks, arrivals.page.js).
    const ARRIVAL_MODES = { all: "Toutes", account: "Identifiant Apple", sidestore: "SideStore du joueur", imported: "Certificat (Installeur)", iphone: "Certificat (sur l'iPhone)", unsaid: "Non dit" };
    const ARRIVAL_STEPS = { certificate: "Certificat qui marche", tunnel: "Tunnel du VPN", installed: "Jeu installé", played: "Ont joué", returned: "Un autre jour" };
    const ARRIVAL_PATHS = { cloud: "Cartouche Cloud", mac: "Leur Mac (Cartouche Builder)", ipa: "Une IPA déjà prête", unsaid: "Non dit" };
    const MEASURED_STEPS = {
        wireGuard: "Étape de WireGuard", tunnelBanner: "Bandeau du tunnel sur l'accueil", macStep: "Étape du Mac du guide",
        gamesFolder: "Étape du dossier des jeux du guide", cloudPage: "Page de Cartouche Cloud", cloudGame: "Un jeu sur Cartouche Cloud",
        signedElsewhere: "Copie signée par une app", sideStorePairing: "SideStore du joueur sans jumelage",
        sideStoreReinstall: "SideStore du joueur sans LiveProcess", howToGetGame: "Accueil sans jeu",
        fileChosen: "Fichier choisi qui n'est pas une IPA",
    };
    const OFFERS = {
        wireGuardGet: "Obtenir WireGuard", wireGuardAdd: "Ajouter le tunnel de Cartouche", tunnelBanner: "Le bandeau « Configurez WireGuard »",
        buildSend: "Envoyer les étapes à mon Mac", buildCloud: "Sans Mac : Cartouche Cloud", buildHaveIPA: "J'ai déjà mes propres IPA", buildSkip: "Non merci",
        folderChoose: "Choisir le dossier des jeux", cloudSignUp: "Créer un compte sur le site", cloudGetCode: "Obtenir un code sur le site", cloudLink: "Lier",
        installerFirst: "Obtenir l'Installeur Cartouche, en premier", importCertificate: "Importer un certificat de signature",
        ownCertificateIPA: "Télécharger Cartouche (IPA pour son certificat)", signWithProfile: "Télécharger Cartouche, à signer avec son profil",
        noP12: "Je n'ai pas de fichier .p12", getInstaller: "Obtenir l'Installeur Cartouche",
        sideStorePairing: "Demander à SideStore", sideStoreReinstall: "Réinstaller depuis SideStore", howToGetGame: "Comment avoir un jeu",
    };
    // What a step asked, once done; the copies a step counts on when they
    // are not those it came on screen to.
    const MEASURED_TAKEN = { wireGuard: "Tunnel ouvert", tunnelBanner: "Tunnel qui a marché", gamesFolder: "Dossier choisi", cloudPage: "iPhone lié", cloudGame: "Un jeu envoyé", fileChosen: "Un jeu installé ensuite" };
    const MEASURED_BASE = { cloudGame: "liées" };
    // What a file chosen for a game was, no IPA (decision 260).
    const CHOSEN_FILES = { gameCopy: "copie du jeu", packedIPA: "archive d'une IPA", notAnIPA: "autre fichier" };
    // The ways an offer was taken, or where its share sheet sent what it
    // shares; a games folder's, the kind of its storage (STORAGE). A game
    // sent to Cartouche Cloud goes without saying: it is what was done.
    const TAKEN_KINDS = {
        cloudSignUp: { code: "par un code", link: "par le lien" },
        buildCloud: { sent: null, built: "construit", failed: "échoué" },
        wireGuardAdd: { app: "dans une app", files: "dans Fichiers", other: "ailleurs" },
        buildSend: { airDrop: "par AirDrop", message: "par Messages ou Mail", copy: "copié", other: "ailleurs" },
    };
    // Check my installation's links, the reasons to set one right, and the
    // buttons under them.
    const CHECK_LINKS = {
        signature: "Signature", appGroup: "Groupe d'apps", liveProcess: "LiveProcess", pairing: "Fichier de jumelage", appleID: "Identifiant Apple",
        tunnel: "Tunnel", memory: "Mémoire augmentée", gamesFolders: "Dossiers des jeux", freeSpace: "Espace libre", updates: "Mises à jour",
        nightly: "Renouveler chaque nuit",
    };
    const CHECK_REASONS = {
        noCertificate: "Pas encore de certificat", certificateRefused: "Certificat refusé par iOS", revoked: "Certificat révoqué", expired: "Signature expirée",
        expiresSoon: "Signature qui expire bientôt", appGroupLeftOut: "Permis par le profil, laissé de côté par la signature",
        appGroupAnother: "Celui d'un autre SideStore", appGroupMissing: "Aucun groupe de SideStore", liveProcessMissing: "Manquant",
        pairingMissing: "Manquant", notSignedIn: "Aucun identifiant connecté", signInUnfinished: "Connexion arrêtée avant le certificat",
        deviceLeft: "iPhone à inscrire", sessionExpired: "Session expirée", tunnelNeverWorked: "Le tunnel de WireGuard n'a jamais marché",
        memoryReinstall: "À obtenir en réinstallant Cartouche", memoryMissing: "Refusée par iOS", memoryLeftOut: "Permise par le profil, laissée de côté par la signature",
        memoryNotInProfile: "Absente du profil", foldersOffline: "Ne répondent pas d'ici", foldersUnread: "Pas lus par Cartouche", roomShort: "Moins de 2 Go libres",
        updateAvailable: "Une version plus récente est sortie", sourceUnread: "Source des mises à jour illisible", nightlyTrouble: "N'a pas tourné comme il faut",
    };
    const CHECK_FIXES = {
        setup: "Ouvrir la mise en route", renew: "Renouveler maintenant", getInstaller: "Obtenir l'Installeur Cartouche", tunnel: "Configurez WireGuard",
        memoryReinstall: "Réinstaller pour la mémoire augmentée", storage: "Ouvrir Stockage", update: "Mettre à jour", checkAgain: "Vérifier à nouveau",
        nightly: "Ouvrir Renouveler chaque nuit",
    };
    // Model identifiers by name, for those the catalog does not name.
    const MODEL_NAMES = {
        "iPhone13,1": "iPhone 12 mini", "iPhone13,2": "iPhone 12", "iPhone13,3": "iPhone 12 Pro", "iPhone13,4": "iPhone 12 Pro Max",
        "iPhone14,2": "iPhone 13 Pro", "iPhone14,3": "iPhone 13 Pro Max", "iPhone14,4": "iPhone 13 mini", "iPhone14,5": "iPhone 13", "iPhone14,6": "iPhone SE (3e gén.)",
        "iPhone14,7": "iPhone 14", "iPhone14,8": "iPhone 14 Plus", "iPhone15,2": "iPhone 14 Pro", "iPhone15,3": "iPhone 14 Pro Max",
        "iPhone15,4": "iPhone 15", "iPhone15,5": "iPhone 15 Plus", "iPhone16,1": "iPhone 15 Pro", "iPhone16,2": "iPhone 15 Pro Max",
        "iPhone17,1": "iPhone 16 Pro", "iPhone17,2": "iPhone 16 Pro Max", "iPhone17,3": "iPhone 16", "iPhone17,4": "iPhone 16 Plus", "iPhone17,5": "iPhone 16e",
        "iPhone18,1": "iPhone 17 Pro", "iPhone18,2": "iPhone 17 Pro Max", "iPhone18,3": "iPhone 17", "iPhone18,4": "iPhone Air",
        "iPhone19,4": "iPhone Duo",
        "iPad13,16": "iPad Air (5e gén.)", "iPad13,17": "iPad Air (5e gén.)", "iPad13,18": "iPad (10e gén.)", "iPad13,19": "iPad (10e gén.)",
        "iPad14,1": "iPad mini (6e gén.)", "iPad14,2": "iPad mini (6e gén.)", "iPad14,3": "iPad Pro 11 po (4e gén.)", "iPad14,4": "iPad Pro 11 po (4e gén.)",
        "iPad14,5": "iPad Pro 12,9 po (6e gén.)", "iPad14,6": "iPad Pro 12,9 po (6e gén.)", "iPad14,8": "iPad Air 11 po (M2)", "iPad14,9": "iPad Air 11 po (M2)",
        "iPad14,10": "iPad Air 13 po (M2)", "iPad14,11": "iPad Air 13 po (M2)", "iPad15,3": "iPad Air 11 po (M3)", "iPad15,4": "iPad Air 11 po (M3)",
        "iPad15,5": "iPad Air 13 po (M3)", "iPad15,6": "iPad Air 13 po (M3)", "iPad15,7": "iPad (A16)", "iPad15,8": "iPad (A16)", "iPad16,1": "iPad mini (A17 Pro)", "iPad16,2": "iPad mini (A17 Pro)",
        "iPad16,3": "iPad Pro 11 po (M4)", "iPad16,4": "iPad Pro 11 po (M4)", "iPad16,5": "iPad Pro 13 po (M4)", "iPad16,6": "iPad Pro 13 po (M4)",
    };
    const ORIGINS = {
        install: "Installer un jeu", export: "Envoyer un jeu", start: "Lancer un jeu", uninstall: "Supprimer un jeu",
        update: "Mettre à jour Cartouche", renewal: "Renouveler la signature", pairing: "Fichier de jumelage",
        signIn: "Connexion Apple", storage: "Stockage", saves: "Sauvegardes", mods: "Mods", cheats: "Triches",
        cloud: "Sauvegardes sur le stockage", reset: "Réinitialiser Cartouche",
    };
    const CAUSES = { shaders: "Shaders", textures: "Textures", other: "Autre" };
    // The causes an error of the app gives (CartoucheFailure.Cause).
    const FAILURE_CAUSES = {
        appleCredentials: "Identifiant ou mot de passe Apple", appSpecificPassword: "Mot de passe pour app demandé", verificationCode: "Code de vérification refusé",
        verificationTimeout: "Code non saisi à temps", tooManyAttempts: "Trop de tentatives", accountRepair: "Compte Apple à réparer", noTeam: "Aucune équipe",
        appleRefused: "Refus d'Apple", appleServer: "Réponse d'Apple", anisette: "Serveur anisette", provisioningRefused: "Nouvelle machine refusée par Apple",
        certificateRefused: "Certificat d'un autre appareil", tooManyCertificates: "Trop de certificats", certificate: "Certificat", appID: "Identifiant d'app",
        appGroup: "Groupe d'apps", profile: "Profil", deviceRegistration: "Enregistrement de l'iPhone", notSignedIn: "Pas connecté à Apple", appBundle: "Paquet de l'app", vpn: "VPN (LocalDevVPN)",
        pairing: "Fichier de jumelage", device: "Connexion à l'iPhone", sideStoreQuit: "SideStore s'est arrêté", sideStoreBusy: "SideStore déjà occupé",
        sideStoreSlowStart: "SideStore trop lent à démarrer", liveProcessMissing: "LiveProcess absent", liveProcessFailed: "LiveProcess n'a pas démarré",
        intentMissing: "Action de SideStore introuvable", noOutcome: "SideStore n'a rien laissé", bridgeMissing: "Pont vers SideStore absent", keychain: "Trousseau",
        credentialsMissing: "Identifiants absents", database: "Base de SideStore", noUpdate: "Pas de mise à jour", signature: "Signature de la version", noApps: "Aucune app à renouveler",
        timedOut: "Délai dépassé", offline: "Hors ligne", network: "Réseau", serverStatus: "Statut HTTP d'un serveur", storageOffline: "Stockage hors ligne",
        storageCredentials: "Identifiants du stockage", storagePermission: "Droits sur le stockage", storageNotFound: "Introuvable sur le stockage",
        storageFull: "Stockage plein", storageReadOnly: "Stockage en lecture seule", storageAddress: "Adresse du stockage", storageHostKey: "Clé du serveur SFTP",
        storageAnswer: "Réponse du stockage", storageServer: "Serveur de stockage", storageSetup: "Réglages du stockage", noSpace: "Plus de place sur l'iPhone",
        fileMissing: "Fichier introuvable", fileUnreadable: "Fichier illisible", notAnApp: "Pas une app", notAnIPA: "Fichier choisi qui n'est pas une IPA", notSigned: "Signature impossible",
        interrupted: "Cartouche fermé avant la fin", gameEndedOnError: "Jeu arrêté sur une erreur",
        notPrimary: "Pas le Cartouche principal", gameRunning: "Un jeu tourne", cancelled: "Annulé", other: "Autre", unknown: "Non dite (avant la 0.11.1)",
    };
    // The steps of the Apple sign-in (patch 0014 of SideStore), and Cartouche's own before it.
    const SIGN_IN_STAGES = {
        start: "Avant SideStore", database: "Base de SideStore", credentials: "Identifiants", account: "Compte Apple", verification: "Code de vérification",
        team: "Équipe", certificate: "Certificat", device: "Enregistrement de l'iPhone", finish: "Fin", unknown: "Non dite",
        // Cartouche's check of the iPhone before anything goes to Apple, and SideStore quitting before it launched.
        deviceCheck: "Vérification de l'iPhone", launch: "Lancement de SideStore",
    };
    const CAUSE_TONES = { shaders: "var(--s1)", textures: "var(--s2)", other: "var(--s3)" };
    const SIGNALS = { 4: "SIGILL", 5: "SIGTRAP", 6: "SIGABRT", 8: "SIGFPE", 9: "SIGKILL", 10: "SIGBUS", 11: "SIGSEGV", 13: "SIGPIPE", 15: "SIGTERM" };
    const SWITCHES = { bridge: "Pont vers Cartouche", remote: "Accès à distance", menuBar: "Barre des menus", atLogin: "Ouvert à la connexion", automaticUpdates: "Mises à jour auto", schedule: "Constructions planifiées" };
    // The Builder's own names of its steps (MacSetup.swift) and of why it builds a game again (planner.py).
    const SETUP = { mac: "Ce Mac", xcode: "Xcode", xcodeReady: "Premier lancement de Xcode", iosPlatform: "Plateforme iOS de Xcode", metal: "Metal toolchain", homebrew: "Homebrew", tools: "Outils de nxnative", nxnative: "nxnative" };
    const REBUILD = {
        new: "Jamais construit", forced: "Demandé sur le Mac", missing: "IPA absente du dossier", source: "Fichiers du jeu changés", toolchain: "Xcode changé",
        unknown_base: "Commit d'avant inconnu", profile: "Profil du jeu changé", named: "Commit qui nomme le jeu", shared: "Code commun changé",
    };
    const UPSCALERS = { metalfx: "MetalFX", bilinear: "Bilinéaire" };
    // Why a game ended, when its log says (end.cause).
    const END_CAUSES = { gpuLost: "Perte du GPU" };
    // What an abort of each cause means, said where the abort is.
    const ABORT_WHY = { gpuLost: "le système a retiré le GPU au jeu après des erreurs du GPU, et nxnative l'a arrêté" };
    const EVENTS = {
        "app.opened": "Ouverture de l'app", "app.unfinished": "Lancement inachevé", "app.updated": "Mise à jour de Cartouche", "app.reset": "Cartouche réinitialisé",
        "update.secondAddress": "Mises à jour lues à la deuxième adresse",
        "signature.renewed": "Signature renouvelée", "renewal.done": "Renouvellement réussi", "game.installed": "Jeu installé ou mis à jour",
        "game.infoChanged": "Infos d'un jeu modifiées", "game.shortcut": "Raccourci vers un jeu", "account.signedIn": "Connexion Apple réussie",
        "signing.imported": "Certificat importé", "import.picker": "Sélecteur de fichiers d'un import", error: "Erreur",
        "saves.synced": "Sauvegardes synchronisées", "game.controllerPause": "Pause pour la manette déconnectée",
        "game.homeInPlace": "Bouton Home d'un jeu à la place de Cartouche", "game.roomShort": "Jeu lancé à court de place",
        "game.roomTight": "Jeu lancé avec tout juste assez de place",
        "offer.shown": "Proposition affichée", "offer.tapped": "Bouton d'une proposition touché", "offer.taken": "Proposition suivie",
        "alerts.asked": "Autorisation des alertes demandée", "home.filtered": "Filtre de l'accueil changé",
        "check.done": "Installation vérifiée", "check.fix": "Bouton de Vérifier mon installation touché",
    };
    // What renewed Cartouche's signature (signature.renewed's via).
    const RENEWAL_VIA = {
        update: "Une mise à jour de Cartouche", cartouche: "Cartouche lui-même", outside: "Une autre app ou un raccourci, Cartouche fermé",
        reinstall: "Cartouche réinstallé", mac: "Cartouche pour Mac", unsaid: "Non dit (avant le 13 nov. 2026)",
    };
    const RENEWAL_VIA_TONES = { update: "var(--s1)", cartouche: "var(--good)", outside: "var(--s3)", reinstall: "var(--warning)", mac: "var(--s2)", unsaid: "var(--other)" };
    // Why Cartouche for Mac could not renew Cartouche on an iPhone, or sign
    // in to Apple (cartouche-signer's kinds of error, builder/mac/signer).
    const MAC_RENEWAL_KINDS = {
        "no-session": "Pas connecté à Apple", "session-ended": "Session fermée par Apple", "wrong-password": "Mauvais mot de passe",
        "wrong-code": "Mauvais code", cancelled: "Annulé par le joueur", "account-refused": "Compte refusé par Apple",
        "machine-refused": "Machines anisette refusées par Apple", "too-many-requests": "Trop de demandes à Apple",
        anisette: "Anisette", apple: "Apple en erreur", network: "Réseau", "no-iphone": "iPhone absent", "iphone-refused": "iPhone verrouillé ou sans confiance",
        "no-cartouche": "Cartouche absent de l'iPhone", "other-team": "Installé par un autre compte", "team-unknown": "Installé par un compte inconnu",
        "certificate-gone": "Certificat disparu du compte", "no-app-ids": "Plus d'identifiant d'app libre", "no-certificate-left": "Plus de certificat libre",
        "max-devices": "Trop d'iPhone inscrits au compte", download: "Téléchargement depuis GitHub",
        "profile-refused": "Profil refusé par l'iPhone", iphone: "iPhone en erreur", usage: "Appel de l'app",
        internal: "Erreur de l'outil", "signed-in": "Connecté",
    };
    // The steps of SideStore's renewal (its operations), in words.
    const RENEWAL_STAGES = {
        VerifyCertificate: "Vérification du certificat", BackgroundRefreshApps: "Renouvellement en arrière-plan", RefreshApp: "Renouvellement de l'app",
        ScheduleExpirationWarningNotification: "Rappel d'expiration", PreflightChecks: "Vérifications d'avant", FetchProvisioningProfiles: "Profils de l'app",
        ResignApp: "Nouvelle signature", InstallApp: "Installation", SendApp: "Envoi à l'iPhone",
    };
    // How an import of the player's own certificate ended (signing.imported).
    const IMPORT_OUTCOMES = {
        imported: "importés", reinstall: "réinstallation demandée", refused: "refusés à la signature", keychain: "trousseau en échec", busy: "déjà en cours",
        profileFile: "profil à la place", zipFile: "ZIP à la place", notCertificate: "pas un certificat", passwordNeeded: "mot de passe manquant",
        wrongPassword: "mauvais mot de passe", noPrivateKey: "sans clé privée", unreadableKey: "illisibles", signerRefused: "refusés par le signataire",
        noOwnProfile: "sans profil", ownProfileUnreadable: "profil illisible", expired: "profil expiré", invalidProfile: "profil illisible",
        mismatch: "profil d'une autre équipe", invalidKey: "qui ne s'ouvrent pas (avant la 0.15.0)", other: "autre", unknown: "non dit",
    };
    // Where a game installed came from (game.installed's from), and how the
    // Mac was reached (link).
    const SOURCES = { ...STORAGE, file: "Fichier sur l'iPhone", cloud: "Cartouche Cloud", mac: "Mac (Cartouche Builder)", storage: "Stockage (avant la 0.15.0)" };
    const LINKS = { cable: "Par le câble", network: "Par le réseau", tailnet: "Par Tailscale" };
    // What a sync of a game's saves did, on an iPhone (saves.synced) or a
    // Mac (builder.saves), and when.
    const SAVE_STEPS = {
        send: "Envoyées", fetch: "Venues d'un autre appareil", keep: "Gardées en copie sous de plus récentes", keepAndFetch: "Venues, les siennes gardées en copie",
        heldBack: "Attendent la mise à jour du jeu", putBack: "Copie remise", same: "Déjà à jour", offline: "Stockage hors ligne", failed: "Échec", unknown: "Non dit",
    };
    const SAVE_TONES = { send: "var(--s1)", fetch: "var(--s3)", keep: "var(--warning)", keepAndFetch: "var(--warning)", heldBack: "var(--other)", putBack: "var(--s2)", same: "var(--good)", offline: "var(--other)", failed: "var(--critical)" };
    const SAVE_MOMENTS = { before: "Avant la partie", during: "Pendant la partie", after: "Après la partie", round: "Hors partie (Mac)", player: "Demandé par le joueur", unknown: "Non dit" };
    // Why Cartouche Builder did not build a game (builder/cartouche_builder/causes.py).
    const BUILD_CAUSES = {
        no_space: "un disque plein", metal: "le compilateur Metal de ce Mac", damaged: "des fichiers du jeu abîmés", app_build: "l'app iOS ne se construit pas",
        tables: "tables de shaders différentes de son profil", crashed: "une exception de nxnative", signal: "nxnative arrêté par un signal", refused: "options refusées par nxnative",
        no_start: "nxnative n'a pas démarré", no_ipa: "pas d'IPA à la fin", nxnative: "une erreur de nxnative", zip: "un ZIP illisible ou d'un autre jeu",
        no_room: "moins de place que les réglages n'en gardent", keys: "pas de prod.keys", stopped: "arrêtée", disk: "un disque qui ne lit ou n'écrit plus",
        builder: "une erreur du Builder", old_keys: "un prod.keys plus ancien que le jeu", wrong_keys: "un prod.keys qui n'ouvre pas le jeu",
        no_ticket: "un paquet sans son ticket", no_base: "une mise à jour ou un DLC sans le jeu de base", needs_update: "un jeu sans la mise à jour que nxnative demande",
        bits: "un jeu en 32 bits", several_games: "plusieurs jeux dans un même dossier", no_game: "aucun jeu dans les fichiers",
    };
    // Where a Mac of Cartouche Cloud stopped (the platform's causes).
    const CLOUD_STEPS = {
        unpack: "Lecture du jeu envoyé", plan: "Préparation", build: "Construction", ipa: "IPA introuvable", disk: "Place du Mac", tools: "Outils du Mac",
        fetch: "Téléchargement du jeu", send: "Envoi de l'IPA", mac: "Mac perdu", late: "Trop longue", stopped: "Arrêtée depuis la console", "?": "Non dit",
    };
    // What the page that sends a game to Cartouche Cloud refused (its codes).
    const CLOUD_REFUSALS = {
        away: "Cartouche Cloud injoignable", blocked: "Stockage bloqué (pare-feu, VPN, bloqueur)", browser: "Navigateur trop ancien pour ce ZIP",
        catalogue: "Liste des jeux de nxnative muette", changed: "Fichiers changés pendant l'envoi", choice: "Plus d'une façon de donner le jeu",
        credits: "Crédits insuffisants", damaged: "Jeu abîmé", duplicate: "Même fichier deux fois dans le ZIP", encrypted: "ZIP protégé par un mot de passe",
        failed: "Problème du service", folder: "Un dossier au lieu de ses fichiers", full: "Déjà trois jeux gardés", gone: "Envoi effacé ou expiré",
        heavy: "Plus de 35 Go", keys: "prod.keys illisible", link: "Lien à la place d'un fichier", many: "Trop de fichiers", method: "Compression du ZIP non lue",
        missing: "Une partie du jeu manque", mixed: "Plusieurs jeux dans les fichiers", name: "Nom de fichier impossible", nobase: "Mise à jour sans le jeu de base",
        nodump: "ZIP sans dump (main.npdm)", nogame: "Aucun jeu dans les fichiers", oldkeys: "prod.keys trop ancien pour ce jeu", package: "Paquet donné comme un ZIP",
        path: "Chemin qui sort du ZIP", personal: "Ticket lié au compte de la console", profile: "Jeu sans profil nxnative", sent: "Jeu déjà arrivé",
        several: "Plusieurs jeux dans un fichier", signin: "Plus connecté", split: "ZIP en plusieurs volumes", storage: "Stockage du service muet",
        ticket: "Ticket manquant", today: "Cinq envois en 24 heures", unknown: "Fichier d'un format non lu", unopened: "Paquet fermé à ce prod.keys",
        unreadable: "Fichier que le navigateur ne lit plus", unsupported: "Empaquetage pas encore lu", zip: "ZIP illisible",
    };
    // What the player chose, as the page that sends a game says it.
    const CLOUD_CHOSEN = { zip: "un ZIP", packages: "des paquets", nup: "un NUP", keys: "un prod.keys seul", none: "rien de lisible" };
    // What the newest version of Cartouche does with an error (the model's state).
    const ERROR_STATES = {
        new: ["nouvelle en ", "var(--critical)"],
        still: ["encore en ", "var(--warning)"],
        gone: ["plus vue en ", "var(--good)"],
    };

    const gameName = (id, name) => name || id || "?";
    function language(code) {
        if (!code) return DASH;
        try {
            const found = languageNames && languageNames.of(code);
            return found ? found.charAt(0).toUpperCase() + found.slice(1) : code;
        } catch (error) {
            return code;
        }
    }
    // A model by its name when the page knows it, with its identifier, and its
    // chip and memory when the catalog has them.
    function deviceLabel(identifier) {
        const known = catalog.devices && catalog.devices[identifier];
        const name = MODEL_NAMES[identifier];
        const parts = [name ? identifier : null, known ? known[0] : null, known && has(known[1]) ? known[1] + " Go" : null].filter(Boolean);
        return { name: name || identifier || "?", sub: parts.join(" · ") };
    }

    // MARK: Building blocks

    function h(tag, props, ...children) {
        const node = document.createElement(tag);
        for (const [key, value] of Object.entries(props || {})) {
            if (value === null || value === undefined || value === false) continue;
            if (key === "class") node.className = value;
            else if (key === "text") node.textContent = value;
            else if (key.startsWith("--")) node.style.setProperty(key, value);
            else if (key.startsWith("on")) node.addEventListener(key.slice(2), value);
            else node.setAttribute(key, value === true ? "" : value);
        }
        append(node, children);
        return node;
    }
    function s(tag, attrs, ...children) {
        const node = document.createElementNS(SVG, tag);
        for (const [key, value] of Object.entries(attrs || {})) {
            if (value === null || value === undefined) continue;
            if (key === "text") node.textContent = value;
            else if (key.startsWith("on")) node.addEventListener(key.slice(2), value);
            else node.setAttribute(key, value);
        }
        append(node, children);
        return node;
    }
    function append(node, children) {
        for (const child of children.flat(Infinity)) {
            if (child === null || child === undefined || child === false) continue;
            node.append(child instanceof Node ? child : document.createTextNode(String(child)));
        }
    }

    // One tooltip for the page: values lead, labels follow.
    const tip = document.getElementById("tip");
    function showTip(target, value, lines, event) {
        tip.replaceChildren(h("strong", { text: value }), ...lines.map((line) => (typeof line === "string" ? h("span", { text: line }) : h("span", {}, h("i", { "--fill": line.tone }), line.text))));
        tip.classList.add("on");
        const box = target.getBoundingClientRect();
        const x = event && event.clientX ? event.clientX : box.left + box.width / 2;
        const y = event && event.clientY ? event.clientY : box.top;
        const width = tip.offsetWidth;
        const height = tip.offsetHeight;
        tip.style.left = Math.max(8, Math.min(window.innerWidth - width - 8, x - width / 2)) + "px";
        tip.style.top = (y - height - 12 < 8 ? y + 18 : y - height - 12) + "px";
    }
    function hideTip() {
        tip.classList.remove("on");
    }
    function tipOn(node, value, lines) {
        node.setAttribute("tabindex", "0");
        node.setAttribute("aria-label", [value, ...lines.map((line) => (typeof line === "string" ? line : line.text))].join(", "));
        node.addEventListener("pointermove", (event) => showTip(node, value, lines, event));
        node.addEventListener("pointerleave", hideTip);
        node.addEventListener("focus", () => showTip(node, value, lines));
        node.addEventListener("blur", hideTip);
        return node;
    }

    function card(title, sub, ...content) {
        return h("article", { class: "card" }, h("h3", { text: title }), sub ? h("p", { class: "sub", text: sub }) : null, ...content);
    }
    function empty(textValue) {
        return h("p", { class: "empty", text: textValue || "Rien sur cette période." });
    }
    function facts(items) {
        return h("dl", { class: "facts" }, items.filter(Boolean).map(([label, value, unit]) => h("div", {}, h("dt", { text: label }), h("dd", {}, value, unit ? h("small", { text: unit }) : null))));
    }
    function section(id, title, sub, ...content) {
        return h("section", { class: "block", id }, h("header", {}, h("h2", { text: title }), sub ? h("p", { text: sub }) : null), ...content);
    }

    // Ranked bars: one hue, the most first, the figure printed.
    function bars(items, options = {}) {
        const rows = items.filter((item) => has(item.value) && item.value > 0);
        if (!rows.length) return empty(options.empty);
        const max = options.max || Math.max(...rows.map((item) => item.value));
        return h("ol", { class: "bars" }, rows.map((item) => {
            const width = Math.max(0, Math.min(1, item.value / max));
            const row = h("li", {},
                h("span", { class: "name", title: item.label }, item.label, item.sub ? h("small", { text: item.sub }) : null),
                h("span", { class: "track" + (options.meter ? " meter" : "") },
                    h("span", { class: "fill", "--w": (width * 100).toFixed(2) + "%", "--fill": item.tone || "var(--s1)" }),
                    has(item.mark) ? h("span", { class: "mark", "--at": (Math.min(1, item.mark / max) * 100).toFixed(2) + "%" }) : null),
                h("span", { class: "figure" }, item.figure ?? count(item.value), item.note ? h("small", { text: item.note }) : null));
            return tipOn(row, item.figure ?? count(item.value), [item.label, ...(item.tip || [])]);
        }));
    }

    // One whole, split into parts: tall with its shares, or thin.
    function segmented(parts, options = {}) {
        const shown = parts.filter((part) => has(part.value) && part.value > 0);
        const total = shown.reduce((all, part) => all + part.value, 0);
        if (!total) return options.thin ? h("span", { class: "pill", text: DASH }) : empty(options.empty);
        const bar = h("div", { class: "seg" + (options.thin ? " thin" : ""), role: "img", "aria-label": shown.map((part) => part.label + " " + percent(part.value / total)).join(", ") },
            shown.map((part) => {
                const fraction = part.value / total;
                const block = h("span", { "--part": String(part.value), "--fill": part.tone, class: DARK_INK.has(part.tone) ? "dark-ink" : null },
                    !options.thin && fraction >= 0.09 ? percent(fraction) : null);
                return tipOn(block, part.figure ?? percent(fraction), [{ tone: part.tone, text: part.label + (part.figure ? " · " + percent(fraction) : "") }]);
            }));
        if (options.thin) return bar;
        const legend = h("ul", { class: "legend" }, shown.map((part) => h("li", {}, h("i", { "--fill": part.tone }), part.label, " ", h("b", { text: part.figure ?? percent(part.value / total) }))));
        return h("div", {}, bar, legend);
    }

    // Columns over the days, or over bins: hairline grid, 4px rounded tops,
    // a crosshair that snaps to the nearest column, and its table.
    function columns(points, options = {}) {
        const holder = h("div", { class: "chart" });
        const height = options.height || 190;
        const axis = 26;
        const draw = () => {
            const width = Math.max(260, holder.clientWidth || 600);
            const left = 40;
            const right = 6;
            const plot = width - left - right;
            const max = Math.max(1, ...points.map((point) => point.value || 0));
            const ticks = niceTicks(max, !options.decimal);
            const top = ticks[ticks.length - 1];
            const slot = plot / Math.max(points.length, 1);
            const barWidth = Math.max(2, Math.min(24, slot - 2));
            const y = (value) => height - (value / top) * (height - 8);
            const svg = s("svg", { viewBox: `0 0 ${width} ${height + axis}`, height: height + axis, role: "img", "aria-label": options.label || "", tabindex: "0" });
            for (const tick of ticks) {
                svg.append(s("line", { x1: left, x2: width - right, y1: y(tick), y2: y(tick), stroke: tick === 0 ? "var(--axis)" : "var(--grid)", "stroke-width": 1, "shape-rendering": "crispEdges" }));
                svg.append(s("text", { x: left - 8, y: y(tick) + 4, "text-anchor": "end", "font-size": 11, fill: "var(--ink-3)", "font-variant-numeric": "tabular-nums", text: options.tick ? options.tick(tick) : compactNumber(tick) }));
            }
            const marks = points.map((point, index) => {
                const value = point.value || 0;
                const x = left + index * slot + (slot - barWidth) / 2;
                const barHeight = height - y(value);
                const tone = point.tone || options.tone || "var(--s1)";
                const path = value > 0 ? s("path", { d: roundedTop(x, y(value), barWidth, barHeight, Math.min(4, barWidth / 2, barHeight)), fill: tone }) : null;
                if (path) svg.append(path);
                return { x: x + barWidth / 2, path, point };
            });
            const every = Math.max(1, Math.ceil(points.length / Math.max(2, Math.floor(plot / 64))));
            points.forEach((point, index) => {
                if (options.allLabels || index % every === 0 || index === points.length - 1) {
                    if (!options.allLabels && index !== points.length - 1 && points.length - 1 - index < every * 0.6) return;
                    svg.append(s("text", { x: marks[index].x, y: height + 17, "text-anchor": "middle", "font-size": 11, fill: "var(--ink-3)", text: point.label }));
                }
            });
            const cross = s("line", { y1: 0, y2: height, stroke: "var(--ink-3)", "stroke-width": 1, opacity: 0, "pointer-events": "none" });
            svg.append(cross);
            let focused = -1;
            const show = (index, event) => {
                focused = index;
                const mark = marks[index];
                cross.setAttribute("x1", mark.x);
                cross.setAttribute("x2", mark.x);
                cross.setAttribute("opacity", options.bins ? 0 : 0.6);
                marks.forEach((other) => other.path && other.path.setAttribute("opacity", other === mark ? 1 : 0.55));
                const point = mark.point;
                const box = svg.getBoundingClientRect();
                const scale = box.width / width;
                showTip(svg, point.figure ?? count(point.value), [{ tone: point.tone || options.tone || "var(--s1)", text: point.title || point.label }], {
                    clientX: box.left + mark.x * scale,
                    clientY: box.top + y(point.value || 0) * scale,
                });
            };
            const clear = () => {
                focused = -1;
                cross.setAttribute("opacity", 0);
                marks.forEach((mark) => mark.path && mark.path.setAttribute("opacity", 1));
                hideTip();
            };
            svg.addEventListener("pointermove", (event) => {
                const box = svg.getBoundingClientRect();
                const x = ((event.clientX - box.left) / box.width) * width;
                const index = Math.max(0, Math.min(points.length - 1, Math.floor((x - left) / slot)));
                show(index, event);
            });
            svg.addEventListener("pointerleave", clear);
            svg.addEventListener("blur", clear);
            svg.addEventListener("keydown", (event) => {
                if (event.key === "ArrowRight" || event.key === "ArrowLeft") {
                    event.preventDefault();
                    const next = focused < 0 ? points.length - 1 : Math.max(0, Math.min(points.length - 1, focused + (event.key === "ArrowRight" ? 1 : -1)));
                    show(next);
                }
            });
            holder.replaceChildren(svg);
        };
        holder.draw = draw;
        charts.push(holder);
        requestAnimationFrame(draw);
        return holder;
    }
    function roundedTop(x, y, width, height, radius) {
        if (height <= 0) return "";
        const r = Math.max(0, Math.min(radius, height));
        return `M${x},${y + height}V${y + r}Q${x},${y} ${x + r},${y}H${x + width - r}Q${x + width},${y} ${x + width},${y + r}V${y + height}Z`;
    }
    function niceTicks(max, whole) {
        let step = niceStep(max / 3);
        // Counts go up by whole numbers.
        if (whole) step = step < 1 ? 1 : step === 2.5 ? 2 : step;
        const ticks = [];
        for (let value = 0; value <= max + step * 0.999; value += step) ticks.push(Math.round(value * 1000) / 1000);
        return ticks.length > 1 ? ticks : [0, step];
    }
    function niceStep(raw) {
        const power = Math.pow(10, Math.floor(Math.log10(Math.max(raw, 1e-9))));
        const unit = raw / power;
        return (unit <= 1 ? 1 : unit <= 2 ? 2 : unit <= 2.5 ? 2.5 : unit <= 5 ? 5 : 10) * power;
    }
    function compactNumber(value) {
        if (Math.abs(value) >= 10000) return new Intl.NumberFormat("fr-FR", { notation: "compact", maximumFractionDigits: 1 }).format(value);
        return n1.format(value);
    }

    // Three percentiles on one scale, with the frame the game asks for.
    function percentiles(values, target, label) {
        const known = values.filter((item) => has(item.value));
        if (!known.length) return empty();
        const holder = h("div", { class: "chart" });
        const tones = { p50: "var(--p50)", p95: "var(--p95)", p99: "var(--p99)" };
        const draw = () => {
            const width = Math.max(260, holder.clientWidth || 500);
            const max = Math.max(...known.map((item) => item.value), target || 0) * 1.12;
            const left = 8;
            const right = 8;
            const x = (value) => left + (value / max) * (width - left - right);
            const svg = s("svg", { viewBox: `0 0 ${width} 56`, height: 56, role: "img", "aria-label": label + " : " + known.map((item) => item.key + " " + ms(item.value)).join(", ") });
            svg.append(s("line", { x1: left, x2: width - right, y1: 30, y2: 30, stroke: "var(--axis)", "stroke-width": 1 }));
            for (const tick of niceTicks(max, false).filter((value) => value <= max)) {
                svg.append(s("line", { x1: x(tick), x2: x(tick), y1: 26, y2: 34, stroke: "var(--grid)", "stroke-width": 1 }));
                svg.append(s("text", { x: x(tick), y: 50, "text-anchor": "middle", "font-size": 10.5, fill: "var(--ink-3)", text: n0.format(tick) }));
            }
            if (target) {
                const at = x(target);
                svg.append(s("line", { x1: at, x2: at, y1: 12, y2: 40, stroke: "var(--ink-2)", "stroke-width": 1.5 }));
                svg.append(s("text", { x: at, y: 9, "text-anchor": at > width * 0.7 ? "end" : at < width * 0.3 ? "start" : "middle", "font-size": 10.5, fill: "var(--ink-2)", text: "image visée " + ms(target) }));
            }
            known.forEach((item) => {
                const dot = s("circle", { cx: x(item.value), cy: 30, r: 6, fill: item.tone || tones[item.key] || "var(--s1)", stroke: "var(--surface)", "stroke-width": 2 });
                const hit = s("circle", { cx: x(item.value), cy: 30, r: 12, fill: "transparent" });
                const group = s("g", {}, dot, hit);
                svg.append(group);
                tipOn(group, ms(item.value), [{ tone: item.tone || tones[item.key], text: item.key + ", médiane des parties" }]);
            });
            holder.replaceChildren(svg);
        };
        holder.draw = draw;
        charts.push(holder);
        requestAnimationFrame(draw);
        const legend = h("ul", { class: "legend dots" }, known.map((item) => h("li", {}, h("i", { "--fill": item.tone || tones[item.key] }), item.key, " ", h("b", { text: ms(item.value) }))));
        return h("div", {}, holder, legend);
    }

    // A sparkline of the period's days, broken where a day has no value: a
    // count from zero, with its area; a ratio (zoom) between its lowest and
    // highest days, a line alone.
    function sparkline(values, options = {}) {
        const width = 180;
        const height = 34;
        const known = values.filter(has);
        const low = options.zoom && known.length ? Math.min(...known) : 0;
        const high = Math.max(low + (options.zoom ? 0.01 : 1), ...known);
        const step = values.length > 1 ? width / (values.length - 1) : width;
        const y = (value) => height - 3 - ((value - low) / (high - low)) * (height - 6);
        const svg = s("svg", { viewBox: `0 0 ${width} ${height}`, preserveAspectRatio: "none", "aria-hidden": "true" });
        const line = { fill: "none", stroke: "var(--s1)", "stroke-width": 2, "stroke-linejoin": "round", "stroke-linecap": "round", "vector-effect": "non-scaling-stroke" };
        let run = [];
        const flush = () => {
            if (run.length > 1) {
                const points = run.map(([x, value]) => x.toFixed(1) + "," + y(value).toFixed(1)).join(" ");
                if (!options.zoom) svg.append(s("polygon", { points: run[0][0].toFixed(1) + "," + height + " " + points + " " + run[run.length - 1][0].toFixed(1) + "," + height, fill: "var(--wash)" }));
                svg.append(s("polyline", { points, ...line }));
            } else if (run.length === 1) {
                svg.append(s("line", { x1: run[0][0], x2: run[0][0], y1: y(run[0][1]), y2: y(run[0][1]), ...line, "stroke-width": 4 }));
            }
            run = [];
        };
        values.forEach((value, index) => (has(value) ? run.push([index * step, value]) : flush()));
        flush();
        return svg;
    }

    // A code may break between its words, as in invalid·Response·Format or
    // SideSign.·ServerError, never inside one.
    function breakable(value) {
        if (typeof value !== "string") return value;
        return value.split(/(?<=[a-z0-9])(?=[A-Z])|(?<=[.<_])/).flatMap((part, index) => (index ? [h("wbr"), part] : [part]));
    }

    // A table that sorts by the columns that say how, and that shows its
    // first options.limit rows until asked for the others.
    function table(head, rows, options = {}) {
        if (!rows.length) return empty(options.empty);
        let sorted = rows.slice();
        let by = null;
        let descending = true;
        const hidden = options.limit && rows.length > options.limit ? rows.length - options.limit : 0;
        let all = !hidden;
        const more = hidden ? h("button", { type: "button", class: "linkish more" }) : null;
        const body = h("tbody");
        const headCells = head.map((column, index) => {
            const cell = h("th", { class: column.numeric ? "n" : null, scope: "col" });
            if (column.sort) {
                cell.append(h("button", { type: "button", text: column.label, onclick: () => sortBy(index) }));
            } else {
                cell.textContent = column.label;
            }
            return cell;
        });
        const fill = () => {
            if (more) more.textContent = all ? "Réduire" : options.more ? options.more(hidden) : hidden === 1 ? "Voir la dernière ligne" : "Voir les " + count(hidden) + " autres lignes";
            body.replaceChildren(...(all ? sorted : sorted.slice(0, options.limit)).map((row) => {
                const line = h("tr", { class: options.pick ? "pick" : null }, head.map((column) => {
                    const value = column.cell(row);
                    return h("td", { class: [column.numeric ? "n" : "", column.mono ? "mono" : "", column.wide ? "wide" : ""].join(" ").trim() || null }, column.mono ? breakable(value) : value);
                }));
                if (options.pick) {
                    line.addEventListener("click", () => options.pick(row));
                    line.setAttribute("tabindex", "0");
                    line.addEventListener("keydown", (event) => {
                        if (event.key === "Enter" || event.key === " ") {
                            event.preventDefault();
                            options.pick(row);
                        }
                    });
                }
                return line;
            }));
        };
        const sortBy = (index) => {
            const column = head[index];
            descending = by === index ? !descending : column.numeric !== false;
            by = index;
            sorted = rows.slice().sort((a, b) => {
                const first = column.sort(a);
                const second = column.sort(b);
                const order = typeof first === "number" && typeof second === "number" ? first - second : String(first ?? "").localeCompare(String(second ?? ""));
                return descending ? -order : order;
            });
            headCells.forEach((cell, other) => (other === index ? cell.setAttribute("aria-sort", descending ? "descending" : "ascending") : cell.removeAttribute("aria-sort")));
            fill();
        };
        if (more) more.addEventListener("click", () => {
            all = !all;
            fill();
        });
        fill();
        const shown = h("div", { class: "scroll" }, h("table", {}, h("thead", {}, h("tr", {}, headCells)), body));
        return more ? h("div", {}, shown, more) : shown;
    }

    function cover(id, coverId, name) {
        const initials = String(name || id || "?").replace(/[^A-Za-z0-9À-ÿ ]/g, "").split(/\s+/).filter(Boolean).slice(0, 2).map((word) => word[0]).join("").toUpperCase() || "?";
        const fallback = () => h("span", { class: "cover", "aria-hidden": "true", text: initials });
        if (!coverId) return fallback();
        const image = h("img", { class: "cover", alt: "", loading: "lazy", decoding: "async", referrerpolicy: "no-referrer", src: IGDB + encodeURIComponent(coverId) + ".jpg" });
        image.addEventListener("error", () => image.replaceWith(fallback()), { once: true });
        return image;
    }
    function gameCell(game) {
        return h("div", { class: "game" }, cover(game.id, game.cover, game.name), h("div", {}, h("b", { text: gameName(game.id, game.name) }), h("small", { text: game.name ? game.id || "" : "hors catalogue" })));
    }
    function endBar(ends) {
        return segmented(M.ENDS.map((kind) => ({ label: ENDS[kind], value: ends[kind], tone: END_TONES[kind], figure: count(ends[kind]) })), { thin: true });
    }
    function statusDot(tone, label) {
        return h("span", { class: "status" }, h("i", { "--fill": tone }), label);
    }
    function tag(textValue, tone) {
        return h("span", { class: "tag", "--tone": tone || "var(--s1)", text: textValue });
    }
    // Why a game is not "playable", in words.
    function reasonText(reason) {
        if (reason.key === "noFrame") return "aucune image affichée";
        if (reason.key === "bad") return plural(reason.bad, "partie", "parties") + " sur " + count(reason.sessions) + " finie" + (reason.bad > 1 ? "s" : "") + " mal";
        if (reason.key === "fps") return one(reason.fps) + " im./s pour " + count(reason.target);
        if (reason.key === "slowest") return "5 % les plus lents à " + one(reason.low) + " im./s pour " + count(reason.target);
        return "";
    }
    // The devices a verdict counts: iPhones, or Macs for a Mac's games.
    function verdictLines(judged, devices = ["iPhone", "iPhones"]) {
        if (!judged) return [];
        return [
            STATUS_NOTES[judged.status],
            ...judged.reasons.map(reasonText),
            plural(judged.sessions, "partie", "parties") + " sur " + plural(judged.iphones, ...devices) + (judged.iphones < 3 ? " : peu de mesures" : ""),
        ];
    }
    function verdictPill(judged, devices) {
        if (!judged) return h("span", { class: "verdict quiet", "--tone": "var(--other)" }, h("i"), DASH);
        const pill = h("span", { class: "verdict" + (judged.iphones < 3 ? " quiet" : ""), "--tone": STATUS_TONES[judged.status] }, h("i"), STATUS[judged.status]);
        return tipOn(pill, STATUS[judged.status], verdictLines(judged, devices));
    }

    // The charts on the page, which it draws again when the window's size
    // changes: each section adds its own as it is drawn.
    const charts = [];

    // What the sections are drawn with.
    window.CartoucheBlocks = {
        ABORT_WHY, ARRIVAL_MODES, ARRIVAL_PATHS, ARRIVAL_STEPS, BUILD_CAUSES, CAUSES, CAUSE_TONES, CHECK_FIXES, CHECK_LINKS,
        CHECK_REASONS, CHOSEN_FILES, CLOUD_CHOSEN, CLOUD_REFUSALS, CLOUD_STEPS, DASH, ENDS, END_CAUSES, END_TONES, ERROR_STATES, EVENTS,
        FAILURE_CAUSES, IMPORT_OUTCOMES, JOURNEY, LINKS, MAC_RENEWAL_KINDS, MEASURED_BASE, MEASURED_STEPS, MEASURED_TAKEN, OFFERS,
        ORIGINS, REBUILD, RENEWAL_STAGES, RENEWAL_VIA, RENEWAL_VIA_TONES, SAVE_STEPS, SAVE_TONES, SETUP, SIGNALS,
        SIGN_IN_STAGES, SOURCES, STATUS, STATUS_NOTES, STATUS_TONES, STORAGE, SWITCHES, TAKEN_KINDS, THERMAL, THERMAL_TONES, TONES,
        UPSCALERS, bars, breakable, bytesText, capital, card, catalog, charts, clock, columns, count, cover, dayText,
        deviceLabel, duration, empty, endBar, facts, gameCell, gameName, h, has, hideTip, isDemo, language, long, mib,
        ms, n0, n1, one, percent, percentiles, plural, section, segmented, shareText, sparkline, statusDot, table, tag,
        tipOn, two, verdictLines, verdictPill,
    };
})();
