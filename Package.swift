// swift-tools-version:6.0
// Alleen om de rekenkern (apple/Darts/Kern) zonder Mac te testen: `swift test`.
// De app zelf bouwt met XcodeGen (apple/project.yml).
import PackageDescription

let package = Package(
    name: "DartsKern",
    targets: [
        .target(name: "Darts", path: "apple/Darts/Kern"),
        .testTarget(name: "DartsKernTests", dependencies: ["Darts"], path: "apple/DartsTests",
                    exclude: ["ToernooiModelTests.swift", "ProefTests.swift", "SpelModelTests.swift", "StatistiekTests.swift", "UitslagTests.swift", "OefenUitslagTests.swift", "CricketModelTests.swift", "KillerModelTests.swift", "LaatstePotjeTests.swift", "BordenModelTests.swift", "BordenUitslagenTests.swift", "MigratieTests.swift", "OudeSchemas.swift", "AfrondenTests.swift", "BewarenTests.swift"],
                    sources: ["SpelTests.swift", "UitgooiTests.swift", "SpelCijfersTests.swift", "OmroepTests.swift", "ToernooiTests.swift", "OefenenTests.swift", "CricketTests.swift", "CricketBotTests.swift", "DartbotTests.swift", "KillerTests.swift", "SpraakGetalTests.swift", "SpraakBesluitTests.swift", "SpelvormTests.swift", "BordenTests.swift", "BackupTests.swift", "NamenTests.swift"]),
    ]
)
