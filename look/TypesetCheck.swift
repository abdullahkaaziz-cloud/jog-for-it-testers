import SwiftUI
import UIKit

// English on an iPhone whose first language is Japanese: does a line end inside "Qur’an", as it is and with the language named?
@main struct TypesetCheck: App {
    var body: some Scene { WindowGroup { Color.white.onAppear { Self.ask() } } }
    @MainActor static func ask() {
        func size(_ text: some View, width: CGFloat) -> CGSize {
            UIHostingController(rootView: text.font(.system(size: 17))).sizeThatFits(in: CGSize(width: width, height: 2000))
        }
        let line = size(Text(verbatim: "Ag"), width: 500).height
        let room = size(Text(verbatim: "Read the Qur’").fixedSize(), width: 2000).width + 2
        // Broken after the apostrophe it takes two lines, whole three.
        let text = Text(verbatim: "Read the Qur’an aloud now").fixedSize(horizontal: false, vertical: true)
        let plain = (size(text, width: room).height / line).rounded()
        let named = (size(text.typesettingLanguage(Locale.Language(identifier: "en")), width: room).height / line).rounded()
        let first = Locale.preferredLanguages.first ?? "?"
        let said = "first language \(first), app \(Bundle.main.preferredLocalizations.first ?? "?"): as it is \(plain == 2 ? "BROKEN" : "whole") (\(Int(plain)) lines), named \(named == 2 ? "BROKEN" : "whole") (\(Int(named)) lines)"
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        try? said.write(to: folder.appendingPathComponent("typeset.txt"), atomically: true, encoding: .utf8)
    }
}
