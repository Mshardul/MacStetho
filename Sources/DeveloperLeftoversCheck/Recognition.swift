import MacStethoCore

/// Decides how safe a build folder is to remove. Anything not recognised is Careful.
public enum Recognition {
    /// Build folder names, each with the files that show what made it.
    private static let pairs: [String: Set<String>] = [
        "node_modules": ["package.json"],
        ".build": ["Package.swift"],
        "target": ["Cargo.toml"],
        "Pods": ["Podfile"],
        ".dart_tool": ["pubspec.yaml"],
        ".next": ["package.json"],
        ".nuxt": ["package.json"],
        "build": ["build.gradle", "build.gradle.kts", "CMakeLists.txt"],
    ]

    /// Every folder name a finder reports as a build folder. Names with no marker pair, such as `dist`, are
    /// reported too, and are never Safe.
    public static let buildFolderNames: Set<String> = Set(pairs.keys).union(["dist"])

    /// Safe only when the name and a marker beside it agree and it is not a link.
    public static func risk(folder: String, siblings: Set<String>, isLink: Bool) -> Risk {
        guard !isLink, let markers = pairs[folder], !markers.isDisjoint(with: siblings) else {
            return .careful
        }
        return .safe
    }
}

extension CacheKind {
    /// The plain name the doctor uses.
    public var displayName: String {
        switch self {
        case .xcodeBuildData: "Xcode build data"
        case .npm: "npm cache"
        case .pnpmStore: "pnpm store"
        case .yarn: "Yarn cache"
        case .pip: "pip cache"
        case .cocoaPods: "CocoaPods cache"
        case .gradle: "Gradle cache"
        case .homebrew: "Homebrew downloads"
        }
    }

    /// What is lost when it goes, in the doctor's voice.
    var lossExplanation: String {
        switch self {
        case .xcodeBuildData:
            "I found build files Xcode made earlier. Xcode makes them again. "
                + "The next build of each project takes longer."
        case .npm, .pnpmStore, .yarn, .pip:
            "I found packages kept from earlier installs. I lose nothing you wrote. "
                + "The next install downloads what it needs again."
        case .cocoaPods:
            "I found pods kept from earlier installs. The next install downloads what it needs again."
        case .gradle:
            "I found files Gradle kept from earlier builds. "
                + "The next build downloads and makes them again, so it takes longer."
        case .homebrew:
            "I found installers Homebrew kept after installing. I lose nothing that is installed. "
                + "A reinstall downloads them again."
        }
    }
}
