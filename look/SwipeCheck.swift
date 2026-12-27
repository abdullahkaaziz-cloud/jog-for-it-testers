import SwiftUI
import UIKit

// A page turner at page 10 for a real swipe: the page it turned to is written to Documents/turned.txt.
@main struct SwipeCheck: App {
    @State private var page = 10
    var body: some Scene {
        WindowGroup {
            ArabicPagePager(
                selection: $page, revision: { _ in [] },
                content: { Text(verbatim: "\($0)").frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.yellow) })
                .onAppear { Self.say("ready") }
                .onChange(of: page) { _, now in Self.say("\(now)") }
        }
    }
    static func say(_ text: String) {
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        try? text.write(to: folder.appendingPathComponent("turned.txt"), atomically: true, encoding: .utf8)
    }
}
