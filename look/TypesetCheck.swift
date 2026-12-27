import SwiftUI
import UIKit

// English on an iPhone whose first language is Japanese: does a title's line end inside "Qur’an", as it is and with the language
// named on the view around it?
final class Seen: @unchecked Sendable { var widths: [String: [CGFloat]] = [:] }

struct Lines: TextRenderer {
    let name: String
    let seen: Seen
    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        seen.widths[name] = layout.map { $0.typographicBounds.width }
        for line in layout { context.draw(line) }
    }
}

struct Title: View {
    let text: String
    let name: String
    let seen: Seen
    var body: some View {
        Text(verbatim: text).font(.largeTitle.bold()).textRenderer(Lines(name: name, seen: seen))
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }
}

@main struct TypesetCheck: App {
    let seen = Seen()
    var body: some Scene {
        WindowGroup {
            VStack(alignment: .leading, spacing: 20) {
                Title(text: "Give the Qur’an its due time", name: "plain", seen: seen)
                VStack { Title(text: "Give the Qur’an its due time", name: "named", seen: seen) }
                    .typesettingLanguage(Locale.Language(identifier: "en"))
                Title(text: "Give the Qur’", name: "broken", seen: seen)
            }
            .frame(width: 353)
            .task {
                try? await Task.sleep(for: .seconds(3))
                let cut = seen.widths["broken"]?.first ?? -1
                func said(_ name: String) -> String {
                    let w = seen.widths[name] ?? []
                    return "\(abs((w.first ?? 0) - cut) < 2 ? "BROKEN" : "whole") (\(w.map { String(Int($0)) }.joined(separator: " + ")))"
                }
                let all = "first language \(Locale.preferredLanguages.first ?? "?"), app \(Bundle.main.preferredLocalizations.first ?? "?"): as it is \(said("plain")), named \(said("named")); Give the Qur’ is \(Int(cut))"
                let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                try? all.write(to: folder.appendingPathComponent("typeset.txt"), atomically: true, encoding: .utf8)
            }
        }
    }
}
