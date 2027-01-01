//
//  CartouchePipelineArchive.swift
//  Cartouche
//
//  The pipeline archives of a game's IPA, of which this iPhone reads one.
//
//  nxnative packs in the game's app, in pso/, the bases of its Metal 4
//  pipelines, made on the Mac for each GPU the IPA is for (--gpu, decision
//  275): applegpu_g18p.mtl4a for the iPhone 17 Pro's, in numbered parts for
//  the largest games (applegpu_g18p-part-01-of-04.mtl4a), each file with its
//  keys beside it (.keys). An IPA has one for each of the player's iPhones,
//  or for the two most common GPUs when what built it knows none of them. A
//  game opens that of the GPU it runs on and no other: one made for another
//  iPhone, half a gigabyte for many games and several for some, would take
//  that room here for nothing. An install leaves it in the IPA, neither read
//  nor downloaded (decision 278).
//
//  The folder itself and the lists in it (prebuilt.tsv and the like) are
//  for every GPU, and stay: with them and no archive for its GPU, the game
//  says so in its log (CartoucheGameLog) and makes its pipelines itself.
//
//  Platform-independent: tested on its own by launcher/Package.swift.
//

import Foundation

enum CartouchePipelineArchive {
    /// What the names of Apple's GPUs start with, as Metal gives them
    /// (MTLDevice.architecture) and nxnative its archives: "applegpu_g18p".
    private static let metalPrefix = "applegpu_"

    /// ENTRIES, those of a game's IPA, without the archives made for other
    /// GPUs than GPU, this iPhone's (CartoucheDevice.gpuArchitecture): what
    /// an install unpacks. All of them when Metal did not name it.
    static func entries(_ entries: [CartoucheZipEntry], for gpu: String?) -> [CartoucheZipEntry] {
        guard let gpu else { return entries }
        return entries.filter { entry in
            guard let other = architecture(ofFile: entry.name) else { return true }
            return bare(other) == bare(gpu)
        }
    }

    /// The GPU the file NAME of an IPA was made for, when it is one of the
    /// game's pipeline archives, a part of one, or its keys: "applegpu_g18p"
    /// for "Payload/Game.app/pso/applegpu_g18p-part-01-of-02.mtl4a". Nil for
    /// any other file.
    static func architecture(ofFile name: String) -> String? {
        let parts = name.split(separator: "/")
        guard parts.count == 4, parts[0] == "Payload", parts[1].hasSuffix(".app"), parts[2] == "pso",
              parts[3].hasPrefix(metalPrefix) else { return nil }
        let gpu = String(parts[3].prefix(while: { $0 != "." && $0 != "-" }))
        guard gpu.count < parts[3].count, CartoucheBridgeDevice.isGPUArchitecture(gpu) else { return nil }
        return gpu
    }

    /// GPU's name without Metal's prefix, "g18p", as nxnative takes it too.
    private static func bare(_ gpu: String) -> String {
        gpu.hasPrefix(metalPrefix) ? String(gpu.dropFirst(metalPrefix.count)) : gpu
    }
}
