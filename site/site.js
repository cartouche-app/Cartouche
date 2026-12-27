(function () {
    "use strict";

    var root = document.documentElement;
    var $ = function (selector, scope) { return (scope || document).querySelector(selector); };
    var $$ = function (selector, scope) { return Array.prototype.slice.call((scope || document).querySelectorAll(selector)); };
    var reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

    // An image IGDB does not give, offline or blocked: the label Cartouche
    // draws under it stays, as in the app. Covers fade in once they arrive.
    document.addEventListener("error", function (e) {
        if (e.target.tagName === "IMG") e.target.classList.add("is-missing");
    }, true);
    document.addEventListener("load", function (e) {
        if (e.target.tagName === "IMG") e.target.classList.add("is-in");
    }, true);

    // What the page holds as JSON, the texts and the games the screens are
    // drawn from: they are written as HTML, where a "<" of theirs shows as
    // one, and opens no element.
    function data(selector) { return JSON.parse($(selector).textContent.replace(/</g, "&lt;")); }

    // The texts the screens show, by key, each in French, English, Spanish
    // and German: those of the site's catalog under "screens." (Site.xcstrings),
    // which the publication puts in #words (tools/words.py).
    var WORDS = data("#words");
    // A text in the four languages, with its VALUES in place of its {name}:
    // the page shows the one of <html data-lang>. A value is the same in each
    // language, or one per language, as a number is written.
    function t(key, values) {
        var texts = WORDS[key].map(function (text, i) {
            return text.replace(/\{(\w+)\}/g, function (all, name) {
                var value = values[name];
                return Array.isArray(value) ? value[i] : value;
            });
        });
        if (texts[1] === texts[0] && texts[2] === texts[0] && texts[3] === texts[0]) return texts[0];
        return '<span lang="fr">' + texts[0] + '</span><span lang="en">' + texts[1] + '</span><span lang="es">' + texts[2] + '</span><span lang="de">' + texts[3] + "</span>";
    }
    // A label in the four languages, as an element's attributes: the page's
    // script gives aria-label the one of <html data-lang> (applyLang).
    function label(key) {
        var texts = WORDS[key];
        return ' data-label-fr="' + texts[0] + '" data-label-en="' + texts[1] + '" data-label-es="' + texts[2] + '" data-label-de="' + texts[3] + '" aria-label="' + texts[1] + '"';
    }
    function ic(name, cls) {
        return '<svg class="ic' + (cls ? " " + cls : "") + '" aria-hidden="true" focusable="false"><use href="#i-' + name + '"/></svg>';
    }
    function glyph(inner) { return '<i class="uglyph" aria-hidden="true"><b>' + inner + "</b></i>"; }
    var MENU = '<i class="uglyph" aria-hidden="true">' + ic("menu") + "</i>";

    var GAMES = data("#games");
    var BY_ID = {};
    GAMES.forEach(function (g) { BY_ID[g.id] = g; });
    // The player's games, by name as the home has them: installed, or in
    // the games folder (Celeste).
    var OWNED = GAMES.filter(function (g) { return g.status === "ready" || g.status === "stored"; });
    var FIRST = OWNED.indexOf(BY_ID.mk8d);
    var SERVER = "NAS";
    var PLATFORM = { "switch": "Switch", "switch2": "Switch 2" };
    // CartoucheText.genre and CartoucheTheme.symbol(genre:): "other" has a
    // symbol and no name.
    var GENRE = {
        racing: { icon: "flag", name: "screens.racing" },
        simulation: { icon: "building", name: "screens.simulation" },
        action: { icon: "bolt", name: "screens.action" },
        other: { icon: "gamepad" }
    };
    var STATUS = {
        ready: { icon: "check", color: "var(--ready)", label: "screens.ready" },
        stored: { icon: "drive", color: "var(--stored)", label: "screens.inStorage" },
        iphone: { icon: "iphone", color: "var(--ready)", label: "screens.onIphone" },
        mac: { icon: "laptop", color: "var(--mac)", label: "screens.onMac" },
        paused: { icon: "pause", color: "var(--pink)", label: "screens.paused" },
        done: { icon: "check", color: "var(--ready)", label: "screens.done" },
        active: { icon: "check", color: "var(--ready)", label: "screens.active" },
        nightly: { icon: "check", color: "var(--ready)", label: "screens.nightlyOn" }
    };

    // IGDB's images, by the IDs of catalog/covers.json, as Cartouche loads
    // them (CartoucheCoverStore): nothing of them is kept in this repository.
    var IGDB = "https://images.igdb.com/igdb/image/upload/";
    function igdb(size, id) { return IGDB + size + "/" + id + ".jpg"; }

    function status(kind) {
        var s = STATUS[kind];
        return '<span class="ustat" style="--c:' + s.color + '">' + ic(s.icon) + t(s.label) + "</span>";
    }
    function statusbar() {
        return '<div class="statusbar" aria-hidden="true"><span>9:41</span><span class="statusbar__icons">' +
            ic("signal", "ic--signal") + ic("wifi", "ic--wifi") + ic("battery", "ic--battery") + "</span></div>";
    }
    function chips(g, kind) {
        var genre = GENRE[g.genre];
        return '<span class="uchip">' + PLATFORM[g.platform] + "</span>" +
            (genre.name ? '<span class="umeta">' + ic(genre.icon) + t(genre.name) + "</span>" : "") + (kind ? status(kind) : "");
    }

    // The stage of a screen: the artwork of the game in focus, blurred at
    // the top. The others' load when the focus comes to them.
    function stage(games, focusId) {
        return '<div class="stage" aria-hidden="true">' + games.map(function (g) {
            var on = g.id === focusId;
            return "<img " + (on ? "src" : "data-src") + '="' + igdb("t_screenshot_med", g.artwork) + '" alt="" decoding="async" loading="lazy" data-art="' + g.id + '"' + (on ? ' class="is-on"' : "") + ">";
        }).join("") + "</div>";
    }
    var DASH = '<svg class="dash" viewBox="0 0 100 147" preserveAspectRatio="none" aria-hidden="true"><rect x=".8" y=".8" width="98.4" height="145.4" rx="8" fill="none" stroke="rgba(255,255,255,.38)" stroke-width="1.6" stroke-dasharray="6 4.5"/></svg>';

    // A game's cartridge: the label Cartouche draws for it (CartoucheLabelArt),
    // and over it the game's cover from IGDB once it has loaded.
    function cartridge(g, o) {
        var sizes = o.sizes || "auto, 120px";
        return '<span class="art" aria-hidden="true"><i class="art__band"></i>' + ic(GENRE[g.genre].icon, "art__sym") +
            '<b class="art__plat">' + PLATFORM[g.platform] + '</b><b class="art__name">' + g.name + "</b></span>" +
            '<img src="' + igdb("t_cover_big", g.cover) + '" srcset="' + igdb("t_cover_small", g.cover) + " 90w, " + igdb("t_cover_big", g.cover) + " 264w, " +
            igdb("t_cover_big_2x", g.cover) + ' 528w" sizes="' + sizes + '" alt="" decoding="async"' +
            (o.eager ? (o.priority ? ' fetchpriority="high"' : "") : ' loading="lazy"') + ">";
    }
    function tile(g, o) {
        var focused = o.focused, tag = o.interactive ? "button" : "span";
        var attrs = o.interactive ? ' type="button" aria-label="' + g.name + '"' + (focused ? ' aria-current="true"' : "") : ' aria-hidden="true"';
        return "<" + tag + ' class="tile' + (focused ? " is-focused" : "") + '" data-game="' + g.id + '" style="--glow:' + g.light + ";--a:" + g.light + ";--b:" + g.dark + '"' + attrs + ">" +
            cartridge(g, o) + (o.paused ? '<i class="tile__badge" aria-hidden="true">' + ic("pausebars") + "</i>" : "") + "</" + tag + ">";
    }
    function outline(icon, label) {
        return '<span class="tile tile--outline" aria-hidden="true">' + DASH + '<span class="tile__out">' + ic(icon) + "<span>" + label + "</span></span></span>";
    }

    var DOCK = [
        { icon: "grid", key: glyph("Y"), label: "screens.allGames", href: "#console" },
        { icon: "import", key: "", label: "screens.import", href: "#storage" },
        { icon: "cpu", key: MENU, label: "screens.system", href: "#system" }
    ];
    function dock(where, links) {
        return '<span class="dock dock--' + where + ' glass">' + DOCK.map(function (d) {
            var open = links ? '<a class="dock__item" href="' + d.href + '">' : '<span class="dock__item">';
            var close = links ? "</a>" : "</span>";
            if (where === "top") return open + (d.key || ic(d.icon)) + t(d.label) + close;
            return open + ic(d.icon) + '<span class="dock__label">' + d.key + t(d.label) + "</span>" + close;
        }).join("") + "</span>";
    }

    // The game in focus on the home: its name on one line, as the app
    // shrinks it to fit, its badges, play time and size, and its actions.
    function focusInfo(g, o) {
        var paused = o.pausedId === g.id, stored = g.status === "stored";
        var stats = stored
            ? "<span>" + ic("drive") + t(g.stored) + "</span>"
            : "<span>" + ic("clock") + t(g.time) + "</span><span>" + ic("iphone") + t(g.size) + "</span>";
        var note = paused ? t("screens.pausedBehindCartoucheWhere")
            : stored ? t("screens.itsIpaIsIn") : "";
        var open = function (href, cls) { return o.links ? '<a class="ubtn ' + cls + '" href="' + href + '">' : '<span class="ubtn ' + cls + '">'; };
        var close = o.links ? "</a>" : "</span>";
        var actions;
        if (paused) {
            actions = '<button type="button" class="ubtn ubtn--primary" data-resume>' + glyph("A") + t("screens.resume") + "</button>" +
                '<span class="ubtn glass">' + ic("stop") + t("screens.quit") + "</span>" +
                '<span class="ubtn glass ubtn--round" aria-hidden="true">' + glyph("X") + "</span>";
        } else if (stored) {
            actions = open("#storage", "ubtn--primary") + glyph("A") + t("screens.installFrom", { server: SERVER }) + close +
                '<span class="ubtn glass ubtn--round" aria-hidden="true">' + glyph("X") + "</span>";
        } else {
            actions = open("#pause", "ubtn--primary") + glyph("A") + t("screens.play") + close +
                open("#sheet", "glass") + glyph("X") + t("screens.details") + close;
        }
        return '<h3 class="focus__title" style="--len:' + g.name.length + '">' + g.name + "</h3>" +
            '<div class="focus__chips">' + chips(g, paused ? "paused" : g.status) + "</div>" +
            '<div class="focus__stats">' + stats + "</div>" + (note ? '<p class="focus__note">' + note + "</p>" : "") +
            '<div class="focus__actions">' + actions + "</div>";
    }

    // Beside the sheet of the game in focus (o.split, on the iPad), the home
    // leaves out the game in focus, which the sheet describes in full, and
    // the iPad's stage, status bar and home indicator.
    function home(o) {
        var games = o.games, g = games[o.index];
        return '<div class="ui home' + (o.pausedId ? " home--paused" : "") + (o.split ? " home--split" : "") + '">' +
            (o.split ? "" : stage(games, g.id) + statusbar()) +
            '<div class="home__bar"><span class="mark" aria-hidden="true"><i></i><b>Cartouche</b></span>' +
            '<span class="upill glass" aria-hidden="true">' + ic("gamepad") + "</span>" + dock("top", o.links) + "</div>" +
            '<div class="home__main"><p class="home__label">' + t("screens.myLibrary") + "</p>" +
            '<div class="shelf"><div class="track" style="--i:' + o.index + ";--n:" + (games.length + 2) + '">' +
            games.map(function (x, i) {
                return tile(x, { focused: i === o.index, interactive: o.interactive, paused: o.pausedId === x.id, eager: o.eager, priority: o.eager && i === o.index, sizes: o.sizes });
            }).join("") +
            outline("import", t("screens.importAGame")) + outline("grid", t("screens.allGames")) + "</div></div>" +
            (o.split ? "" : '<div class="focus" data-focus>' + focusInfo(g, o) + "</div>") + "</div>" +
            dock("bottom", o.links) +
            (o.island ? '<i class="island"></i>' : "") + (o.split ? "" : '<i class="indicator"></i>') + "</div>";
    }

    // A game's sheet: Play and its settings for an installed game, Install
    // for one in the games folder; its play time and size; what it needs.
    // Beside the console (o.split, on the iPad), it has no OK, the iPad's
    // stage and status bar are behind it, and it says iPad for iPhone.
    function sheet(g, o) {
        o = o || {};
        var stored = g.status === "stored", split = o.split;
        var actions = stored
            ? '<span class="ubtn ubtn--primary ubtn--wide">' + ic("download") + t("screens.installFrom", { server: SERVER }) + "</span>" +
              '<span class="ubtn glass ubtn--wide ubtn--slim">' + ic("import") + t("screens.importAnotherCopy") + "</span>"
            : '<span class="ubtn ubtn--primary ubtn--wide">' + ic("play") + t("screens.play") + "</span>" +
              '<span class="ubtn glass ubtn--wide ubtn--slim">' + ic("sliders") + t("screens.gameSettings") + "</span>";
        var stats = stored
            ? '<div class="urow"><span class="urow__main">' + t("screens.inServer", { server: SERVER }) + '</span><span class="urow__val">' + t(g.stored) + "</span></div>"
            : '<div class="urow"><span class="urow__main">' + t("screens.playTime") + "<small>" + t(g.sessions) + '</small></span><span class="urow__val">' + t(g.time) + "</span></div>" +
              '<div class="urow"><span class="urow__main">' + (split ? t("screens.onThisIpad") : t("screens.onThisIphone")) + "<small>" + t(g.detail) + '</small></span><span class="urow__val">' + t(g.size) + "</span></div>";
        return '<div class="ui sheet' + (split ? " split-sheet" : "") + '">' +
            (split ? "" : stage([g], g.id) + statusbar() + '<span class="okbtn glass" aria-hidden="true">OK</span>') +
            '<div class="sheet__body"><div class="sheet__head"><span class="tile sheet__tile" style="--a:' + g.light + ";--b:" + g.dark + '" aria-hidden="true">' + cartridge(g, { sizes: "auto, 80px" }) + "</span>" +
            '<div><h3 class="sheet__title">' + g.name + '</h3><div class="sheet__chips">' + chips(g) + "</div>" +
            '<div class="sheet__status">' + status(g.status) + "</div></div></div>" + actions +
            '<p class="ugroup">' + t("screens.playTimeAndSize") + '</p><div class="ucard">' + stats + "</div>" +
            '<div class="ucard"><div class="urow"><span class="ustat" style="--c:var(--ready)">' + ic("check") + '</span><span class="urow__main">' +
            (split ? t("screens.thisIpadHasWhat") : t("screens.thisIphoneHasWhat")) + "</span>" + ic("chevron", "urow__chev") + "</div></div>" +
            (stored ? "" : '<div class="ucard"><div class="urow urow--danger">' + ic("trash") + '<span class="urow__main">' + t("screens.uninstall") + "</span></div></div>") +
            "</div>" + (split ? "" : '<i class="island"></i><i class="indicator"></i>') + "</div>";
    }

    // The iPad in landscape (CartoucheArrangement): the console and the sheet
    // of the game in focus, each in half the screen, on one stage.
    function ipadStatusbar() {
        return '<div class="statusbar" aria-hidden="true"><span>' + t("screens.clock") + '<span class="statusbar__date">' + t("screens.date") + "</span></span>" +
            '<span class="statusbar__icons">' + ic("wifi", "ic--wifi") + ic("battery", "ic--battery") + "</span></div>";
    }
    function ipad(index) {
        var g = OWNED[index];
        return '<div class="ui ipad">' + stage(OWNED, g.id) + ipadStatusbar() +
            '<div class="ipad__half ipad__home">' + home({ games: OWNED, index: index, interactive: true, split: true, sizes: "auto, 170px" }) + "</div>" +
            '<div class="ipad__half ipad__sheet" data-ipad-sheet>' + sheet(g, { split: true }) + "</div>" +
            '<i class="indicator"></i></div>';
    }

    function scaleText(s) {
        var w = Math.round(1280 * s / 100), h = Math.round(720 * s / 100);
        return t("screens.renderSize", { width: w, height: h, scale: s });
    }
    function settings(g) {
        var pick = function (key) { return '<span class="upick">' + t(key) + ic("updown") + "</span>"; };
        return '<div class="ui sheet">' + stage([g], g.id) + statusbar() +
            '<p class="navtitle">' + t("screens.gameSettings") + '</p><span class="okbtn glass" aria-hidden="true">OK</span>' +
            '<div class="sheet__body"><p class="settings__intro">' + t("screens.theSettingsPlayStarts") + "</p>" +
            '<div class="tabs" aria-hidden="true"><span class="tab is-on">' + ic("gamepad") + t("screens.game") + '</span><span class="tab">' + ic("dpad") + t("screens.controls") +
            '</span><span class="tab">' + ic("gauge") + t("screens.performance") + '</span><span class="tab">' + ic("cloud") + t("screens.saves") + "</span></div>" +
            '<div class="ucard">' +
            '<div class="urow"><span class="urow__main">' + t("screens.frameRate") + "</span>" + pick("screens.fps60") + "</div>" +
            '<div class="urow urow--stack"><span class="urow__main">' + t("screens.renderScale") + "</span>" +
            '<div class="uscale"><input class="uslider" type="range" min="50" max="100" step="5" value="85" data-scale' + label("screens.renderScale") + '>' +
            '<div class="uscale__legend"><span>50' + t("screens.percentSign") + "</span><output data-scale-out>" + scaleText(85) + "</output><span>100" + t("screens.percentSign") + "</span></div></div></div>" +
            '<div class="urow"><span class="urow__main">' + t("screens.consoleMode") + "</span>" + pick("screens.handheld") + "</div>" +
            '<div class="urow"><span class="urow__main">' + t("screens.upscaling") + ic("info", "uinfo") + "</span>" + pick("screens.standard") + "</div>" +
            '<div class="urow"><span class="urow__main">' + t("screens.gameLanguage") + "</span>" + pick("screens.english") + "</div>" +
            '<div class="urow"><span class="urow__main">' + t("screens.picture") + ic("info", "uinfo") + "</span>" + pick("screens.fit") + "</div>" +
            '<div class="urow"><span class="urow__main">' + t("screens.frameRateCounter") + '</span><span class="uswitch" aria-hidden="true"></span></div>' +
            "</div>" +
            '<div class="ucard"><div class="urow"><span class="urow__main ulink">' + t("screens.resetToTestedDefaults") + "</span></div></div>" +
            '</div><i class="island"></i><i class="indicator"></i></div>';
    }

    function system() {
        return '<div class="ui sheet">' + stage([], null) + statusbar() + '<span class="okbtn glass" aria-hidden="true">OK</span>' +
            '<div class="sheet__body"><h3 class="bigtitle">' + t("screens.system") + "</h3>" +
            '<div class="ucard"><div class="urow">' + ic("checklist", "ublue") + '<span class="urow__main">' + t("screens.setup") + "</span>" + status("done") + ic("chevron", "urow__chev") + "</div></div>" +
            '<div class="ucard"><div class="urow">' + ic("drive", "ublue") + '<span class="urow__main">' + t("screens.storage") + '</span><span class="urow__val">' + SERVER + "</span>" + ic("chevron", "urow__chev") + "</div></div>" +
            '<p class="ugroup">' + t("screens.whileAGameRuns") + "</p>" +
            '<div class="ucard"><div class="urow"><span class="urow__main">' + t("screens.keepCartoucheOpenBehind") + '</span><span class="uswitch uswitch--on" aria-hidden="true"></span></div></div>' +
            '<p class="ufoot">' + t("screens.theHomeButtonOver") + "</p>" +
            '<p class="ugroup">' + t("screens.signature") + "</p>" +
            '<div class="ucard"><div class="urow"><span class="urow__main">' + t("screens.expires") + '</span><span class="urow__val">' + t("screens.expiryDate") + "</span></div>" +
            '<div class="urow"><span class="urow__main">' + t("screens.daysLeft") + '</span><span class="urow__val">6</span></div>' +
            '<div class="urow">' + ic("refresh", "ublue") + '<span class="urow__main ulink">' + t("screens.renewNow") + "</span></div></div>" +
            '<p class="ugroup">' + t("screens.automaticRenewal") + "</p>" +
            '<div class="ucard"><div class="urow">' + ic("moon", "ublue") + '<span class="urow__main">' + t("screens.renewEveryNight") + "</span>" + status("nightly") + ic("chevron", "urow__chev") + "</div>" +
            '<div class="urow"><span class="urow__main">' + t("screens.expiryAlerts") + '</span><span class="urow__val">' + t("screens.alertsOn") + "</span></div></div>" +
            '</div><i class="island"></i><i class="indicator"></i></div>';
    }

    // Cartouche Cloud's page, from System, on an iPhone linked to an
    // account (CartoucheCloudPage.swift): its games with their covers, one
    // being built, at its fifth step of six with the four phases of the build
    // of the game itself (#290), and one built, to install, then the ways to
    // the site, where the screen ends, above the home indicator. It shows the
    // page scrolled past the account's credits: the site says no price
    // (site/tests).
    function cloud() {
        var building = BY_ID.sword, built = BY_ID.cuphead;
        var track = [1, 2, 3, 4, 5, 6].map(function (n) { return n < 5 ? '<i class="is-done"></i>' : n === 5 ? '<i class="is-on"></i>' : "<i></i>"; }).join("");
        var head = function (g, color, state) {
            return '<div class="ucloud__head">' + mcover(g) + '<p><b>' + g.name + '</b><span class="ucloud__state" style="--c:' + color + '">' + state + "</span></p></div>";
        };
        // Done, under way, then next, as the page marks each phase.
        var phase = function (at, name, detail, done) {
            return '<li class="uphase uphase--' + at + '"><i aria-hidden="true"></i><p><span>' + t(name) + "</span>" + (detail ? "<small>" + detail + "</small>" : "") +
                (done ? '<span class="uphase__bar" aria-hidden="true"><i style="--p:' + done + '%"></i></span>' : "") + "</p></li>";
        };
        var phases = '<div class="uphases"><p class="uphases__head">' + t("screens.whereTheBuildIs") + "</p><ul>" +
            phase("done", "screens.preparingTheGamesFiles", "5 min") +
            phase("now", "screens.compilingShadersForThe",
                t("screens.shadersProgress"), 42) +
            phase("next", "screens.buildingTheApp") +
            phase("next", "screens.packingTheIpa") + "</ul></div>";
        return '<div class="ui sheet">' + stage([], null) + statusbar() + '<p class="navtitle">Cartouche Cloud</p>' +
            '<div class="sheet__body"><p class="ugroup">' + t("screens.yourGames") + "</p>" +
            '<div class="ucard"><div class="urow urow--stack">' + head(building, "var(--link)", t("screens.beingBuilt")) +
            '<div class="utrack" aria-hidden="true">' + track + "</div>" +
            '<span class="ucloud__step">' + t("screens.cloudStep") + "</span>" +
            phases + "</div>" +
            '<div class="urow urow--stack">' + head(built, "var(--ready)", t("screens.built")) +
            '<span class="ucloud__note">' + t("screens.keptUntil") + "</span></div>" +
            '<div class="urow">' + ic("cloud", "ublue") + '<span class="urow__main ulink">' + t("screens.install") + '</span><span class="urow__val">' + t("screens.builtSize") + "</span></div></div>" +
            '<p class="ufoot">' + t("screens.youGetAnEmail") + "</p>" +
            '<div class="ucard"><div class="urow">' + ic("globe", "ublue") + '<span class="urow__main ulink">' + t("screens.yourGamesOnThe") + "</span></div>" +
            '<div class="urow">' + ic("globe", "ublue") + '<span class="urow__main ulink">' + t("screens.yourAccountOnThe") + "</span></div></div>" +
            '</div><i class="island"></i><i class="indicator"></i></div>';
    }

    // All games: the player's first, then those nxnative plays on the
    // iPhone, then the others, each by name, as the app sorts them.
    function library() {
        var rank = function (g) { return g.status === "ready" || g.status === "stored" ? 0 : g.catalog === "iphone" ? 1 : 2; };
        var games = GAMES.slice().sort(function (a, b) { return rank(a) - rank(b) || a.name.localeCompare(b.name); });
        var mine = OWNED.length, iphone = GAMES.filter(function (g) { return g.catalog === "iphone"; }).length;
        var tiles = games.map(function (g, i) {
            return '<div class="gtile">' + tile(g, { focused: i === 0, sizes: "auto, 100px" }) + '<p class="gtile__name">' + g.name + "</p>" + status(g.status) + "</div>";
        }).join("");
        return '<div class="ui lib">' + stage([games[0]], games[0].id) + statusbar() +
            '<p class="navtitle">' + t("screens.allGames") + "</p>" +
            '<div class="lib__body"><div class="usearch glass">' + ic("search") + "<span>" + t("screens.nameOrTitleId") + "</span></div>" +
            // The counts of the catalog, as the filters count them: On iPhone has
            // the games nxnative plays there, and those a sheet's result says
            // play there (catalog/games, CartoucheEntry.playsOnIPhone).
            '<div class="filters"><span class="filter is-on">' + ic("grid") + t("screens.all") + " <b>615</b></span>" +
            '<span class="filter">' + ic("check") + t("screens.myLibrary") + " <b>" + mine + "</b></span>" +
            '<span class="filter">' + ic("iphone") + t("screens.onIphone") + " <b>84</b></span>" +
            '<span class="filter">' + ic("laptop") + t("screens.onMac") + " <b>421</b></span></div>" +
            '<div class="ggrid">' + tiles + "</div></div>" +
            '<div class="hints glass" aria-hidden="true">' + glyph("A") + t("screens.play") + glyph("X") + t("screens.details") +
            '<i class="ushoulder">L1</i><i class="ushoulder">R1</i>' + t("screens.filter") + glyph("B") + t("screens.back") + "</div>" +
            '<i class="island"></i><i class="indicator"></i></div>';
    }

    // The game behind the console: its artwork stands for the game, over
    // its colours and name until it has loaded.
    function playScreen(g) {
        return '<div class="ui play" data-state="console">' +
            '<div class="game" aria-hidden="true" style="--a:' + g.light + ";--b:" + g.dark + '"><b class="game__name">' + g.name + "</b>" +
            '<img class="game__art" src="' + igdb("t_screenshot_big", g.artwork) + '" srcset="' + igdb("t_screenshot_big", g.artwork) + " 889w, " +
            igdb("t_720p", g.artwork) + " 1280w, " + igdb("t_1080p", g.artwork) + ' 1920w" sizes="auto, 940px" alt="" decoding="async" loading="lazy"></div>' +
            '<button type="button" class="homebtn glass" data-home' + label("screens.homeBackToThe") + '>' + ic("house") + "</button>" +
            '<div class="console">' + home({ games: OWNED, index: OWNED.indexOf(g), pausedId: g.id, island: false }) + "</div>" +
            '<i class="island"></i><i class="indicator"></i></div>';
    }

    // ---------- Cartouche, on the Mac ----------
    // Its window (builder/mac), in its own words: the player's games as its
    // library shows them, two of them improved by nxnative, a batch under
    // way, what it keeps on the Mac, the iPhone it serves and this Mac's
    // tools. Sizes and times are examples.
    var BUILDS = [
        { id: "mk8d", state: "due", changes: 2, why: "screens.nxnativeChangedItsProfile" },
        { id: "silksong", state: "due", changes: 1, why: "screens.aFixOfNxnative" },
        { id: "celeste", state: "up" },
        { id: "stardew", state: "up" },
        { id: "smash", state: "up" }
    ];
    var MAC_NAME = "MacBook Air";
    var MAC_PAGES = [
        { page: "library", icon: "grid", label: "screens.library", badge: "2" },
        { page: "activity", icon: "hammer", label: "screens.builds", badge: "%" },
        { page: "storage", icon: "drive", label: "screens.storage" },
        { page: "iphone", icon: "iphonewaves", label: "screens.iphone", badge: "1" },
        { page: "setup", icon: "wrench", label: "screens.thisMacsTools" }
    ];
    // What the library says when a filter leaves no game.
    var MAC_EMPTY = {
        due: "screens.nothingToRebuild",
        up: "screens.noGameUpTo",
        look: "screens.nothingToLookAt"
    };
    // This Mac's tools (MacSetup): each one's name, what it found, and what it is for.
    var MAC_TOOLS = [
        ["screens.thisMac", "screens.macos266Apple", "screens.macos266Or"],
        ["screens.xcode", "screens.xcodeVersion", "screens.applesFreeDeveloperApp"],
        ["screens.xcodesFirstLaunch", "screens.licenceAgreed", "screens.itsLicenceAgreedAnd"],
        ["screens.xcodesIosPlatform", "screens.iosVersion", "screens.whatXcodeBuildsIphone"],
        ["screens.metalToolchain", "screens.metalInstalled", "screens.compilesTheGamesShaders"],
        ["screens.homebrew", "screens.homebrewInstalled", "screens.installsTheFreeTools"],
        ["screens.nxnativesTools", "screens.python313Xcodegen", "screens.pythonXcodegenZstdAnd"],
        ["screens.nxnative", "screens.downloadedEnvironmentReady", "screens.theProjectThatMakes"]
    ];
    // What the builder keeps on the Mac (StorageView), with what it may free.
    var MAC_KEPT = [
        ["folder", "screens.extractedGameFiles", "screens.asBigAsThe", "screens.extractedSize", "screens.free"],
        ["box", "screens.ipaCopies", "screens.thoseBesideTheGames", "screens.ipaCopiesSize"],
        ["grid", "screens.shadersAndAppsOf", "screens.makeTheNextBuilds", "screens.shadersSize"],
        ["doc", "screens.logs", "screens.thoseOlderThanA", "screens.logsSize", "screens.clean"],
        ["cpu", "screens.nxnativeAndItsPython", "screens.neededForEveryBuild", "screens.nxnativeSize"]
    ];

    function mcover(g) {
        return '<span class="mcover" style="--a:' + g.light + ";--b:" + g.dark + '" aria-hidden="true">' + cartridge(g, { sizes: "auto, 180px" }) + "</span>";
    }
    function mheader(title, sub, extra) {
        return '<div class="mwh"><div><h3 class="mwh__title">' + title + '</h3><p class="mwh__sub">' + sub + "</p></div>" + (extra || "") + "</div>";
    }
    // A button of the app: one the visitor can press, or one only shown.
    function mbtn(icon, label, attr) {
        var tag = attr ? "button" : "span";
        return "<" + tag + ' class="mbtn"' + (attr ? ' type="button" ' + attr : "") + ">" + (icon ? ic(icon) : "") + label + "</" + tag + ">";
    }
    function mrow(g, value, color) {
        return '<div class="mrow">' + mcover(g) + '<p class="mrow__main"><b>' + g.name + '</b></p><span class="mrow__val"' + (color ? ' style="--c:' + color + '"' : "") + ">" + value + "</span></div>";
    }
    function changes(n) {
        return t(n > 1 ? "screens.improved" : "screens.improved.one", { count: n });
    }

    function macLibrary() {
        var due = BUILDS.filter(function (b) { return b.state === "due"; });
        var filters = [["all", "screens.filterAll"], ["due", "screens.filterDue"], ["up", "screens.filterUp"], ["look", "screens.filterLook"]];
        return '<section class="mwp" data-mwp="library">' +
            mheader(t("screens.library"), t("screens.gamesToRebuild", { games: BUILDS.length, due: due.length }),
                '<div class="mseg" role="group"' + label("screens.filter") + '>' + filters.map(function (f, i) {
                    return '<button type="button" data-filter="' + f[0] + '" aria-pressed="' + (i === 0) + '">' + t(f[1]) + "</button>";
                }).join("") + "</div>") +
            '<div class="mban"><span class="mban__covers">' + due.map(function (b) { return mcover(BY_ID[b.id]); }).join("") + "</span>" +
            '<p class="mban__text"><b>' + t("screens.nxnativeImproved", { count: due.length }) + "</b><span>" +
            due.map(function (b) { return BY_ID[b.id].name; }).join(", ") + "</span></p>" +
            mbtn("sparkle", t("screens.rebuildAll"), "data-rebuild") + "</div>" +
            '<div class="mgrid">' + BUILDS.map(function (b) {
                var g = BY_ID[b.id], isDue = b.state === "due";
                return '<div class="mgame" data-state="' + b.state + '" data-id="' + b.id + '">' + mcover(g) +
                    (isDue ? '<i class="mgame__badge" aria-hidden="true">' + ic("sparkle") + "</i>" : "") +
                    '<p class="mgame__name">' + g.name + '</p><p class="mgame__state" style="--c:var(--' + (isDue ? "orange" : "green") + ')">' +
                    (isDue ? changes(b.changes) : t("screens.upToDate")) + "</p></div>";
            }).join("") + '</div><p class="mempty" data-empty hidden></p></section>';
    }

    function macActivity() {
        var g = BY_ID.mk8d;
        return '<section class="mwp" data-mwp="activity" hidden>' +
            mheader(t("screens.builds"), t("screens.gamesToGo"), mbtn("stopfill", t("screens.stop"))) +
            '<div class="mcard mrun">' + mcover(g) + '<div class="mrun__main"><p class="mrun__name">' + g.name + "</p>" +
            '<p class="mrun__stage">' + t("screens.compilingShadersForThe") + " · <span data-pipes></span></p>" +
            '<div class="mbar"><i data-bar></i></div><p class="mrun__row"><b data-pct></b><span data-eta></span></p></div></div>' +
            '<p class="mlabel">' + t("screens.waitingTheirTurn") + '</p><div class="mcard">' + mrow(BY_ID.silksong, t("screens.waiting")) + "</div>" +
            '<p class="mlabel">' + t("screens.doneInThisBatch") + '</p><div class="mcard">' + mrow(BY_ID.celeste, t("screens.built14Min"), "var(--green)") + "</div>" +
            '<div class="mcard mnight">' + ic("moon") + "<p><b>" + t("screens.buildAtNight") + "</b><span>" +
            t("screens.everyNight") +
            '</span></p><i class="mswitch is-on" aria-hidden="true"></i></div></section>';
    }

    function macStorage() {
        return '<section class="mwp" data-mwp="storage" hidden>' +
            mheader(t("screens.storage"), t("screens.cartoucheKeeps"), mbtn("refresh", t("screens.measureAgain"))) +
            '<div class="mdisks"><div class="mcard mdisk"><b>' + ic("drive") + t("screens.buildDisk") + '</b><div class="mbar"><i style="--p:82%"></i></div>' +
            "<p>" + t("screens.buildDiskFree") + "</p><small>" + t("screens.keeps20GbFree") + "</small></div>" +
            '<div class="mcard mdisk"><b>' + ic("nas") + t("screens.gamesFolder") + '</b><div class="mbar"><i style="--p:71%"></i></div>' +
            "<p>" + t("screens.gamesFolderFree") + "</p><small>" + t("screens.onYourNas") + "</small></div></div>" +
            '<div class="mcard mlist">' + MAC_KEPT.map(function (k) {
                return '<div class="mrow">' + ic(k[0]) + '<p class="mrow__main"><b>' + t(k[1]) + "</b><small>" + t(k[2]) + '</small></p><span class="mrow__size">' + t(k[3]) + "</span>" + (k[4] ? mbtn("", t(k[4])) : "") + "</div>";
            }).join("") + "</div></section>";
    }

    function macIphone() {
        return '<section class="mwp" data-mwp="iphone" hidden>' +
            mheader("iPhone", t("screens.cartoucheReadsItsGames")) +
            '<div class="mcard mshare"><span class="mshare__icon">' + ic("iphonewaves") + "</span><p><b>" + t("screens.shareWithCartoucheOn") + "</b><span>" +
            t("screens.visibleOnYourNetwork", { mac: MAC_NAME }) +
            '</span></p><i class="mswitch is-on" aria-hidden="true"></i></div>' +
            '<div class="mcard msteps"><b>' + t("screens.onTheIphone") + "</b><ol>" +
            "<li>" + t("screens.openCartoucheThenSystem") + "</li>" +
            "<li>" + t("screens.chooseTheMac", { mac: MAC_NAME }) + "</li>" +
            "<li>" + t("screens.aCodeShowsOn") + "</li></ol></div>" +
            '<p class="mlabel">' + t("screens.whatTheIphoneSees") + '</p><div class="mcard">' +
            '<div class="mrow">' + ic("gamepad") + '<p class="mrow__main"><b>' + t("screens.games") + "</b><small>/Volumes/Jeux</small><small>" + t("screens.onYourNasThrough") + "</small></p></div>" +
            '<div class="mrow">' + ic("cloud") + '<p class="mrow__main"><b>' + t("screens.saves") + "</b><small>~/Library/Application Support/Cartouche Builder/Saves</small><small>" +
            t("screens.inCartouchesFolder") + "</small></p>" + mbtn("", t("screens.change")) + "</div></div>" +
            '<p class="mlabel">' + t("screens.pairedIphones") + '</p><div class="mcard"><div class="mrow">' + ic("iphone") +
            '<p class="mrow__main"><b>iPhone 17 Pro</b><small>' + t("screens.sendingAGame") + "</small></p>" + mbtn("", t("screens.remove")) + "</div></div></section>";
    }

    function macSetup() {
        return '<section class="mwp" data-mwp="setup" hidden>' +
            mheader(t("screens.thisMacsTools"), t("screens.everythingABuildNeeds"), mbtn("refresh", t("screens.checkAgain"), "data-recheck")) +
            '<div class="mcard mtools">' + MAC_TOOLS.map(function (x) {
                return '<div class="mtool">' + ic("check") + '<i class="mtool__spin" aria-hidden="true"></i><p><b>' + t(x[0]) + "<small>" + t(x[1]) + "</small></b><span>" + t(x[2]) + "</span></p></div>";
            }).join("") + "</div></section>";
    }

    function macSide() {
        return '<div class="mw__side"><div class="mw__top"><span class="mw__lights" aria-hidden="true"><i></i><i></i><i></i></span><span class="mw__toggle" aria-hidden="true">' + ic("sidebar") + "</span></div>" +
            '<nav class="mw__nav"' + label("screens.theBuildersPages") + '>' + MAC_PAGES.map(function (p, i) {
                return '<button type="button" class="mw__item" data-go="' + p.page + '"' + (i === 0 ? ' aria-current="page"' : "") +
                    label(p.label) + '>' + ic(p.icon) + "<span>" + t(p.label) + "</span>" +
                    (p.badge === "%" ? "<b data-pct></b>" : p.badge ? "<b>" + p.badge + "</b>" : "") + "</button>";
            }).join("") + "</nav>" +
            '<div class="mw__foot"><p>' + ic("box") + "nxnative 6c3aeb3" + ic("refresh") + "</p><small>" + t("screens.checked1HourAgo") + "</small></div></div>";
    }
    // Console | Builder at the top of the window, where its title was (#201),
    // the builder shown; then the library's tools.
    function macBar() {
        return '<div class="mw__bar"><span class="mw__switch" role="img"' + label("screens.consoleOrBuilderAt") + '><span>Console</span><span class="is-on">Builder</span></span><span class="mw__tools">' +
            '<button type="button" class="mw__round" data-rebuild' + label("screens.rebuildWhatIsDue") + '>' + ic("sparkle") + "</button>" +
            '<span class="mw__search">' + ic("search") + t("screens.searchAGame") + "</span></span></div>";
    }
    function macWindow() {
        return '<div class="mw" data-page="library">' + macSide() + '<div class="mw__main">' + macBar() +
            '<div class="mw__page">' + macLibrary() + macActivity() + macStorage() + macIphone() + macSetup() + "</div></div></div>";
    }

    // A game's sheet beside the library (GameDetailView): how it is, Rebuild
    // and Follow, Play on this Mac and its saves, what it is built for, and
    // why it is due. Its saves came from the saves folder, in the app's words,
    // which name no device since #201.
    function msheet(g) {
        var b = BUILDS.filter(function (x) { return x.id === g.id; })[0] || { state: "up" };
        var due = b.state === "due";
        function part(title, inner) { return '<div><p class="mlabel">' + title + '</p><div class="mcard">' + inner + "</div></div>"; }
        function platform(icon, name, detail) {
            return '<div class="msheet__plat">' + ic(icon) + "<p><b>" + name + "</b><small>" + detail + '</small></p><i class="mswitch is-on"></i></div>';
        }
        return '<div class="msheet__head">' + mcover(g) + '<div><p class="msheet__name">' + g.name + '</p><p class="msheet__id">' + g.titleId + "</p>" +
            '<p class="msheet__look" style="--c:var(--' + (due ? "orange" : "green") + ')">' + ic(due ? "sparkle" : "check") + "<span>" + (due ? changes(b.changes) : t("screens.upToDate")) + "</span></p></div>" +
            '<span class="msheet__close">' + ic("xmark") + "</span></div>" +
            '<div class="msheet__acts">' + mbtn(due ? "sparkle" : "refresh", due ? t("screens.rebuild") : t("screens.buildAgain")) +
            '<span class="msheet__follow">' + t("screens.follow") + '<i class="mswitch is-on"></i></span></div>' +
            '<div class="mcard msheet__play"><span class="mbtn mbtn--go">' + ic("play") + t("screens.playOnThisMac") + "</span>" +
            mbtn("sliders", t("screens.gameSettings")) +
            '<p class="msheet__note">' + ic("refresh") + "<span>" + t("screens.theNewestSavesCame") + "</span></p></div>" +
            part(t("screens.builtFor"),
                platform("iphone", "iPhone", t("screens.itsIpaInThe")) +
                platform("laptop", t("screens.thisMac"), t("screens.itsAppToPlay"))) +
            (b.why ? part(t("screens.why"), '<p class="msheet__why">' + t(b.why) + "</p>") : "");
    }
    // The MacBook's screen: the menu bar, and on the desktop Cartouche
    // Builder's window with the library and the sheet beside it.
    function laptop(g) {
        return '<div class="osdesk"><div class="osbar"><b>Cartouche</b>' +
            ["screens.file", "screens.edit", "screens.view", "screens.window", "screens.help"].map(function (m) { return "<span>" + t(m) + "</span>"; }).join("") +
            '<span class="osbar__right">' + ic("wifi", "ic--wifi") + ic("battery", "ic--battery") + "<span>" + t("screens.macClock") + "</span></span></div>" +
            '<div class="lwin"><div class="mw" data-page="library">' + macSide() + '<div class="mw__main">' + macBar() +
            '<div class="mw__split"><div class="mw__page">' + macLibrary() + '</div><div class="msheet" data-msheet>' + msheet(g) + "</div></div></div></div></div></div>";
    }

    // Moves the focus of a home to the game at index, as the console does.
    function setFocus(scope, games, index, o) {
        var g = games[index];
        $$(".tile[data-game]", scope).forEach(function (el) {
            var on = el.getAttribute("data-game") === g.id;
            el.classList.toggle("is-focused", on);
            if (el.tagName === "BUTTON") { if (on) el.setAttribute("aria-current", "true"); else el.removeAttribute("aria-current"); }
        });
        var track = $(".track", scope);
        if (track) track.style.setProperty("--i", index);
        $$("[data-art]", scope).forEach(function (img) {
            var on = img.getAttribute("data-art") === g.id;
            if (on && img.hasAttribute("data-src")) { img.src = igdb("t_screenshot_med", g.artwork); img.removeAttribute("data-src"); }
            img.classList.toggle("is-on", on);
        });
        var focus = $("[data-focus]", scope);
        if (focus) focus.innerHTML = focusInfo(g, o || {});
        var target = (o && o.light) || scope;
        target.style.setProperty("--light", g.light);
        target.style.setProperty("--dark", g.dark);
    }
    function indexOfTile(button) {
        return OWNED.indexOf(BY_ID[button.getAttribute("data-game")]);
    }

    // ---------- Language ----------
    // The title and the description, in the four languages on this page and
    // in its own on each page the site publishes in one.
    function applyLang(lang) {
        root.setAttribute("data-lang", lang);
        root.lang = lang;
        var title = $("title");
        if (title.hasAttribute("data-" + lang)) document.title = title.getAttribute("data-" + lang);
        var meta = $('meta[name="description"]');
        if (meta && meta.hasAttribute("data-" + lang)) meta.setAttribute("content", meta.getAttribute("data-" + lang));
        $$("[data-set-lang]").forEach(function (b) { b.setAttribute("aria-pressed", String(b.getAttribute("data-set-lang") === lang)); });
        $$("[data-label-fr]").forEach(function (el) { el.setAttribute("aria-label", el.getAttribute("data-label-" + lang)); });
        updatePauseToggle();
    }
    var ADDRESSES = { fr: "/fr/", en: "/", es: "/es/", de: "/de/" };
    $$("[data-set-lang]").forEach(function (b) {
        b.addEventListener("click", function () {
            var lang = b.getAttribute("data-set-lang"), page = root.getAttribute("data-page-lang");
            try { localStorage.setItem("cartouche.site.lang", lang); } catch (e) {}
            // A page the site publishes in one language holds that one's
            // texts only: the page in the other, at the same place.
            if (page) {
                if (lang !== page) location.href = ADDRESSES[lang] + location.hash;
                return;
            }
            applyLang(lang);
        });
    });

    // ---------- The screens ----------
    var heroSection = $("#top");
    var heroDevice = $("[data-hero]");
    var heroScreen = $('[data-screen="hero"]');
    var heroIndex = FIRST;
    // The hero's covers load at once, at the size the hero shows them.
    heroScreen.innerHTML = home({ games: OWNED, index: FIRST, links: true, interactive: true, island: true, eager: true,
        sizes: "(max-width: 699px) 104px, (max-width: 1140px) 20vw, 216px" });
    $('[data-screen="library"]').innerHTML = library();
    $('[data-screen="sheet"]').innerHTML = sheet(BY_ID.stardew);
    $('[data-screen="settings"]').innerHTML = settings(BY_ID.stardew);
    $('[data-screen="system"]').innerHTML = system();
    $('[data-screen="cloud"]').innerHTML = cloud();
    var pauseScreen = $('[data-screen="pause"]');
    pauseScreen.innerHTML = playScreen(BY_ID.mk8d);

    // The iPad: a tap, or the arrows, puts a game in focus, and the sheet
    // beside the console shows it; the iPhone and the Mac follow, and a tap
    // on the iPhone moves the three.
    var ipadDevice = $("[data-ipad]");
    var ipadScreen = $('[data-screen="ipad"]');
    var ipadIndex = OWNED.indexOf(BY_ID.silksong);
    ipadScreen.innerHTML = ipad(ipadIndex);
    setFocus(ipadScreen, OWNED, ipadIndex);
    function ipadFocus(i) {
        i = (i + OWNED.length) % OWNED.length;
        if (i === ipadIndex) return;
        ipadIndex = i;
        setFocus(ipadScreen, OWNED, ipadIndex);
        $("[data-ipad-sheet]", ipadScreen).innerHTML = sheet(OWNED[ipadIndex], { split: true });
        setFocus(duoPhone, OWNED, ipadIndex);
        laptopFocus();
    }
    // The iPhone in front of the Mac: the console, with the same game in focus.
    var duoPhone = $('[data-screen="duo-phone"]');
    duoPhone.innerHTML = home({ games: OWNED, index: ipadIndex, interactive: true, island: true, sizes: "(max-width: 699px) 90px, 120px" });
    setFocus(duoPhone, OWNED, ipadIndex);
    // The MacBook behind them: Cartouche for Mac shows the sheet of the same
    // game, picked in its library. It is only shown: its screen is inert.
    var laptopScreen = $("[data-laptop]");
    laptopScreen.innerHTML = laptop(OWNED[ipadIndex]);
    function laptopFocus() {
        var g = OWNED[ipadIndex];
        $("[data-msheet]", laptopScreen).innerHTML = msheet(g);
        $$(".mgame", laptopScreen).forEach(function (el) { el.classList.toggle("is-picked", el.getAttribute("data-id") === g.id); });
    }
    laptopFocus();
    function ipadTile(e) {
        var b = e.target.closest("button.tile");
        if (b) ipadFocus(indexOfTile(b));
    }
    ipadScreen.addEventListener("click", ipadTile);
    ipadScreen.addEventListener("focusin", ipadTile);
    duoPhone.addEventListener("click", ipadTile);
    duoPhone.addEventListener("focusin", ipadTile);
    ipadDevice.addEventListener("keydown", function (e) {
        if (e.key !== "ArrowRight" && e.key !== "ArrowLeft") return;
        e.preventDefault();
        ipadFocus(ipadIndex + (e.key === "ArrowRight" ? 1 : -1));
    });

    // The hero's home: the focus moves on by itself until the visitor takes over.
    function heroFocus(i) {
        i = (i + OWNED.length) % OWNED.length;
        if (i === heroIndex) return;
        heroIndex = i;
        setFocus(heroScreen, OWNED, heroIndex, { links: true, light: heroSection });
    }
    var heldUntil = 0, heroVisible = true;
    function hold(ms) { heldUntil = Date.now() + ms; }
    function heroTile(e) {
        var b = e.target.closest("button.tile");
        if (!b) return;
        heroFocus(indexOfTile(b));
        hold(14000);
    }
    heroScreen.addEventListener("click", heroTile);
    heroScreen.addEventListener("focusin", heroTile);
    heroDevice.addEventListener("keydown", function (e) {
        if (e.key !== "ArrowRight" && e.key !== "ArrowLeft") return;
        e.preventDefault();
        heroFocus(heroIndex + (e.key === "ArrowRight" ? 1 : -1));
        hold(14000);
    });
    heroDevice.addEventListener("pointerenter", function () { hold(Infinity); });
    heroDevice.addEventListener("pointerleave", function () { hold(2500); });
    if ("IntersectionObserver" in window) {
        new IntersectionObserver(function (entries) { heroVisible = entries[0].isIntersecting; }).observe(heroDevice);
    }
    if (!reduced) {
        setInterval(function () {
            if (!heroVisible || document.hidden || Date.now() < heldUntil) return;
            heroFocus(heroIndex + 1);
        }, 3800);
    }

    // Render scale: nxnative's handheld picture, 1280 × 720 at 100 %.
    $$("[data-scale]").forEach(function (input) {
        var out = input.closest(".uscale").querySelector("[data-scale-out]");
        function update() {
            var s = Number(input.value);
            input.style.setProperty("--fill", ((s - 50) * 2) + "%");
            out.innerHTML = scaleText(s);
        }
        input.addEventListener("input", update);
        update();
    });

    // The game behind the console: Home brings the console back, Resume the game.
    var pauseState = "console";
    var toggle = $("[data-pause-toggle]");
    var playUi = $(".play", pauseScreen);
    function updatePauseToggle() {
        if (!toggle) return;
        toggle.innerHTML = pauseState === "console"
            ? '<svg aria-hidden="true"><use href="#i-play"/></svg>' + t("screens.resumeTheGame")
            : '<svg aria-hidden="true"><use href="#i-house"/></svg>' + t("screens.pressHome");
    }
    function setPause(state) {
        pauseState = state;
        playUi.setAttribute("data-state", state);
        updatePauseToggle();
    }
    pauseScreen.addEventListener("click", function (e) {
        if (e.target.closest("[data-resume]")) setPause("game");
        else if (e.target.closest("[data-home]")) setPause("console");
    });
    toggle.addEventListener("click", function () { setPause(pauseState === "console" ? "game" : "console"); });

    // The window of Cartouche for Mac: its sidebar leads to its pages, Rebuild
    // all to the batch, which goes on while the window is in view.
    var macWin = $("[data-builder]");
    macWin.innerHTML = macWindow();
    var mw = $(".mw", macWin);
    function macPage(name) {
        mw.setAttribute("data-page", name);
        $$("[data-go]", mw).forEach(function (b) {
            if (b.getAttribute("data-go") === name) b.setAttribute("aria-current", "page");
            else b.removeAttribute("aria-current");
        });
        $$("[data-mwp]", mw).forEach(function (p) { p.hidden = p.getAttribute("data-mwp") !== name; });
        $(".mw__page", mw).scrollTop = 0;
    }
    mw.addEventListener("click", function (e) {
        var go = e.target.closest("[data-go]"), filter = e.target.closest("[data-filter]");
        if (go) {
            macPage(go.getAttribute("data-go"));
        } else if (e.target.closest("[data-rebuild]")) {
            macPage("activity");
        } else if (filter) {
            var want = filter.getAttribute("data-filter"), shown = 0;
            $$("[data-filter]", mw).forEach(function (b) { b.setAttribute("aria-pressed", String(b === filter)); });
            $$(".mgame", mw).forEach(function (game) {
                game.hidden = want !== "all" && game.getAttribute("data-state") !== want;
                if (!game.hidden) shown += 1;
            });
            var empty = $("[data-empty]", mw);
            empty.hidden = shown > 0;
            if (!shown) empty.innerHTML = t(MAC_EMPTY[want]);
        } else if (e.target.closest("[data-recheck]")) {
            $$(".mtool", mw).forEach(function (row, i) {
                row.classList.add("is-checking");
                setTimeout(function () { row.classList.remove("is-checking"); }, reduced ? 0 : 350 + i * 180);
            });
        }
    });
    // The batch: Mario Kart 8 Deluxe's shaders, 2,300 pipelines, from 68 %.
    var macPercent = 68, macVisible = false;
    function grouped(n, sep) { return String(n).replace(/\B(?=(\d{3})+$)/g, sep); }
    function macProgress() {
        var pipes = Math.round(1412 + (macPercent - 68) / 32 * 888), left = (100 - macPercent) * 12;
        var min = Math.floor(left / 60), sec = left % 60;
        var eta = (min ? min + " min" : "") + (min && sec ? " " : "") + (sec ? sec + " s" : "");
        $$("[data-pct]", mw).forEach(function (el) { el.innerHTML = t("screens.percent", { value: macPercent }); });
        $("[data-bar]", mw).style.setProperty("--p", macPercent + "%");
        $("[data-pipes]", mw).innerHTML = t("screens.pipelines", { done: WORDS["screens.thousands"].map(function (sep) { return grouped(pipes, sep); }) });
        $("[data-eta]", mw).innerHTML = t("screens.timeLeft", { time: eta });
    }
    macProgress();
    if ("IntersectionObserver" in window) {
        new IntersectionObserver(function (entries) { macVisible = entries[0].isIntersecting; }).observe(macWin);
    }
    if (!reduced) {
        setInterval(function () {
            if (!macVisible || document.hidden || macPercent >= 99) return;
            macPercent += 1;
            macProgress();
        }, 2600);
    }

    setPause("console");
    applyLang(["fr", "es", "de"].indexOf(root.getAttribute("data-lang")) >= 0 ? root.getAttribute("data-lang") : "en");
})();
