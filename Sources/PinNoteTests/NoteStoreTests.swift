import XCTest
@testable import PinNote

final class NoteStoreTests: XCTestCase {
    private var directoryURL: URL!

    override func setUp() {
        super.setUp()
        directoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("PinNoteTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directoryURL)
        super.tearDown()
    }

    func testSaveThenLoadRoundTrip() {
        let store = NoteStore(directoryURL: directoryURL)
        let frame = NoteFrame(x: 12, y: 34, width: 400, height: 500)
        let note = Note(text: "你好，便签", fontSize: 24, color: .blue, isPinned: true, frame: frame)

        store.save(note)

        XCTAssertEqual(store.load(), note)
    }

    func testSaveCreatesMissingDirectory() {
        let nested = directoryURL.appendingPathComponent("nested", isDirectory: true)
        let store = NoteStore(directoryURL: nested)

        store.save(Note())

        XCTAssertTrue(FileManager.default.fileExists(atPath: nested.appendingPathComponent("note.json").path))
    }

    func testMissingFileReturnsDefaultNote() {
        XCTAssertEqual(NoteStore(directoryURL: directoryURL).load(), Note())
    }

    func testCorruptedFileFallsBackToDefault() throws {
        let fileURL = directoryURL.appendingPathComponent("note.json")
        try Data("not a json".utf8).write(to: fileURL)

        XCTAssertEqual(NoteStore(directoryURL: directoryURL).load(), Note())
    }

    /// 配置文件损坏时必须保留原件，避免用户数据被默认值覆盖后无法找回。
    func testCorruptedFileIsBackedUpBeforeFallback() throws {
        let fileURL = directoryURL.appendingPathComponent("note.json")
        let original = Data("not a json".utf8)
        try original.write(to: fileURL)

        _ = NoteStore(directoryURL: directoryURL).load()

        let backupURL = directoryURL.appendingPathComponent("note.json.corrupted")
        XCTAssertTrue(FileManager.default.fileExists(atPath: backupURL.path))
        XCTAssertEqual(try Data(contentsOf: backupURL), original)
    }

    func testPartialJSONUsesDefaultValues() throws {
        let data = Data(#"{"text":"仅文本"}"#.utf8)

        let note = try JSONDecoder().decode(Note.self, from: data)

        XCTAssertEqual(note.text, "仅文本")
        XCTAssertEqual(note.fontSize, 14)
        XCTAssertEqual(note.color, .yellow)
        XCTAssertFalse(note.isPinned)
        XCTAssertEqual(note.frame, .default)
    }
}
