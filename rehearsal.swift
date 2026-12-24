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
        for n in 14...19 { await play(ayah(n)); await quiet(0.35) }
        // Tilawa v6: الجبال left out of 78:20; read on, it turns red; said again, it clears.
        check(reds.isEmpty, "nothing red so far: \(reds)")
        let b = ayah(20); await play(Array(b.prefix(24416))); let cutAt = second; await play(Array(b.dropFirst(39776)))
        check(await quiet(atMost: 8) { r.correctionWord != nil }, "a word left out: red \(String(format: "%.1f", redAt - cutAt)) s after"); check(reds == ["78:20:2"], "that word: \(reds)"); await shot("6-left-out")
        await quiet(0.8); await play(b); check(await quiet(atMost: 5) { r.correctionWord == nil && r.ledger.place >= at("78:21") }, "said again: right, saved")
        for n in 21...30 { await play(ayah(n)); await quiet(0.35) }
        check(await quiet(atMost: 25) { r.ledger.active == nil }, "to its end: \(r.status)"); check(reds.count == 1, "nothing else red: \(reds)"); note("memory \(Int(MemoryUse.megabytes())) MB")
        check(r.ledger.lastCompletion?.id == session.id && r.ledger.pendingCompletions.count == 1 && r.wordsShown(in: session.id) == 2, "one receipt, two words shown")
        await shot("7-complete")
        // Short surahs, each after the basmala: from one to the next without a word turning red.
        r.closeMoment(); reds = []; r.setMemorised(juz: [], surahs: Array(103...108), pages: nil); r.setRevisionAmount(20); r.chooseRevision(true); await r.start()
        guard let short = r.ledger.active else { return note("FAILED  the short surahs: \(r.status)") }
        seen = r.ledger.place; note("short surahs: listening \(r.listening), \(name(short.start)) to \(name(short.target - 1))"); check(short.start == at("103:1") && short.target == at("109:1"), "103 to 108")
        for (surah, ayat) in [(103, 3), (104, 9), (105, 5), (106, 4), (107, 7), (108, 3)] {
            await play(ayah(1, of: 1)); await quiet(0.35)
            for n in 1...ayat where (surah, n) != (107, 7) { await play(ayah(n, of: surah)); await quiet(n == ayat ? 0.8 : 0.35) }
            if surah == 105 { await shot("8-short") }
            guard surah == 107 else { continue }
            // Its last ayah forgotten, on into the next surah: red; said, it clears, and the next surah begins again.
            check(reds.isEmpty, "nothing red over five surahs: \(reds)"); let forgotten = second
            await quiet(0.5); await play(ayah(1, of: 1)); await quiet(0.35); await play(ayah(1, of: 108))
            check(await quiet(atMost: 10) { r.correctionWord != nil }, "107:7 forgotten: red \(String(format: "%.1f", redAt - forgotten)) s after"); check(reds.first?.hasPrefix("107:7:") == true, "in that ayah: \(reds)"); await shot("8b-forgotten")
            await quiet(0.8); await play(ayah(7, of: 107)); check(await quiet(atMost: 6) { r.correctionWord == nil }, "said: it clears"); await quiet(0.8)
        }
        check(await quiet(atMost: 25) { r.ledger.active == nil }, "to its end: \(r.status)"); check(reds.count == 1, "nothing else red: \(reds)"); check(r.ledger.lastCompletion?.id == short.id, "its receipt"); note("memory \(Int(MemoryUse.megabytes())) MB")
        // Read Freely from the beginning: an ayah skipped, then said; then silence.
        r.closeMoment(); reds = []; r.chooseRevision(false); await r.start(freely: true); seen = r.ledger.place; note("freely: listening \(r.listening) from \(name(r.ledger.place)), \(r.status)"); check(r.listening && r.ledger.place == at("1:1"), "from 1:1")
        for n in 1...7 { await play(ayah(n, of: 1)); await quiet(0.35) }
        check(await quiet(atMost: 6) { r.ledger.place >= at("2:1") }, "Al-Fatihah saved"); await play(ayah(1, of: 1)); await quiet(0.35)
        for n in 1...2 { await play(ayah(n, of: 2)); await quiet(0.35) }
        await play(ayah(4, of: 2)); check(await quiet(atMost: 8) { r.correctionWord != nil }, "2:3 skipped: red"); check(reds == ["2:3:4"], "at the first word of it he had not said (2:4 begins with the same three): \(reds)"); await shot("9-skipped")
        await quiet(0.8); for n in 3...5 { await play(ayah(n, of: 2)); await quiet(0.35) }
        check(await quiet(atMost: 6) { r.correctionWord == nil && r.ledger.place >= at("2:6") }, "said: on, to the end of 2:5"); let since = second
        check(await quiet(atMost: 40) { !r.listening }, "silence: it stops by itself after \(String(format: "%.1f", second - since)) s: \(r.status)"); check(second - since > 25 && second - since < 33, "about 30 s")
        while r.processing { try? await Task.sleep(for: .milliseconds(50)) }
        await shot("10-stopped"); note("memory \(Int(MemoryUse.megabytes())) MB")
        note(failed ? "DONE FAILED" : "DONE PASSED")
    }
}
