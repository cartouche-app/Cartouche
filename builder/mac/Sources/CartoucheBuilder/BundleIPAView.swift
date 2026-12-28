// An existing slim nxnative IPA and its matching game data, without a build.

import AppKit
import BuilderKit
import SwiftUI
import UniformTypeIdentifiers

struct BundleIPAView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var ipa: URL?
    @State private var image: URL?
    @State private var result: String?
    @State private var problem: BuilderProblem?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(tr("bundleIPA.importIpaRomfs", "Import IPA + ROMFS"))
                .font(.title2.bold())
            Text(tr("bundleIPA.addMatchingGameDataTo", "Add matching game data to an existing nxnative IPA without compiling. The build must support romfs.img inside its app bundle. Your original files stay as they are."))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            fileRow("IPA", url: ipa) { ipa = chooseFile("IPA", extension: "ipa") }
            fileRow("romfs.img", url: image) { image = chooseFile("romfs.img", extension: "img") }
            if model.bundling {
                HStack {
                    ProgressView().controlSize(.small)
                    Text(model.bundleMessage).font(.callout)
                }
            }
            if let problem {
                Text(problem.message).foregroundStyle(.red).textSelection(.enabled)
                ReportButton { problem }
                    .controlSize(.small)
            }
            if let result {
                Text(tr("bundleIPA.completeIpaIsInYour", "The complete IPA is in your games folder. Refresh Cartouche on the iPhone to install it."))
                Button(tr("bundleIPA.showInFinder", "Show in Finder")) {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: result)])
                }
            }
            HStack {
                Spacer()
                Button(tr("common.close", "Close")) { dismiss() }
                    .disabled(model.bundling)
                    .keyboardShortcut(.cancelAction)
                if result == nil {
                    Button(tr("bundleIPA.createCompleteIpa", "Create complete IPA")) { importIPA() }
                        .buttonStyle(.borderedProminent)
                        .disabled(ipa == nil || image == nil || model.bundling)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(24)
        .frame(width: 500)
        .interactiveDismissDisabled(model.bundling)
    }

    private func fileRow(_ title: String, url: URL?, choose: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(url?.lastPathComponent ?? tr("common.notChosenYet", "Not chosen yet"))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            Button(tr("common.choose", "Choose…"), action: choose)
                .disabled(model.bundling || result != nil)
        }
    }

    private func chooseFile(_ title: String, extension suffix: String) -> URL? {
        let panel = NSOpenPanel()
        panel.message = title
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if let type = UTType(filenameExtension: suffix) { panel.allowedContentTypes = [type] }
        return panel.runModal() == .OK ? panel.url : nil
    }

    private func importIPA() {
        guard let ipa, let image else { return }
        problem = nil
        Task {
            do { result = try await model.bundleIPA(ipa, image: image) }
            catch { problem = BuilderProblem(error, message: error.localizedDescription, step: "import") }
        }
    }
}
