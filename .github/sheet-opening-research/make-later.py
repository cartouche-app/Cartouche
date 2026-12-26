"""ResearchLaterSheet.swift from the sheet to try: make-later.py SHEET.swift OUT.swift"""
import re, sys
s = open(sys.argv[1], encoding='utf-8').read()


def once(old, new):
    global s
    assert s.count(old) == 1, (s.count(old), old)
    s = s.replace(old, new)


s = re.sub(r'\bCartoucheGameSheetView\b', 'ResearchLaterSheet', s)
# The gallery scrolls main's sheet by its own statics: one set for both.
for name in ('galleryToSaves', 'galleryToMods', 'galleryToCheats', 'galleryToAmiibo', 'galleryToAlbum'):
    s = re.sub(r'\bSelf\.' + name + r'\b', 'CartoucheGameSheetView.' + name, s)
once('            DisclosureGroup(CartoucheText.sheetDetails) {',
     '            DisclosureGroup(CartoucheText.sheetDetails, isExpanded: $researchDetails) {')
once('    @State private var showsBelow = false\n',
     '    @State private var showsBelow = false\n    @State private var researchDetails = ResearchSwitch.details\n')
once("""    var body: some View {
        ScrollViewReader { reader in
""", """    var body: some View {
        let _ = ResearchSwitch.changes ? ResearchLog.changes("sheet") { Self._printChanges() } : ()
        ScrollViewReader { reader in
""")
once("""        var body: some View { sheet.below }
""", """        var body: some View {
            let _ = ResearchSwitch.changes ? ResearchLog.changes("below") { Self._printChanges() } : ()
            sheet.below
        }
""")
open(sys.argv[2], 'w', encoding='utf-8').write(s)
