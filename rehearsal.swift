import AVFoundation
import Foundation

// A check's stand-in for the microphone: it plays files, and a run through the reading page writes down what it shows.
struct LabError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}
final class LiveAudio: @unchecked Sendable {
    nonisolated(unsafe) static weak var current: LiveAudio?
    private let lock = NSLock()
    private var output: (@Sendable ([Float]) -> Void)?
    @MainActor func start(output: @escaping @Sendable ([Float]) -> Void, failure: @escaping @Sendable (String) -> Void) throws {
        lock.withLock { self.output = output }
        Self.current = self
    }
    @MainActor func stop(released: (@Sendable (Double) -> Void)? = nil) {
        lock.withLock { output = nil }
        released?(0)
    }
    func push(_ samples: [Float]) { lock.withLock { output }?(samples) }
}

@MainActor enum Rehearsal {
    static let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("rehearsal")
    static var lines: [String] = []
    static var failed = false
    static var second = 0.0, paused = 0.0, began = 0.0
    static func note(_ s: String) {
        lines.append(String(format: "%6.1f  ", second) + s)
        try? lines.joined(separator: "\n").write(to: folder.appendingPathComponent("log.txt"), atomically: true, encoding: .utf8)
    }
    static func check(_ ok: Bool, _ what: String) { note((ok ? "ok      " : "FAILED  ") + what); if !ok { failed = true } }
    static func ayah(_ n: Int) -> [Float] {
        let data = (try? Data(contentsOf: folder.appendingPathComponent(String(format: "%03d.raw", n)))) ?? Data()
        return data.withUnsafeBytes { $0.bindMemory(to: Int16.self).map { Float($0) / 32768 } }
    }
    static func run(_ r: ReaderCoordinator) async {
        guard let c = r.catalog, let session = r.ledger.active else { return note("FAILED  nothing under way: \(r.status)") }
        func at(_ v: String) -> Int { c.data.words.firstIndex { $0.verse == v } ?? 0 }
        func name(_ w: Int) -> String { let x = c.data.words[max(0, w)]; return "\(x.verse):\(x.position)" }
        var seen = r.ledger.place, red = false
        began = ProcessInfo.processInfo.systemUptime
        func chunk(_ s: [Float]) async {
            LiveAudio.current?.push(s); second += Double(s.count) / 16000
            let wait = began + paused + second - ProcessInfo.processInfo.systemUptime
            try? await Task.sleep(for: .milliseconds(max(1, Int(wait * 1000))))
            if r.ledger.active != nil, r.ledger.place != seen { seen = r.ledger.place; note("shows to \(name(seen - 1))") }
            if (r.correctionWord != nil) != red { red.toggle(); note(red ? "RED \(r.correctionWord.map { "\($0.verse):\($0.position)" } ?? "")" : "red gone") }
        }
        func play(_ samples: [Float]) async {
            for i in stride(from: 0, to: samples.count, by: 1600) {
                var part = Array(samples[i..<min(i + 1600, samples.count)])
                part += [Float](repeating: 0, count: 1600 - part.count)
                await chunk(part)
            }
        }
        func quiet(_ seconds: Double) async { for _ in 0..<Int(seconds * 10) { await chunk([Float](repeating: 0, count: 1600)) } }
        func quiet(atMost seconds: Double, until done: () -> Bool) async -> Bool {
            for _ in 0..<Int(seconds * 10) { if done() { return true }; await chunk([Float](repeating: 0, count: 1600)) }
            return done()
        }
        func shot(_ name: String) async { note("SHOT \(name)"); try? await Task.sleep(for: .seconds(7)); paused += 7 }
        note("listening \(r.listening), \(name(session.start)) to \(name(session.target - 1)), \(r.status)")
        check(!ayah(1).isEmpty && r.listening, "ready")
        for n in 1...13 { await play(ayah(n)); await quiet(0.35) }
        let a = ayah(14); await play(Array(a.prefix(a.count * 55 / 100)))
        check(await quiet(atMost: 20) { r.ledger.place > at("78:14") + 1 }, "part-way through 14")
        r.showNextWord(); r.showNextWord(); check(r.lastShowing?.ayah == 14, "two words shown"); await shot("1-stuck")
        r.hideAyah(); check(r.ledger.place == at("78:14") && r.lastShowing?.ayah == 13, "hidden: 14"); await quiet(3)
        check(r.listening && r.ledger.place == at("78:14"), "still hidden, still listening: \(r.status)"); await shot("2-hidden")
        for n in 14...17 { await play(ayah(n)); await quiet(0.35) }
        check(await quiet(atMost: 20) { r.ledger.place >= at("78:18") }, "recited again, to the end of 17"); await shot("3-again")
        r.hideAyah(); r.hideAyah(); r.hideAyah(); check(r.ledger.place == at("78:15"), "hidden: 17, 16, 15"); await quiet(3)
        check(r.listening && r.ledger.place == at("78:15"), "still hidden, still listening: \(r.status)")
        r.stop(); while r.processing { try? await Task.sleep(for: .milliseconds(50)) }
        check(r.partWay && r.ledger.place == at("78:15") && r.lastShowing?.ayah == 14, "paused: \(r.status)"); await shot("4-paused")
        r.hideAyah(); check(r.ledger.place == at("78:14") && !r.listening, "hidden while paused: 14"); await shot("5-paused-hidden")
        await r.start(); check(r.listening, "Continue: \(r.status)")
        for n in 14...30 { await play(ayah(n)); await quiet(0.35) }
        check(await quiet(atMost: 25) { r.ledger.active == nil }, "to its end: \(r.status)")
        check(r.ledger.lastCompletion?.id == session.id && r.ledger.pendingCompletions.count == 1 && r.wordsShown(in: session.id) == 2, "one receipt, two words shown")
        await shot("6-complete")
        note(failed ? "DONE FAILED" : "DONE PASSED")
    }
}
