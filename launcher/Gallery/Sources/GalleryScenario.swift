//
//  GalleryScenario.swift
//  CartoucheGallery
//
//  The scenario of scenarios.json that the gallery shows, as capture.sh
//  passes it in launch arguments, read; GalleryApp.swift prepares it and
//  shows it.
//
//  Each value of -GalleryScreen, -GalleryWork and -GalleryCategory is on a
//  line of its own, in the order of their names, which a pull request that
//  adds one adds at its place; the gallery's own types for a new scenario go
//  in a file of their own in Sources/. Pull requests that each add one then
//  do not meet, as they did in one line or at the end of this file.
//
//      -GalleryScreen <screen>           the screen, one of these, the home
//                                        when none:
//        cheats                          the cheats of the sheet's game,
//                                        from its sheet, with work: cheats
//        check                           Check my installation, as System
//                                        opens it (decision 243)
//        album                           the album of the sheet's game, from
//                                        its sheet (work: album)
//        album-picture                   its newest picture, open
//        amiibo                          the player's amiibo, from the
//                                        sheet of its game, with work:
//                                        amiibo: two files picked as it
//                                        opens, one refused (GalleryAmiibo)
//        cloud                           Cartouche Cloud, as System opens
//                                        it: for an iPhone not linked yet,
//                                        or with a work cloud-* below
//                                        (GalleryCloud)
//        console-files                   the files of the player's console,
//                                        from the System page: a ZIP copied
//                                        from a Switch, picked as the page
//                                        opens (GalleryConsoleFiles)
//        controller-pause                Cartouche's screen over a game in
//                                        its place, the sheet's, whose last
//                                        controller disconnected, as the
//                                        game's process shows it
//                                        (GalleryControllerPause)
//        gameinfo                        what the player says of the sheet's
//                                        game
//        gamelog                         the log of the sheet's game, with
//                                        -GalleryWork log
//        gamelog-answered                that page once the player touched
//                                        what went wrong, a crash
//        gamelog-sent                    what Send to Cartouche sends of that
//                                        log, cleaned
//        game-saving                     the card over a game, the sheet's,
//                                        that saves before it ends, once
//                                        quit (GalleryGameSaving)
//        games                           the home
//        guide                           Your first game
//        home-in-place                   the Home button over a game in
//                                        Cartouche's place, the sheet's,
//                                        with the line that says how to
//                                        bring it back once it has faded
//                                        away (GalleryHomeInPlace)
//        home-in-place-paused            the screen the button pauses the
//                                        game under
//        home-in-place-saving            that screen as the game saves
//                                        before it ends
//        library                         every game, open over the home
//        licences                        the licences of what Cartouche is
//                                        built with, from the System page,
//                                        or that of the work whose name is
//                                        -GalleryCategory
//        mac-builds                      all the Mac's builds, as System
//                                        opens them (work: mac-builds,
//                                        mac-crashing, or mac-too-old)
//        mods                            the mods of the sheet's game, from
//                                        its sheet: with work: mods, a ZIP
//                                        of a mod that changes the game's
//                                        code, picked and refused
//        nightly                         Renew every night, its steps, from
//                                        the System page
//        release-notes                   the System page's What's new, the
//                                        notes of the last versions the
//                                        gallery carries
//        report                          Report a problem
//        reset                           Reset Cartouche's page, as the
//                                        System page opens it
//        reset-end                       the same, at its end, on its button
//        settings                        the settings of the sheet's game,
//                                        open at -GalleryCategory
//        setup                           the setup
//        sheet                           the sheet of -GallerySheet's game
//        sheet-mac                       the sheet, scrolled to the game's
//                                        build on the player's Mac (work:
//                                        mac-builds, mac-crashing, or
//                                        mac-too-old)
//        sheet-saves                     the sheet, further down, at its
//                                        saves
//        shortcuts                       Siri and Home Screen, from the
//                                        sheet of the player's game
//        signin                          the Apple ID sign-in
//        signing                         the import of the player's own
//                                        certificate
//        storage                         the Storage page
//        storage-drive                   Add Google Drive, with the player's
//                                        own client
//        storage-drive-guide             the steps that make that client
//        storage-mac                     Add your Mac, the form that pairs
//                                        this iPhone with a Mac nearby
//        storage-names                   How to name your games, as the
//                                        Storage page opens it, at its top
//                                        or down to -GalleryCategory
//        storage-smb                     Add a shared folder, with a NAS
//                                        nearby (GallerySMB)
//        save-copies                     Put back a copy, from the sheet of
//                                        the sheet's game, with -GalleryWork
//                                        saves or start-copies
//        switch-save                     the saves of the sheet's game
//                                        between the Switch and this iPhone,
//                                        with -GalleryWork saves the save
//                                        JKSV exported, read
//        system                          the System page, down to
//                                        -GalleryCategory
//        telemetry                       Game measurements
//        tunnel                          the tunnel's page, as the home's
//                                        banner opens it while WireGuard's
//                                        tunnel has never worked (work:
//                                        tunnel-never)
//        tv                              the TV while the sheet's game, or
//                                        the first of the player's, runs
//                                        behind the console, its card where
//                                        the game leaves its own scene on
//                                        the TV empty (CartoucheTV.swift)
//      -GallerySigning <signing>         Cartouche signed with the player's
//                                        own certificate, one of these (none:
//                                        with the player's Apple ID):
//        installer                       by the Cartouche Installer, with
//                                        every entitlement
//        iphone                          by a signing app on the iPhone,
//                                        which kept the profile's keychain
//                                        pattern as it is
//                                        (GalleryScenario.ownSignature)
//        sidestore                       the IPA for the player's own
//                                        SideStore, which signed it with
//                                        the player's Apple ID and left
//                                        Increased Memory Limit out
//                                        (CartoucheSideStoreInstall)
//      -GalleryWidth 402 -GalleryHeight 874     (none: the whole screen)
//      -GalleryInsets 62,0,34,0          top, leading, bottom, trailing
//      -GalleryWidthClass compact        the width class at a scenario's
//                                        size, where iOS gives another one
//                                        than its width says: an iPhone 17
//                                        Pro sideways is compact
//      -GalleryTextSize XXXL             the player's text size, by the end of
//                                        iOS's name for it: XXXL, the largest
//                                        of the Text Size slider, or
//                                        AccessibilityL, one of Larger Text's
//                                        (none: iOS's default, L;
//                                        GalleryTextSize)
//      -GalleryOwned 0400C3F00006E000,…  the player's games; TITLEID:Name
//                                        for one nxnative.json does not
//                                        have, which IGDB has by its name
//                                        when the catalogue has a game of
//                                        that name (showFound)
//      -GallerySetup 1 -GalleryController 1
//      -GalleryModel iPad15,3            the device of catalog/devices.json
//                                        the screen is drawn as, whose words
//                                        call an iPad the iPad (none: the
//                                        iPhone, iPhone19,4, CartoucheDevice)
//      -GallerySheet <title ID>          the game of the sheet, of its
//                                        settings, or being installed
//      -GalleryWork <work>               what goes on, one of these:
//        album                           the saves and the mods of the
//                                        sheet's game, as for mods, and its
//                                        album: 11 pictures saved over four
//                                        days, two in the same second,
//                                        landscapes drawn by the gallery
//                                        (GalleryAlbum.swift)
//        altstore                        with -GallerySigning sidestore,
//                                        the IPA for the player's own
//                                        SideStore installed by AltStore,
//                                        which gives Cartouche neither the
//                                        pairing file nor the certificate,
//                                        LocalDevVPN connected
//        amiibo                          the saves of the sheet's game, as
//                                        for saves, and the player's amiibo:
//                                        three, the game starting with the
//                                        second (GalleryAmiibo)
//        amiibo-running                  the same, the game paused behind
//                                        the console, started with its
//                                        reader (GalleryAmiibo)
//        app-password                    a sign-in for which Apple asked for
//                                        an app-specific password, before
//                                        any code, LocalDevVPN connected
//                                        (GalleryAppleAnswer)
//        build-skipped                   No thanks said to the guide's Mac
//                                        step
//        cannot-complete                 a sign-in Apple refused without
//                                        saying why, before any code,
//                                        LocalDevVPN connected
//                                        (GalleryAppleAnswer)
//        certificate                     a certificate iOS no longer accepts
//        cheats                          the saves of the sheet's game, as
//                                        for saves, and its cheats: the
//                                        master code, a section of two,
//                                        three ticked, one that writes the
//                                        game's code, kept off, and a file
//                                        of an older build (GalleryCheats)
//        cloud-games                     this iPhone linked to a Cartouche
//                                        Cloud account, a game of it built,
//                                        one being built, one waiting for it
//                                        and one not built, as the page of
//                                        Cartouche Cloud, System, the
//                                        library and the built game's sheet
//                                        show them (GalleryCloud)
//        cloud-installing                the same, its game built being
//                                        installed from Cartouche Cloud,
//                                        over the console
//        cloud-service                   what Cartouche Cloud tells an
//                                        iPhone not linked yet, wherever
//                                        its page opens from, never asked
//                                        of the platform (GalleryCloud)
//        cloud-linking                   on Cartouche Cloud (screen cloud),
//                                        the code of the account's page
//                                        linking this iPhone, as the page's
//                                        link opened Cartouche with it
//        cloud-refused                   the same code, which the service
//                                        refused
//        cloud-replacing                 this iPhone linked, as cloud-games,
//                                        and the link of another account's
//                                        page opening Cartouche: System, on
//                                        Cartouche Cloud, asks before it
//                                        links the iPhone to that account
//                                        (decision 237)
//        cloud-replace-linking           the same, said yes to: the iPhone
//                                        being linked to the other account
//        cloud-replace-refused           the same, its code refused by the
//                                        service: the iPhone stays linked
//                                        to its account
//        cloud-failed                    on Cartouche Cloud (screen cloud),
//                                        the account's games not built, each
//                                        with what its player reads of it:
//                                        a 32-bit version to send again with
//                                        its update, what the build ended
//                                        with, a damaged NUP (GalleryCloud)
//        cloud-queued                    on Cartouche Cloud, or in System, a
//                                        game of the account in the queue,
//                                        its turn to come (GalleryCloud)
//        cloud-late                      on Cartouche Cloud, or in System, a
//                                        game of the account in the queue
//                                        while no Mac builds: the page says
//                                        so, and until when it may wait
//                                        (decision 274, GalleryCloud)
//        code                            Apple asks for a verification code,
//                                        on the sign-in
//        confirm                         on Reset Cartouche's page, its
//                                        confirmation, at the page's end,
//                                        from its button
//        console-files                   the Mii heads of the Switch and 12
//                                        Miis, which Cartouche keeps from the
//                                        player's console (GalleryConsoleFiles)
//        device-handshake                a sign-in that stopped at the check
//                                        of this iPhone, LocalDevVPN
//                                        connected: a pairing file this
//                                        iPhone refused (deviceChecks)
//        device-no-ipsec                 the same: a Lockdown pairing file
//                                        from iOS 26.4
//        device-port-closed              the same: minimuxer could not reach
//                                        this iPhone on its port
//        drive-signed-out                the player's Google Drive as the
//                                        games folder and the saves folder,
//                                        whose sign-in Google ended, as after
//                                        7 days for a project in testing,
//                                        with two games' saves waiting for it
//        erasing                         on Reset Cartouche's page, the reset
//                                        under way
//        folder-gone                     a folder of Files, the games folder,
//                                        which iOS no longer opens, and a
//                                        NAS's after it, the player's games
//                                        there: Cartouche asks about it once,
//                                        over the console
//                                        (GalleryGamesFolders)
//        folder-gone-both                the same of a folder of Files that
//                                        holds the games and the saves, as
//                                        after Cartouche was installed again
//        frame-generation                the game's settings with 30 fps
//                                        chosen, and Frame generation with
//                                        it (GallerySettings)
//        game-files-apart                the install of an IPA built without
//                                        its game files, picked in Files
//                                        with no romfs.img Cartouche can
//                                        read beside it: Choose the
//                                        romfs.img (decision 238,
//                                        GalleryGameFiles)
//        game-files-missing              the same of the sheet's game, from
//                                        the games folder, its romfs.img
//                                        not beside its IPA
//        game-files-wrong                the same, the file the player chose
//                                        not the romfs.img the IPA was built
//                                        with
//        games-folders                   two games folders, a NAS's, out of
//                                        reach away from home, and a Google
//                                        Drive's, the player's games in
//                                        both, the sheet's game newer on the
//                                        NAS (GalleryGamesFolders)
//        game-mode-later                 Game Mode coming 1.5 s after
//                                        Cartouche first measures its
//                                        memory: its own limit 6,144 MiB
//                                        until then, 8,192 after, as on an
//                                        iPhone with 12 GB
//                                        (GalleryState.ownLimitMiB)
//        gpu-no-bc                       an iPhone whose GPU reads no
//                                        BC-compressed texture, an A16's,
//                                        the sheet's game built by nxnative,
//                                        which refuses it
//                                        (GalleryBCConversion)
//        gpu-no-bc-converted             the same, the sheet's game built by
//                                        a fork of nxnative that converts
//                                        those textures for it, a game drawn
//                                        with NVN's, as on 18 November
//        gpu-no-bc-converted-vulkan      the same, built by that fork as
//                                        since 22 November, which converts
//                                        a Vulkan game's too
//        localdevvpn                     LocalDevVPN on this iPhone, which
//                                        Cartouche connects by itself; every
//                                        other work but vpn-wait and
//                                        tailscale-turned-off, WireGuard in
//                                        its place, as on a new iPhone since
//                                        LocalDevVPN left the App Store
//                                        (CartoucheWireGuard)
//        mac-gpu-no-bc                   the same iPhone, paired with the
//                                        Mac, the sheet's game there, not
//                                        installed, built by nxnative
//        mac-gpu-no-bc-converted         the same, built by a fork that
//                                        converts those textures, which
//                                        Cartouche read where the IPA sits
//        cloud-gpu-no-bc                 the same iPhone, linked to
//                                        Cartouche Cloud, the sheet's game
//                                        built there from nxnative, not
//                                        installed (GalleryCloud)
//        cloud-gpu-no-bc-converted       the same, built from
//                                        nxnative-nobc, as the platform
//                                        says it
//        iml-left-out                    signed by a signing app on the
//                                        iPhone (-GallerySigning iphone),
//                                        without Increased Memory Limit,
//                                        which the profile allows
//        iml-not-in-profile              the same, with a profile that allows
//                                        neither Increased Memory Limit nor
//                                        the games' keychain groups
//        import-game-copy                the player's copy of a game, chosen
//                                        to import: what it is, and How to
//                                        get a game (GalleryImportedFile,
//                                        decision 260)
//        import-not-an-ipa               the same of a file that is no copy
//                                        of a game that its name tells
//        import-packed-ipa               the same of an archive that holds
//                                        an IPA, to unpack in Files
//        in-place                        a game that ran behind the console,
//                                        which iOS gave 6,144 MiB there, as
//                                        on an iPhone with 12 GB: a game
//                                        that needs more by its sheet, as
//                                        Mario Kart World, starts in
//                                        Cartouche's place, and its sheet
//                                        says so (CartoucheGameKeeping)
//        install-failed                  the install of the sheet's game,
//                                        which the network dropped halfway,
//                                        with its report to copy
//        install-unfinished              an install that Cartouche closed in
//                                        the middle of, told as it opens
//                                        again
//        installed                       the word an update leaves when
//                                        What's new has no notes to show
//                                        (GalleryUpdates)
//        installed-not-a-game            the same two apps (other-apps), and
//                                        what Cartouche says once it has
//                                        installed the first: where it is
//        installing                      a game being installed, over the
//                                        console
//        installing-cable                the same from the MacBook Air, by
//                                        cable, at 31 MB/s
//        installing-elsewhere            the same, its file still in iCloud
//                                        Drive: iOS downloads it first
//        installing-mac                  the same on the Wi-Fi, the MacBook
//                                        Air on its 2.4 GHz band, at 3.1 MB/s,
//                                        with what would go faster
//        installing-nas                  the same from the NAS, which the
//                                        iPhone reads on its Wi-Fi, at 11 MB/s
//        installing-relay                the same from the NAS, through the
//                                        Mac mini on its Ethernet, by cable,
//                                        at 36 MB/s (decision 162)
//        installing-stop                 the same, once the player tapped
//                                        Stop: whether to stop it
//        iphone-step                     a sign-in Apple accepted that
//                                        stopped at the step that registers
//                                        this iPhone, LocalDevVPN being off
//        languages-from-files            the settings of a game nxnative
//                                        found no list of languages for, its
//                                        files listing four, an edition for
//                                        Asia's (decision 184,
//                                        GalleryLanguages)
//        languages-unlisted              the same game, its files listing
//                                        none: nxnative's eighteen and its
//                                        note
//        log                             the logs of the sheet's game's last
//                                        two sessions, the last ended in a
//                                        crash (GalleryLogs.swift)
//        mac                             the player's Mac, paired, as the
//                                        games folder and the saves folder
//        mac-builds                      that Mac building one game and
//                                        another waiting its turn, as the
//                                        games' sheets, System and the
//                                        Mac's builds show them
//                                        (GalleryMac.builds)
//        mac-crashing                    that Mac with nothing building, a
//                                        game it built that crashes as it
//                                        starts, by the nxnative it was
//                                        built from (GalleryMac.crashing)
//        mac-folder-away                 that Mac, which no longer finds its
//                                        games folder, on a NAS it lost: the
//                                        last list stays, and the Storage
//                                        page says what to do
//                                        (GalleryGamesFolders)
//        mac-cable                       two Macs nearby: the MacBook Air
//                                        through the cable this iPhone is
//                                        plugged into it by, the Mac mini
//                                        on the Wi-Fi
//        mac-code                        two Macs nearby, pairing with the
//                                        first, with the six digits on both
//                                        screens
//        mac-nearby                      two Macs nearby whose Cartouche
//                                        Builder shares with Cartouche
//        mac-offline                     the player's Mac out of reach, away
//                                        from home, with two games' saves
//                                        waiting for it
//        mac-refused                     no Mac nearby, iOS refusing
//                                        Cartouche the local network
//        mac-tailscale                   the player's Mac, paired, as the
//                                        games folder and the saves folder,
//                                        with its addresses in the tailnet,
//                                        Tailscale connected on this iPhone;
//                                        on Add your Mac (screen
//                                        storage-mac), that Mac's own form
//        mac-tailscale-off               the same Mac out of reach, away
//                                        from home, Tailscale off on this
//                                        iPhone, with two games' saves
//                                        waiting for it
//        mac-too-old                     the player's Mac, paired, whose
//                                        app is 0.5.0 or older: too old to
//                                        share its builds, and no longer
//                                        finding its updates by itself
//        machine-refused                 a sign-in for which Apple refused
//                                        every anisette machine, before the
//                                        password, LocalDevVPN connected
//                                        (GalleryAppleAnswer)
//        microphone                      the player lets the sheet's game
//                                        hear them, by nxnative's setting
//                                        Microphone: it starts in
//                                        Cartouche's place, and its sheet
//                                        says so (decision 264)
//        mods                            the saves of the sheet's game, as
//                                        for saves, and its mods: two on, one
//                                        off made for version 1.0.0, and one
//                                        copied in by hand without a romfs
//                                        folder (GalleryMods.swift)
//        motion                          the game's settings with the right
//                                        stick chosen for Motion, Cartouche's
//                                        own among nxnative's
//                                        (GallerySettings)
//        newer-build                     a newer build of the sheet's game,
//                                        or of the first of the player's, in
//                                        the games folder
//        nightly-no-vpn                  the automation of Shortcuts that
//                                        renews Cartouche every night,
//                                        whose Refresh All Apps ran at 4:00
//                                        this night without LocalDevVPN
//                                        connected (CartoucheNightly)
//        nightly-renewed                 the same, which renewed Cartouche
//                                        at 4:00 this night
//        no-app-group                    a sign-in whose built-in SideStore
//                                        found no app group, as when a
//                                        signing app signed the IPA for an
//                                        Apple ID, LocalDevVPN connected
//        no-own-profile                  signed on the iPhone (-GallerySigning
//                                        iphone) by a signing app that left
//                                        Cartouche's profile out: its first
//                                        step says to sign it again with its
//                                        profile, in the place of an import
//                                        that cannot work (decision 236)
//        no-p12                          the first step of a copy a signing
//                                        app signed, I have no .p12 file
//                                        open (CartoucheNoP12, decision 183)
//        not-signed-install              the sheet's game installed but not
//                                        signed whole, with Sign again and
//                                        play
//        not-signed-start                the same, as Play signed it again
//        other-apps                      two apps installed that are not
//                                        nxnative games, an IPA the player
//                                        tried, which the System page lists
//                                        under Other installed apps
//        offline                         the player's NAS, out of reach, with
//                                        a newer build of that game in its
//                                        games folder and two games' saves
//                                        waiting for it
//        own-cover                       the sheet's game, or the first of
//                                        the player's, with a cover of the
//                                        player's own
//        paused                          the sheet's game, or the first of
//                                        the player's, paused behind the
//                                        console; on the TV (screen tv), the
//                                        game paused behind the console
//        paused-controller               the same, paused as it lost its
//                                        last controller, which the console
//                                        says (decision 166)
//        paused-saves                    the same as paused, and Quit, on
//                                        the whole console, leaves it saving
//                                        before it ends (GalleryGameSaving)
//        provisioning-refused            a sign-in for which Apple refused a
//                                        new machine for now, LocalDevVPN
//                                        connected, with the wait under way
//                                        (GalleryAppleAnswer)
//        renewal-failed                  Cartouche's renewal in its last 3
//                                        days, which failed, the network gone
//        renewal-no-liveprocess          Cartouche in its last 3 days,
//                                        LiveProcess missing from the app:
//                                        no renewal by itself, and what to
//                                        do on the System page
//        renewal-revoked                 Cartouche's renewal in its last 3
//                                        days, which failed as Apple had
//                                        revoked its certificate
//        renewal-session-expired         Cartouche's renewal in its last 3
//                                        days, which failed as Apple said
//                                        that the session SideStore renews
//                                        with had expired: the System page
//                                        and the setup ask to sign in again
//        renewal-unanswered              Cartouche's renewal in its last 3
//                                        days, which failed as this iPhone
//                                        did not answer through LocalDevVPN
//        renewing                        Cartouche renewing itself in its
//                                        last 3 days, as it came to the front
//        saves                           the saves of the sheet's game, or of
//                                        the first of the player's, and a
//                                        folder in Files as the saves folder,
//                                        which Cartouche's own sync uses
//                                        (GallerySaves)
//        start-copies                    the saves of the sheet's game, or
//                                        of the first of the player's, with
//                                        the copies nxnative made as its
//                                        last sessions started, and no saves
//                                        folder; with screen save-copies and
//                                        work saves, the saves folder holds
//                                        copies too (GallerySaves)
//        saves-newer                     the same, the newest copy of the
//                                        game's saves waiting for its update,
//                                        version 1.2.0 of the game having
//                                        written it, and this iPhone's being
//                                        1.0.0
//        saves-folder-gone               the saves folder alone in a folder of
//                                        Files that iOS no longer opens, the
//                                        games on a NAS: Cartouche asks about
//                                        it once, over the console
//                                        (GalleryGamesFolders)
//        saves-offer                     no saves folder once the first game
//                                        is over: the home offers one
//                                        (decision 178), the only work it
//                                        shows with
//        saves-waiting                   the player's Mac out of reach, as
//                                        with mac-offline, two games' saves
//                                        waiting for it for five days, which
//                                        the home says (decision 267), the
//                                        only work it does with
//        session-expired                 a sign-in whose session Apple says
//                                        has expired, before any code,
//                                        LocalDevVPN connected
//                                        (GalleryAppleAnswer)
//        setup-no-liveprocess            the setup, LiveProcess missing
//                                        from the app; with -GallerySigning
//                                        sidestore, the player's SideStore
//                                        installs Cartouche again with it
//        sidestore-quit                  a sign-in whose built-in SideStore
//                                        quit as it launched, LocalDevVPN
//                                        connected
//        sign-in-no-liveprocess          a sign-in whose built-in SideStore
//                                        could not start, LiveProcess missing
//                                        from the app, LocalDevVPN connected
//        sign-in-not-here                the setup, or the home, of a copy
//                                        whose keychain holds the Apple ID and
//                                        the certificate of another, and whose
//                                        built-in SideStore is not signed in
//        sign-in-unfinished              the setup after a sign-in that
//                                        stopped before the certificate,
//                                        the Apple ID having one made
//                                        elsewhere, with why and its report
//                                        to copy
//        signature-refused               the sheet's game's process ended as
//                                        iOS refused its signature
//                                        (CartoucheGameActions failSigning)
//        signed-elsewhere                the IPA for an Apple ID, signed by a
//                                        signing app without its app group,
//                                        which cannot sign in
//        signing-no-own-profile          signed on the iPhone (-GallerySigning
//                                        iphone) by a signing app that put no
//                                        profile in Cartouche: the import of
//                                        a certificate, which the setup
//                                        refused, with where the right file
//                                        is (decision 236)
//        signing-password-needed         the same, Cartouche's profile in
//                                        it, for a .p12 that has a password,
//                                        none typed
//        signing-profile-file            the same, for a profile
//                                        (.mobileprovision) chosen in the
//                                        certificate's place
//        signing-wrong-password          the same, for a .p12 whose password
//                                        is not the one typed
//        smb-no-guests                   on Add a shared folder (screen
//                                        storage-smb), the NAS refusing a
//                                        guest, without a user name
//        smb-refused                     on Add a shared folder (screen
//                                        storage-smb), the NAS refusing the
//                                        user name or the password the
//                                        player signed in with
//        start-not-installed             Play on the sheet's game, which the
//                                        player deleted in Files
//                                        (CartoucheGameActions isStillThere)
//        starting                        on the TV (screen tv), the game
//                                        starting
//        tailscale                       Tailscale connected on this iPhone,
//                                        away from home: no Mac nearby on
//                                        Add your Mac (screen storage-mac)
//        tailscale-turned-off            Tailscale turned off half an hour
//                                        ago by LocalDevVPN, which Cartouche
//                                        connected to renew itself: the
//                                        console's top bar says so
//        stopped-newer-ios               the sheet's game's process ended as
//                                        this iOS lacks something it needs
//                                        (CartoucheGameActions
//                                        stoppedOnError)
//        stopped-on-error                the sheet's game's process ended on
//                                        another error (CartoucheGameActions
//                                        stoppedOnError)
//        stretch                         the game's settings with Stretch the
//                                        picture turned on, Cartouche's own
//                                        among nxnative's (GallerySettings)
//        too-many                        Apple refused the sign-in for too
//                                        many requests, with the wait under
//                                        way
//        tunnel-never                    signed in through WireGuard, whose
//                                        tunnel has never worked on this
//                                        copy, as the Cartouche Installer
//                                        registered the iPhone: the guide's
//                                        first step stays open, and the
//                                        home's banner brings the player
//                                        back to the tunnel (decision 239)
//        update                          a new version of Cartouche on offer,
//                                        over the console, or on the System
//                                        page (screen system); the update-*
//                                        works too (GalleryUpdates)
//        update-no-liveprocess           the update of Cartouche to 0.4.0,
//                                        failed as LiveProcess is missing
//                                        from the app
//        update-revoked                  the update of Cartouche to 0.4.0,
//                                        failed as Apple had revoked the
//                                        certificate of its signature
//        update-session-expired          the update of Cartouche to 0.4.0,
//                                        failed as Apple said that the
//                                        session SideStore asks it with had
//                                        expired
//        update-signature                the update of Cartouche to 0.4.0,
//                                        stopped before SideStore as the
//                                        version in the source does not
//                                        carry the project's signature
//        update-tunnel                   the update of Cartouche to 0.4.0,
//                                        failed with the tunnel down: the
//                                        card leads to the tunnel's page,
//                                        and the update starts again by
//                                        itself once it is up, which its
//                                        UI test has happen in the
//                                        background (decision 240)
//        updated                         Cartouche opening after an update
//                                        started from it, from 0.2.0 to the
//                                        gallery's own version (project.yml),
//                                        which What's new shows as Cartouche
//                                        does
//        vpn-wait                        the sign-in waiting for LocalDevVPN
//        whats-new                       What's new over the console, as
//                                        after an update to the newest
//                                        version the gallery carries notes
//                                        for (app/releases)
//        whats-new-several               the same, to the newest two,
//                                        scrolled to where the older one's
//                                        notes begin
//      -GalleryOrientation landscape     the gallery turns itself sideways,
//                                        as a game does; the simulator
//                                        stays upright
//      -GalleryReady <scenario>          once the screen has settled, the
//                                        gallery writes
//                                        tmp/ready-<scenario>.json in its
//                                        container (Ready below)
//      -GalleryReadyWithIOS 1            once iOS's notification service
//                                        has answered the gallery too, which
//                                        a simulator that has just booted
//                                        does minutes later (uitests.sh)
//      -GalleryCategory <category>       where the screen opens, one of these:
//        <a section of nxnative's>       on a game's settings, that section,
//                                        such as Controls
//        <the name of a work>            on the licences (screen licences),
//                                        that work's
//        cartouche.saves                 on a game's settings, its cloud
//                                        saves
//        cloud                           on the System page, the page
//                                        scrolled down to Cartouche Cloud
//        consoleFiles                    on the System page, the page
//                                        scrolled down to the console's files
//        controller                      on the System page, the page
//                                        scrolled down to While a game runs,
//                                        on its pause for the controller
//        device                          on the System page, the page
//                                        scrolled down to this iPhone
//        dumps                           on how to name the games (screen
//                                        storage-names), the page down to
//                                        Cartouche Builder's dumps folder
//        installed                       on the home, the shelf filtered to
//                                        the games installed, with games not
//                                        installed besides, as with work
//                                        cloud-games (CartoucheHomeFilter)
//        manage                          on the sheet, the sheet opened on
//                                        the game's management
//        otherApps                       on the System page, the page
//                                        scrolled down to Other installed
//                                        apps (work other-apps)
//        notInstalled                    on the home, the same, filtered to
//                                        the games not installed
//        nightly                         on the Mac's builds (screen
//                                        mac-builds), down to the nightly
//                                        build; on the System page, the
//                                        page scrolled down to Renew every
//                                        night; on the setup, the page at
//                                        its end, on that step
//        requirements                    on a game's sheet, what the game
//                                        needs, opened on each need
//        playing                         on the System page, the page
//                                        scrolled down to While a game runs
//        reset                           on the System page, the page at its
//                                        end, on Reset Cartouche
//        results                         on a game's sheet, the testers'
//                                        results, what they wrote in French
//                                        as the iPhone translates it
//        saves                           on how to name the games (screen
//                                        storage-names), the page down to
//                                        the saves folder
//        signature                       on the System page, the page
//                                        scrolled down to its signature
//        tailscale                       on the Storage page or Renew every
//                                        night (screen nightly), the page
//                                        scrolled down to Tailscale
//        update                          on the System page, the page
//                                        scrolled down to its updates
//
//  The UI tests (launcher/Gallery/UITests) open the whole console, as
//  Cartouche shows it, and drive it (GalleryTesting.swift):
//
//      -GalleryScreen root               the console with the System page
//                                        over it, as Cartouche's root view
//      -GalleryTest 1                    a clean start, the IPA the Files
//                                        picker offers, and the watch on
//                                        the main thread
//      -GalleryPairing 1                 the pairing file without the rest
//                                        of the setup, to sign in
//      -GalleryHoldMainThread 1.5        the main thread held once, for
//                                        that many seconds, which the
//                                        watch must see
//      -GalleryKeyboard 1                for a test that types: the
//                                        keyboard shown and put away once,
//                                        before the watch counts
//      -GalleryTurns 1                   for a test that turns the iPhone:
//                                        UIKit's animations off, so that it
//                                        turns at once
//      -GalleryShortcut <title ID>       Siri asks for that game as the
//                                        gallery opens, before its console
//                                        shows
//      -GalleryShortcutOnPost <title ID> Siri asks for that game each time
//                                        a test posts GalleryShortcut.posted
//      -GalleryTestName <name>           the test's, which the watch writes
//                                        down as the gallery starts
//

import SwiftUI

struct GalleryScenario {
    var screen = "games"
    /// nil: the whole screen of the simulator.
    var size: CGSize?
    var insets = EdgeInsets()
    /// nil: regular from 600 points wide, as an unfolded Duo is.
    var widthClass: UserInterfaceSizeClass?
    var owned: [String] = []
    var setupDone = false
    var controller = false
    var sheet: String?
    var work: String?
    var landscape = false
    /// The name of the file that says the screen has settled.
    var ready: String?
    /// Whether it waits for iOS's notification service to answer too.
    var readyWithIOS = false
    var category: String?
    /// "iphone" or "installer": signed with the player's own certificate.
    var signing: String?
    /// The end of iOS's name for the player's text size; nil: the
    /// simulator's, iOS's default.
    var textSize: String?

    static func fromArguments() -> GalleryScenario {
        let defaults = UserDefaults.standard
        var scenario = GalleryScenario()
        if let screen = defaults.string(forKey: "GalleryScreen") { scenario.screen = screen }
        let width = defaults.double(forKey: "GalleryWidth")
        let height = defaults.double(forKey: "GalleryHeight")
        if width > 0, height > 0 { scenario.size = CGSize(width: width, height: height) }
        let insets = (defaults.string(forKey: "GalleryInsets") ?? "").split(separator: ",").compactMap { Double($0) }
        if insets.count == 4 {
            scenario.insets = EdgeInsets(top: insets[0], leading: insets[1], bottom: insets[2], trailing: insets[3])
        }
        switch defaults.string(forKey: "GalleryWidthClass") {
        case "compact": scenario.widthClass = .compact
        case "regular": scenario.widthClass = .regular
        default: break
        }
        scenario.owned = (defaults.string(forKey: "GalleryOwned") ?? "").split(separator: ",").map(String.init)
        scenario.setupDone = defaults.bool(forKey: "GallerySetup")
        scenario.controller = defaults.bool(forKey: "GalleryController")
        scenario.sheet = defaults.string(forKey: "GallerySheet")
        scenario.work = defaults.string(forKey: "GalleryWork")
        scenario.landscape = defaults.string(forKey: "GalleryOrientation") == "landscape"
        scenario.ready = defaults.string(forKey: "GalleryReady")
        scenario.readyWithIOS = defaults.bool(forKey: "GalleryReadyWithIOS")
        scenario.category = defaults.string(forKey: "GalleryCategory")
        scenario.signing = defaults.string(forKey: "GallerySigning")
        scenario.textSize = defaults.string(forKey: "GalleryTextSize")
        return scenario
    }

    /// The title IDs of the player's games.
    var ownedTitles: [String] { owned.map { item in String(item.prefix { $0 != ":" }) } }

    /// The certificate the player chose and the password they typed, in a
    /// Cartouche signed on the iPhone, for an import that the setup refused
    /// as the scenario's work says (works signing-…): the import's page, and
    /// the guide's and the setup's step, say why.
    var signingTrial: (certificate: Data, password: String)? {
        switch work {
        case "signing-wrong-password", "signing-no-own-profile": return (Self.standInPKCS12, "cartouche")
        case "signing-password-needed": return (Self.standInPKCS12, "")
        case "signing-profile-file": return (Self.standInProfile, "cartouche")
        default: return nil
        }
    }

    /// The first bytes of a .p12, as iOS reads them: a SEQUENCE whose first
    /// value is the INTEGER 3, its version (RFC 7292); no key, no
    /// certificate.
    static let standInPKCS12 = Data([0x30, 0x82, 0x01, 0x00, 0x02, 0x01, 0x03] + [UInt8](repeating: 0, count: 253))

    /// A provisioning profile for the gallery's team, a year from expiring:
    /// its property list, in the CMS envelope's place.
    static let standInProfile: Data = {
        let plist: [String: Any] = ["Name": "Gallery", "TeamIdentifier": ["GALLERY123"],
                                    "ExpirationDate": Date(timeIntervalSinceNow: 365 * 86_400), "DeveloperCertificates": [Data]()]
        let xml = (try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)) ?? Data()
        // A CMS envelope's first bytes: a SEQUENCE, then signedData's OID.
        return Data([0x30, 0x80, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07, 0x02]) + xml
    }()

    /// The checks of this iPhone that minimuxer failed, LocalDevVPN
    /// connected, by work: SideStore's
    /// kind of error, minimuxer's reason and the library's words behind it,
    /// the kind of pairing file minimuxer loaded (app/patches/sidestore/0022)
    /// and minimuxer's sentence.
    static let deviceChecks: [String: (kind: String, reason: String, detail: String?, pairingKind: String, sentence: String)] = [
        // A Lockdown pairing file, from iOS 26.4, without an IPsec interface.
        "device-no-ipsec": ("invalidVPN", "noIPsec", nil, "lockdown",
                            "utun is present but no ipsec/IKEv2 interface found — LocalDevVPN may not support the lockdown protocol on iOS 26.4+"),
        // A pairing file this iPhone refused at the handshake.
        "device-handshake": ("invalidPairingFile", "handshake", "reset", "rppairing",
                             "Handshake failed: Connection reset by peer (os error 54)"),
        // The tunnel up, and this iPhone not answering on its port.
        "device-port-closed": ("invalidVPN", "portClosed", nil, "rppairing",
                               "VPN tunnel iface is up and tunnel peer IP 10.7.0.1 is known, but TCP port poll failed — device may be unreachable on this interface"),
    ]

    /// The player's games that nxnative.json does not have: title ID and
    /// name.
    var unknownGames: [(titleId: String, name: String)] {
        owned.compactMap { item in
            guard let colon = item.firstIndex(of: ":") else { return nil }
            return (String(item[..<colon]), String(item[item.index(after: colon)...]))
        }
    }

    /// The name of the player's game of TITLEID.
    func name(of titleId: String) -> String? {
        unknownGames.first { $0.titleId == titleId }?.name ?? CartoucheCatalog.shared.game(titleId: titleId)?.name
    }

    /// What the signature of the player's own certificate gives Cartouche,
    /// as a signing app on the iPhone signs it: every entitlement of the
    /// profile, its keychain pattern as it is, which gives the games no
    /// keychain group; work iml-left-out: without Increased Memory Limit,
    /// which the profile allows; iml-not-in-profile: a profile that allows
    /// neither; no-own-profile: none, the profile left out. The Cartouche
    /// Installer signs every group in.
    var ownSignature: CartoucheOwnSignature? {
        let team = "GALLERY123"
        let memory = CartoucheOwnSignature.memoryEntitlement
        let keychain = CartoucheOwnSignature.keychainEntitlement
        let profile: [String: Any] = [memory: true, keychain: [team + ".*"]]
        switch (signing, work) {
        // A Cartouche whose profile was left out has no signature to read
        // (CartoucheOwnSignature.current), as app.opened's ownProfile tells.
        case ("iphone"?, "no-own-profile"?):
            return nil
        case ("iphone"?, "iml-left-out"?):
            return CartoucheOwnSignature(signed: [keychain: [team + ".*"]], profile: profile, team: team)
        case ("iphone"?, "iml-not-in-profile"?):
            return CartoucheOwnSignature(signed: [keychain: [team + ".io.github.clabeuhtegrite.cartouche"]],
                                         profile: [keychain: [team + ".io.github.clabeuhtegrite.cartouche"]], team: team)
        case ("iphone"?, _):
            return CartoucheOwnSignature(signed: profile, profile: profile, team: team)
        case ("installer"?, _):
            return CartoucheOwnSignature(signed: [memory: true, keychain: CartoucheOwnSignature.gameKeychainGroups(team: team)],
                                         profile: profile, team: team)
        default:
            return nil
        }
    }
}
