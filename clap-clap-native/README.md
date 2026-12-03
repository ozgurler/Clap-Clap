# Clap! Clap! native (version 1.2)

The game rewritten in Swift: SwiftUI for the menus, SpriteKit for the clapping table. No web view.

- Open `ClapClap.xcodeproj` in Xcode, pick your iPhone, press Run.
- `ClapClap/Core` holds the rules, levels, daily challenge and saving. It has no drawing code.
- `ClapClap/Game` holds the scene, the artwork, sound and haptics.
- `ClapClap/UI` holds the screens.
- `Tests/main.swift` checks the rules: `swiftc -O ClapClap/Core/*.swift Tests/main.swift -o coretest && ./coretest`
- After adding or removing files, rebuild the project file: `gem install xcodeproj && ruby make_project.rb`

Same bundle ID as 1.1 (`com.emre.clapclap`), so it updates the app already on the App Store
and carries over each player's record, coins, partner and settings.
