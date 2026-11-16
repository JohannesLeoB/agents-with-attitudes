import Foundation
import XCTest
import Design

final class DesignTests: XCTestCase {
    func testGeneratedFilesMatchGenerator() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = ["-I", root.appendingPathComponent("utils/generate_tokens.py").path, "--check"]
        try process.run()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)
    }
}
