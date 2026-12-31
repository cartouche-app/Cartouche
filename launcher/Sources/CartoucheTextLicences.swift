//
//  CartoucheTextLicences.swift
//  Cartouche
//
//  The words of the Licences page (CartoucheLicencesView.swift), in
//  Cartouche.xcstrings with the others (CartoucheText.swift). A licence's
//  own text is in the language it was written in.
//

import Foundation

extension CartoucheText {
    static var licencesTitle: String { s("licences.title", "Licences") }
    static var licencesSource: String { s("licences.source", "Source code") }
    static var licencesFooter: String { s("licences.footer", "Cartouche is free software. Anyone may read its source code, change it and share it, under the terms of this licence.") }
    /// Over the works Cartouche is built with.
    static var licencesWorks: String { s("licences.works", "What Cartouche is built with") }

    // MARK: A work's page

    static var licencesLicence: String { s("licences.licence", "Licence") }
    static var licencesPage: String { s("licences.page", "Project page") }
}
