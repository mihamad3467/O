import XCTest
@testable import TermiuxMajor

final class TermiuxMajorTests: XCTestCase {
    private var tempRoot: URL!
    private var fs: LocalFileSystemManager!

    override func setUp() {
        super.setUp()
        tempRoot = FileManager.default.temporaryDirectory.appendingPathComponent("termiux-test-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        fs = LocalFileSystemManager(baseDocumentsURL: tempRoot)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempRoot)
        super.tearDown()
    }

    func testBootstrapCreatesStandardHierarchy() {
        for rel in LocalFileSystemManager.standardDirectories {
            let url = tempRoot.appendingPathComponent(rel)
            XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), "Missing directory: \(rel)")
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: tempRoot.appendingPathComponent("README.md").path))
    }

    func testFileCRUDAndEditing() throws {
        let file = fs.homeURL.appendingPathComponent("notes.txt")
        try fs.createFile(at: file, contents: "hello")
        XCTAssertEqual(try fs.readText(at: file), "hello")
        try fs.writeText("updated", to: file)
        XCTAssertEqual(try fs.readText(at: file), "updated")
        try fs.removeItem(at: file)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testRealShellCommandsAndPipes() async {
        let engine = CommandExecutionEngine(fs: fs)
        var cwd = fs.homeURL
        var env = ["USER": "major", "HOME": "/home/major", "PWD": "/home/major"]

        let pwdRes = await engine.execute(rawLine: "pwd", cwd: &cwd, env: &env, history: [])
        XCTAssertEqual(pwdRes.exitCode, 0)
        XCTAssertEqual(pwdRes.stdout, "/home/major")

        _ = await engine.execute(rawLine: "echo alpha > test.txt", cwd: &cwd, env: &env, history: [])
        _ = await engine.execute(rawLine: "echo beta >> test.txt", cwd: &cwd, env: &env, history: [])

        let pipeRes = await engine.execute(rawLine: "cat test.txt | grep beta", cwd: &cwd, env: &env, history: [])
        XCTAssertEqual(pipeRes.exitCode, 0)
        XCTAssertEqual(pipeRes.stdout, "beta")
    }

    func testJavaScriptCoreExecution() async {
        let engine = CommandExecutionEngine(fs: fs)
        var cwd = fs.homeURL
        var env = ["USER": "major"]
        let res = await engine.execute(rawLine: "js \"6 * 7\"", cwd: &cwd, env: &env, history: [])
        XCTAssertEqual(res.exitCode, 0)
        XCTAssertEqual(res.stdout, "42")
    }

    func testUnsupportedCommandDoesNotCrashOrFakeOutput() async {
        let engine = CommandExecutionEngine(fs: fs)
        var cwd = fs.homeURL
        var env = ["USER": "major"]
        let res = await engine.execute(rawLine: "apt update", cwd: &cwd, env: &env, history: [])
        XCTAssertEqual(res.status, .unsupported)
        XCTAssertEqual(res.exitCode, 127)
        XCTAssertTrue(res.stderr.contains("unavailable locally"))
    }

    func testSandboxPathEscapeIsBlocked() {
        let escaped = fs.resolve(path: "../../../../../../etc/passwd", relativeTo: fs.homeURL)
        XCTAssertTrue(escaped.standardizedFileURL.path.hasPrefix(fs.rootURL.standardizedFileURL.path))
    }

    @MainActor
    func testIndependentSessions() {
        let manager = SessionManager(fs: fs)
        let s1 = manager.createSession(title: "Alpha", cwd: fs.homeURL)
        let s2 = manager.createSession(title: "Beta", cwd: fs.projectsURL)
        XCTAssertNotEqual(s1.id, s2.id)
        XCTAssertNotEqual(s1.currentDirectory.path, s2.currentDirectory.path)
    }

    @MainActor
    func testAppearanceFontAndThemePersistence() {
        let app = AppearanceManager()
        let before = app.config.fontSize
        app.increaseFont()
        XCTAssertEqual(app.config.fontSize, before + 1)
        app.config.themeId = "green"
        XCTAssertEqual(app.activeTheme.id, "green")
    }

    @MainActor
    func testPackageManagerRefusesFakeUnsupportedInstall() {
        let pkg = LocalPackageManager(fs: fs)
        let res = pkg.install(id: "apt")
        XCTAssertEqual(res.status, .unsupported)
        XCTAssertNotEqual(res.exitCode, 0)
    }
}
