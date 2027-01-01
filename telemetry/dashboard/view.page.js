// The page: the controls, then each section drawn from the model
// (model.page.js, arrivals.page.js, summary.page.js, sample.page.js) with
// the words and the building blocks of blocks.page.js.
(function () {
    "use strict";
    const M = window.CartoucheModel;
    const {
        ABORT_WHY, ARRIVAL_MODES, ARRIVAL_PATHS, ARRIVAL_STEPS, BUILD_CAUSES, CAUSES, CAUSE_TONES, CHECK_FIXES, CHECK_LINKS,
        CHECK_REASONS, CHOSEN_FILES, CLOUD_CHOSEN, CLOUD_REFUSALS, CLOUD_STEPS, DASH, ENDS, END_CAUSES, END_TONES, ERROR_STATES, EVENTS,
        FAILURE_CAUSES, IMPORT_OUTCOMES, JOURNEY, LINKS, MAC_RENEWAL_KINDS, MEASURED_BASE, MEASURED_STEPS, MEASURED_TAKEN, OFFERS,
        ORIGINS, REBUILD, RENEWAL_STAGES, RENEWAL_VIA, RENEWAL_VIA_TONES, SAVE_STEPS, SAVE_TONES, SETUP, SIGNALS,
        SIGN_IN_STAGES, SOURCES, STATUS, STATUS_NOTES, STATUS_TONES, STORAGE, SWITCHES, TAKEN_KINDS, THERMAL, THERMAL_TONES, TONES,
        UPSCALERS, bars, breakable, bytesText, capital, card, catalog, charts, clock, columns, count, cover, dayText,
        deviceLabel, duration, empty, endBar, facts, gameCell, gameName, h, has, hideTip, isDemo, language, long, mib,
        ms, n0, n1, one, percent, percentiles, plural, section, segmented, shareText, sparkline, statusDot, table, tag,
        tipOn, two, verdictLines, verdictPill,
    } = window.CartoucheBlocks;

    // MARK: Sections

    // A share as a tile's figure: its number, and % as its unit.
    const shareFigure = (value) => (has(value) ? [n0.format(value * 100), "%"] : [DASH, null]);
    const toneOf = (value, good, bad, higherIsBetter = true) => {
        if (!has(value)) return "var(--other)";
        if (higherIsBetter) return value >= good ? "var(--good)" : value >= bad ? "var(--warning)" : "var(--critical)";
        return value <= good ? "var(--good)" : value <= bad ? "var(--warning)" : "var(--critical)";
    };
    // A share as a short bar beside its figure, in a table's cell.
    const meter = (value, tone) => (has(value) ? h("span", { class: "meter", "aria-hidden": "true" }, h("i", { "--w": (Math.min(1, value) * 100).toFixed(1) + "%", "--tone": tone })) : null);

    function overview(model) {
        const t = model.totals;
        const spark = (key, options) => sparkline(model.daily.map((day) => (options && options.zoom ? day[key] : day[key] || 0)), options);
        const played = t.iphones ? t.players / t.iphones : null;
        const [playedValue, playedUnit] = shareFigure(played);
        const [signInValue, signInUnit] = shareFigure(t.signIn && t.signIn.share);
        const [badValue, badUnit] = has(t.bad) ? [n1.format(t.bad * 100), "%"] : [DASH, null];
        const [buildValue, buildUnit] = shareFigure(t.builds && t.builds.share);
        const [renewValue, renewUnit] = shareFigure(t.renewals && t.renewals.share);
        const [cloudValue, cloudUnit] = shareFigure(t.cloud && t.cloud.share);
        const tiles = [
            ["Copies actives", count(t.iphones), null, plural(t.players, "a joué", "ont joué") + " · " + duration(t.minutes) + " de jeu", spark("iphones")],
            ["Copies qui ont joué", playedValue, playedUnit, played !== null ? statusDot(toneOf(played, 0.6, 0.35), plural(t.players, "copie", "copies") + " sur " + count(t.iphones)) : "", spark("players")],
            ["Connexion Apple", signInValue, signInUnit, t.signIn ? statusDot(toneOf(t.signIn.share, 0.8, 0.5), "des copies qui l'ont tentée (" + count(t.signIn.through) + " sur " + count(t.signIn.copies) + ")") : "Aucune tentative", spark("signIn", { zoom: true })],
            ["Parties qui finissent mal", badValue, badUnit, has(t.bad) ? statusDot(toneOf(t.bad, 0.03, 0.1, false), plural(model.endings.ends.bad, "partie", "parties") + " sur " + count(t.sessions)) : "", spark("bad")],
            ["Erreurs / 100 ouvertures", has(t.errorsPer100) ? n0.format(t.errorsPer100) : DASH, null, t.errors ? plural(t.errors, "erreur", "erreurs") + " sur " + plural(t.errorIphones, "copie", "copies") + (t.errors > t.counted ? ", dont " + plural(t.errors - t.counted, "répétée", "répétées") : "") : "Aucune erreur", spark("errorsPer100", { zoom: true })],
            ["Constructions réussies", buildValue, buildUnit, t.builds ? statusDot(toneOf(t.builds.share, 0.8, 0.5), count(t.builds.built) + " sur " + count(t.builds.built + t.builds.failed) + ", " + plural(t.macs, "Mac", "Macs")) : "Aucune construction", sparkline(model.builder.daily.map((day) => day.built + day.failed ? day.built / (day.built + day.failed) : null), { zoom: true })],
            ["Renouvellements réussis", renewValue, renewUnit, t.renewals ? statusDot(toneOf(t.renewals.share, 0.8, 0.5), "des copies qui ont essayé (" + count(t.renewals.through) + " sur " + count(t.renewals.copies) + ")") : "Aucun essai de Cartouche", sparkline(model.renewals.daily.map((day) => day.renewed || 0))],
            ["Cartouche Cloud", cloudValue, cloudUnit, t.cloud ? statusDot(toneOf(t.cloud.share, 0.8, 0.5), "des constructions (" + count(t.cloud.built) + " sur " + count(t.cloud.built + t.cloud.failed) + ")") : model.cloud.iphone.installs ? plural(model.cloud.iphone.installs, "jeu installé", "jeux installés") + " depuis le Cloud" : "Aucune construction", sparkline(model.cloud.daily.map((day) => day.built + day.failed ? day.built / (day.built + day.failed) : null), { zoom: true })],
        ];
        return h("div", { class: "tiles" }, tiles.map(([label, value, unit, note, chart]) =>
            h("div", { class: "tile" }, h("span", { class: "label", text: label }), h("span", { class: "value" }, value, unit ? h("small", { text: unit }) : null), h("span", { class: "note" }, note || ""), chart)));
    }

    // MARK: What needs a look

    function attentionText(item) {
        const name = (id, value) => gameName(id, value || M.gameOf(catalog, id).name);
        // A sentence ends with one period, even after a date that has its own.
        const sentence = (words) => (/[.…]$/.test(words) ? words : words + ".");
        switch (item.key) {
            case "signIn":
                return [
                    "Jamais connectées à Apple",
                    (item.cause ? "Cause la plus fréquente : " + (FAILURE_CAUSES[item.cause] || item.cause) + ", pour " + plural(item.causeCopies, "copie", "copies") + ". " : "") + "Sans elle, Cartouche ne se renouvelle pas seul chaque semaine.",
                ];
            case "game": {
                const ended = plural(item.bad, "partie", "parties") + " sur " + count(item.sessions) + " finie" + (item.bad > 1 ? "s" : "") + " mal (" + M.ENDS.filter((kind) => kind !== "ok" && kind !== "unknown" && item.ends[kind]).map((kind) => ENDS[kind].toLowerCase() + " " + count(item.ends[kind])).join(", ") + ")";
                if (item.status !== "none") return [name(item.game, item.name) + " ne tient pas", ended + "."];
                if (item.uncounted) {
                    return [
                        name(item.game, item.name) + " : aucune image comptée",
                        "Sur " + plural(item.copies, "iPhone", "iPhones") + ", pour " + duration(item.minutes) + " de parties : son journal ne compte peut-être pas ses images, ou le jeu reste sur un écran noir.",
                    ];
                }
                return [
                    name(item.game, item.name) + " ne tourne pas",
                    "Aucune image affichée, sur " + plural(item.copies, "iPhone", "iPhones") + (item.bad ? " : " + ended : "") + ".",
                ];
            }
            case "build": {
                const where = (item.stage ? ", surtout à l'étape « " + item.stage + " »" : "") + ", le dernier le " + dayText(item.last);
                return item.regressions
                    ? [
                        "nxnative " + item.commit.slice(0, 8) + " : des jeux qui se construisaient échouent",
                        sentence(plural(item.regressions, "jeu déjà construit sur ces Macs échoue", "jeux déjà construits sur ces Macs échouent") + " avec lui" + where),
                    ]
                    : [
                        "nxnative " + item.commit.slice(0, 8) + " : aucune construction réussie",
                        sentence(plural(item.failed, "jeu en échec", "jeux en échec") + where),
                    ];
            }
            case "newError": {
                const stage = item.stage ? (item.origin === "signIn" ? SIGN_IN_STAGES[item.stage] || item.stage : item.stage) : null;
                return [
                    "Nouvelle en " + item.version + " : " + (ORIGINS[item.origin] || item.origin || "erreur") + (stage ? " › " + stage : ""),
                    (item.cause ? (FAILURE_CAUSES[item.cause] || item.cause) + ", " : "") + plural(item.count, "fois", "fois") + ", jamais vue dans les versions d'avant.",
                ];
            }
            case "crash":
                return [
                    "Le même plantage, " + [has(item.signal) ? SIGNALS[item.signal] || "signal " + item.signal : null, item.cause ? (END_CAUSES[item.cause] || item.cause).replace(/^./, (letter) => letter.toLowerCase()) : null].filter(Boolean).join(", "),
                    sentence("À " + (item.pc || "?") + " dans le code du jeu, " + plural(item.count, "fois", "fois") + " : " + item.games.map((id) => name(id)).slice(0, 3).join(", ") + (item.games.length > 3 ? "…" : "")),
                ];
            case "abort":
                return [
                    name(item.game, item.name) + (item.cause ? " : " + (END_CAUSES[item.cause] || item.cause).replace(/^./, (letter) => letter.toLowerCase()) : " s'arrête brutalement"),
                    sentence(plural(item.count, "arrêt", "arrêts") + (has(item.signal) ? " (" + (SIGNALS[item.signal] || "signal " + item.signal) + ")" : "") + (item.sessions ? " en " + plural(item.sessions, "partie", "parties") : "") + " : "
                        + (item.cause ? ABORT_WHY[item.cause] || "le jeu s'est arrêté de lui-même" : "le jeu s'est arrêté de lui-même, et son adresse, la même pour tous les jeux, ne dit pas pourquoi")),
                ];
            case "renewal":
                return [
                    "Ne se renouvellent plus",
                    (item.cause ? "Cause la plus fréquente : " + (FAILURE_CAUSES[item.cause] || item.cause) + ", pour " + plural(item.causeCopies, "copie", "copies") + ". " : "") + "Leur dernier renouvellement a échoué, et aucun n'a réussi depuis : sans lui, Cartouche et leurs jeux ne démarrent plus au bout de 7 jours.",
                ];
            case "cloud":
                return [
                    "Cartouche Cloud : des constructions échouent " + (item.stage ? "à « " + item.stage + " »" : "à l'étape « " + (CLOUD_STEPS[item.step] || item.step).toLowerCase() + " »"),
                    sentence((item.cause ? "Le Builder y a trouvé " + (BUILD_CAUSES[item.cause] || item.cause) + ", sur " : "Sur ") + plural(item.games, "jeu", "jeux") + (item.commit ? ", avec nxnative " + item.commit.slice(0, 8) : "") + ", la dernière le " + dayText(item.last)),
                ];
            case "memory":
                return [
                    name(item.game, item.name) + " frôle sa limite de mémoire",
                    "Pic de " + n0.format(item.peak) + " Mio pour une limite de " + n0.format(item.limit) + " Mio (" + percent(item.ratio) + ") : au-delà, iOS arrête le jeu.",
                ];
            default:
                return [item.key, ""];
        }
    }

    function attention(model, pickGame) {
        if (!model.attention.length) {
            return h("div", { class: "all-clear" }, statusDot("var(--good)", ""), model.totals.reports ? "Rien d'alarmant sur cette période." : "Pas encore de mesure sur cette période.");
        }
        const point = (item) => {
            const [title, detail] = attentionText(item);
            const action = item.game
                ? h("button", { type: "button", class: "linkish", text: "Voir ce jeu", onclick: () => pickGame(item.game) })
                : item.section ? h("a", { href: "#" + item.section, class: "linkish", text: "Voir le détail" }) : null;
            const unit = item.key === "build" ? ["Mac", "Macs"] : item.key === "cloud" ? ["construction", "constructions"] : ["game", "crash", "abort"].includes(item.key) ? ["iPhone", "iPhones"] : ["copie", "copies"];
            return h("li", { "--tone": TONES[item.tone] || "var(--warning)" },
                h("span", { class: "count" }, count(item.copies), h("small", { text: unit[item.copies > 1 ? 1 : 0] })),
                h("div", {}, h("b", { text: title }), h("p", { text: detail }), action));
        };
        const list = h("ol", { class: "attention" }, model.attention.map(point));
        if (!model.attentionMore) return h("div", {}, list);
        // The others, less widespread, on demand.
        const more = h("button", { type: "button", class: "linkish", text: model.attentionMore === 1 ? "Voir l'autre point, moins répandu" : "Voir les " + count(model.attentionMore) + " autres, moins répandus" });
        more.addEventListener("click", () => {
            list.append(...model.attentionRest.map(point));
            more.remove();
        });
        return h("div", {}, list, h("p", { class: "foot" }, more));
    }

    // MARK: Journey

    function journey(model) {
        const j = model.journey;
        if (!j.copies) return [card("Parcours des joueurs", null, empty("Aucune copie sur cette période."))];
        const base = j.copies;
        const steps = h("ol", { class: "journey" }, j.steps.map((step, index) => {
            const [label, sub] = JOURNEY[step.key];
            const before = index ? j.steps[index - 1].copies : null;
            const lost = before !== null ? before - step.copies : 0;
            const row = h("li", {},
                h("span", { class: "step", text: String(index + 1) }),
                h("span", { class: "label" }, label, sub ? h("small", { text: sub }) : null),
                h("span", { class: "track" }, h("span", { class: "fill", "--w": ((step.copies / base) * 100).toFixed(2) + "%" })),
                h("span", { class: "figure" }, count(step.copies), h("small", { text: percent(step.copies / base) })),
                index && lost > 0 ? h("span", { class: "lost", text: "− " + plural(lost, "copie", "copies") + " (" + percent(lost / before) + ") à cette étape" }) : null);
            return tipOn(row, plural(step.copies, "copie", "copies"), [label, percent(step.copies / base) + " des copies"]);
        }));
        const stopped = j.stuck.filter((step) => step.copies);
        return [
            h("article", { class: "card span" },
                h("h3", { text: "Du premier lancement au jeu" }),
                h("p", { class: "sub", text: "Chaque copie de Cartouche de la période, à la dernière étape qu'elle a atteinte : une étape atteinte compte celles d'avant, même quand une ancienne version ne les disait pas." }),
                steps),
            card("Où s'arrêtent ceux qui n'ont pas joué", plural(j.stuckCopies, "copie n'a", "copies n'ont") + " jamais joué : la dernière étape atteinte.",
                bars(stopped.map((step) => ({ label: JOURNEY[step.key][0], value: step.copies, figure: plural(step.copies, "copie", "copies"), note: percent(step.copies / Math.max(1, j.stuckCopies)), tone: "var(--serious)" })), { empty: "Toutes les copies ont joué." })),
            card("Ce qu'ils ont rencontré", "Les erreurs des copies qui n'ont jamais joué, chacune comptée une fois.",
                bars(j.blockers.map((row) => ({ label: (ORIGINS[row.origin] || row.origin) + " › " + (FAILURE_CAUSES[row.cause] || row.cause), value: row.copies, figure: plural(row.copies, "copie", "copies"), tone: "var(--serious)" })), { empty: "Aucune erreur chez elles." })),
        ];
    }

    // MARK: Arrivals

    // The way of signing the weeks' table shows, "all" for every copy.
    let arrivalsMode = "all";
    // A number of copies, or that they were too few to say more.
    const fewer = "moins de " + M.LEAST;
    const copiesText = (value) => (value > 0 && value < M.LEAST ? fewer : count(value));

    function arrivals(model) {
        const a = model.arrivals;
        if (!a.copies) return [card("Nouvelles copies", null, empty("Aucune nouvelle copie sur cette période : une copie est nouvelle quand la période tient l'un de ses " + M.STARTED + " premiers rapports."))];
        // The whole period first, so that it stays in sight when the weeks are many.
        const rows = [{ period: true, ...a.period }, ...a.weeks];
        const weekLabel = (row) => (row.period
            ? h("b", { text: "Toute la période" })
            : [h("span", { class: "nowrap", text: dayText(row.week) + " – " + dayText(row.end) }), row.running ? tag("en cours") : null, row.cut ? tag("coupée", "var(--other)") : null]);

        // How far the copies of each week got, for the way of signing picked.
        const holder = h("div");
        const draw = () => {
            const tally = (row) => (arrivalsMode === "all" ? row.all : row.modes[arrivalsMode]);
            const step = (key) => ({
                label: ARRIVAL_STEPS[key],
                numeric: true,
                cell: (row) => {
                    const found = tally(row);
                    if (!found.copies) return DASH;
                    if (found.few) return h("small", { text: "trop peu" });
                    const said = found.steps[key];
                    return said ? [shareText(said), meter(said.share, "var(--s1)")] : DASH;
                },
            });
            const tabs = h("div", { class: "tabs", role: "tablist", "aria-label": "Façon de signer" },
                ["all", ...M.ARRIVAL_MODES].filter((mode) => mode === "all" || a.period.modes[mode].copies).map((mode) => h("button", {
                    type: "button",
                    role: "tab",
                    "aria-selected": String(mode === arrivalsMode),
                    onclick: () => {
                        arrivalsMode = mode;
                        draw();
                    },
                }, ARRIVAL_MODES[mode], " ", h("b", { text: copiesText(mode === "all" ? a.period.all.copies : a.period.modes[mode].copies) }))));
            holder.replaceChildren(tabs, table([
                { label: "Semaine", cell: weekLabel },
                { label: "Nouvelles copies", numeric: true, cell: (row) => copiesText(tally(row).copies) },
                ...M.ARRIVAL_STEPS.map(step),
            ], rows, { limit: 9, more: (hidden) => (hidden === 1 ? "Voir la semaine d'avant" : "Voir les " + count(hidden) + " semaines d'avant") }));
        };
        if (arrivalsMode !== "all" && !a.period.modes[arrivalsMode].copies) arrivalsMode = "all";
        draw();
        const weeks = h("article", { class: "card span" },
            h("h3", { text: "Semaine par semaine" }),
            h("p", { class: "sub", text: "Chaque nouvelle copie compte dans la semaine de son premier rapport, du lundi au dimanche en UTC, avec tout ce qu'elle a fait depuis : les dernières semaines se remplissent encore. Un certificat qui marche : la connexion Apple réussie, son propre certificat importé, ou Cartouche qui dit le sien valide ; un jeu installé en suppose un. Le tunnel ne compte que les copies signées avec un identifiant Apple, dans Cartouche ou par le SideStore du joueur : un démarrage qui l'a dit ouvert, le tunnel de WireGuard venu après son étape ou le bandeau de l'accueil, ou un renouvellement de Cartouche par lui-même. Un autre jour : une partie un deuxième jour. Sous " + M.LEAST + " copies, une ligne ne dit que leur nombre ; un filtre de version ou d'appareil garde les copies qui ont commencé avec." }),
            holder);

        // How the copies of each week were signed.
        const ways = h("article", { class: "card span" },
            h("h3", { text: "Comment elles sont signées" }),
            h("p", { class: "sub", text: "D'après le premier démarrage de chaque copie qui le dit : avec un identifiant Apple dans Cartouche, installée par le SideStore du joueur, ou avec son propre certificat, donné par l'Installeur Cartouche ou signée par une app sur l'iPhone. Non dit : une copie qui n'est jamais allée jusque-là." }),
            table([
                { label: "Semaine", cell: weekLabel },
                { label: "Nouvelles copies", numeric: true, cell: (row) => copiesText(row.all.copies) },
                ...M.ARRIVAL_MODES.map((mode) => ({
                    label: ARRIVAL_MODES[mode],
                    numeric: true,
                    cell: (row) => {
                        const copies = row.modes[mode].copies;
                        if (!copies) return DASH;
                        return [copiesText(copies), copies >= M.LEAST && row.all.copies >= M.FEW ? h("small", { text: " " + percent(copies / row.all.copies) }) : null];
                    },
                })),
            ], rows, { limit: 9, more: (hidden) => (hidden === 1 ? "Voir la semaine d'avant" : "Voir les " + count(hidden) + " semaines d'avant") }));

        // Where the first game of those that installed one came from.
        const paths = card("D'où vient leur premier jeu", plural(a.installed, "nouvelle copie a", "nouvelles copies ont") + " installé un jeu : de Cartouche Cloud, de leur Mac par Cartouche Builder, ou une IPA qu'elles avaient déjà, d'un fichier ou d'un dossier de jeux.",
            bars(a.paths.filter((path) => path.copies >= M.LEAST).map((path) => ({ label: ARRIVAL_PATHS[path.key], value: path.copies, figure: plural(path.copies, "copie", "copies"), note: percent(path.copies / Math.max(1, a.installed)), tone: "var(--s1)" })), { empty: "Moins de " + M.LEAST + " copies de chaque origine." }),
            a.paths.some((path) => path.copies > 0 && path.copies < M.LEAST) ? h("p", { class: "foot", text: "Une origine de moins de " + M.LEAST + " copies n'est pas montrée." }) : null);

        // What they did at the steps the app measures on the way, and the
        // ways a button's share sheet or what a step asked said, or what the
        // files chosen were, each from three copies; a way named null goes
        // without saying.
        const waysOf = (offer) => (offer === "folderChoose" ? STORAGE : TAKEN_KINDS[offer] || {});
        const kindsText = (names, kinds) => {
            const said = (kinds || []).filter((kind) => kind.copies >= M.LEAST && names[kind.key] !== null);
            return said.length ? h("small", { class: "block", text: said.map((kind) => (names[kind.key] || kind.key) + " : " + count(kind.copies)).join(", ") }) : null;
        };
        const measured = h("article", { class: "card span" },
            h("h3", { text: "Aux étapes mesurées" }),
            h("p", { class: "sub", text: "Les nouvelles copies de la période, chacune une fois, d'une version qui mesure ces étapes (décisions 231, 239, 241, 242 et 260) : celles à qui l'étape est venue à l'écran, celles qui ont touché chacun de ses boutons, avec où la feuille de partage d'un bouton a envoyé ce qu'il partage, et celles qui ont fait ce que l'étape demandait : le tunnel de WireGuard ouvert, après son étape ou le bandeau de l'accueil, un dossier des jeux choisi, avec la durée en médiane, l'iPhone lié à Cartouche Cloud, puis un premier jeu envoyé sur son compte, compté sur les copies liées. Un fichier choisi pour un jeu qui n'est pas une IPA : ce qu'il était, d'après le message de Cartouche, et les copies qui ont installé un jeu ensuite, d'où qu'il vienne ; la page ne le compte pas parmi les erreurs. Une part se lit sur celles qui ont vu l'étape." }),
            table([
                { label: "Étape", cell: (row) => [MEASURED_STEPS[row.key] || row.key, kindsText(CHOSEN_FILES, row.files)] },
                { label: "Vue", numeric: true, cell: (row) => (row.shown === null ? DASH : [copiesText(row.shown), MEASURED_BASE[row.key] ? h("small", { text: " " + MEASURED_BASE[row.key] }) : null]) },
                {
                    label: "Boutons touchés",
                    wide: true,
                    cell: (row) => {
                        if (row.few) return h("small", { text: "trop peu de copies" });
                        if (!row.tapped.length) return DASH;
                        return row.tapped.map((button) => h("div", {}, OFFERS[button.offer] || button.offer, " ", h("b", { text: copiesText(button.copies) }),
                            row.shown >= M.LEAST && button.copies >= M.LEAST ? h("small", { text: " " + percent(button.copies / row.shown) }) : null,
                            kindsText(waysOf(button.offer), button.sent)));
                    },
                },
                {
                    label: "Fait",
                    cell: (row) => {
                        if (row.taken === null) return DASH;
                        if (row.few) return h("small", { text: "trop peu de copies" });
                        return [
                            MEASURED_TAKEN[row.key] + " ", h("b", { text: copiesText(row.taken) }),
                            row.shown >= M.LEAST && row.taken >= M.LEAST ? h("small", { text: " " + percent(row.taken / row.shown) }) : null,
                            has(row.minutes) && row.taken >= M.LEAST ? h("small", { class: "block", text: "en " + duration(row.minutes) + ", en médiane" }) : null,
                            kindsText(waysOf(row.offer), row.kinds),
                        ];
                    },
                },
            ], a.measured));

        return [weeks, ways, paths, measured];
    }

    // What Check my installation found, on every copy that opened it, new
    // or not, and the buttons tapped under its links.
    function installChecks(model) {
        const c = model.checks;
        const title = "Vérifier mon installation";
        const sub = "Les copies qui ont ouvert Système › Vérifier mon installation (décision 243), nouvelles ou non, chacune une fois : à leur première vérification, celles qui avaient un maillon en rouge, qui casse la chaîne ; de celles-là, celles qui ont vérifié à nouveau, et celles dont la dernière vérification n'en trouvait plus. Puis chaque raison de régler un maillon, en rouge ou en orange, à la première vérification et à la dernière.";
        if (!c.copies) return [card(title, sub, empty("Aucune copie ne l'a ouvert sur cette période."))];
        if (c.few) return [card(title, sub, empty("Moins de " + M.LEAST + " copies l'ont ouvert : trop peu pour en dire plus."))];
        const said = c.reasons.filter((row) => row.first >= M.LEAST || row.last >= M.LEAST);
        const fixes = c.fixes.filter((row) => row.copies >= M.LEAST);
        return [
            h("article", { class: "card span" },
                h("h3", { text: title }),
                h("p", { class: "sub", text: sub }),
                facts([
                    ["Copies", count(c.copies)],
                    ["Un maillon en rouge à la première", copiesText(c.troubled), c.troubled >= M.LEAST ? percent(c.troubled / c.copies) : ""],
                    ["Vérifiées à nouveau", copiesText(c.again)],
                    ["Plus rien en rouge à la dernière", c.again >= M.LEAST ? copiesText(c.mended) : DASH, c.again >= M.LEAST && c.mended >= M.LEAST ? percent(c.mended / c.again) : ""],
                ]),
                table([
                    { label: "Maillon", cell: (row) => CHECK_LINKS[row.link] || row.link },
                    { label: "À régler", wide: true, cell: (row) => statusDot(row.problem ? "var(--serious)" : "var(--warning)", CHECK_REASONS[row.reason] || row.reason) },
                    { label: "Première", numeric: true, cell: (row) => (row.first ? copiesText(row.first) : DASH) },
                    { label: "Dernière", numeric: true, cell: (row) => (row.last ? copiesText(row.last) : DASH) },
                ], said, { limit: 8, empty: "Aucune raison de régler un maillon sur " + M.LEAST + " copies ou plus.", more: (hidden) => (hidden === 1 ? "Voir l'autre raison" : "Voir les " + count(hidden) + " autres raisons") }),
                said.length < c.reasons.length ? h("p", { class: "foot", text: "Une raison de moins de " + M.LEAST + " copies, à la première comme à la dernière, n'est pas montrée." }) : null),
            card("Boutons touchés sous un maillon", "Chaque copie une fois par bouton, sur " + plural(c.copies, "copie", "copies") + " qui ont ouvert la page.",
                bars(fixes.map((row) => ({ label: CHECK_FIXES[row.key] || row.key, value: row.copies, figure: plural(row.copies, "copie", "copies"), note: percent(row.copies / c.copies), tone: "var(--s1)" })),
                    { empty: c.fixes.length ? "Moins de " + M.LEAST + " copies pour chaque bouton." : "Aucun bouton touché." })),
        ];
    }

    // MARK: Versions

    // Where an error happened and why; its code when the app could not name
    // the cause, which says more than « Autre ».
    function errorLabel(error) {
        const unnamed = !error.cause || error.cause === "other" || error.cause === "unknown";
        return [
            (ORIGINS[error.origin] || error.origin || "?") + " › ",
            unnamed && error.error ? h("code", { class: "code" }, breakable(error.error.replace(/ (?=-?\d)/g, "\u00a0"))) : FAILURE_CAUSES[error.cause] || error.cause,
        ];
    }

    // A version Cartouche never published, which a copy built or signed
    // elsewhere says: LiveContainer's own, when it was built without
    // Cartouche's packaging.
    const UNPUBLISHED = "non publiée";
    const UNPUBLISHED_NOTE = "« Non publiée » : une version que Cartouche n'a jamais publiée, celle d'une copie construite ou signée ailleurs ; une copie construite sans l'empaquetage de Cartouche dit celle de LiveContainer.";
    const unpublishedTag = () => tag(UNPUBLISHED, "var(--other)");

    function versionsTable(model) {
        const rows = model.versions;
        if (!rows.length) return [card("Par version de Cartouche", null, empty())];
        // The newest Cartouche published, never one it did not.
        const newest = rows.find((row) => row.published)?.version ?? null;
        const table = h("div", { class: "scroll" }, h("table", {},
            h("thead", {}, h("tr", {}, ["Version", "Copies", "Ont joué", "Connexion Apple", "Config. terminée", "Parties finies mal", "Erreurs / 100 ouv.", "Erreur la plus répandue", "Vue"].map((label, index) => h("th", { class: index && index < 7 || index === 8 ? "n" : null, scope: "col", text: label })))),
            h("tbody", {}, rows.map((row) => {
                const signIn = row.signIn.copies ? row.signIn.okCopies / row.signIn.copies : null;
                const played = row.copies ? row.players / row.copies : null;
                const bad = row.sessions ? row.bad / row.sessions : null;
                const errors = row.opens ? (row.counted / row.opens) * 100 : null;
                return h("tr", { class: row.version === newest ? "newest" : null },
                    h("td", { class: "nowrap" }, h("b", { text: row.version || "?" }), row.version === newest ? tag("la plus récente") : row.published ? null : unpublishedTag()),
                    h("td", { class: "n" }, count(row.copies)),
                    h("td", { class: "n" }, shareText(row.copies ? { share: played, yes: row.players, known: row.copies } : null), meter(played, toneOf(played, 0.6, 0.35))),
                    h("td", { class: "n", title: row.signIn.copies ? count(row.signIn.okCopies) + " copies passées sur " + count(row.signIn.copies) + " qui l'ont tentée ; " + count(row.signIn.ok) + " réussites, " + count(row.signIn.failed) + " échecs" : "" },
                        shareText(row.signIn.copies ? { share: signIn, yes: row.signIn.okCopies, known: row.signIn.copies } : null), meter(signIn, toneOf(signIn, 0.8, 0.5))),
                    h("td", { class: "n" }, shareText(row.setUp), meter(row.setUp && row.setUp.share, toneOf(row.setUp && row.setUp.share, 0.6, 0.3))),
                    h("td", { class: "n" }, shareText(row.sessions ? { share: bad, yes: row.bad, known: row.sessions } : null, 1)),
                    h("td", { class: "n", title: row.errors > row.counted ? count(row.errors) + " erreurs envoyées, dont " + count(row.errors - row.counted) + " répétées avant que la copie rouvre l'app, comptées une fois" : "" }, has(errors) ? n0.format(errors) : DASH),
                    h("td", { class: "wide" }, row.topError ? [errorLabel(row.topError), " ", h("small", { class: "nowrap", text: plural(row.topError.copies, "copie", "copies") })] : DASH),
                    h("td", { class: "n" }, row.first === row.last ? dayText(row.last) : dayText(row.first) + " – " + dayText(row.last)));
            }))));
        return [h("article", { class: "card span" },
            h("h3", { text: "Santé de chaque version" }),
            h("p", { class: "sub", text: "Les copies, d'après les rapports de chaque version : à comparer d'une version à l'autre, nombres compris. Sous " + M.FEW + ", une part n'est donnée que par ses nombres, et quelques points d'écart entre deux versions ne disent rien. La connexion Apple compte les copies qui l'ont tentée et celles qui l'ont réussie ; la configuration, celles qui l'ont terminée ; les erreurs, une fois chacune tant que la copie ne rouvre pas l'app." + (rows.some((row) => !row.published) ? " " + UNPUBLISHED_NOTE : "") }),
            table)];
    }

    // MARK: Games on each model

    function compatibility(model, pickGame) {
        const c = model.compatibility;
        if (!c.games.length) return [card("Par appareil", null, empty("Aucune partie sur cette période."))];
        const head = h("tr", {}, h("th", { scope: "col", text: "Jeu" }), c.models.map((identifier) => {
            const label = deviceLabel(identifier);
            return h("th", { scope: "col" }, label.name, label.name !== identifier ? h("small", { text: identifier }) : null);
        }));
        const rows = c.games.map((game) => h("tr", {},
            h("td", { class: "cellname" }, h("div", { class: "game small" }, cover(game.id, game.cover, game.name), h("div", {}, h("b", { text: gameName(game.id, game.name) })))),
            game.cells.map((cell, index) => {
                if (!cell) return h("td", {}, h("span", { class: "cell none", text: "·" }));
                const figure = has(cell.fps) ? one(cell.fps) : cell.status === "none" ? "0" : DASH;
                const node = h("span", { class: "cell", "--tone": STATUS_TONES[cell.status] }, figure, h("small", { text: cell.target ? "/ " + cell.target : plural(cell.sessions, "partie", "parties") }));
                const lines = [deviceLabel(c.models[index]).name + " · " + STATUS[cell.status], ...verdictLines(cell).slice(1), has(cell.peak) ? "pic mémoire " + mib(cell.peak) : null].filter(Boolean);
                tipOn(node, gameName(game.id, game.name), lines);
                node.addEventListener("click", () => pickGame(game.id));
                return h("td", {}, node);
            })));
        const legend = h("ul", { class: "legend dots" }, M.STATUSES.map((key) => h("li", {}, h("i", { "--fill": STATUS_TONES[key] }), STATUS[key])), h("li", {}, "Le chiffre : images par seconde, pour la cadence visée."));
        return [h("article", { class: "card span" },
            h("h3", { text: "Chaque jeu sur chaque appareil" }),
            h("p", { class: "sub", text: "Les jeux les plus joués sur les modèles les plus utilisés, avec les règles des fiches des jeux. Un clic filtre la page sur le jeu." }),
            h("div", { class: "scroll" }, h("table", { class: "grid-table" }, h("thead", {}, head), h("tbody", {}, rows))),
            legend)];
    }

    const ACTIVITY = [
        { key: "iphones", label: "iPhones actifs", figure: (value) => plural(value, "iPhone", "iPhones") },
        { key: "sessions", label: "Parties", figure: (value) => plural(value, "partie", "parties") },
        { key: "hours", label: "Heures de jeu", figure: (value) => duration(value * 60) },
        { key: "opens", label: "Ouvertures de l'app", figure: (value) => plural(value, "ouverture", "ouvertures") },
        { key: "bad", label: "Parties qui finissent mal", figure: (value) => plural(value, "partie", "parties"), tone: "var(--critical)" },
        { key: "errors", label: "Erreurs", figure: (value) => plural(value, "erreur", "erreurs"), tone: "var(--serious)" },
    ];
    let activityKey = "iphones";
    function activity(model) {
        const holder = h("div");
        const tabs = h("div", { class: "tabs", role: "tablist" });
        let asTable = false;
        const toggle = h("button", { type: "button", class: "linkish", text: "Voir en tableau" });
        const draw = () => {
            const metric = ACTIVITY.find((item) => item.key === activityKey);
            tabs.replaceChildren(...ACTIVITY.map((item) => h("button", { type: "button", role: "tab", "aria-selected": String(item.key === activityKey), text: item.label, onclick: () => { activityKey = item.key; draw(); } })),
                h("span", { class: "spacer" }), toggle);
            const points = model.daily.map((day) => ({ label: dayText(day.day), title: long.format(new Date(day.day + "T00:00:00Z")), value: day[metric.key], figure: metric.figure(day[metric.key]), tone: metric.tone }));
            toggle.textContent = asTable ? "Voir le graphique" : "Voir en tableau";
            const body = asTable
                ? table([{ label: "Jour", cell: (point) => point.title }, { label: metric.label, numeric: true, cell: (point) => point.figure }], points.slice().reverse())
                : columns(points, { label: metric.label + " par jour", tone: metric.tone, decimal: metric.key === "hours" });
            holder.replaceChildren(tabs, body);
        };
        toggle.addEventListener("click", () => { asTable = !asTable; draw(); });
        draw();
        const shown = card("Par jour", "Chaque jour de la période, en UTC.", holder);
        shown.classList.add("span");
        return shown;
    }

    const weekday = new Intl.DateTimeFormat("fr-FR", { weekday: "long", timeZone: "UTC" });
    function weekdays(model) {
        // Monday first; each day of the week by its mean over the period.
        const days = Array.from({ length: 7 }, (_, index) => ({ index, days: 0, hours: 0, sessions: 0 }));
        for (const day of model.daily) {
            const index = (new Date(day.day + "T00:00:00Z").getUTCDay() + 6) % 7;
            days[index].days += 1;
            days[index].hours += day.hours;
            days[index].sessions += day.sessions;
        }
        const name = (index) => {
            const text = weekday.format(new Date(Date.UTC(2026, 10, 9 + index)));
            return text.charAt(0).toUpperCase() + text.slice(1);
        };
        return card("Par jour de la semaine", "Temps de jeu d'un jour, en moyenne sur la période.",
            bars(days.filter((day) => day.days).map((day) => ({ label: name(day.index), value: day.hours / day.days, figure: duration((day.hours / day.days) * 60), note: one(day.sessions / day.days) + " parties", tip: ["moyenne de " + plural(day.days, "jour", "jours")] })), { empty: "Aucune partie sur cette période." }));
    }

    function eventsCard(model) {
        return card("Événements de l'app", "Tout ce que Cartouche a signalé, même ce que cette page ne détaille pas encore.",
            bars(model.eventNames.map((row) => ({ label: EVENTS[row.key] || row.key, sub: EVENTS[row.key] ? row.key : null, value: row.count, figure: count(row.count), note: plural(row.installs, "iPhone", "iPhones") })), { empty: "Aucun événement sur cette période." }));
    }

    // The verdict the games' table shows, "" for every game; the worst first.
    let gamesStatus = "";
    const STATUS_ORDER = ["none", "boots", "issues", "playable"];
    function gamesTable(model, pickGame) {
        if (!model.games.length) return card("Jeux joués", null, empty("Aucune partie sur cette période."));
        // The slowest 5% only once a game has parties read without their pauses.
        const slowest = model.games.some((game) => has(game.low5));
        const waiting = model.games.some((game) => game.low5Waiting);
        const builds = model.games.some((game) => game.build);
        const statuses = Object.fromEntries(model.gameStatuses.map((item) => [item.status, item]));
        if (gamesStatus && !(statuses[gamesStatus] && statuses[gamesStatus].games)) gamesStatus = "";
        const holder = h("div");
        const draw = () => {
            const choice = (status, label, games, tone, tip) => h("button", {
                type: "button",
                role: "tab",
                "aria-selected": String(gamesStatus === status),
                title: tip,
                onclick: () => {
                    gamesStatus = status;
                    draw();
                },
            }, tone ? h("span", { class: "status" }, h("i", { "--fill": tone }), label) : label, " ", h("b", { text: count(games) }));
            const tabs = h("div", { class: "tabs", role: "tablist", "aria-label": "Verdict" },
                choice("", "Tous", model.games.length),
                STATUS_ORDER.filter((status) => statuses[status] && statuses[status].games).map((status) =>
                    choice(status, STATUS[status], statuses[status].games, STATUS_TONES[status], STATUS_NOTES[status] + " " + plural(statuses[status].measured, "jeu mesuré", "jeux mesurés") + " sur au moins 3 iPhones.")));
            const shown = gamesStatus ? model.games.filter((game) => game.verdict.status === gamesStatus) : model.games;
            holder.replaceChildren(tabs, gamesRows(shown));
        };
        const gamesRows = (shown) =>
            table([
                { label: "Jeu", cell: gameCell, sort: (game) => gameName(game.id, game.name), numeric: false },
                { label: "Verdict", cell: (game) => verdictPill(game.verdict), sort: (game) => M.STATUSES.indexOf(game.verdict.status) * 1000 - game.verdict.iphones, numeric: false },
                { label: "iPhones", numeric: true, cell: (game) => count(game.iphones), sort: (game) => game.iphones },
                { label: "Parties", numeric: true, cell: (game) => count(game.sessions), sort: (game) => game.sessions },
                { label: "Temps", numeric: true, cell: (game) => duration(game.minutes), sort: (game) => game.minutes },
                { label: "Images/s", numeric: true, cell: (game) => [one(game.fps), game.target ? h("small", { text: " / " + game.target }) : null], sort: (game) => game.cadence ?? -1 },
                slowest ? { label: "5 % lents", numeric: true, cell: (game) => (has(game.low5) ? one(game.low5) : game.low5Waiting ? h("small", { text: "attend", title: "Le 5 % le plus lent ne compte qu'à partir de la lecture 2 du journal, qui retire les pauses." }) : DASH), sort: (game) => game.low5 ?? -1 } : null,
                { label: "Saccades/min", numeric: true, cell: (game) => one(game.stutters), sort: (game) => game.stutters ?? -1 },
                { label: "Pic mémoire", numeric: true, cell: (game) => [mib(game.peak), game.tightest ? h("small", { text: " · " + percent(game.tightest.ratio) }) : null], sort: (game) => (game.tightest ? game.tightest.ratio : -1) },
                { label: "Fins", cell: (game) => h("div", { class: "endcell" }, endBar(game.ends)), sort: (game) => game.badShare ?? -1, numeric: true },
                builds ? { label: "nxnative", mono: true, cell: (game) => [game.build ? game.build.slice(0, 8) : DASH, game.builds > 1 ? h("small", { text: " +" + (game.builds - 1) }) : null], sort: (game) => game.build || "", numeric: false } : null,
                { label: "Dernière", numeric: true, cell: (game) => dayText(game.last), sort: (game) => game.last, },
            ].filter(Boolean), shown, { pick: (game) => pickGame(game.id), limit: 20, more: (hidden) => (hidden === 1 ? "Voir l'autre jeu" : "Voir les " + count(hidden) + " autres jeux") });
        draw();
        return h("article", { class: "card span" },
            h("h3", { text: "Jeux joués" }),
            h("p", { class: "sub", text: "Le verdict suit les règles des fiches des jeux : chaque iPhone compte une fois, par la médiane de ses parties. Le pic mémoire est le plus haut, avec la part de la limite d'iOS que le jeu a le plus approchée." + (!slowest && waiting ? " Les 5 % les plus lents viendront avec les parties lues sans leurs pauses (lecture 2 du journal)." : "") + " Les plus joués d'abord ; un clic sur un jeu filtre toute la page." }),
            holder);
    }

    function fluidity(model) {
        const f = model.fluidity;
        if (!f.sessions) return [card("Fluidité", null, empty("Aucune partie sur cette période."))];
        const target = f.target ? 1000 / f.target : null;
        return [
            card("Cadence tenue", "Images par seconde de chaque partie, rapportées à celles que le jeu vise.",
                facts([["Médiane", has(f.cadence) ? percent(f.cadence) : DASH], ["Images/s médianes", one(f.fps), f.target ? "/ " + f.target : ""], ["5 % les plus lents", one(f.low5), has(f.low5) ? "im./s" : ""]]),
                columns(f.bins.map((bin) => ({ label: bin.label, title: bin.label + " de la fréquence visée", value: bin.count, figure: plural(bin.count, "partie", "parties"), tone: TONES[bin.tone] })), { height: 120, bins: true, allLabels: true, label: "Parties par cadence tenue" }),
                f.low5Waiting ? h("p", { class: "foot", text: "Les 5 % les plus lents ne comptent que dans les parties lues sans leurs pauses, ni le jeu laissé derrière la console, ni Cartouche en arrière-plan (lecture 2 du journal) : " + plural(f.low5Waiting, "partie lue avant n'y compte pas", "parties lues avant n'y comptent pas") + (f.low5Measured ? ", " + count(f.low5Measured) + " y comptent." : ".") }) : null),
            card("Temps d'une image", "p50, p95 et p99 : médianes des parties.",
                percentiles(f.frameMs.map((item) => ({ key: item.key, value: item.value })), target, "Temps d'une image"),
                facts([["Images en retard", has(f.overTarget) ? one(f.overTarget) : DASH, "%"], ["Non affichées", has(f.dropped) ? one(f.dropped) : DASH, "%"]])),
            card("Travail du GPU", "Temps de GPU d'une image.",
                percentiles(f.gpuMs.map((item) => ({ key: item.key, value: item.value })), target, "Travail du GPU"),
                h("p", { class: "minor", text: "Upscaler : la part des parties, et son temps de GPU médian par image." }),
                bars(f.upscaler.map((item) => ({ label: UPSCALERS[item.key] || item.key, value: item.count / f.sessions, figure: percent(item.count / f.sessions), note: has(item.gpuMs) ? ms(item.gpuMs) : null, tip: [plural(item.count, "partie", "parties")] })), { max: 1, meter: true, empty: "Pas d'upscaler mesuré sur cette période." })),
            card("Saccades", "Images nettement plus longues que les précédentes, et ce qu'elles attendaient.",
                facts([["Par minute", one(f.stutters.perMinute)], ["Au total", count(f.stutters.count)], ["Attente des shaders", has(f.shaderStall) ? n0.format(f.shaderStall) : DASH, "ms/min"]]),
                segmented(f.stutters.causes.map((cause) => ({ label: CAUSES[cause.key], value: cause.count, tone: CAUSE_TONES[cause.key] })))),
            card("Démarrage d'une partie", "Préparation des pipelines avant la première image.",
                facts([["Médiane", has(f.prepare.seconds) ? one(f.prepare.seconds) : DASH, "s"], ["La plus longue", has(f.prepare.longest) ? one(f.prepare.longest) : DASH, "s"], ["Pipelines préparés", count(f.prepare.lines)]])),
            card("Son, écran et contenu", null,
                facts([
                    ["Coupures du son", has(f.audio) ? two(f.audio) : DASH, "/min"],
                    ["Parties avec coupures", shareText(f.audioAny)],
                    ["Sur une télé", shareText(f.tv)],
                    ["Autour du pli d'un Duo", shareText(f.fold)],
                    ["Avec contenu additionnel", shareText(f.dlc)],
                    ["Avec des mods", shareText(f.mods)],
                    ["Avec des triches", shareText(f.cheats)],
                    ["Têtes des Mii de la console du joueur", shareText(f.miiHeads)],
                    ["Avec des captures dans l'album", shareText(f.album)],
                    ["Captures non enregistrées", count(f.albumFailed)],
                    ["Build nxnative modifié", shareText(f.changed)],
                    ["GPU sans BC : textures converties", shareText(f.bcConverted)],
                    ["Converties : parties avec une image", shareText(f.bcConvertedPlayed)],
                ])),
            card("Réglages nxnative", "Les réglages DM_ qui changent d'une partie à l'autre, et leurs valeurs : les plus partagés d'abord.",
                f.variedSettings.length
                    ? h("dl", { class: "settings" }, f.variedSettings.map((item) => h("div", {},
                        h("dt", {}, item.key, h("small", { text: " " + item.values.slice(0, 3).map((value) => (value.value === null ? "non réglé" : value.value) + " " + percent(value.count / item.sessions)).join(" · ") + (item.values.length > 3 ? " · …" : "") })),
                        h("dd", {}, segmented(item.values.slice(0, 6).map((value, index) => ({ label: value.value === null ? "non réglé" : item.key + "=" + value.value, value: value.count, tone: value.value === null ? "var(--other)" : ["var(--s1)", "var(--s2)", "var(--s3)", "var(--p99)", "var(--p50)", "var(--warning)"][index], figure: plural(value.count, "partie", "parties") })), { thin: true })))))
                    : empty("Aucun réglage ne change d'une partie à l'autre."),
                f.sameSettings.length ? h("p", { class: "foot", text: "Identiques dans toutes les parties : " + f.sameSettings.join(", ") }) : null,
                h("p", { class: "foot", text: "Lecture du journal : " + (f.readers.map((item) => "version " + item.key + " (" + count(item.count) + ")").join(", ") || DASH) + " · " + plural(f.frames, "image comptée", "images comptées") })),
            f.gameVersions.length ? card("Versions des jeux", null,
                bars(f.gameVersions.map((item) => ({ label: item.key, value: item.count, figure: plural(item.count, "partie", "parties") })))) : null,
        ];
    }

    function heat(model) {
        const t = model.heat;
        const total = t.minutes.reduce((all, item) => all + item.minutes, 0);
        if (!model.fluidity.sessions) return [card("Chaleur", null, empty("Aucune partie sur cette période."))];
        return [
            card("États thermiques", "Le temps passé dans chaque état qu'iOS signale.",
                segmented(t.minutes.map((item) => ({ label: THERMAL[item.key], value: item.minutes, tone: THERMAL_TONES[item.key], figure: duration(item.minutes) })), { empty: "Pas d'état thermique dans ces parties." }),
                facts([["Parties qui chauffent", shareText(t.hot)], ["Chaude au bout de", has(t.seriousAfter) ? one(t.seriousAfter) : DASH, "min"]])),
            card("Énergie", "Médianes des parties.",
                // What nxnative does not measure on iOS, such as the GPU's busy
                // time, which every session says is 0, is left out.
                facts([
                    has(t.watts) ? ["CPU", two(t.watts), "W"] : null,
                    has(t.cpu) ? ["Charge CPU (100 % = un cœur)", n0.format(t.cpu), "%"] : null,
                    has(t.performanceCores) ? ["Cœurs performance", n0.format(t.performanceCores), "%"] : null,
                    has(t.gpuBusy) ? ["GPU occupé", n0.format(t.gpuBusy), "ms/s"] : null,
                    ["Économie d'énergie", total ? percent(t.lowPowerMinutes / Math.max(t.playMinutes, total)) : DASH, "du temps"],
                    ["Parties en économie", shareText(t.lowPower)],
                ])),
            card("Jeux qui chauffent le plus", "Part du temps en état chaud ou critique, des jeux mesurés une demi-heure au moins.",
                bars(t.byGame.map((game) => ({ label: gameName(game.id, game.name), value: game.hotShare, figure: percent(game.hotShare), tone: game.hotShare >= 0.4 ? "var(--critical)" : game.hotShare >= 0.2 ? "var(--serious)" : "var(--s1)", tip: [duration(game.minutes) + " mesurées", plural(game.iphones, "iPhone", "iPhones")] })), { max: 1, meter: true, empty: "Aucun jeu n'a chauffé." })),
        ];
    }

    // A limit in GiB, or in MiB when another reads the same in GiB, as
    // 8,192 and 8,191 MiB do.
    function limitLabel(key, limits) {
        if (!has(key)) return "Inconnue";
        const alike = limits.filter((item) => has(item.key) && mib(item.key) === mib(key));
        return alike.length > 1 ? count(key) + " Mio" : mib(key);
    }

    function memory(model) {
        const m = model.memory;
        return [
            card("Au plus près de la limite", "La partie de chaque jeu qui a le plus approché la limite d'iOS de son iPhone : son pic, face à la limite (le trait).",
                bars(m.byGame.map((game) => ({
                    label: gameName(game.id, game.name),
                    value: game.peak,
                    mark: game.limit,
                    figure: mib(game.peak),
                    note: percent(game.ratio),
                    tone: game.ratio >= 0.9 ? "var(--critical)" : game.ratio >= 0.75 ? "var(--warning)" : "var(--s1)",
                    tip: ["limite de l'iPhone " + mib(game.limit), "pic le plus haut " + mib(game.highest), "pic médian " + mib(game.median)],
                })), { max: Math.max(1, ...m.byGame.map((game) => Math.max(game.peak, game.limit))), meter: true, empty: "Pas de mesure de mémoire sur cette période." })),
            card("Mémoire des parties", "Médianes des parties.",
                facts([["Pic", mib(m.peak)], ["Pic le plus haut", mib(m.highest)], ["Mémoire du GPU", mib(m.gpuPeak)], ["Marge la plus basse", mib(m.headroom)], ["Marge minimale vue", mib(m.lowestHeadroom)], ["Pic exact du système", shareText(m.exactPeak)], ["Mémoire dans un fichier", shareText(m.guestFile)]])),
            card("Limite d'iOS", "La limite qu'iOS donne à Cartouche et à ses jeux, par iPhone.",
                bars(m.limits.map((item) => ({ label: limitLabel(item.key, m.limits), value: item.count, figure: plural(item.count, "iPhone", "iPhones"), tone: item.key && item.key < 4096 ? "var(--warning)" : "var(--s1)" }))),
                facts([["Mémoire augmentée", shareText(m.increased)]])),
        ];
    }

    function endings(model) {
        const e = model.endings;
        const builds = e.byBuild.some((build) => build.build);
        return [
            card("Fin des parties", "Comment chaque partie s'est terminée, d'après son journal.",
                segmented(M.ENDS.map((kind) => ({ label: ENDS[kind], value: e.ends[kind], tone: END_TONES[kind], figure: count(e.ends[kind]) })), { empty: "Aucune partie sur cette période." }),
                e.ends.unknown ? h("p", { class: "minor", text: "Une fin inconnue est un jeu que le joueur a fermé, ou qu'iOS a arrêté sans un mot : seuls un plantage, la mémoire et un démarrage raté comptent contre un jeu." }) : null,
                e.gpuLost.read ? h("p", { class: "minor", text: "Pertes du GPU : " + count(e.gpuLost.count) + " sur " + plural(e.gpuLost.read, "plantage lu", "plantages lus") + " depuis la lecture " + M.GPU_LOST_READER + " du journal. Le système a retiré le GPU au jeu après des erreurs du GPU, et nxnative l'a arrêté." }) : null),
            !builds ? null : card("Par build de nxnative", "Les builds vus le plus récemment d'abord, avec le jour où chacun est apparu.",
                bars(e.byBuild.map((build) => ({ label: build.build ? build.build.slice(0, 12) : "inconnu", sub: build.first ? "depuis le " + dayText(build.first) : null, value: build.sessions, figure: plural(build.sessions, "partie", "parties"), note: build.sessions ? percent(build.bad / build.sessions) + " mal finies" : null, tone: build.sessions && build.bad / build.sessions >= 0.1 ? "var(--critical)" : "var(--s1)" })))),
            h("article", { class: "card span" }, h("h3", { text: "Plantages" }),
                h("p", { class: "sub", text: "Un plantage dans le code du jeu est groupé par son adresse (module + décalage) : la même adresse sur plusieurs iPhones est le même bug. Un arrêt du jeu (SIGABRT) passe toujours par la même adresse du système, quelle qu'en soit la raison : il est groupé par jeu, avec ses parties. Les plus répandus d'abord." }),
                table([
                    { label: "Plantage", cell: (crash) => crashLabel(crash), sort: (crash) => (crash.where === "code" ? 1 : 0) * 100 + (crash.signal ?? 0), numeric: false },
                    { label: "Jeu", wide: true, cell: (crash) => crash.games.map((id) => gameName(id, M.gameOf(catalog, id).name)).slice(0, 4).join(", ") + (crash.games.length > 4 ? "…" : "") || DASH },
                    { label: "Fois", numeric: true, cell: (crash) => [count(crash.count), crash.of ? h("small", { text: " en " + plural(crash.of, "partie", "parties") }) : null], sort: (crash) => crash.count },
                    { label: "iPhones", numeric: true, cell: (crash) => count(crash.iphones), sort: (crash) => crash.iphones },
                    { label: "Adresse", mono: true, cell: (crash) => (crash.where === "code" ? [crash.pc, crash.lr ? h("small", { class: "block", text: "← " + crash.lr }) : null] : DASH) },
                    builds ? { label: "nxnative", mono: true, cell: (crash) => crash.builds.map((build) => build.slice(0, 8)).slice(0, 3).join(", ") + (crash.builds.length > 3 ? " +" + (crash.builds.length - 3) : "") || DASH } : null,
                    { label: "Cartouche", cell: (crash) => crash.versions.slice(0, 2).join(", ") + (crash.versions.length > 2 ? "…" : "") || DASH },
                    { label: "Dernier", numeric: true, cell: (crash) => dayText(crash.last), sort: (crash) => crash.last },
                ].filter(Boolean), e.crashes, { empty: "Aucun plantage sur cette période.", limit: 12 })),
        ];
    }
    // A crash by its signal, and where: in the game's code, or an abort.
    function crashLabel(crash) {
        const name = has(crash.signal) ? SIGNALS[crash.signal] || "signal " + crash.signal : "Arrêt";
        const where = crash.where === "code" ? "dans le code du jeu" : crash.signal === 6 || !has(crash.signal) ? "arrêt du jeu" : "dans le système";
        return [h("b", { text: name }), h("small", { class: "block", text: where }), crash.cause ? tag(END_CAUSES[crash.cause] || crash.cause, "var(--critical)") : null];
    }

    function devices(model) {
        const d = model.devices;
        const ranked = (items, label = (key) => key, sub) => bars(items.map((item) => ({ label: has(item.key) ? label(item.key) : "Inconnu", sub: sub ? sub(item.key) : null, value: item.count, figure: count(item.count) })));
        return [
            card("Modèles", "Chaque iPhone une fois, tel qu'il s'est présenté en dernier.", ranked(d.models.slice(0, 12), (key) => deviceLabel(key).name, (key) => deviceLabel(key).sub),
                d.models.length > 12 ? h("p", { class: "foot", text: "Et " + plural(d.models.length - 12, "autre modèle", "autres modèles") + " : " + plural(d.models.slice(12).reduce((all, item) => all + item.count, 0), "appareil", "appareils") + "." }) : null),
            card("iOS", null, ranked(d.ios, (key) => "iOS " + key)),
            card("Versions de Cartouche", null, ranked(d.versions, (key) => key, (key) => (d.versions.find((item) => item.key === key)?.published === false ? UNPUBLISHED : null)),
                d.updates.length ? h("p", { class: "foot", text: "Mises à jour : " + d.updates.map((item) => item.key + " (" + count(item.count) + ")").join(", ") }) : null,
                d.moves.length ? h("p", { class: "foot", text: "Autres changements de version, une version plus ancienne installée de nouveau ou une version jamais publiée : " + d.moves.map((item) => item.key + " (" + count(item.count) + ")").join(", ") }) : null),
            card("Langue de Cartouche", null, ranked(d.languages, language)),
            card("Langue de l'iPhone", "La première de ses langues, sans sa région. Les iPhones la disent à partir de la version qui suit la 0.15.1.", ranked(d.deviceLanguages, language)),
            card("Jeux installés par iPhone", null,
                columns(d.games.map((bin) => ({ label: bin.label, title: bin.label, value: bin.count, figure: plural(bin.count, "iPhone", "iPhones") })), { height: 110, bins: true, allLabels: true, label: "iPhones par nombre de jeux" }),
                facts([["Ouvertures de l'app", count(d.opens)]])),
        ];
    }

    function installs(model) {
        const i = model.installs;
        if (!i.count) return [card("Jeux installés ou mis à jour", null, empty("Aucun jeu installé ni mis à jour sur cette période."))];
        return [
            card("Jeux installés ou mis à jour", plural(i.count, "installation", "installations") + " sur " + plural(i.iphones, "iPhone", "iPhones") + ".",
                bars(i.byGame.map((row) => ({ label: gameName(row.key, row.name), value: row.count, figure: count(row.count), note: plural(row.installs, "iPhone", "iPhones") })))),
            card("D'où ils viennent", i.fromKnown ? "Ce que " + plural(i.fromKnown, "installation dit", "installations disent") + " de leur provenance, depuis la 0.15.0." : "Les versions de cette période ne le disent pas encore.",
                bars(i.from.map((row) => ({ label: SOURCES[row.key] || row.key, value: row.count, figure: count(row.count), note: plural(row.installs, "iPhone", "iPhones"), tone: row.key === "cloud" ? "var(--s2)" : row.key === "mac" ? "var(--s3)" : "var(--s1)" })), { empty: "Aucune installation ne dit d'où elle vient." }),
                i.link.length ? h("p", { class: "foot", text: "Depuis le Mac : " + i.link.map((row) => (LINKS[row.key] || row.key) + " " + count(row.count)).join(", ") + "." }) : null,
                i.relayed ? h("p", { class: "foot", text: "Depuis le NAS par le Mac, sur son Ethernet puis par le câble : " + count(i.relayed) + "." }) : null,
                i.otherFolder ? h("p", { class: "foot", text: "Copie d'un autre dossier de jeux que le premier : " + percent(i.otherFolder.share) + "." }) : null),
            i.versions.length ? card("Versions installées", null, bars(i.versions.map((row) => ({ label: row.key, value: row.count, figure: count(row.count) })))) : null,
            i.builds.length ? card("Builds nxnative installés", null, bars(i.builds.map((row) => ({ label: row.key, value: row.count, figure: count(row.count) })))) : null,
        ];
    }

    function errors(model) {
        const e = model.errors;
        const unpublished = new Set(model.unpublished);
        const s = e.signIn;
        const tried = s.succeeded + s.failed;
        return [
            card("Où l'app a échoué", plural(e.count, "erreur", "erreurs") + " sur " + plural(e.iphones, "iPhone", "iPhones") + (e.background ? ", " + percent(e.background.share) + " en arrière-plan." : "."),
                bars(e.byOrigin.map((row) => ({ label: ORIGINS[row.key] || row.key, value: row.count, figure: count(row.count), note: plural(row.installs, "iPhone", "iPhones") })), { empty: "Aucune erreur sur cette période." })),
            card("Pourquoi", "La cause que l'app tire de l'erreur, de ses codes et de l'étape atteinte, jamais de son texte.",
                bars(e.byCause.slice(0, 12).map((row) => ({ label: FAILURE_CAUSES[row.key] || row.key, value: row.count, figure: count(row.count), note: plural(row.installs, "iPhone", "iPhones") })), { empty: "Aucune erreur sur cette période." }),
                e.byCause.length > 12 ? h("p", { class: "foot", text: "Et " + plural(e.byCause.length - 12, "autre cause", "autres causes") + ", " + plural(e.byCause.slice(12).reduce((all, row) => all + row.count, 0), "erreur", "erreurs") + " en tout." }) : null),
            card("Connexion Apple", tried ? plural(s.succeeded, "connexion réussie", "connexions réussies") + " sur " + plural(tried, "essai", "essais") + (s.failed ? ", " + plural(s.failed, "échec", "échecs") + " sur " + plural(s.iphones, "iPhone", "iPhones") + "." : ".") : "Aucune connexion sur cette période.",
                facts([
                    ["Réussite", tried ? percent(s.succeeded / tried) : DASH],
                    ["VPN connecté aux échecs", shareText(s.vpn)],
                    ["Fichier de jumelage", shareText(s.pairing)],
                    ["Code demandé", shareText(s.codeAsked)],
                    ["Relancée seule", shareText(s.automatic)],
                    ["Durée d'un échec", has(s.seconds) ? n0.format(s.seconds) : DASH, "s"],
                    ["Durée d'une réussite", has(s.secondsOk) ? n0.format(s.secondsOk) : DASH, "s"],
                ]),
                bars(s.byStage.map((row) => ({ label: SIGN_IN_STAGES[row.key] || row.key, value: row.count, figure: count(row.count), note: plural(row.installs, "iPhone", "iPhones"), tip: ["étape atteinte"] })), { empty: "Aucun échec de connexion sur cette période." })),
            card("Par version de Cartouche", "Erreurs pour 100 ouvertures de l'app, les versions récentes d'abord, celles que Cartouche n'a pas publiées après. Une erreur qu'une copie rencontre encore avant de rouvrir l'app compte une fois.",
                bars(e.byVersion.filter((row) => row.opens).map((row) => ({ label: "Cartouche " + row.version, sub: row.published ? null : UNPUBLISHED, value: (row.counted / row.opens) * 100, figure: one((row.counted / row.opens) * 100) + " / 100", note: plural(row.counted, "erreur", "erreurs"), tip: [plural(row.opens, "ouverture", "ouvertures"), ...(row.errors > row.counted ? [plural(row.errors - row.counted, "répétition", "répétitions") + " en plus"] : [])] })), { empty: "Aucune erreur sur cette période." })),
            h("article", { class: "card span" }, h("h3", { text: "Codes d'erreur" }),
                h("p", { class: "sub", text: (e.newest ? "D'abord celles que la " + e.newest + ", la version publiée la plus récente, envoie encore, puis celles qu'elle n'envoie plus ; dans chaque groupe, " : "") + "celles que le plus de copies ont rencontrées d'abord : cause, étape atteinte, cas de l'erreur, domaines et codes de l'erreur et de celles qu'elle contient, jamais son texte. « Nouvelle » : seule la version la plus récente l'a envoyée ; « plus vue » : elle ne l'a pas envoyée, sur " + count(M.GONE_COPIES) + " copies au moins." }),
                table([
                    { label: "Où", cell: (row) => [ORIGINS[row.origin] || row.origin || DASH, row.state ? tag(ERROR_STATES[row.state][0] + e.newest, ERROR_STATES[row.state][1]) : null], sort: (row) => row.origin || "", numeric: false },
                    { label: "Cause", cell: (row) => (row.cause ? FAILURE_CAUSES[row.cause] || row.cause : DASH), sort: (row) => row.cause || "", numeric: false },
                    { label: "Étape", mono: true, cell: (row) => row.stage || DASH },
                    { label: "Cas", mono: true, cell: (row) => row.kind || DASH },
                    { label: "Erreur", mono: true, cell: (row) => row.error || DASH },
                    { label: "Fois", numeric: true, cell: (row) => count(row.count), sort: (row) => row.count },
                    { label: "iPhones", numeric: true, cell: (row) => count(row.iphones), sort: (row) => row.iphones },
                    { label: "Arrière-plan", numeric: true, cell: (row) => shareText(row.background) },
                    { label: "Versions", cell: (row) => row.versions.map((version) => (unpublished.has(version) ? version + " (" + UNPUBLISHED + ")" : version)).join(", ") || DASH },
                    { label: "Dernière", numeric: true, cell: (row) => dayText(row.last), sort: (row) => row.last },
                ], e.byCode, { empty: "Aucune erreur sur cette période.", limit: 12 })),
        ];
    }

    function problems(model) {
        const p = model.problems;
        const github = p && p.github;
        const list = github && github.issues ? github.issues : [];
        const lines = list.length
            ? h("ul", { class: "issues" }, list.map((issue) => h("li", {},
                statusDot(issue.state === "OPEN" ? "var(--warning)" : "var(--good)", ""),
                h("span", {}, issue.url ? h("a", { href: issue.url, target: "_blank", rel: "noopener noreferrer", text: issue.title || "#" + issue.number }) : h("b", { text: issue.title || "#" + issue.number }),
                    " ", h("small", { text: "#" + issue.number + " · " + (issue.created ? dayText(issue.created.slice(0, 10)) : "") + (issue.comments ? " · " + plural(issue.comments, "réponse", "réponses") : "") + (issue.labels && issue.labels.length ? " · " + issue.labels.join(", ") : "") })))))
            : empty(github && github.error ? "GitHub : " + github.error + "." : github ? "Aucun problème signalé." : "Le serveur n'a pas le jeton des problèmes : ils l'attendent dans la base.");
        return [
            card("Problèmes signalés", "Envoyés depuis Système › Signaler un problème, déposés dans le dépôt privé" + (github && github.repository ? " " + github.repository : "") + ".",
                facts([["Ouverts", github ? count(github.open) : DASH], ["Fermés", github ? count(github.closed) : DASH], ["Aujourd'hui", count(p ? p.today : null)], ["En attente de GitHub", count(p ? p.waiting : null)]]),
                lines),
        ];
    }

    // MARK: Renewals

    function renewalsSection(model) {
        const r = model.renewals;
        const tried = r.tried;
        const ranked = (rows, label, unit = ["copie", "copies"]) => bars(rows.map((row) => ({ label: label(row), value: row.count, figure: count(row.count), note: plural(row.installs, unit[0], unit[1]) })));
        return [
            card("Signatures renouvelées", plural(r.renewed, "signature renouvelée", "signatures renouvelées") + " sur " + plural(r.renewedCopies, "copie", "copies") + ", vues au lancement suivant.",
                columns(r.daily.map((day) => ({ label: dayText(day.day), title: long.format(new Date(day.day + "T00:00:00Z")) + (day.failed ? " · " + plural(day.failed, "échec", "échecs") : ""), value: day.renewed, figure: plural(day.renewed, "renouvelée", "renouvelées") + (day.failed ? ", " + plural(day.failed, "échec", "échecs") : ""), tone: day.failed > day.renewed ? "var(--critical)" : "var(--good)" })), { height: 110, label: "Signatures renouvelées par jour" }),
                h("p", { class: "sub", text: "Ce qui les a renouvelées :" }),
                segmented(r.via.map((row) => ({ label: RENEWAL_VIA[row.key] || row.key, value: row.count, tone: RENEWAL_VIA_TONES[row.key] || "var(--other)", figure: count(row.count) })), { empty: "Aucune signature renouvelée sur cette période." })),
            card("Quand Cartouche se renouvelle lui-même", tried ? plural(r.through, "copie y est arrivée", "copies y sont arrivées") + " sur " + plural(tried, "qui a essayé", "qui ont essayé") + "." : "Aucun essai sur cette période.",
                facts([
                    ["Réussis", count(r.done)],
                    ["Tout seul", shareText(r.automatic), r.automatic ? "sans le joueur" : ""],
                    ["Durée médiane", has(r.seconds) ? n0.format(r.seconds) : DASH, "s"],
                    ["Échecs", count(r.failed), r.failed ? "sur " + plural(r.failedCopies, "copie", "copies") : ""],
                ]),
                ranked(r.why.slice(0, 8), (row) => (row.stage ? (RENEWAL_STAGES[row.stage] || row.stage) + " › " : "") + (FAILURE_CAUSES[row.cause] || row.cause)),
                r.stuck ? h("p", { class: "foot", text: plural(r.stuck, "copie a", "copies ont") + " échoué en dernier, sans renouvellement réussi depuis." }) : null),
            card("Jours de signature", "Ce qu'il restait à chaque copie à son dernier lancement.",
                segmented(r.signature.map((bin) => ({ label: bin.label, value: bin.count, tone: TONES[bin.tone], figure: plural(bin.count, "copie", "copies") })), { empty: "Pas encore de lancement." }),
                facts([["À 1 jour ou moins", count(r.low), r.low === 1 ? "copie" : "copies"]])),
            card("Mises à jour de Cartouche", plural(r.updates.count, "mise à jour", "mises à jour") + " sur " + plural(r.updates.copies, "copie", "copies") + (r.updates.failed ? ", " + plural(r.updates.failed, "échec", "échecs") + " sur " + plural(r.updates.failedCopies, "copie", "copies") + "." : "."),
                ranked(r.updates.byCause.slice(0, 6), (row) => FAILURE_CAUSES[row.key] || row.key),
                r.updates.moves ? h("p", { class: "foot", text: "Une mise à jour va d'une version publiée à une plus récente. " + (r.updates.moves === 1 ? "L'autre changement de version" : "Les " + count(r.updates.moves) + " autres changements de version") + ", une version plus ancienne installée de nouveau ou une version jamais publiée, " + (r.updates.moves === 1 ? "est" : "sont") + " dans Appareils et versions." }) : null,
                r.imported.length ? h("p", { class: "foot", text: "Certificats donnés : " + r.imported.map((row) => count(row.count) + " " + (IMPORT_OUTCOMES[row.key] || row.key) + " (" + plural(row.installs, "copie", "copies") + ")").join(", ") + "." }) : null),
            card("Quand Cartouche pour Mac le renouvelle", r.mac.done || r.mac.failed || r.mac.reinstalled ? plural(r.mac.done, "renouvellement", "renouvellements") + " sur " + plural(r.mac.macs, "Mac", "Macs") + ", d'un iPhone que le Mac atteint, par câble ou sur le Wi-Fi." : "Aucun renouvellement par un Mac sur cette période.",
                facts([
                    ["Réussis", count(r.mac.done)],
                    ["Demandés", shareText(r.mac.asked), r.mac.asked ? "par le joueur" : ""],
                    ["Par câble", shareText(r.mac.cable)],
                    ["Durée médiane", has(r.mac.seconds) ? n1.format(r.mac.seconds) : DASH, "s"],
                    ["Échecs", count(r.mac.failed), r.mac.failed ? "sur " + plural(r.mac.failedMacs, "Mac", "Macs") : ""],
                    ["Réinstallés par-dessus", count(r.mac.reinstalled), r.mac.reinstallFailed ? plural(r.mac.reinstallFailed, "échec", "échecs") + " de réinstallation" : "certificat disparu"],
                ]),
                ranked(r.mac.kinds.slice(0, 8), (row) => MAC_RENEWAL_KINDS[row.key] || row.key, ["Mac", "Macs"]),
                r.mac.signIns.length ? h("p", { class: "foot", text: "Connexions à Apple : " + r.mac.signIns.map((row) => (MAC_RENEWAL_KINDS[row.key] || row.key) + " (" + count(row.count) + ")").join(", ") + "." }) : null),
        ];
    }

    // MARK: Storage and saves

    function storageSection(model) {
        const st = model.storage;
        const sv = st.saves;
        const savesKnown = st.savesKind.reduce((all, row) => all + row.count, 0);
        const savesKept = st.savesKind.filter((row) => row.key !== "none").reduce((all, row) => all + row.count, 0);
        const ranked = (rows, label, unit = ["copie", "copies"]) => bars(rows.map((row) => ({ label: label(row.key), value: row.count, figure: count(row.count), note: plural(row.installs, unit[0], unit[1]) })));
        return [
            card("Où les copies gardent leurs jeux", "Au dernier lancement de chaque copie.",
                ranked(st.games, (key) => STORAGE[key] || key),
                facts([
                    ["Sauvegardes gardées", savesKnown ? percent(savesKept / savesKnown) : DASH, savesKnown ? "des copies" : ""],
                    ["Tailscale connecté", shareText(st.tailscale)],
                    ["Plusieurs dossiers de jeux", st.foldersKnown ? percent(st.folders.filter((row) => row.key !== "0" && row.key !== "1").reduce((all, row) => all + row.count, 0) / st.foldersKnown) : DASH],
                ]),
                st.savesKind.length ? h("p", { class: "foot", text: "Sauvegardes : " + st.savesKind.map((row) => (STORAGE[row.key] || row.key) + " " + count(row.count)).join(", ") + "." }) : null),
            card("Sauvegardes synchronisées", sv.count ? plural(sv.count, "synchronisation", "synchronisations") + (sv.iphones ? " de " + plural(sv.iphones, "iPhone", "iPhones") : "") + (sv.macs ? (sv.iphones ? " et " : " de ") + plural(sv.macs, "Mac", "Macs") : "") + "." : "Les iPhones le disent à partir de la version qui suit la 0.15.1 ; les Macs depuis le 19 nov. 2026.",
                segmented(sv.steps.map((row) => ({ label: SAVE_STEPS[row.key] || row.key, value: row.count, tone: SAVE_TONES[row.key] || "var(--other)", figure: count(row.count) })), { empty: "Aucune synchronisation sur cette période." }),
                facts([
                    ["Envoyées en jouant", count(sv.during), sv.duringFailed ? count(sv.duringFailed) + " ratées" : ""],
                    ["Après la partie", count(sv.moments.find((row) => row.key === "after")?.count ?? 0)],
                    ["Avant la partie", count(sv.moments.find((row) => row.key === "before")?.count ?? 0)],
                ])),
            card("Ce qui échoue", plural(st.errors.count, "erreur de stockage", "erreurs de stockage") + " sur " + plural(st.errors.copies, "copie", "copies") + (st.errors.background ? ", " + percent(st.errors.background.share) + " en arrière-plan" : "") + " ; " + plural(sv.errors, "erreur", "erreurs") + " des sauvegardes sur " + plural(sv.errorCopies, "copie", "copies") + ".",
                h("p", { class: "sub", text: "Stockage" }),
                ranked(st.errors.byCause.slice(0, 6), (key) => FAILURE_CAUSES[key] || key),
                h("p", { class: "sub", text: "Sauvegardes" }),
                ranked(sv.byCause.slice(0, 5), (key) => FAILURE_CAUSES[key] || key)),
        ];
    }

    // MARK: Cartouche Cloud

    function cloudSection(model) {
        const c = model.cloud;
        const tried = c.built + c.failed;
        const failures = c.why.map((row) => ({
            label: row.cause ? capital(BUILD_CAUSES[row.cause] || row.cause) : CLOUD_STEPS[row.step] || row.step,
            sub: row.cause ? (CLOUD_STEPS[row.step] || row.step) + (row.stage ? " › " + row.stage : "") : row.stage,
            value: row.count,
            figure: count(row.count),
            note: plural(row.games, "jeu", "jeux"),
            tone: "var(--critical)",
        }));
        return [
            card("Constructions", tried ? plural(c.built, "construction réussie", "constructions réussies") + " sur " + count(tried) + (has(c.minutes) ? ", " + duration(c.minutes) + " de Mac en médiane." : ".") : null,
                !tried ? empty("Aucune construction sur cette période : le service les dit à partir de sa version qui envoie ses mesures.") : columns(c.daily.map((day) => ({ label: dayText(day.day), title: long.format(new Date(day.day + "T00:00:00Z")) + (day.failed ? " · " + plural(day.failed, "échec", "échecs") : ""), value: day.built + day.failed, figure: plural(day.built, "réussie", "réussies") + (day.failed ? ", " + plural(day.failed, "échec", "échecs") : ""), tone: day.failed && !day.built ? "var(--critical)" : "var(--s2)" })), { height: 110, label: "Constructions de Cartouche Cloud par jour" }),
                c.games.length ? h("p", { class: "foot", text: "Jeux : " + c.games.map((game) => gameName(game.id, game.name) + " (" + count(game.built) + (game.failed ? ", " + plural(game.failed, "échec", "échecs") : "") + ")").join(", ") + "." }) : null,
                c.commits.length ? h("p", { class: "foot", text: (has(c.gigabytes) ? "IPA de " + one(c.gigabytes) + " Go en médiane. " : "") + "Commits de nxnative : " + c.commits.map((row) => row.key + " (" + count(row.count) + ")").join(", ") + "." }) : null),
            card("Pourquoi elles échouent", "L'étape où le Mac s'est arrêté, et pour la construction elle-même, l'étape et la raison que donne le Builder.",
                bars(failures, { empty: "Aucun échec sur cette période." })),
            card("Ce que la page d'envoi refuse", c.refusedCount ? plural(c.refusedCount, "refus", "refus") + (c.refusedKinds.length ? ", pour " + c.refusedKinds.slice(0, 3).map((row) => (CLOUD_CHOSEN[row.key] || row.key) + " " + count(row.count)).join(", ") : "") + "." : null,
                bars(c.refused.map((row) => ({ label: CLOUD_REFUSALS[row.key] || row.key, sub: CLOUD_REFUSALS[row.key] ? row.key : null, value: row.count, figure: count(row.count), tone: "var(--warning)" })), { empty: "Aucun refus sur cette période." })),
            card("Sur les iPhones", c.iphone.installs ? plural(c.iphone.installs, "jeu installé", "jeux installés") + " depuis le Cloud sur " + plural(c.iphone.copies, "copie", "copies") + "." : "Aucun jeu installé depuis le Cloud sur cette période.",
                facts([
                    ["Copies liées", c.iphone.linked ? count(c.iphone.linked.yes) : DASH, c.iphone.linked ? "sur " + count(c.iphone.linked.known) : "à partir de la version qui le dit"],
                    ["Installations ratées", count(c.iphone.failed)],
                ]),
                c.iphone.byCause.length ? bars(c.iphone.byCause.slice(0, 5).map((row) => ({ label: FAILURE_CAUSES[row.key] || row.key, value: row.count, figure: count(row.count), note: plural(row.installs, "copie", "copies"), tone: "var(--serious)" }))) : null),
        ];
    }

    function builder(model) {
        const b = model.builder;
        if (!b.events) return [card("Cartouche Builder", null, empty("Aucun Mac n'a envoyé de mesure sur cette période."))];
        const ranked = (items, label = (key) => key) => bars(items.map((item) => ({ label: has(item.key) ? label(item.key) : "Inconnu", value: item.count, figure: count(item.count) })));
        return [
            card("Macs", plural(b.macs, "Mac", "Macs") + " avec Cartouche Builder.",
                facts([
                    ["Builder", b.versions.length ? b.versions[0].key : DASH, b.versions.length > 1 ? "+ " + (b.versions.length - 1) : ""],
                    ["Prêts à construire", shareText(b.ready)],
                    ["Xcode", b.xcode.length ? b.xcode[0].key : DASH, b.xcode.length > 1 ? "+ " + (b.xcode.length - 1) : ""],
                    ["Jeux suivis", has(b.followed) ? n0.format(b.followed) : DASH, has(b.games) ? "sur " + n0.format(b.games) : ""],
                ]),
                ranked(b.hardware.slice(0, 6)),
                has(b.followed) ? h("p", { class: "foot", text: "Jeux suivis : médiane des " + plural(b.withGames, "Mac", "Macs") + " qui ont des jeux. Builder : " + b.versions.slice(0, 4).map((item) => item.key + " (" + count(item.count) + ")").join(", ") + "." }) : null,
                h("p", { class: "foot", text: b.switches.filter((item) => item.value).map((item) => SWITCHES[item.key] + " " + percent(item.value.share)).join(" · ") }),
                b.languages.length ? h("p", { class: "foot", text: "Langue de Cartouche : " + b.languages.slice(0, 4).map((item) => language(item.key) + " (" + count(item.count) + ")").join(", ") + (b.deviceLanguages.some((item) => has(item.key)) ? ". Du Mac : " + b.deviceLanguages.filter((item) => has(item.key)).slice(0, 4).map((item) => language(item.key) + " (" + count(item.count) + ")").join(", ") : "") + "." }) : null),
            card("Constructions par jour", plural(b.built.count, "jeu construit", "jeux construits") + ", " + plural(b.failed.count, "échec", "échecs") + ".",
                columns(b.daily.map((day) => ({ label: dayText(day.day), title: long.format(new Date(day.day + "T00:00:00Z")) + (day.failed ? " · " + plural(day.failed, "échec", "échecs") : ""), value: day.built + day.failed, figure: plural(day.built, "construit", "construits") + (day.failed ? ", " + plural(day.failed, "échec", "échecs") : ""), tone: day.failed && !day.built ? "var(--critical)" : "var(--s1)" })), { height: 120, label: "Constructions par jour" }),
                facts([["Durée médiane", duration(has(b.built.seconds) ? b.built.seconds / 60 : null)], ["IPA médiane", has(b.built.ipaMB) ? n0.format(b.built.ipaMB) : DASH, "Mo"], ["Lots", count(b.batches.count)], ["Lot médian", duration(b.batches.minutes)]])),
            h("article", { class: "card span" }, h("h3", { text: "Par commit de nxnative" }),
                h("p", { class: "sub", text: "Ce que chaque commit de nxnative a donné aux Macs qui ont construit avec, les jours les plus récents d'abord. Chaque jeu d'un Mac compte une fois, comme son dernier essai a fini : un jeu relancé dix fois ne fait qu'un échec. Une régression est un jeu que ce Mac construisait et qui échoue avec ce commit : un commit que nxnative a cassé en fait sur plusieurs Macs." }),
                table([
                    { label: "Commit", mono: true, cell: (row) => row.commit ? row.commit.slice(0, 12) : "inconnu" },
                    { label: "Réussite", cell: (row) => h("span", { class: "verdict", "--tone": toneOf(row.built / Math.max(1, row.built + row.failed), 0.8, 0.5) }, h("i"), percent(row.built / Math.max(1, row.built + row.failed))), sort: (row) => row.built / Math.max(1, row.built + row.failed), numeric: true },
                    { label: "Construits", numeric: true, cell: (row) => count(row.built), sort: (row) => row.built },
                    { label: "Échecs", numeric: true, cell: (row) => [count(row.failed), row.tries > row.failed ? h("small", { text: " en " + plural(row.tries, "essai", "essais") }) : null], sort: (row) => row.failed },
                    { label: "Régressions", numeric: true, cell: (row) => (row.regressions ? [count(row.regressions), h("small", { text: " sur " + plural(row.regressedMacs, "Mac", "Macs") })] : DASH), sort: (row) => row.regressions },
                    { label: "Macs", numeric: true, cell: (row) => [count(row.macs), row.failedMacs ? h("small", { text: " dont " + count(row.failedMacs) + " en échec" }) : null], sort: (row) => row.macs },
                    { label: "Jeux", numeric: true, cell: (row) => count(row.games), sort: (row) => row.games },
                    { label: "Étape des échecs", cell: (row) => row.stage || DASH },
                    { label: "Vu", numeric: true, cell: (row) => (row.first === row.last ? dayText(row.last) : dayText(row.first) + " – " + dayText(row.last)), sort: (row) => row.last },
                ], b.byCommit, { empty: "Aucune construction sur cette période." })),
            card("Pourquoi construire", "Ce qui a fait construire chaque jeu, à nouveau ou pour la première fois.", ranked(b.built.reasons, (key) => REBUILD[key] || key),
                h("p", { class: "foot", text: "Sources : " + (b.built.sources.map((item) => item.key + " (" + count(item.count) + ")").join(", ") || DASH) })),
            card("Échecs", plural(b.failed.count, "échec", "échecs") + " de construction" + (b.failed.count ? ", de " + plural(b.failed.macGames, "jeu", "jeux") + " sur " + plural(b.failed.macs, "Mac", "Macs") + " : un jeu relancé compte à chaque essai. Par raison, avec l'étape où il s'est arrêté." : "."),
                bars(b.failed.whys.slice(0, 10).map((item) => ({ label: item.cause ? capital(BUILD_CAUSES[item.cause] || item.cause) : item.stage === "?" ? "Avant nxnative" : "Étape " + item.stage, sub: !item.cause ? "raison non dite" : item.stage === "?" ? "avant nxnative" : item.stage, tip: [item.stage === "?" ? "Avant que nxnative ne démarre" : "Étape " + item.stage], value: item.count, figure: count(item.count), note: plural(item.installs, "Mac", "Macs") }))),
                b.failed.whys.length > 10 ? h("p", { class: "foot", text: "Et " + plural(b.failed.whys.length - 10, "autre raison", "autres raisons") + " : " + plural(b.failed.whys.slice(10).reduce((all, item) => all + item.count, 0), "échec", "échecs") + "." }) : null,
                h("p", { class: "foot", text: "Raisons : " + (b.failed.reasons.map((item) => (REBUILD[item.key] || item.key) + " (" + count(item.count) + ")").join(", ") || DASH) + " · Jeux : " + (b.failed.games.map((item) => gameName(item.key, item.name)).join(", ") || DASH) })),
            card("Installation des outils et entretien", null,
                bars(b.setup.map((item) => ({ label: SETUP[item.item] || item.item, value: item.count, figure: count(item.ready) + " prêt" + (item.ready > 1 ? "s" : ""), note: duration(has(item.seconds) ? item.seconds / 60 : null) })), { empty: "Aucun outil installé sur cette période." }),
                facts([["Place libérée", has(b.cleaned.freedMB) ? n1.format(b.cleaned.freedMB / 1024) : DASH, "Go"], ["Jumelages", count(b.paired.count)], ["Erreurs", b.errors.reduce((all, item) => all + item.count, 0) ? count(b.errors.reduce((all, item) => all + item.count, 0)) : "0"]]),
                b.errors.length ? h("p", { class: "foot", text: "Erreurs : " + b.errors.map((item) => item.key + " (" + count(item.count) + ")").join(", ") }) : null,
                b.console.length ? h("p", { class: "foot", text: "Erreurs de la console : " + b.console.map((item) => (ORIGINS[item.origin] || item.origin) + " › " + (FAILURE_CAUSES[item.cause] || item.cause) + " (" + count(item.count) + ")").join(", ") }) : null,
                b.updates.length ? h("p", { class: "foot", text: "Mises à jour : " + b.updates.map((item) => item.key + " (" + count(item.count) + ")").join(", ") }) : null),
        ];
    }

    function macGamesTable(model, pickGame) {
        const p = model.macPlay;
        if (!model.macGames.length) return card("Jeux joués sur le Mac", null, empty("Aucune partie sur un Mac sur cette période."));
        const builds = model.macGames.some((game) => game.build);
        return h("article", { class: "card span" },
            h("h3", { text: "Jeux joués sur le Mac" }),
            h("p", { class: "sub", text: plural(p.sessions, "partie", "parties") + " sur " + plural(p.macs, "Mac", "Macs") + ", " + duration(p.minutes) + " de jeu, dans l'app de nxnative pour le Mac, que la console de Cartouche lit dans son journal. Le verdict suit les règles des fiches des jeux, chaque Mac comptant une fois par la médiane de ses parties ; les fiches et les autres sections ne comptent que les iPhones. Un clic sur un jeu filtre toute la page." }),
            table([
                { label: "Jeu", cell: gameCell, sort: (game) => gameName(game.id, game.name), numeric: false },
                { label: "Verdict", cell: (game) => verdictPill(game.verdict, ["Mac", "Macs"]), sort: (game) => M.STATUSES.indexOf(game.verdict.status) * 1000 - game.verdict.iphones, numeric: false },
                { label: "Macs", numeric: true, cell: (game) => count(game.macs), sort: (game) => game.macs },
                { label: "Parties", numeric: true, cell: (game) => count(game.sessions), sort: (game) => game.sessions },
                { label: "Temps", numeric: true, cell: (game) => duration(game.minutes), sort: (game) => game.minutes },
                { label: "Images/s", numeric: true, cell: (game) => [one(game.fps), game.target ? h("small", { text: " / " + game.target }) : null], sort: (game) => game.cadence ?? -1 },
                { label: "5 % lents", numeric: true, cell: (game) => one(game.low5), sort: (game) => game.low5 ?? -1 },
                { label: "Saccades/min", numeric: true, cell: (game) => one(game.stutters), sort: (game) => game.stutters ?? -1 },
                { label: "Pic mémoire", numeric: true, cell: (game) => mib(game.peak), sort: (game) => game.peak ?? -1 },
                { label: "Fins", cell: (game) => h("div", { class: "endcell" }, endBar(game.ends), game.gpuLost ? h("small", { text: plural(game.gpuLost, "perte du GPU", "pertes du GPU") }) : null), sort: (game) => game.badShare ?? -1, numeric: true },
                { label: "Modèles", cell: (game) => game.models.slice(0, 2).join(", ") + (game.models.length > 2 ? " +" + (game.models.length - 2) : ""), sort: (game) => game.models.length, numeric: false },
                builds ? { label: "nxnative", mono: true, cell: (game) => [game.build ? game.build.slice(0, 8) : DASH, game.builds > 1 ? h("small", { text: " +" + (game.builds - 1) }) : null], sort: (game) => game.build || "", numeric: false } : null,
                { label: "Dernière", numeric: true, cell: (game) => dayText(game.last), sort: (game) => game.last },
            ].filter(Boolean), model.macGames, { pick: (game) => pickGame(game.id) }));
    }

    function server(model) {
        const sv = model.server;
        const limit = 500 * 1024 * 1024;
        return [
            card("Serveur de télémétrie", "Cloudflare Worker et base D1 dans l'Union européenne ; les rapports sont gardés 25 mois.",
                facts([["Reçus aujourd'hui", count(sv.received && sv.received.today)], ["Hier", count(sv.received && sv.received.yesterday)], ["iPhones aujourd'hui", count(sv.received && sv.received.installsToday)], ["Rapports lus ici", count(sv.count)]]),
                bars([
                    { label: "Taille de la base", value: has(sv.bytes) ? sv.bytes / limit : null, figure: bytesText(sv.bytes), note: has(sv.bytes) ? percent(sv.bytes / limit, 1) + " des 500 Mo" : null },
                    { label: "Lignes lues pour cette page", value: has(sv.rowsRead) ? sv.rowsRead / 5e6 : null, figure: count(sv.rowsRead), note: has(sv.rowsRead) ? percent(sv.rowsRead / 5e6, 2) + " des 5 M du jour" : null },
                ], { max: 1, meter: true, empty: "Pas de mesure de la base." }),
                h("p", { class: "foot", text: "Limites de l'offre gratuite de Cloudflare : 500 Mo par base, 5 millions de lignes lues par jour." }),
                sv.truncated ? h("p", { class: "foot", text: "La période est coupée : seuls les rapports les plus récents sont lus." }) : null,
                sv.generated ? h("p", { class: "foot", text: "Lu à " + clock.format(new Date(sv.generated)) + "." }) : null),
        ];
    }

    // MARK: The page

    const state = { days: 28, game: "", device: "", version: "" };
    let data = null;
    let loading = false;
    const main = document.getElementById("main");

    function readHash() {
        const params = new URLSearchParams(location.hash.slice(1));
        const days = Number(params.get("days"));
        if ([7, 28, 90, 365].includes(days)) state.days = days;
        state.game = params.get("game") || "";
        state.device = params.get("device") || "";
        state.version = params.get("version") || "";
    }
    function writeHash() {
        const params = new URLSearchParams();
        if (state.days !== 28) params.set("days", state.days);
        for (const key of ["game", "device", "version"]) if (state[key]) params.set(key, state[key]);
        const wanted = params.toString();
        if (location.hash.slice(1) !== wanted) history.replaceState(null, "", wanted ? "#" + wanted : location.pathname + location.search);
    }

    function fillSelect(select, items, current, label) {
        const first = select.options[0];
        select.replaceChildren(first, ...items.map((item) => h("option", { value: item.value, text: label(item) + " (" + count(item.count) + ")" })));
        if (current && !items.some((item) => String(item.value) === current)) select.append(h("option", { value: current, text: current }));
        select.value = current;
    }

    function render() {
        if (!data) return;
        const model = M.build(data, catalog, { game: state.game, device: state.device, version: state.version });
        charts.length = 0;
        fillSelect(document.getElementById("f-game"), model.options.games, state.game, (item) => item.label);
        fillSelect(document.getElementById("f-device"), model.options.devices, state.device, (item) => item.value);
        fillSelect(document.getElementById("f-version"), model.options.versions, state.version, (item) => item.value + (item.published ? "" : " · " + UNPUBLISHED));
        document.getElementById("reset").hidden = !(state.game || state.device || state.version);
        document.querySelectorAll(".range button").forEach((button) => button.setAttribute("aria-checked", String(Number(button.dataset.days) === state.days)));
        const span = document.getElementById("span");
        span.textContent = "Du " + long.format(new Date(data.from + "T00:00:00Z")) + " au " + long.format(new Date(data.today + "T00:00:00Z")) + " · " + plural(model.totals.reports, "rapport", "rapports");
        document.getElementById("viewer").textContent = data.viewer ? "Connecté : " + data.viewer : isDemo ? "Aperçu" : "";
        document.getElementById("logout").hidden = isDemo;
        document.getElementById("demo").hidden = !data.demo;
        const pickGame = (id) => {
            state.game = state.game === id ? "" : id;
            writeHash();
            render();
            window.scrollTo({ top: 0, behavior: "smooth" });
        };
        const picked = state.game ? model.options.games.find((game) => game.value === state.game) : null;
        const nothing = !model.totals.reports;
        main.replaceChildren(...[
            nothing ? h("p", { class: "notice" }, h("b", { text: "Aucune mesure sur cette période. " }), "Les iPhones envoient leurs mesures après chaque partie, avec Système › Mesures de jeu activé. ", isDemo ? null : h("a", { href: "?demo", text: "Voir la page avec des données d'exemple" })) : null,
            picked ? h("p", { class: "notice" }, "Filtré sur ", h("b", { text: picked.label }), " : ses parties, et les iPhones qui y ont joué. ", h("button", { type: "button", class: "linkish", text: "Retirer", onclick: () => pickGame(state.game) })) : null,
            section("apercu", "En bref", null, overview(model)),
            section("regarder", "À regarder", "Ce qui touche le plus de copies, de jeux ou de Macs en ce moment.", attention(model, pickGame)),
            section("parcours", "Parcours des joueurs", "Combien de copies vont du premier lancement au jeu, et où les autres s'arrêtent.", h("div", { class: "grid wide" }, journey(model))),
            section("arrivees", "Arrivées", "Les nouvelles copies, semaine par semaine : comment elles sont signées, jusqu'où elles vont, et ce qu'elles font aux étapes mesurées ; puis ce que trouve « Vérifier mon installation ».", h("div", { class: "grid wide" }, arrivals(model), installChecks(model))),
            section("versions", "Versions de Cartouche", "Chaque version, ses copies et ce qu'elles ont rencontré.", h("div", { class: "grid wide" }, versionsTable(model))),
            section("jeux", "Jeux", "Ce qui a été joué, et comment ça a tourné.", h("div", { class: "grid wide" }, gamesTable(model, pickGame))),
            section("compatibilite", "Par appareil", "Comment chaque jeu tourne sur chaque modèle.", h("div", { class: "grid wide" }, compatibility(model, pickGame))),
            section("fins", "Fins de partie et plantages", "Comment les parties se terminent, et ce qui les arrête.", h("div", { class: "grid wide" }, endings(model))),
            section("erreurs", "Erreurs de Cartouche", "Ce qui échoue dans l'app, et ce que la version la plus récente fait encore.", h("div", { class: "grid wide" }, errors(model))),
            section("renouvellements", "Renouvellements et mises à jour", "Ce qui garde la signature de Cartouche en vie, et ce qui l'en empêche.", h("div", { class: "grid wide" }, renewalsSection(model))),
            section("stockage", "Stockage et sauvegardes", "Où les copies gardent jeux et sauvegardes, et comment ça se synchronise.", h("div", { class: "grid" }, storageSection(model))),
            section("builder", "Cartouche Builder", "Les Macs qui construisent les jeux.", h("div", { class: "grid" }, builder(model))),
            section("cloud", "Cartouche Cloud", "Les constructions du service, ce que sa page refuse, et les jeux qui en viennent.", h("div", { class: "grid wide" }, cloudSection(model))),
            section("mac", "Jeux sur le Mac", "Les parties jouées sur les Macs, à part de celles des iPhones.", h("div", { class: "grid wide" }, macGamesTable(model, pickGame))),
            section("activite", "Activité", null, h("div", { class: "grid wide" }, activity(model), eventsCard(model), weekdays(model))),
            section("fluidite", "Fluidité", "Ce que nxnative a mesuré pendant les parties.", h("div", { class: "grid" }, fluidity(model))),
            section("chaleur", "Chaleur et énergie", null, h("div", { class: "grid" }, heat(model))),
            section("memoire", "Mémoire", null, h("div", { class: "grid" }, memory(model))),
            section("appareils", "Appareils et versions", plural(model.devices.iphones, "iPhone", "iPhones") + " sur la période.", h("div", { class: "grid" }, devices(model))),
            section("installations", "Installations de jeux", null, h("div", { class: "grid" }, installs(model))),
            section("problemes", "Problèmes signalés", null, h("div", { class: "grid" }, problems(model))),
            section("serveur", "Serveur", null, h("div", { class: "grid" }, server(model))),
        ].filter(Boolean));
        main.setAttribute("aria-busy", "false");
    }

    async function load() {
        if (loading) return;
        loading = true;
        main.classList.add("loading");
        const stateLine = document.getElementById("state");
        stateLine.textContent = "Lecture…";
        const problem = document.getElementById("problem");
        try {
            if (isDemo) {
                data = M.demo(state.days, catalog, Date.now());
            } else {
                const response = await fetch("/data?days=" + state.days, { credentials: "same-origin", cache: "no-store", headers: { accept: "application/json" } });
                if (response.status === 403) throw new Error("La session Cloudflare Access a expiré : recharge la page pour te reconnecter.");
                if (!response.ok) throw new Error("Le serveur n'a pas pu lire la base (" + response.status + "). Réessaie dans un moment.");
                data = await response.json();
            }
            problem.hidden = true;
            render();
            stateLine.textContent = "À jour à " + clock.format(new Date());
        } catch (error) {
            problem.hidden = false;
            problem.textContent = error && error.message && !(error instanceof TypeError) ? error.message : "Impossible de lire les données : recharge la page pour te reconnecter.";
            stateLine.textContent = "";
        } finally {
            loading = false;
            main.classList.remove("loading");
        }
    }

    document.querySelectorAll(".range button").forEach((button) => button.addEventListener("click", () => {
        const days = Number(button.dataset.days);
        if (days === state.days) return;
        state.days = days;
        writeHash();
        load();
    }));
    for (const key of ["game", "device", "version"]) {
        document.getElementById("f-" + key).addEventListener("change", (event) => {
            state[key] = event.target.value;
            writeHash();
            render();
        });
    }
    document.getElementById("reset").addEventListener("click", () => {
        state.game = state.device = state.version = "";
        writeHash();
        render();
    });
    document.getElementById("refresh").addEventListener("click", load);
    let resizing = 0;
    window.addEventListener("resize", () => {
        cancelAnimationFrame(resizing);
        resizing = requestAnimationFrame(() => charts.forEach((chart) => chart.isConnected && chart.draw()));
    });
    window.addEventListener("scroll", hideTip, { passive: true });
    readHash();
    load();
})();
