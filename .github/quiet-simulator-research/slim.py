"""Research only (README.md): a simulator that starts without the services
quiet.py leaves out, and some more that no test of Cartouche's uses: Siri's,
iCloud's, the App Store's, Mail's, Health's and others, by what they do.

    python3 slim.py UDID
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "launcher/Harness"))

import quiet  # noqa: E402

MORE = {
    "widgets": """
        PosterBoard chronod liveactivitiesd navd
        """,
    "siri": """
        assistant_cdmd assistant_service siriinferenced siriknowledged sirittsd siri.context.service
        siri.acousticsignature corespeechd voiced voicebankingd speechmodeltrainingd intelligenceplatformd
        intelligencecontextd intelligenceflowd intelligencetasksd generativeexperiencesd
        knowledgeconstructiond naturallanguaged textunderstandingd modelcatalogd modelmanagerd mlhostd
        mlruntimed suggestd parsecd parsec-fbf proactiveeventtrackerd
        """,
    "icloud": """
        appleaccountd appleaccounttransparencyd appleidsetupd akd amsaccountsd amsengagementd
        amsondevicestoraged cloudphotod ckdiscretionaryd cloudsettingssyncagent syncdefaultsd cdpd sosd
        SecureBackupDaemon TrustedPeersHelper protectedcloudstorage.protectedcloudkeysyncing icloudmailagent
        icloudsubscriptionoptimizerd communicationtrustd
        """,
    "store": """
        appstored appstorecomponentsd apsd itunescloudd itunesstored storekitd passd financed
        videosubscriptionsd assetsubscriptiond musicd
        """,
    "pim": """
        email.maild exchangesyncd dataaccess.dataaccessd calaccessd remindd contacts.postersyncd peopled
        """,
    "web": """
        SafariBookmarksSyncAgent Safari.History Safari.passwordbreachd Safari.SafeBrowsing.Service
        safarifetcherd WebBookmarks.webbookmarksd webkit.adattributiond webkit.webpushd webprivacyd
        """,
    "family": """
        familycircled FamilyControlsAgent familynotification askpermissiond asktod ScreenTimeAgent
        ScreenTimeSettingsAgent UsageTrackingAgent
        """,
    "health": """
        healthd healthappd healthcontentd healtheventsd healthrecordsd finhealthd homed homeeventsd fitcore
        fitcore.session fitnesscoachingd fitnessintelligenced activityawardsd activitysharingd
        """,
    "photos": """
        photoanalysisd photosface mediaanalysisd mediaanalysisd.service mediastream.mstreamd
        """,
    "apps": """
        newsd weatherd Maps.mapssyncd Maps.mapspushd Maps.geocorrectiond maps.destinationd
        MapKit.SnapshotService jetpackassetd tipsd gamesaved
        """,
    "messaging": """
        identityservicesd ids_simd imautomatichistorydeletionagent imcore.imtransferagent
        imdpersistence.IMDPersistenceAgent facetimemessagestored
        """,
    "connectivity": """
        rapportd companiond carkitd wcd tvremoted avatarsd stickersd sociallayerd announced
        findmy.findmylocated
        """,
    "telemetry": """
        ap.adprivacyd ap.promotedcontentd diagnosticextensionsd feedbackd rtcreportingd securityuploadd
        geoanalyticsd triald followupd purplebuddy.budd devicecheckd
        """,
    "mdm": """
        remotemanagementd RemoteManagementAgent managedassetsd
        """,
    "other": """
        merchantd coreidvd businessservicesd deviceaccessd replicatord ind storagedatad StatusKitAgent
        countryd mobileassetd accessibility.axassetsd ClipServices.clipserviced
        """,
    # What streams the log to whoever listens, at 0.3 to 0.6 processors.
    "log": "diagnosticd",
}

quiet.SERVICES = dict.fromkeys(["com.apple.apsd", *(f"com.apple.{name}" for names in MORE.values() for name in names.split())], "")
if __name__ == "__main__":
    quiet.leave_out(sys.argv[1])
    print(f"{len(quiet.SERVICES)} services left out")
