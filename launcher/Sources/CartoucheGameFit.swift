//
//  CartoucheGameFit.swift
//  Cartouche
//
//  How a game fits this iPhone, from its sheet and what was measured here:
//  the rule, which CartoucheFit (CartoucheDevice.swift) puts into words on
//  the game's sheet. nxnative refuses a GPU that cannot read BC-compressed
//  textures for every game, the A16's and older, whatever the game's sheet
//  says and for a game without a sheet too: players with an iPhone 13 Pro
//  or an iPhone 15 saw their games close before their first image
//  (docs/decisions.md, 67). A build of the game that converts those
//  textures for such a GPU, which a fork of nxnative makes, lifts it
//  (CartoucheBCConversion, docs/decisions/137.md and 145.md), and a game
//  the player has no copy of yet can be built so: its sheet says how
//  (needsBuild, docs/decisions/268.md).
//
//  Platform-independent: tested on its own by launcher/Package.swift.
//

enum CartoucheGameFit {
    /// Why a game does not fit.
    enum Reason: Hashable {
        /// This iOS is older than MINIMUM, which the game needs.
        case iOS(minimum: String)
        /// The GPU cannot read BC-compressed textures, and the player's copy
        /// of the game does not convert them, or no build of it can.
        case gpu
        /// The game needs Increased Memory Limit, which Cartouche's
        /// signature lacks.
        case increasedMemoryLimit
        /// The game's peak, NEEDEDMIB, is above the memory it has here,
        /// LIMITMIB.
        case memory(neededMiB: Int, limitMiB: Int)
        /// The testers' last result on this model: it does not run.
        case doesNotRun
    }

    enum Verdict: Hashable {
        /// Testers ran it on this model, and nothing here stands in the way.
        case recommended
        /// Nothing stands in the way, but nobody has tried this model yet.
        case untested
        /// It may start, but the reasons say why it should not be expected to.
        case notRecommended([Reason])
        /// iOS or the GPU cannot run it.
        case unsupported([Reason])
    }

    /// The verdict for a game with a sheet: MINIMUMIOS, the iOS it needs,
    /// which this iPhone runs, RUNSMINIMUMIOS, or not; READSBCTEXTURES,
    /// whether this iPhone's GPU reads BC-compressed textures, which the
    /// player's build of the game may convert for it, CONVERTSBCTEXTURES,
    /// so that it needs none; TOBUILD, whether the player has no copy of it
    /// yet and one can be built for this GPU (needsBuild), which the
    /// verdict is then about; NEEDSIML,
    /// whether the game needs Increased Memory Limit, which Cartouche's
    /// signature has, HASIML, or not; PEAKMIB, the most the game used,
    /// against LIMITMIB, the memory it has here, where Play starts it;
    /// LATESTHERE, the status of the testers' last result on this model.
    static func verdict(minimumIOS: String, runsMinimumIOS: Bool, readsBCTextures: Bool,
                        convertsBCTextures: Bool = false, toBuild: Bool = false,
                        needsIML: Bool, hasIML: Bool, peakMiB: Int?, limitMiB: Int?,
                        latestHere: String?) -> Verdict {
        var blockers: [Reason] = []
        if !runsMinimumIOS { blockers.append(.iOS(minimum: minimumIOS)) }
        if !readsBCTextures && !convertsBCTextures && !toBuild { blockers.append(.gpu) }
        if !blockers.isEmpty { return .unsupported(blockers) }

        var warnings: [Reason] = []
        if needsIML && !hasIML { warnings.append(.increasedMemoryLimit) }
        if let peakMiB, let limitMiB, peakMiB > limitMiB {
            warnings.append(.memory(neededMiB: peakMiB, limitMiB: limitMiB))
        }
        if latestHere == "does-not-run" { warnings.append(.doesNotRun) }
        if !warnings.isEmpty { return .notRecommended(warnings) }
        if let latestHere, plays(latestHere) { return .recommended }
        return .untested
    }

    /// Whether a result of STATUS says that the game plays there, with
    /// issues or without.
    private static func plays(_ status: String) -> Bool {
        status == "playable" || status == "playable-with-issues"
    }

    /// The verdict for a game without a sheet, of which nothing is known
    /// but what this iPhone says, READSBCTEXTURES, whether the player's
    /// build converts those textures, CONVERTSBCTEXTURES, and whether one is
    /// still to build, TOBUILD: nil when that is nothing against it.
    static func verdictWithoutSheet(readsBCTextures: Bool, convertsBCTextures: Bool = false, toBuild: Bool = false)
        -> Verdict? {
        readsBCTextures || convertsBCTextures || toBuild ? nil : .unsupported([.gpu])
    }

    /// Whether a game drawn with GRAPHICS, as nxnative's list says it, plays
    /// here once it is built for this iPhone: its GPU reads no BC-compressed
    /// texture, not READSBCTEXTURES, nxnative-nobc, a separate fork of
    /// nxnative, converts the game's, and no build the player has does, not
    /// CONVERTSBCTEXTURES. Its sheet then says who builds it.
    static func needsBuild(graphics: String?, readsBCTextures: Bool, convertsBCTextures: Bool) -> Bool {
        !readsBCTextures && !convertsBCTextures && CartoucheBCConversion.isConvertible(graphics: graphics)
    }

    /// The peak a sheet gives the game on DEVICE, a model identifier such
    /// as iPhone19,4, iPad19,1 or Mac16,13, which its verdict and where Play
    /// starts it count (docs/decisions.md, 48): the sheet's own, SHEETMIB,
    /// and the highest of its RESULTS on the devices closest to DEVICE that
    /// give one:
    ///
    /// - for an iPhone, the iPhones with as much memory that the game plays
    ///   on (docs/decisions/246.md). Super Mario Odyssey peaked at 6,135 MiB
    ///   on iPhones with 8 GB and at 4,278 on those with 12, where it fits
    ///   behind the console: the higher peak sent it to Cartouche's place
    ///   there, where going back to Cartouche closes it. Where a game does
    ///   not play, it stopped before it took all it needs: Donkey Kong
    ///   Bananza, at 2,233 MiB on an iPhone where half of its sessions
    ///   crashed, takes 4,600;
    /// - then DEVICE's kind, the iPhones for an iPhone and the iPads for an
    ///   iPad (docs/decisions/225.md). An iPad gives a game 8,192 to 16,384
    ///   MiB behind the console, where an iPhone gives 6,144 at most, and a
    ///   game takes more there: Ocarina of Time peaked at 8,243 MiB on four
    ///   iPads of a model, at 8,100 at most on the iPhones, where
    ///   Cartouche's place gives it 8,192 with 12 GB;
    /// - then every one of them, as on a Mac.
    ///
    /// MEMORYGB is DEVICE's memory as iOS says it, for an iPhone that came
    /// out after this list of them (memoryGB(ofIPhone:)).
    static func peakMiB(sheetMiB: Int?, results: [(device: String, peakMiB: Int?, status: String)],
                        on device: String, memoryGB: Int? = nil) -> Int? {
        let kind = ["iPhone", "iPad"].first { device.hasPrefix($0) }
        let ofKind = results.filter { result in kind.map { result.device.hasPrefix($0) } ?? false }
        let ofMemory = ofKind.filter { result in
            kind == "iPhone" && plays(result.status) && haveAsMuchMemory(result.device, device, memoryGB: memoryGB)
        }
        let measured = [ofMemory, ofKind, results].first { $0.contains { $0.peakMiB != nil } } ?? []
        return ([sheetMiB] + measured.map { $0.peakMiB }).compactMap { $0 }.max()
    }

    /// Whether an iPhone of MODEL, which a result names, has as much memory
    /// as DEVICE, with MEMORYGB when the list does not have it. False when
    /// the memory of either is not known, unless they are the same model.
    private static func haveAsMuchMemory(_ model: String, _ device: String, memoryGB: Int?) -> Bool {
        guard model != device else { return true }
        guard let memory = self.memoryGB(ofIPhone: device) ?? memoryGB else { return false }
        return self.memoryGB(ofIPhone: model) == memory
    }

    /// The memory of an iPhone in GB, by its MODEL, which is all that a
    /// sheet's result says of it: of every iPhone that iOS 26 runs on, up to
    /// those of September 2026. A model that comes out later joins it once a
    /// sheet has a result on it.
    static func memoryGB(ofIPhone model: String) -> Int? {
        iPhones.first { $0.models.contains(model) }?.memoryGB
    }

    private static let iPhones: [(memoryGB: Int, models: Set<String>)] = [
        // iPhone SE (2nd generation).
        (3, ["iPhone12,8"]),
        // iPhone 11, 11 Pro and 11 Pro Max, 12 mini and 12, 13 mini and 13,
        // SE (3rd generation).
        (4, ["iPhone12,1", "iPhone12,3", "iPhone12,5", "iPhone13,1", "iPhone13,2", "iPhone14,4", "iPhone14,5",
             "iPhone14,6"]),
        // iPhone 12 Pro and 12 Pro Max, 13 Pro and 13 Pro Max, 14 and 14
        // Plus, 14 Pro and 14 Pro Max, 15 and 15 Plus.
        (6, ["iPhone13,3", "iPhone13,4", "iPhone14,2", "iPhone14,3", "iPhone14,7", "iPhone14,8", "iPhone15,2",
             "iPhone15,3", "iPhone15,4", "iPhone15,5"]),
        // iPhone 15 Pro and 15 Pro Max, the iPhone 16 family, 17 and 17e.
        (8, ["iPhone16,1", "iPhone16,2", "iPhone17,1", "iPhone17,2", "iPhone17,3", "iPhone17,4", "iPhone17,5",
             "iPhone18,3", "iPhone18,5"]),
        // iPhone 17 Pro and 17 Pro Max, Air, 18 Pro, 18 Pro Max (a model in
        // the United States, another elsewhere) and Duo.
        (12, ["iPhone18,1", "iPhone18,2", "iPhone18,4", "iPhone19,2", "iPhone19,3", "iPhone19,4", "iPhone19,7"]),
    ]
}
