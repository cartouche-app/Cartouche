import XCTest
@testable import CartoucheCore

final class CartoucheGameSigningTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("CartoucheGameSigningTests-" + UUID().uuidString,
                                                                                isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    // MARK: Files

    private static let arm64: UInt32 = 0x0100_000C
    private static let x86_64: UInt32 = 0x0100_0007
    private static let arm: UInt32 = 12
    /// Apple's GPU, as a Metal binary archive's Mach-O names it.
    private static let gpu: UInt32 = 0x0100_0013

    /// A 64-bit Mach-O, little-endian, as Xcode or Metal writes one.
    private static func machO(cpu: UInt32, fileType: UInt32, subtype: UInt32 = 0, bytes: Int = 4096) -> Data {
        var data = Data()
        for value in [0xFEED_FACF, cpu, subtype, fileType, 0, 0, 0x0020_0085, 0] as [UInt32] {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        data.append(Data(repeating: 0xA5, count: max(0, bytes - data.count)))
        return data
    }

    /// A universal file of SLICES, its header big-endian, each slice at a
    /// multiple of 4 KiB.
    private static func universal(_ slices: [(cpu: UInt32, data: Data)], magic: UInt32 = 0xCAFE_BABE) -> Data {
        var header = Data()
        func big(_ value: UInt32) { withUnsafeBytes(of: value.bigEndian) { header.append(contentsOf: $0) } }
        big(magic)
        big(UInt32(slices.count))
        var offset = 4096
        var body = Data()
        for slice in slices {
            big(slice.cpu); big(0); big(UInt32(offset)); big(UInt32(slice.data.count)); big(12)
            body.append(slice.data)
            body.append(Data(count: (4096 - slice.data.count % 4096) % 4096))
            offset += slice.data.count + (4096 - slice.data.count % 4096) % 4096
        }
        header.append(Data(count: 4096 - header.count))
        return header + body
    }

    @discardableResult
    private func write(_ data: Data, _ path: String) throws -> URL {
        let url = folder.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        return url
    }

    private static func plist(_ keys: [String: Any]) throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: keys, format: .xml, options: 0)
    }

    /// A game's bundle as nxnative builds it (build_ipa.sh): its
    /// executable, Info.plist and PkgInfo, dm/ with its settings screen,
    /// romfs.img, MoltenVK, and the Metal pipeline archive of a game built
    /// with pso_mtl4, as Breath of the Wild is; with the code a bundle may
    /// hold besides, a library and a plug-in, thin or universal, and every
    /// kind of file iOS loads no code from.
    private func makeBundle() throws -> URL {
        try write(Self.machO(cpu: Self.arm64, fileType: 2), "Game.app/Game")
        try write(Self.plist(["CFBundleExecutable": "Game", "CFBundleIdentifier": "org.nxnative.01007ef00011e000",
                              "CFBundlePackageType": "APPL", "DMTitleID": "01007EF00011E000"]), "Game.app/Info.plist")
        try write(Data("APPL????".utf8), "Game.app/PkgInfo")
        try write(Data("{\"settings\":[]}".utf8), "Game.app/dm/launcher.json")
        try write(Data("DM_LANG\tchoice\tLanguage\n".utf8), "Game.app/dm/settings.tsv")
        try write(Self.plist(["files": [String: Any]()]), "Game.app/_CodeSignature/CodeResources")
        try write(Self.machO(cpu: Self.arm64, fileType: 6), "Game.app/Frameworks/MoltenVK.framework/MoltenVK")
        try write(Self.plist(["CFBundleExecutable": "MoltenVK", "CFBundlePackageType": "FMWK"]),
                  "Game.app/Frameworks/MoltenVK.framework/Info.plist")
        try write(Self.universal([(Self.arm, Self.machO(cpu: Self.arm, fileType: 8)),
                                  (Self.arm64, Self.machO(cpu: Self.arm64, fileType: 8))]), "Game.app/PlugIns/Widget.appex/Widget")
        // arm64e, the same processor.
        try write(Self.machO(cpu: Self.arm64, fileType: 6, subtype: 2), "Game.app/Frameworks/libextra.dylib")
        // The Metal pipeline archive nxnative bundles, a universal file of
        // the GPU's, and one of a single GPU.
        try write(Self.universal([(Self.gpu, Self.machO(cpu: Self.gpu, fileType: 2, bytes: 8192))]),
                  "Game.app/pso/applegpu_g18p.mtl4a")
        try write(Self.machO(cpu: Self.gpu, fileType: 2), "Game.app/pso/applegpu_g17p.mtl4a")
        try write(Data("chain\tfixture\n".utf8), "Game.app/pso/prebuilt.tsv")
        try write(Data("MTLB".utf8) + Data(repeating: 1, count: 4092), "Game.app/msl/game.metallib")
        try write(Data("DMROMFS1".utf8) + Data(repeating: 2, count: 4088), "Game.app/romfs.img")
        // Code iOS never loads: another processor's, an object file, 32
        // bits, a universal file the signer does not read (64-bit offsets).
        try write(Self.machO(cpu: Self.x86_64, fileType: 2), "Game.app/tools/helper")
        try write(Self.machO(cpu: Self.arm64, fileType: 1), "Game.app/tools/part.o")
        var thin32 = Data()
        for value in [0xFEED_FACE, Self.arm, 0, 2, 0, 0, 0] as [UInt32] {
            withUnsafeBytes(of: value.littleEndian) { thin32.append(contentsOf: $0) }
        }
        try write(thin32 + Data(count: 4068), "Game.app/tools/legacy")
        try write(Self.universal([(Self.arm64, Self.machO(cpu: Self.arm64, fileType: 6))], magic: 0xCAFE_BABF),
                  "Game.app/tools/fat64.dylib")
        // A Java class starts as a universal file does.
        try write(Data([0xCA, 0xFE, 0xBA, 0xBE, 0x00, 0x00, 0x00, 0x34]) + Data(repeating: 7, count: 2040), "Game.app/Lib/Main.class")
        // Hidden, or a link: the signer never goes through them.
        try write(Self.machO(cpu: Self.arm64, fileType: 6), "Game.app/.hidden.dylib")
        try FileManager.default.createSymbolicLink(atPath: folder.appendingPathComponent("Game.app/GameLink").path,
                                                   withDestinationPath: "Game")
        return folder.appendingPathComponent("Game.app", isDirectory: true)
    }

    /// The files of makeBundle iOS loads code from, in each place a game's
    /// bundle holds code: its executable, a framework, a library and a
    /// plug-in, thin or universal. The signer must get every one of them.
    private static let codeFiles = ["Game", "Frameworks/MoltenVK.framework/MoltenVK", "Frameworks/libextra.dylib",
                                    "PlugIns/Widget.appex/Widget"]

    /// The files the signer gets, by their path in the bundle.
    private func signedFiles(in bundle: URL) -> [String] {
        CartoucheGameSigning.filesToSign(inBundle: bundle).map { $0.path.components(separatedBy: "/Game.app/").last! }.sorted()
    }

    func testTheSignerSignsTheFilesIOSLoadsCodeFromOnly() throws {
        XCTAssertEqual(signedFiles(in: try makeBundle()), Self.codeFiles.sorted())
    }

    /// What the signer gets is what a file's Mach-O header says, thin or
    /// universal, never its name or its folder: code under any name,
    /// anywhere in the bundle, and never a file named or put as code that
    /// holds none of the iPhone's.
    func testAFileIsSignedForItsHeaderNeverItsNameOrFolder() throws {
        let bundle = try makeBundle()
        try write(Self.machO(cpu: Self.arm64, fileType: 8), "Game.app/dm/renderer.dat")
        try write(Self.universal([(Self.x86_64, Self.machO(cpu: Self.x86_64, fileType: 6)),
                                  (Self.arm64, Self.machO(cpu: Self.arm64, fileType: 6))]), "Game.app/Assets/audio.png")
        try write(Data("// not code\n".utf8) + Data(repeating: 0x20, count: 4084), "Game.app/Frameworks/libnotes.dylib")
        try write(Data(repeating: 0, count: 4096), "Game.app/PlugIns/Empty.appex/Empty")
        try write(Self.machO(cpu: Self.gpu, fileType: 6), "Game.app/Frameworks/Shaders.framework/Shaders")
        try write(Self.machO(cpu: Self.x86_64, fileType: 2), "Game.app/Game.x86")
        XCTAssertEqual(signedFiles(in: bundle), (Self.codeFiles + ["dm/renderer.dat", "Assets/audio.png"]).sorted())
    }

    /// Breath of the Wild's install: zsign was handed the pipeline archive,
    /// which it cannot sign, and the whole signing failed.
    func testAMetalPipelineArchiveIsNeverSigned() throws {
        let archive = try write(Self.universal([(Self.gpu, Self.machO(cpu: Self.gpu, fileType: 2, bytes: 8192))]),
                                "pso/applegpu_g18p.mtl4a")
        XCTAssertFalse(CartoucheGameSigning.isSignable(at: archive))
        XCTAssertFalse(CartoucheGameSigning.isSignable(at: try write(Self.machO(cpu: Self.gpu, fileType: 2), "gpu.mtl4a")))
        // A universal file with a slice of the iPhone's among others is
        // signed, every slice with it, as the signer does.
        XCTAssertTrue(CartoucheGameSigning.isSignable(at: try write(Self.universal([
            (Self.gpu, Self.machO(cpu: Self.gpu, fileType: 6)), (Self.arm64, Self.machO(cpu: Self.arm64, fileType: 6)),
        ]), "mixed.dylib")))
    }

    func testAFileCutShortOrLyingIsNotSigned() throws {
        let whole = Self.universal([(Self.arm64, Self.machO(cpu: Self.arm64, fileType: 6, bytes: 8192))])
        XCTAssertTrue(CartoucheGameSigning.isSignable(at: try write(whole, "whole.dylib")))
        // Its slice ends past the end of the file.
        XCTAssertFalse(CartoucheGameSigning.isSignable(at: try write(whole.prefix(8192), "cut.dylib")))
        // Its list of slices ends past the end of the file.
        XCTAssertFalse(CartoucheGameSigning.isSignable(at: try write(whole.prefix(16), "header.dylib")))
        XCTAssertFalse(CartoucheGameSigning.isSignable(at: try write(Self.machO(cpu: Self.arm64, fileType: 2).prefix(20), "short")))
        XCTAssertFalse(CartoucheGameSigning.isSignable(at: try write(Data(), "empty")))
        XCTAssertFalse(CartoucheGameSigning.isSignable(at: folder.appendingPathComponent("missing")))
        // Its slice says arm64, but holds another processor's code.
        XCTAssertFalse(CartoucheGameSigning.isSignable(at: try write(Self.universal([(Self.arm64, Self.machO(cpu: Self.gpu, fileType: 2))]),
                                                                    "lying")))
        // Too many slices to be a universal file.
        var many = whole
        many.replaceSubrange(4..<8, with: [0, 0, 0, 33])
        XCTAssertFalse(CartoucheGameSigning.isSignable(at: try write(many, "many.dylib")))
    }

    func testTheListReadsAFileFromOffsets() {
        // A read that fails, or comes back short, signs nothing.
        let header = Self.machO(cpu: Self.arm64, fileType: 2)
        XCTAssertTrue(CartoucheGameSigning.isSignable(size: UInt64(header.count)) { offset, count in
            header.subdata(in: Int(offset)..<min(header.count, Int(offset) + count))
        })
        XCTAssertFalse(CartoucheGameSigning.isSignable(size: UInt64(header.count)) { _, _ in nil })
        XCTAssertFalse(CartoucheGameSigning.isSignable(size: UInt64(header.count)) { _, count in header.prefix(count - 1) })
    }

    // MARK: Why signing failed

    private let bundle = "/private/var/mobile/Containers/Data/Application/0A1B2C3D-4E5F-6071-8293-A4B5C6D7E8F9/Documents/Applications/org.nxnative.01007ef00011e000.app"

    func testLiveContainersKeysGiveTheirReason() {
        let french = [
            "lc.signer.noCertificateFoundErr": "Aucun certificat trouvé.",
            "lc.signer.latestCertificateInvalidErr": "Le certificat n’est plus valide.",
            "lc.signer.crashDuringSignErr": "L’app s’est arrêtée pendant la signature.",
        ]
        for (key, reason) in [("lc.signer.noCertificateFoundErr", CartoucheGameSigning.Reason.noCertificate),
                              ("lc.signer.latestCertificateInvalidErr", .certificateRefused),
                              ("lc.signer.crashDuringSignErr", .interrupted)] {
            XCTAssertEqual(CartoucheGameSigning.failure(key).reason, reason)
            // As the player's language gives it.
            XCTAssertEqual(CartoucheGameSigning.failure(french[key]!, localized: { french[$0] ?? $0 }).reason, reason)
        }
        XCTAssertEqual(CartoucheGameSigning.failure("lc.signer.noCertificateFoundErr").reason.cause, .certificate)
        XCTAssertEqual(CartoucheGameSigning.failure("lc.signer.latestCertificateInvalidErr").reason.cause, .certificate)
        XCTAssertEqual(CartoucheGameSigning.failure("lc.signer.crashDuringSignErr").reason.cause, .notSigned)
    }

    /// What every install of Breath of the Wild said, its kind now, in the
    /// words of the signer LiveContainer signs with: a line for each file
    /// it could not sign, its path, then why.
    func testTheSignersLinesGiveTheFilesAndTheirKindNeverTheirPath() {
        let why = ": Could not sign the executable (The specified item could not be found in the keychain.)"
        let archive = CartoucheGameSigning.failure(bundle + "/pso/applegpu_g18p.mtl4a" + why, executable: "BreathoftheWild")
        XCTAssertEqual(archive, CartoucheGameSigning.Failure(reason: .filesNotSigned, fileKind: "other", files: 1))
        XCTAssertEqual(archive.reason.cause, .notSigned)
        XCTAssertTrue(archive.reason.signingAgainHelps)

        // Several files, in the order the signer went through them, the
        // deepest first: the kind of the one most needed to start.
        let several = CartoucheGameSigning.failure([
            bundle + "/PlugIns/Widget.appex/Widget" + why,
            bundle + "/Frameworks/MoltenVK.framework/MoltenVK" + why,
            bundle + "/lib/libz.dylib: The operation couldn’t be completed. (OSStatus error -67030.)",
            bundle + "/BreathoftheWild" + why,
        ].joined(separator: "\n"), executable: "BreathoftheWild")
        XCTAssertEqual(several, CartoucheGameSigning.Failure(reason: .filesNotSigned, fileKind: "executable", files: 4))
        XCTAssertEqual(CartoucheGameSigning.failure(bundle + "/Frameworks/MoltenVK.framework/MoltenVK" + why + "\n"
                                                    + bundle + "/PlugIns/Widget.appex/Widget" + why).fileKind, "framework")
        XCTAssertEqual(CartoucheGameSigning.failure(bundle + "/lib/libz.dylib" + why),
                       CartoucheGameSigning.Failure(reason: .filesNotSigned, fileKind: "library", files: 1))
        // Signed all the same, as LiveContainer may say.
        XCTAssertEqual(CartoucheGameSigning.failure(bundle + "/PlugIns/Widget.appex/Widget" + why, signed: true),
                       CartoucheGameSigning.Failure(reason: .filesNotSigned, fileKind: "plugIn", files: 1, signedAnyway: true))

        // Nothing of the path leaves the iPhone: names and numbers, which
        // the measurements keep whole.
        let details = several.details
        XCTAssertEqual(details, ["kind": .text("filesNotSigned"), "fileKind": .text("executable"), "files": .number(4)])
        XCTAssertEqual(CartoucheFailure(several.reason.cause, details: details).details, details)
        let partly = CartoucheGameSigning.Failure(reason: .filesNotSigned, fileKind: "plugIn", files: 1, signedAnyway: true)
        XCTAssertEqual(CartoucheFailure(.notSigned, details: partly.details).details, partly.details)
    }

    func testTheExecutableIsTheBundlesOwnFileOfItsName() {
        XCTAssertEqual(CartoucheGameSigning.fileKind(of: bundle + "/Game", executable: "Game"), "executable")
        XCTAssertEqual(CartoucheGameSigning.fileKind(of: "/var/x/Game.app/Game", executable: "Game"), "executable")
        // A file of that name elsewhere is not the game's executable.
        XCTAssertEqual(CartoucheGameSigning.fileKind(of: "/var/x/Game.app/tools/Game", executable: "Game"), "other")
        XCTAssertEqual(CartoucheGameSigning.fileKind(of: bundle + "/Game", executable: nil), "other")
        XCTAssertEqual(CartoucheGameSigning.fileKind(of: bundle + "/Extensions/Widget.appex/Widget", executable: "Game"), "plugIn")
        XCTAssertEqual(CartoucheGameSigning.fileKind(of: bundle + "/Frameworks/libc++.dylib", executable: "Game"), "library")
    }

    func testLiveContainersAndItsSignersWordsGiveTheirReason() {
        let cases: [(String, CartoucheGameSigning.Reason)] = [
            ("The PKCS#12 password is incorrect or the file is damaged.", .certificateUnreadable),
            ("Could not parse the PKCS#12 signing identity (Unable to decode the provided data.)", .certificateUnreadable),
            ("Missing PKCS#12 data (-50)", .certificateUnreadable),
            ("PKCS#12 cryptographic operation failed (status -4301).", .certificateUnreadable),
            ("No Mach-O executables found (The code object has no main executable.)", .notMachO),
            ("The app you tried to install is encrypted. Please provide decrypted app.", .encrypted),
            ("Info.plist not found", .infoPlistMissing),
            ("Failed to map " + bundle + "/Game: Operation not permitted", .executableUnreadable),
            ("Failed to open " + bundle + "/Game: No such file or directory", .executableUnreadable),
            ("Not a Mach-O file", .executableUnreadable),
            ("Something else entirely", .other),
            ("", .other),
        ]
        for (message, reason) in cases {
            let failure = CartoucheGameSigning.failure(message)
            XCTAssertEqual(failure, CartoucheGameSigning.Failure(reason: reason), message)
        }
        XCTAssertEqual(CartoucheGameSigning.Reason.certificateUnreadable.cause, .certificate)
        XCTAssertEqual(CartoucheGameSigning.Reason.encrypted.cause, .notSigned)
        // Signing again never decrypts an app, nor mends its files.
        XCTAssertFalse(CartoucheGameSigning.Reason.encrypted.signingAgainHelps)
        XCTAssertFalse(CartoucheGameSigning.Reason.executableUnreadable.signingAgainHelps)
        XCTAssertFalse(CartoucheGameSigning.Reason.noCertificate.signingAgainHelps)
        // Not before Cartouche has taken the new certificate.
        XCTAssertFalse(CartoucheGameSigning.Reason.certificateRefused.signingAgainHelps)
        XCTAssertTrue(CartoucheGameSigning.Reason.interrupted.signingAgainHelps)
        // The kinds the measurements gave LiveContainer's own errors.
        XCTAssertEqual(CartoucheGameSigning.failure("lc.signer.noCertificateFoundErr").details["kind"], .text("noCertificateFound"))
        XCTAssertEqual(CartoucheGameSigning.failure("lc.signer.latestCertificateInvalidErr").details["kind"],
                       .text("latestCertificateInvalid"))
        XCTAssertEqual(CartoucheGameSigning.failure("lc.signer.crashDuringSignErr").details["kind"], .text("crashDuringSign"))
    }

    func testEveryReasonAndKindIsANameTheMeasurementsKeep() {
        for reason in CartoucheGameSigning.Reason.allCases {
            XCTAssertNotNil(CartoucheFailure.name(reason.rawValue), reason.rawValue)
        }
        for kind in CartoucheGameSigning.StartFailure.Kind.allCases {
            XCTAssertNotNil(CartoucheFailure.name(kind.rawValue), kind.rawValue)
        }
        for kind in CartoucheGameSigning.fileKinds {
            XCTAssertNotNil(CartoucheFailure.name(kind), kind)
        }
    }

    // MARK: What LiveContainer, its signer and LiveProcess say

    /// launcher/Tests/livecontainer-words.json: what they say, each format
    /// with a message of theirs, which app/tests/test_game_signing.py finds
    /// in LiveContainer's sources, and what the launcher makes of it.
    private struct Words: Decodable {
        struct Said: Decodable {
            let format: String
            let message: String
            let reason: String?
            let files: Int?
            let kind: String?
            let code: Int?
        }

        struct Key: Decodable {
            let key: String
            let reason: String
        }

        let signing: [Said]
        let ending: [Said]
        let keys: [Key]
    }

    private func livecontainerWords() throws -> Words {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../livecontainer-words.json").standardizedFileURL
        return try JSONDecoder().decode(Words.self, from: Data(contentsOf: url))
    }

    func testWhatLiveContainerAndItsSignerSayAsTheyFailToSignGivesItsReason() throws {
        let words = try livecontainerWords()
        XCTAssertFalse(words.signing.isEmpty)
        for said in words.signing {
            let failure = CartoucheGameSigning.failure(said.message)
            XCTAssertEqual(failure.reason.rawValue, said.reason, said.format)
            XCTAssertEqual(failure.files, said.files, said.format)
        }
        // Every key of LiveContainer's the launcher reads, which
        // test_game_signing.py finds in LiveContainer's strings, with the
        // kind the measurements gave it.
        XCTAssertEqual(CartoucheGameSigning.keys.map { $0.key }.sorted(), words.keys.map { $0.key }.sorted())
        for key in words.keys {
            XCTAssertEqual(CartoucheGameSigning.failure(key.key).reason.rawValue, key.reason, key.key)
        }
    }

    func testWhatLiveProcessSaysAsItEndsAGameGivesItsKind() throws {
        let words = try livecontainerWords()
        XCTAssertFalse(words.ending.isEmpty)
        for said in words.ending {
            let ended = CartoucheGameSigning.startFailure(said.message)
            XCTAssertEqual(ended.kind.rawValue, said.kind, said.format)
            XCTAssertEqual(ended.code, said.code, said.format)
        }
    }

    // MARK: Why the game's process ended on an error

    func testLiveProcesssWordsGiveWhyTheGameDidNotStart() {
        let game = bundle + "/BreathoftheWild"
        let cases: [(String, CartoucheGameSigning.StartFailure.Kind)] = [
            ("dlopen(" + game + ", 0x0009): tried: '" + game + "' (code signature invalid in <D3B1F3C2-9C1A-3B6E-8F0A-2C4D5E6F7A8B> '"
                + game + "' (errno=1) sliceOffset=0x00000000, codeBlobOffset=0x0A4B2C30, codeBlobSize=0x0012F4A0)", .codeSignature),
            ("dlopen(" + game + ", 0x0009): Library not loaded: @rpath/MoltenVK.framework/MoltenVK\n  Referenced from: <UUID> " + game
                + "\n  Reason: tried: '" + bundle + "/Frameworks/MoltenVK.framework/MoltenVK' (code signature in <UUID> '"
                + bundle + "/Frameworks/MoltenVK.framework/MoltenVK' not valid for use in process: Trust evaluation failed)", .codeSignature),
            ("dlopen(" + game + ", 0x0009): Library not loaded: @rpath/MoltenVK.framework/MoltenVK\n  Referenced from: <UUID> " + game
                + "\n  Reason: tried: '" + bundle + "/Frameworks/MoltenVK.framework/MoltenVK' (no such file)", .libraryMissing),
            ("dlopen(" + game + ", 0x0009): Symbol not found: _MTLCreateSystemDefaultDevice\n  Referenced from: <UUID> " + game,
             .symbolMissing),
            ("dlopen(" + game + ", 0x0009): tried: '" + game + "' (mach-o file, but is an incompatible architecture (have 'x86_64', need 'arm64e' or 'arm64'))",
             .architecture),
            ("dlopen(" + game + ", 0x0009): tried: '" + game + "' (no such file)", .fileMissing),
            ("App's executable path not found. Please try force re-signing or reinstalling this app.", .fileMissing),
            ("App bundle not found! Unable to read LCAppInfo.plist.", .fileMissing),
            ("Could not find the main entry point", .noEntryPoint),
            ("*** -[__NSArrayM objectAtIndex:]: index 3 beyond bounds [0 .. 1]\nCall stack: (\n0 CoreFoundation 0x1)", .exception),
            ("Failed to start app. Child process has unexpectedly crashed", .crashedAtStart),
            ("JITLess mode is required since iOS 26. Please set it up in settings.", .jitRequired),
            ("JIT was not enabled. If you want to use LiveContainer without JIT, setup JITLess mode in settings.", .jitRequired),
            ("Container not found!", .containerMissing),
            ("dlopen: an unknown error occurred", .other),
        ]
        for (message, kind) in cases {
            XCTAssertEqual(CartoucheGameSigning.startFailure(message), CartoucheGameSigning.StartFailure(kind: kind), message)
        }
        XCTAssertEqual(CartoucheGameSigning.startFailure("App returned from its main function with code 1."),
                       CartoucheGameSigning.StartFailure(kind: .returnedFromMain, code: 1))
        XCTAssertEqual(CartoucheGameSigning.startFailure("App returned from its main function with code -6."),
                       CartoucheGameSigning.StartFailure(kind: .returnedFromMain, code: -6))

        let signature = CartoucheGameSigning.startFailure("tried: 'x' (code signature invalid in <x> 'x' (errno=1))")
        XCTAssertEqual(signature.cause, .notSigned)
        XCTAssertTrue(signature.signingAgainHelps)
        let returned = CartoucheGameSigning.startFailure("App returned from its main function with code 1.")
        XCTAssertEqual(returned.cause, .gameEndedOnError)
        XCTAssertFalse(returned.signingAgainHelps)
        XCTAssertEqual(returned.details, ["kind": .text("returnedFromMain"), "code": .number(1)])
        XCTAssertEqual(CartoucheFailure(returned.cause, details: returned.details).details, returned.details)
    }

    func testAGameBuiltForANewerIOSIsToldFromOneThatLacksALibraryOfItsOwn() {
        let game = bundle + "/BreathoftheWild"
        let start = "dlopen(" + game + ", 0x0009): "
        let from = "\n  Referenced from: <2F1A6C3E-5B7D-3E4F-8A9B-0C1D2E3F4A5B> " + game
        let cases: [(String, CartoucheGameSigning.StartFailure.Kind, Bool)] = [
            // A function, or a library, of a newer iOS than the iPhone's.
            (start + "Symbol not found: __ZNSt3__122__libcpp_verbose_abortEPKcz" + from
                + "\n  Expected in:     <8D2C4B6A-1E3F-3A5B-9C7D-6E8F0A1B2C3D> /usr/lib/libc++.1.dylib", .symbolMissing, true),
            (start + "Symbol not found: _OBJC_CLASS_$_MTL4CommandQueueDescriptor" + from
                + "\n  Expected in: /System/Library/Frameworks/Metal.framework/Metal", .symbolMissing, true),
            (start + "Library not loaded: /usr/lib/swift/libswift_StringProcessing.dylib" + from
                + "\n  Reason: tried: '/usr/lib/swift/libswift_StringProcessing.dylib' (no such file)", .libraryMissing, true),
            // One of the game's own: iOS has nothing to do with it.
            (start + "Symbol not found: _vkCreateInstance" + from
                + "\n  Expected in:     <8D2C4B6A-1E3F-3A5B-9C7D-6E8F0A1B2C3D> " + bundle + "/Frameworks/MoltenVK.framework/MoltenVK",
             .symbolMissing, false),
            (start + "Library not loaded: @rpath/MoltenVK.framework/MoltenVK" + from
                + "\n  Reason: tried: '/usr/lib/swift/MoltenVK.framework/MoltenVK' (no such file), '" + bundle
                + "/Frameworks/MoltenVK.framework/MoltenVK' (no such file)", .libraryMissing, false),
            // The other lines of what dyld says do not count.
            (start + "Library not loaded: @rpath/libGame.dylib\n  Referenced from: <2F1A6C3E-5B7D-3E4F-8A9B-0C1D2E3F4A5B> "
                + "/usr/lib/libobjc.A.dylib", .libraryMissing, false),
            // dyld did not say where it looked.
            (start + "Symbol not found: _MTLCreateSystemDefaultDevice" + from, .symbolMissing, false),
            (start + "Symbol not found: _x" + from + "\n  Expected in:", .symbolMissing, false),
        ]
        for (message, kind, newer) in cases {
            let ended = CartoucheGameSigning.startFailure(message)
            XCTAssertEqual(ended.kind, kind, message)
            XCTAssertEqual(ended.needsNewerSystem, newer, message)
            XCTAssertEqual(ended.details, ["kind": .text(kind.rawValue)], "the measurements keep the kind alone")
            XCTAssertFalse(ended.signingAgainHelps, message)
        }
    }
}
