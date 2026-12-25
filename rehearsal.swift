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
    static func ayah(_ n: Int, of surah: Int = 78) -> [Float] {
        let data = (try? Data(contentsOf: folder.appendingPathComponent(String(format: "%03d%03d.raw", surah, n)))) ?? Data()
        return data.withUnsafeBytes { $0.bindMemory(to: Int16.self).map { Float($0) / 32768 } }
    }
    static func run(_ r: ReaderCoordinator) async {
        guard let c = r.catalog, let session = r.ledger.active else { return note("FAILED  nothing under way: \(r.status)") }
        func at(_ v: String) -> Int { c.data.words.firstIndex { $0.verse == v } ?? 0 }
        func name(_ w: Int) -> String { let x = c.data.words[max(0, w)]; return "\(x.verse):\(x.position)" }
        var seen = r.ledger.place, red = false, reds: [String] = [], redAt = 0.0
        began = ProcessInfo.processInfo.systemUptime
        func chunk(_ s: [Float]) async {
            LiveAudio.current?.push(s); second += Double(s.count) / 16000
            let wait = began + paused + second - ProcessInfo.processInfo.systemUptime
            try? await Task.sleep(for: .milliseconds(max(1, Int(wait * 1000))))
            if r.ledger.active != nil, r.ledger.place != seen { seen = r.ledger.place; note("shows to \(name(seen - 1))") }
            if (r.correctionWord != nil) != red {
                red.toggle(); let w = r.correctionWord.map { "\($0.verse):\($0.position)" } ?? ""
                if red { reds.append(w); redAt = second }
                note(red ? "RED \(w)" : "red gone")
            }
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
        /// The words of `range`: k shows, # hidden, R red.
        func row(_ range: Range<Int>) -> String { String(range.map { w in let p = c.data.words[w].page; return r.wordIsRed(w, page: p) ? "R" : r.wordIsHidden(w, page: p) ? "#" : "k" }) }
        func words(_ n: Int) -> Range<Int> { at("78:\(n)")..<at("78:\(n + 1)") }
        for n in 1...13 { await play(ayah(n)); await quiet(0.35) }
        // Hide ayah, part-way through 14: its words hide up to the last one read, and he carries on from there.
        let a = ayah(14); var i = 0; while i < a.count && r.ledger.place <= at("78:14") + 1 { let e = min(i + 1600, a.count); await play(Array(a[i..<e])); i = e }; check(i < a.count, "part-way through 14, \(100 * i / a.count)%, reciting on")
        let place = r.ledger.place, said = place - at("78:14"); await shot("1-before"); r.hideAyah()
        check(r.ledger.place == place && row(words(14)) == String(repeating: "#", count: words(14).count) && r.lastShowing?.ayah == 13, "hidden, his place stays: \(row(words(14)))"); await shot("2-hidden")
        await play(Array(a[i...])); await quiet(0.35); await play(ayah(15)); check(await quiet(atMost: 8) { r.ledger.place >= at("78:16") }, "he carries on, to the end of 15")
        check(reds.isEmpty && row(words(14)).hasPrefix(String(repeating: "#", count: said)) && row(words(14)).hasSuffix("k") && !row(words(15)).contains("#"), "what he hid stays hidden, what he says after shows: 14 \(row(words(14))), 15 \(row(words(15)))"); await shot("3-carries-on")
        // Two ayat hidden, and said again: they show as he says them.
        for n in 16...17 { await play(ayah(n)); await quiet(0.35) }; check(await quiet(atMost: 8) { r.ledger.place >= at("78:18") }, "to the end of 17")
        r.hideAyah(); r.hideAyah(); check(row(words(16)) + row(words(17)) == String(repeating: "#", count: words(16).count + words(17).count) && r.lastShowing?.ayah == 15 && r.ledger.place == at("78:18"), "17 and 16 hidden"); await quiet(1.5)
        for n in 16...17 { await play(ayah(n)); await quiet(0.35) }; let end17 = second
        check(await quiet(atMost: 8) { !(row(words(16)) + row(words(17))).contains("#") }, "said again: they show, \(String(format: "%.1f", second - end17)) s after"); check(r.ledger.place == at("78:18") && reds.isEmpty, "his place stays, nothing red: \(reds)"); await shot("4-said-again")
        await play(ayah(18)); await quiet(0.35); await play(ayah(19)); check(await quiet(atMost: 8) { r.ledger.place >= at("78:20") }, "and on, to the end of 19")
        // The switch to Reading part-way, and back.
        func pause() async -> Double { let t = ProcessInfo.processInfo.systemUptime; r.stop(); while r.processing { try? await Task.sleep(for: .milliseconds(20)) }; return ProcessInfo.processInfo.systemUptime - t }
        note(String(format: "Pause took %.2f s", await pause())); let revised = r.ledger.place, share = r.sessionFraction; check(r.partWay && r.canRead, "paused: \(r.status)")
        r.hideAyah(); check(r.ledger.place == revised && r.lastShowing?.ayah == 18, "hidden while paused: 19, his place stays"); await shot("5-paused")
        r.chooseRevision(false); r.configure(goal: "1", mode: .gentle); check(!r.revising && r.ledger.place == at("1:1"), "Reading: from 1:1"); await r.start(freely: true); seen = r.ledger.place; check(r.listening && r.reach == .freely, "Read Freely, 1 page set: \(r.status)")
        for n in 1...3 { await play(ayah(n, of: 1)); await quiet(0.35) }; check(await quiet(atMost: 6) { r.ledger.place >= at("1:4") }, "to 1:3"); await shot("6-freely")
        _ = await pause(); let read = r.ledger.place, part = r.sessionFraction; r.chooseRevision(true); check(r.revising && r.ledger.place == revised && r.sessionFraction == share && r.partWay, "Hifdh again: where it was, \(name(r.ledger.place))"); await shot("7-hifdh-again")
        r.chooseRevision(false); check(!r.revising && r.ledger.place == read && r.sessionFraction == part && r.partWay, "Reading again: where it was, \(name(r.ledger.place))"); await shot("8-reading-again")
        // On to 2:5, which opens as 31:5 does: begun, left, begun again, twice over; then Pause and Continue.
        await r.start(freely: true); seen = r.ledger.place; for n in 4...7 { await play(ayah(n, of: 1)); await quiet(0.35) }; check(await quiet(atMost: 6) { r.ledger.place >= at("2:1") }, "Al-Fatihah saved")
        await play(ayah(1, of: 1)); await quiet(0.35); for n in 1...4 { await play(ayah(n, of: 2)); await quiet(0.35) }; check(await quiet(atMost: 6) { r.ledger.place >= at("2:5") }, "to 2:4")
        let five = ayah(5, of: 2); for k in 1...2 { await play(Array(five.prefix(five.count * 45 / 100))); await quiet(1.5); note("begun and left \(k)") }; await play(five); let end5 = second
        check(await quiet(atMost: 8) { r.ledger.place >= at("2:6") }, String(format: "2:5, begun again: saved %.1f s after its end", second - end5)); check(reds.isEmpty, "nothing red: \(reds)")
        let took = await pause(); check(took < 3 && r.canRead, String(format: "Pause took %.2f s, and Continue can be tapped", took)); await r.start(); check(r.listening, "Continue: \(r.status)"); await play(ayah(1, of: 2)); _ = await pause(); note("memory \(Int(MemoryUse.megabytes())) MB")
        // The revision to its end, with ayat still hidden: one receipt.
        r.chooseRevision(true); check(r.ledger.place == revised, "Hifdh: \(name(r.ledger.place))"); await r.start(); seen = r.ledger.place; check(r.listening, "Continue: \(r.status)"); let from = r.ledger.place; check(from == at("78:20"), "from 78:20")
        await play(ayah(19)); await quiet(0.35); let end19 = second; check(await quiet(atMost: 8) { !row(words(19)).contains("#") }, String(format: "19, hidden while paused, said again: it shows %.1f s after", second - end19)); check(r.ledger.place == at("78:20"), "his place stays")
        for n in 20...30 { await play(ayah(n)); await quiet(0.35) }; check(await quiet(atMost: 25) { r.ledger.active == nil }, "to its end: \(r.status)"); check(reds.isEmpty, "nothing red: \(reds)")
        check(r.ledger.lastCompletion?.revision == true && r.ledger.lastCompletion?.start == session.start && r.ledger.pendingCompletions.filter { $0.revision == true }.count == 1 && r.covered.isEmpty, "one receipt for the revision, from its start: \(r.ledger.pendingCompletions.map { ($0.revision == true, name($0.start), name($0.end - 1)) })"); await shot("9-complete"); note("memory \(Int(MemoryUse.megabytes())) MB")
        r.closeMoment(); r.chooseRevision(false); check(r.ledger.place >= at("2:6"), "and the reading is where it was: \(name(r.ledger.place)), part-way \(r.partWay)")
        note(failed ? "DONE FAILED" : "DONE PASSED")
    }
}
