import Foundation

extension CartoucheText {
    static var signingTitle: String { s("signing.title", "Import signing certificate") }
    static var signingHow: String { s("signing.how", "Choose your certificate (.p12), its password and its profile (.mobileprovision). Neither an Apple ID nor LocalDevVPN is needed.") }
    static var signingChooseCertificate: String { s("signing.chooseCertificate", "Choose the certificate (.p12)") }
    static var signingCertificateChosen: String { s("signing.certificateChosen", "Choose another certificate (.p12)") }
    static var signingChooseProfile: String { s("signing.chooseProfile", "Choose its profile (.mobileprovision)") }
    static var signingProfileChosen: String { s("signing.profileChosen", "Choose another profile (.mobileprovision)") }
    static var signingPassword: String { s("signing.password", "Certificate password") }
    static var signingUse: String { s("signing.use", "Use this certificate") }
    static var signingInvalidProfile: String { s("signing.invalidProfile", "The provisioning profile is invalid, expired or does not match this certificate.") }
    static var signingReinstall: String { s("signing.reinstall", "If the profile Cartouche was installed with does not allow this certificate, install Cartouche again with it and its profile, from the Cartouche Installer.") }
    static var signingRefused: String { s("signing.refused", "iOS refused this certificate. Import another one, or install Cartouche again with a new certificate and its profile, from the Cartouche Installer.") }
    static var signingUpdateOnComputer: String { s("signing.updateOnComputer", "Cartouche is signed with your own certificate: install its updates, and a new certificate before it expires, from the Cartouche Installer on your computer. It needs no renewal each week.") }
    static var signingInvalidFile: String { s("signing.invalidFile", "Choose a signing file smaller than 4 MB.") }
    static var guideImportedIntro: String { s("guide.importedIntro", "Four steps from here to your first game. Each one ticks itself once it is done.") }
    static var signingWait: String { s("signing.wait", "Wait for the current sign-in or update to finish before changing certificates.") }
    static var signingHandoffFailed: String { s("signing.handoffFailed", "Cartouche could not open the certificate the installer gave it. Install Cartouche again with your certificate and its profile.") }

    // Why a certificate the player chose did not go in, each in words of
    // its own (CartoucheSigningCheck.swift): the file chosen, its password,
    // its key, then the profile.
    static var signingProfileFile: String { s("signing.profileFile", "This file is a profile (.mobileprovision), not the certificate. Choose the .p12 file that came with it.") }
    static var signingZipFile: String { s("signing.zipFile", "This file is a .zip. Tap it in the Files app first, which opens it as a folder, then choose the .p12 file in that folder.") }
    static var signingNotCertificate: String { s("signing.notCertificate", "This file is not a certificate. Choose the file whose name ends in .p12.") }
    static var signingPasswordNeeded: String { s("signing.passwordNeeded", "This certificate has a password. Type the one that came with it, then try again.") }
    static var signingWrongPassword: String { s("signing.wrongPassword", "This password does not open this certificate. Type the one that came with the .p12, capital letters included.") }
    static var signingWrongPasswordOnIPhone: String { s("signing.wrongPasswordOnIPhone", "This password does not open this certificate. Type the one that came with the .p12, which your signing app asked for too, capital letters included.") }
    static var signingNoPrivateKey: String { s("signing.noPrivateKey", "This .p12 holds the certificate without its private key, which signing needs. Choose a .p12 exported with its private key.") }
    static var signingUnreadableKey: String { s("signing.unreadableKey", "iOS cannot read this .p12: it may be damaged or incomplete. Download or copy it again, then choose it.") }
    static var signingSignerRefused: String { s("signing.signerRefused", "Its password is right, but Cartouche cannot sign with this certificate. Export the .p12 again with its private key, or use another certificate.") }

    // Under each, where the right file is, or how to get it
    // (CartoucheSigningHint, decision 236).
    static var signingHintBesideTheProfile: String { s("signing.hint.besideTheProfile", "The .p12 usually came with this profile, in the same folder or the same .zip: in the Files app, look in Downloads, or where you saved the profile.") }
    static var signingHintPasswordInTheZip: String { s("signing.hint.passwordInTheZip", "That folder often holds the certificate’s password too, in a text file.") }
    static var signingHintWhereTheP12Is: String { s("signing.hint.whereTheP12Is", "It often comes with its profile (.mobileprovision) and its password, in a .zip or a folder: in the Files app, look in Downloads, or where you saved it.") }
    static var signingHintWhereThePassword: String { s("signing.hint.whereThePassword", "The password came with the .p12: in a text file beside it or in its .zip, or in the message it came with. If you exported the .p12 yourself, it is the one you chose then.") }
    static var signingHintExportAgain: String { s("signing.hint.exportAgain", "Ask whoever gave you the certificate for a .p12 exported with its private key. If the certificate was made on your Mac, export it from Keychain Access, under My Certificates.") }
    static var signingHintDownloadAgain: String { s("signing.hint.downloadAgain", "Take it again from where it came, the link or the message, and wait until it has downloaded before choosing it.") }
    static var signingHintSignAgainWithProfile: String { s("signing.hint.signAgainWithProfile", "If your signing app has a setting that removes the profile from the app, turn it off before signing.") }
    static var signingHintValidProfile: String { s("signing.hint.validProfile", "Ask whoever gave you the certificate for a valid profile, or make one in your Apple Developer account, under Profiles.") }
    static var signingHintProfileBesideTheP12: String { s("signing.hint.profileBesideTheP12", "The profile (.mobileprovision) for this certificate came with its .p12, in the same folder or the same .zip. If it was made in your Apple Developer account, download it from there, under Profiles.") }
    static var signingHintCertificateInstalledWith: String { s("signing.hint.certificateInstalledWith", "It is the certificate you chose in the Cartouche Installer when it installed Cartouche.") }
    static var signingHintCertificateSignedWith: String { s("signing.hint.certificateSignedWith", "It is the .p12 you added to your signing app for the certificate it signed Cartouche with.") }
    static var signingHintNewCertificate: String { s("signing.hint.newCertificate", "A revoked certificate does not come back: ask whoever gave it to you for a new one, with its profile, or make one in your Apple Developer account.") }

    // Signed on the iPhone, by a signing app, from the IPA for the player's
    // own certificate (docs/imported-signing.md).
    static var signingHowOnIPhone: String { s("signing.howOnIPhone", "Choose the certificate (.p12) your signing app signed Cartouche with, and type its password. Cartouche reads its profile by itself. Neither an Apple ID nor LocalDevVPN is needed.") }
    static var signingOtherCertificate: String { s("signing.otherCertificate", "Cartouche was signed with another certificate. Choose that one, or sign Cartouche again with this one in your signing app.") }
    static var signingOnlyOwnCertificate: String { s("signing.onlyOwnCertificate", "Cartouche takes only the certificate it was signed with. To change certificates, sign Cartouche again with the new one in your signing app, then choose it here.") }
    static var signingOwnProfileUnreadable: String { s("signing.ownProfileUnreadable", "Cartouche cannot read the profile your signing app signed it with. Sign Cartouche again in your signing app with your certificate and its profile (.mobileprovision), then choose the certificate here.") }
    static var signingOwnProfileExpired: String { s("signing.ownProfileExpired", "The profile your signing app signed Cartouche with has expired. Sign Cartouche again with a valid profile, then choose the certificate here.") }
    static var signingRefusedOnIPhone: String { s("signing.refusedOnIPhone", "iOS refused this certificate, which may have been revoked. Sign Cartouche again with a valid certificate in your signing app, then choose that certificate here.") }
    static var signingUpdateOnIPhone: String { s("signing.updateOnIPhone", "Cartouche is signed with your own certificate and needs no renewal each week. When a new version is out, Cartouche says so: download it, sign it in your signing app as the first time, then install it over this one. Your games and saves stay.") }
    static var setupIntroOwnCertificate: String { s("setup.intro.ownCertificate", "One step, once on this iPhone: the certificate Cartouche signs your games with.") }
    static var setupAllDoneOwnCertificate: String { s("setup.done.ownCertificate", "Cartouche signs your games with your own certificate. There is nothing more to do here.") }

    // What the signature gives Cartouche (CartoucheOwnSignature.swift).
    static var signatureCheckTitle: String { s("signature.check.title", "Your signature") }
    static var signatureMemoryLeftOut: String { s("signature.memory.leftOut", "Your signing app left out Increased Memory Limit, which your profile allows: without it, iOS gives Cartouche and its games about 3 GB. Sign Cartouche again, keeping every entitlement of the profile.") }
    static var signatureMemoryNotInProfile: String { s("signature.memory.notInProfile", "Your profile does not allow Increased Memory Limit: without it, iOS gives Cartouche and its games about 3 GB, too little for most games. Use a profile whose App ID has this capability, then sign Cartouche again.") }
    static var signatureKeychains: String { s("signature.keychains", "Games’ keychains") }
    static var signatureKeychainsGranted: String { s("signature.keychains.granted", "Each game keeps its own.") }
    static var signatureKeychainsLeftOut: String { s("signature.keychains.leftOut", "Your signing app did not sign in the games’ keychain groups, which your profile allows: the games share Cartouche’s keychain. Most games do not use it.") }
    static var signatureKeychainsNotInProfile: String { s("signature.keychains.notInProfile", "Your profile does not allow the games’ keychain groups: the games share Cartouche’s keychain. Most games do not use it.") }

    // Its updates, which Cartouche offers and does not install.
    static func updateOfferOnIPhone(_ running: String) -> String { f("updates.offer.onIPhone", "You have version %@. Download the new one, sign it in your signing app as the first time, then install it over this one: your games and saves stay.", running) }
    static func updateOfferOnComputer(_ running: String) -> String { f("updates.offer.onComputer", "You have version %@. Install the new one from the Cartouche Installer on your computer, with your certificate: your games and saves stay.", running) }
    static var updateDownload: String { s("updates.download", "Download") }
    static func updateDownloadVersion(_ version: String) -> String { f("system.updates.download", "Download Cartouche %@", version) }

    // The guide's step for the player's own certificate.
    static var guideCertificateTitle: String { s("guide.certificate.title", "Import your certificate") }

    // Cartouche's IPA for an Apple ID, signed by a signing app without its
    // app group (CartoucheImportedSigning.isSignedElsewhere): the setup, the
    // guide and the sign-in's error say which IPA to sign instead.
    static var signedElsewhereTitle: String { s("signing.elsewhere.title", "Sign the IPA for your own certificate") }
    static func signedElsewhere(_ version: String) -> String {
        #if os(iOS)
        if CartoucheImportedSigning.mode == .sideStore { return signedElsewhereSideStore(version) }
        #endif
        return f("signing.elsewhere", "A signing app signed the IPA of Cartouche made for an Apple ID, without the app group its sign-in needs: signing in cannot work here. Sign Cartouche-%@-Own-Certificate.ipa instead, from Cartouche’s releases on GitHub, or install Cartouche with the Cartouche Installer on a computer.", version)
    }
    // The IPA for the player's own SideStore, installed without its own app
    // group: by a signing app, or by a SideStore that did not give it.
    static func signedElsewhereSideStore(_ version: String) -> String { f("signing.elsewhere.sideStore", "The IPA of Cartouche made for SideStore was installed without the app group its sign-in needs: signing in cannot work here. With a signing app, sign Cartouche-%@-Own-Certificate.ipa instead, from Cartouche’s releases on GitHub, or install Cartouche with the Cartouche Installer on a computer.", version) }
    static var setupIntroSignedElsewhere: String { s("setup.intro.signedElsewhere", "One step: the IPA made for your own certificate.") }

    // The first step of a copy that a signing app signed, without the
    // Cartouche Installer (CartoucheWithoutInstaller, decision 183): for the
    // IPA for an Apple ID, or for SideStore, the IPA for the player's own
    // certificate, step by step; for either, what to do without a .p12.
    static var withoutInstallerOtherIPA: String {
        #if os(iOS)
        if CartoucheImportedSigning.mode == .sideStore { return withoutInstallerOtherIPASideStore }
        #endif
        return s("start.otherIPA", "Your signing app signed the IPA of Cartouche made for an Apple ID, which cannot sign in here. With the same certificate:")
    }
    static var withoutInstallerOtherIPASideStore: String { s("start.otherIPA.sideStore", "The IPA of Cartouche made for SideStore was installed without the app group its sign-in needs. With a signing app and your certificate:") }
    static func withoutInstallerDownload(_ version: String) -> String { f("start.otherIPA.download", "Download Cartouche-%@-Own-Certificate.ipa.", version) }
    static var withoutInstallerSign: String { s("start.otherIPA.sign", "Sign it in your signing app, then install it over this one.") }
    static var withoutInstallerImport: String { s("start.otherIPA.import", "Open Cartouche again and import that certificate’s .p12, with its password.") }
    static var withoutInstallerNoP12: String { s("start.noP12", "I have no .p12 file") }
    static var withoutInstallerNoP12How: String { s("start.noP12.how", "The .p12 is your certificate’s file, which you added to your signing app with its password. If your signing app signed with a certificate of its own, you have none, and Cartouche cannot sign your games without one: install Cartouche with the Cartouche Installer instead, on a Mac or a Windows PC, with an Apple ID, a free one too.") }
    static var withoutInstallerGetInstaller: String { s("start.getInstaller", "Get the Cartouche Installer") }
    // The IPA for an Apple ID, or for SideStore, signed without its app
    // group: the Cartouche Installer first, then, without a computer, the
    // IPA for the player's own certificate (decision 241).
    static var installerFirstTitle: String { s("signing.elsewhere.installer.title", "Use the Cartouche Installer") }
    static var setupIntroInstallerFirst: String { s("setup.intro.installerFirst", "One step: the Cartouche Installer, on a computer.") }
    static var withoutInstallerInstallerFirst: String {
        #if os(iOS)
        if CartoucheImportedSigning.mode == .sideStore { return withoutInstallerInstallerFirstSideStore }
        #endif
        return s("start.otherIPA.installer", "Your signing app signed the IPA of Cartouche made for an Apple ID, which cannot sign in here. Install Cartouche with the Cartouche Installer instead, on a Mac or a Windows PC, with an Apple ID, a free one too: it is the surest way to your first game.")
    }
    static var withoutInstallerInstallerFirstSideStore: String { s("start.otherIPA.sideStore.installer", "The IPA of Cartouche made for SideStore was installed without the app group its sign-in needs. Install Cartouche with the Cartouche Installer instead, on a Mac or a Windows PC, with an Apple ID, a free one too: it is the surest way to your first game.") }
    static var withoutInstallerNoComputer: String { s("start.otherIPA.noComputer", "Without a computer, with your signing app and your certificate:") }
    static var setupBannerSignedElsewhere: String { s("setup.banner.signedElsewhere", "This IPA cannot sign in with an Apple ID.") }

    // The IPA for the player's own certificate, installed without its
    // profile, or with one Cartouche does not read
    // (CartoucheWithoutInstaller.noOwnProfile, decision 236): its first
    // step says to sign it again with its profile, in the place of an
    // import that cannot work.
    static var noOwnProfileTitle: String { s("signing.noOwnProfile.title", "Sign Cartouche again with its profile") }
    static var withoutInstallerNoOwnProfile: String { s("start.noOwnProfile", "Your signing app installed Cartouche without its profile (.mobileprovision), or with one Cartouche cannot read, and Cartouche cannot import a certificate without it. With the same certificate:") }
    static var withoutInstallerSignWithProfile: String { s("start.noOwnProfile.sign", "Sign it in your signing app with your .p12 and its profile, then install it over this one. If your signing app has a setting that removes the profile, turn it off.") }
    static var setupBannerNoOwnProfile: String { s("setup.banner.noOwnProfile", "Cartouche was installed without the profile a certificate needs.") }
}
