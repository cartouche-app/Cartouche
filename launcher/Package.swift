// swift-tools-version: 5.9
//
// The launcher's parts that need neither LiveContainer nor UIKit, built and
// tested on their own on a Mac, as the App workflow does before it builds
// Cartouche:
//
//     swift test --package-path launcher
//
// The app compiles the same files from Sources/ with the rest of the
// launcher (app/scripts/prepare.sh); only those listed here are built.
// Cartouche Builder's Mac app (builder/mac) uses the bridge between the two
// (CartoucheBridge.swift) through the CartoucheCore library.

import PackageDescription

let package = Package(
    name: "CartoucheCore",
    platforms: [.macOS(.v13), .iOS(.v15)],
    products: [
        .library(name: "CartoucheCore", targets: ["CartoucheCore"]),
    ],
    targets: [
        .target(
            name: "CartoucheCore",
            path: "Sources",
            exclude: ["Cartouche.xcstrings"],
            // One a line, in the order of their names, which a pull request that adds
            // one adds at its place: pull requests that each add one then do not meet,
            // as they did when the list was one line.
            sources: [
                "CartoucheAmiibo.swift",
                "CartoucheBCConversion.swift",
                "CartoucheBackup.swift",
                "CartoucheBridge.swift",
                "CartoucheBridgeBuilds.swift",
                "CartoucheBridgeCable.swift",
                "CartoucheBridgeRetry.swift",
                "CartoucheCheats.swift",
                "CartoucheCheatsMeta.swift",
                "CartoucheCloud.swift",
                "CartoucheConnections.swift",
                "CartoucheConsoleFiles.swift",
                "CartoucheControllerLoss.swift",
                "CartoucheControllerPauseInPlace.swift",
                "CartoucheCoverList.swift",
                "CartoucheDeviceWords.swift",
                "CartoucheDrive.swift",
                "CartoucheFTP.swift",
                "CartoucheFailure.swift",
                "CartoucheFolderReading.swift",
                "CartoucheFolderRetry.swift",
                "CartoucheFreeSpace.swift",
                "CartoucheGameAlbum.swift",
                "CartoucheGameBuild.swift",
                "CartoucheGameCopies.swift",
                "CartoucheGameCrash.swift",
                "CartoucheGameExit.swift",
                "CartoucheGameFileLanguages.swift",
                "CartoucheGameFit.swift",
                "CartoucheGameHandoff.swift",
                "CartoucheGameLanguage.swift",
                "CartoucheGameLog.swift",
                "CartoucheGameLogShare.swift",
                "CartoucheGameLogZip.swift",
                "CartoucheGameLookup.swift",
                "CartoucheGameNames.swift",
                "CartoucheGameOrientation.swift",
                "CartoucheGamePlace.swift",
                "CartoucheGameRoom.swift",
                "CartoucheGameSettingList.swift",
                "CartoucheGameSigning.swift",
                "CartoucheGameTexts.swift",
                "CartoucheHomeFilter.swift",
                "CartoucheHomeHold.swift",
                "CartoucheHomeInPlace.swift",
                "CartoucheHomeMetrics.swift",
                "CartoucheImportedFile.swift",
                "CartoucheInstallCheck.swift",
                "CartoucheInstallQuestions.swift",
                "CartoucheKits.swift",
                "CartoucheLanPlay.swift",
                "CartoucheLicences.swift",
                "CartoucheLinkShare.swift",
                "CartoucheMeasuredNote.swift",
                "CartoucheMods.swift",
                "CartoucheModCode.swift",
                "CartoucheMoment.swift",
                "CartoucheNaming.swift",
                "CartoucheOffers.swift",
                "CartoucheOwnSignature.swift",
                "CartoucheP12Shape.swift",
                "CartouchePickerMeasures.swift",
                "CartouchePipelineArchive.swift",
                "CartouchePlayTime.swift",
                "CartouchePlayerInfo.swift",
                "CartouchePrewarmList.swift",
                "CartouchePrewarmUpload.swift",
                "CartoucheProblemReport.swift",
                "CartoucheRelease.swift",
                "CartoucheReleaseNotes.swift",
                "CartoucheReleaseSignature.swift",
                "CartoucheRenewalRules.swift",
                "CartoucheReport.swift",
                "CartoucheResetPlan.swift",
                "CartoucheResumingSource.swift",
                "CartoucheRomfs.swift",
                "CartoucheS3.swift",
                "CartoucheSFTP.swift",
                "CartoucheSaveSync.swift",
                "CartoucheSavesWait.swift",
                "CartoucheSessionEvents.swift",
                "CartoucheSettingNumber.swift",
                "CartoucheSetupFacts.swift",
                "CartoucheSideStoreLink.swift",
                "CartoucheSignInMessage.swift",
                "CartoucheSigningCheck.swift",
                "CartoucheSourceAddresses.swift",
                "CartoucheStretchedPicture.swift",
                "CartoucheSwitchSave.swift",
                "CartoucheSwitchSaveArchive.swift",
                "CartoucheTailscale.swift",
                "CartoucheTelemetryReport.swift",
                "CartoucheTextResults.swift",
                "CartoucheTransferSpeed.swift",
                "CartoucheTranslations.swift",
                "CartoucheUnfinishedInstall.swift",
                "CartoucheUpdateWait.swift",
                "CartoucheVPN.swift",
                "CartoucheWithoutInstaller.swift",
                "CartoucheZip.swift",
            ]
        ),
        .testTarget(
            name: "CartoucheCoreTests",
            dependencies: ["CartoucheCore"],
            path: "Tests/CartoucheCoreTests"
        ),
    ]
)
