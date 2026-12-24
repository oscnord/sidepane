import Foundation

/// Runs a protected copy of the app on the login screen, so this Mac works as a monitor with nobody logged in.
enum LoginScreen {
    /// True in the copy that macOS starts on the login screen.
    static let isActive = CommandLine.arguments.contains("--login-screen")

    private static let agent = "/Library/LaunchAgents/io.github.oscnord.sidepane.display.login.plist"

    static var isInstalled: Bool {
        FileManager.default.fileExists(atPath: agent)
    }

    /// Asks for an administrator's password.
    static func setInstalled(_ isInstalled: Bool) {
        guard let script = Bundle.main.path(forResource: "login-screen", ofType: "sh") else { return }
        let runAsAdministrator = """
        on run {script, action}
            do shell script "/bin/sh " & quoted form of script & " " & action with administrator privileges
        end run
        """
        _ = try? Process.run(
            URL(filePath: "/usr/bin/osascript"),
            arguments: ["-e", runAsAdministrator, script, isInstalled ? "install" : "remove"]
        )
    }
}
