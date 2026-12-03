// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Testing
@testable import GreenshotCore

struct DestinationPresentationTests {
    @Test func pickerOrderIsPriorityThenOrdinalName() {
        // Upstream DestinationComparer: priority first, then the names compared character by character.
        let entries: [(priority: Int, title: String)] = [
            (10, "Upload to Jira…"), (1, "Open in Image Editor"), (0, "Save as PDF…"), (2, "Print…"),
            (0, "Save Directly (~/Desktop)"), (10, "External: Preview"), (0, "Save As…"), (2, "Copy to Clipboard"),
        ]
        let sorted = DestinationOrder.sorted(entries) { $0 }.map(\.title)
        #expect(sorted == ["Save As…", "Save Directly (~/Desktop)", "Save as PDF…", "Open in Image Editor",
                           "Copy to Clipboard", "Print…", "External: Preview", "Upload to Jira…"])
    }

    @Test func sortingKeepsTheOrderOfEqualEntries() {
        let entries = [(priority: 4, title: "Same", tag: 1), (priority: 4, title: "Same", tag: 2), (priority: 3, title: "Z", tag: 3)]
        #expect(DestinationOrder.sorted(entries) { ($0.priority, $0.title) }.map(\.tag) == [3, 1, 2])
    }

    @Test func openEditorsAreInUpstreamTitleOrder() {
        // Upstream ImageEditorForm.Editors: the capture titles compared with StringComparison.Ordinal, so every capital
        // comes before every small letter and "10" before "2" (not the Finder's order).
        let titles = ["tradenation (Channel)", "Website L2 Pages", "Trace Details - b", "Traces", "file 2",
                      "Trace Details - a", "file 10"]
        let sorted = DestinationOrder.editorsSorted(titles) { $0 }
        #expect(sorted == ["Trace Details - a", "Trace Details - b", "Traces", "Website L2 Pages", "file 10", "file 2",
                           "tradenation (Channel)"])
    }

    @Test func openEditorsWithTheSameTitleKeepTheirOrder() {
        let editors = [(title: "Same", tag: 1), (title: "Other", tag: 2), (title: "Same", tag: 3)]
        #expect(DestinationOrder.editorsSorted(editors) { $0.title }.map(\.tag) == [2, 1, 3])
    }

    @Test func titlesCompareByUTF16CodeUnitsLikeDotNet() {
        // .NET's ordinal compare works on UTF-16 code units: an emoji (surrogate pair, 0xD83D...) comes before a
        // fullwidth character (0xFF5E), although its Unicode scalar (0x1F600) is larger.
        let fullwidthTilde = String(UnicodeScalar(0xFF5E)!), grinningFace = String(UnicodeScalar(0x1F600)!)
        let sorted = DestinationOrder.editorsSorted([fullwidthTilde, grinningFace]) { $0 }
        #expect(sorted == [grinningFace, fullwidthTilde])
        let precedes = DestinationOrder.precedes((priority: 1, title: grinningFace), (priority: 1, title: fullwidthTilde))
        #expect(precedes)
    }

    @Test func everyDestinationHasATitleSymbolAndUpstreamPriority() {
        for destination in CaptureDestination.allCases {
            #expect(!destination.pickerTitle.isEmpty)
            #expect(!destination.symbolName.isEmpty)
        }
        #expect(CaptureDestination.file.pickerPriority == 0 && CaptureDestination.fileAs.pickerPriority == 0)
        #expect(CaptureDestination.editor.pickerPriority == 1)
        #expect(CaptureDestination.clipboard.pickerPriority == 2 && CaptureDestination.printer.pickerPriority == 2)
        #expect(CaptureDestination.email.pickerPriority == 3 && CaptureDestination.qrCode.pickerPriority == 4)
        #expect(CaptureDestination.jira.pickerPriority == 10 && CaptureDestination.externalCommand.pickerPriority == 10)
    }

    @Test func officeDestinationsFollowUpstreamsDescriptors() {
        #expect(CaptureDestination.outlook.pickerPriority == 3)
        #expect(CaptureDestination.word.pickerPriority == 4)
        #expect(CaptureDestination.powerpoint.pickerPriority == 4)
        #expect(CaptureDestination.notes.pickerPriority == 4)
        #expect(CaptureDestination.excel.pickerPriority == 5)
        #expect(CaptureDestination.word.pickerTitle == "Microsoft Word")
        // Email keeps ⌘E; Outlook has none (upstream gives both Ctrl+E).
        for office in [CaptureDestination.word, .excel, .powerpoint, .outlook, .notes] {
            #expect(office.shortcut == nil)
        }
        let sorted = DestinationOrder.sorted([CaptureDestination.excel, .word, .outlook, .email, .powerpoint]) {
            ($0.pickerPriority, $0.pickerTitle)
        }
        #expect(sorted == [.email, .outlook, .powerpoint, .word, .excel])
    }

    @Test func shortcutsMatchTheFileMenu() {
        #expect(CaptureDestination.file.shortcut == DestinationShortcut("s"))
        #expect(CaptureDestination.fileAs.shortcut == DestinationShortcut("s", shift: true))
        #expect(CaptureDestination.pdf.shortcut == DestinationShortcut("p", option: true))
        #expect(CaptureDestination.clipboard.shortcut?.displayString == "⇧⌘C")
        #expect(CaptureDestination.printer.shortcut?.displayString == "⌘P")
        #expect(CaptureDestination.ocr.shortcut?.displayString == "⌥⌘T")
        #expect(CaptureDestination.email.shortcut?.displayString == "⌘E")
        #expect(CaptureDestination.share.shortcut == nil)
    }

    @Test func uploadsAreOfferedOnceSetUp() {
        var settings = AppSettings()
        for upload in [CaptureDestination.jira, .confluence, .box, .dropbox] {
            #expect(!DestinationAvailability.isSetUp(upload, in: settings))
        }
        settings.jira.url = "https://example.atlassian.net"
        settings.confluence.url = " "
        settings.box.clientID = "client"
        settings.dropbox.appKey = "key"
        #expect(DestinationAvailability.isSetUp(.jira, in: settings))
        #expect(!DestinationAvailability.isSetUp(.confluence, in: settings))
        #expect(DestinationAvailability.isSetUp(.box, in: settings) && DestinationAvailability.isSetUp(.dropbox, in: settings))
        #expect(DestinationAvailability.isSetUp(.clipboard, in: settings))
        #expect(!DestinationAvailability.isSetUp(.picker, in: settings))
    }

    @Test func menuTitlesAreCut() {
        #expect(FilenamePattern.menuTitle("Quarterly report") == "Quarterly report")
        #expect(FilenamePattern.menuTitle("A very long window title here") == "A very long window t…")
        #expect(FilenamePattern.menuTitle("Two\nlines", length: 40) == "Two lines")
    }
}
