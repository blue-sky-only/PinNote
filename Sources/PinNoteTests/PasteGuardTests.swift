import XCTest
@testable import PinNote

final class PasteGuardTests: XCTestCase {
    func testPlainTextTypesAreAllowed() {
        XCTAssertTrue(PasteGuard.isAllowed("public.utf8-plain-text"))
        XCTAssertTrue(PasteGuard.isAllowed("public.plain-text"))
    }

    func testAttachmentTypesAreRejected() {
        XCTAssertFalse(PasteGuard.isAllowed("public.png"))
        XCTAssertFalse(PasteGuard.isAllowed("public.file-url"))
        XCTAssertFalse(PasteGuard.isAllowed("com.apple.rtfd"))
        XCTAssertFalse(PasteGuard.isAllowed("NSFilenamesPboardType"))
    }

    func testFilteredKeepsOnlyAllowedTypes() {
        let input: Set<String> = [
            "public.utf8-plain-text",
            "public.png",
            "public.file-url",
            "com.apple.rtfd",
            "public.plain-text",
        ]

        XCTAssertEqual(PasteGuard.filtered(types: input), [
            "public.utf8-plain-text",
            "public.plain-text",
        ])
    }

    func testSanitizeRemovesAttachmentPlaceholder() {
        XCTAssertEqual(PasteGuard.sanitize("A\u{FFFC}B"), "AB")
    }

    func testSanitizeKeepsNormalText() {
        XCTAssertEqual(PasteGuard.sanitize("第一行\n第二行"), "第一行\n第二行")
    }
}
