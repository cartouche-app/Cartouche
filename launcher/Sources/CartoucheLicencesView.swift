//
//  CartoucheLicencesView.swift
//  Cartouche
//
//  System › Licences: Cartouche's own licence, with the page of its source
//  code, then the free software it is built with, by name, and the text of
//  the licence of the one the player taps, as the build gathered them
//  (CartoucheLicences.swift). Cartouche for Mac shows the same page, of what
//  it is built with itself (builder/mac, ConsoleView.swift).
//

import SwiftUI

@available(iOS 17.0, *)
struct CartoucheLicencesView: View {
    /// Nil until they are read.
    @State private var licences: CartoucheLicences?

    var body: some View {
        List {
            if let licences {
                CartoucheSection {
                    row(licences.app, in: licences)
                    if let source = licences.app.project {
                        Link(destination: source) {
                            Label(CartoucheText.licencesSource, systemImage: "chevron.left.forwardslash.chevron.right")
                        }
                    }
                } footer: {
                    Text(CartoucheText.licencesFooter)
                }
                Section {
                    ForEach(licences.works) { work in
                        row(work, in: licences)
                    }
                } header: {
                    Text(CartoucheText.licencesWorks)
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity)
            }
        }
        .cartoucheStageBackground()
        .navigationTitle(CartoucheText.licencesTitle)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task {
            guard licences == nil else { return }
            licences = await Task.detached(priority: .userInitiated) { CartoucheLicences.carried() }.value
        }
    }

    /// WORK, its version and its licence, which open its page.
    @ViewBuilder
    private func row(_ work: CartoucheLicences.Work, in licences: CartoucheLicences) -> some View {
        let label = VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: work.version.isEmpty ? work.name : work.name + " " + work.version)
            Text(verbatim: work.licence)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        #if os(iOS)
        NavigationLink {
            CartoucheLicenceView(page: licences.page(of: work))
        } label: {
            label
        }
        #else
        NavigationLink(value: CartoucheMacConsoleView.Route.licence(licences.page(of: work))) {
            label
        }
        #endif
    }
}

/// A work's page: its version, its licence, the page of its project, and
/// the text of the licence, or each of its texts when it has several.
@available(iOS 17.0, *)
struct CartoucheLicenceView: View {
    let page: CartoucheLicences.Page

    var body: some View {
        List {
            Section {
                if !page.work.version.isEmpty {
                    LabeledContent(CartoucheText.version, value: page.work.version)
                }
                LabeledContent(CartoucheText.licencesLicence, value: page.work.licence)
                if let project = page.work.project {
                    Link(destination: project) {
                        Label(CartoucheText.licencesPage, systemImage: "safari")
                    }
                }
            }
            ForEach(Array(page.texts.enumerated()), id: \.offset) { _, text in
                Section {
                    // A row for each paragraph: the list lays out those on
                    // the screen alone, of a text as long as thirty pages.
                    ForEach(Array(CartoucheLicences.paragraphs(of: text).enumerated()), id: \.offset) { _, paragraph in
                        Text(verbatim: paragraph)
                            .font(.footnote)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .listRowSeparator(.hidden)
                    }
                }
            }
        }
        .environment(\.defaultMinListRowHeight, 0)
        .cartoucheStageBackground()
        .navigationTitle(page.work.name)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}
