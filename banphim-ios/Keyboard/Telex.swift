import Foundation

enum Telex {
    static let tones: [String: Unicode.Scalar] = ["s": "\u{301}", "f": "\u{300}", "r": "\u{309}", "x": "\u{303}", "j": "\u{323}"]
    static let vowels = Set("aăâeêioôơuưy")

    static func lower(_ c: Character) -> Character { Character(c.lowercased()) }
    static func like(_ c: Character, _ o: Character) -> Character { o.isUppercase ? Character(c.uppercased()) : c }

    static func place(_ word: String, _ tone: Unicode.Scalar?) -> String {
        guard let tone = tone else { return word }
        var w = Array(word)
        let low = w.map(lower)
        var start = 0
        if low.count > 2, low[0] == "q", low[1] == "u" { start = 2 }
        if low.count > 2, low[0] == "g", low[1] == "i", vowels.contains(low[2]) { start = 2 }
        while start < low.count && !vowels.contains(low[start]) { start += 1 }
        var end = start
        while end < low.count && vowels.contains(low[end]) { end += 1 }
        if start == end { return word }
        let length = end - start
        var p = start + (length == 3 || (length == 2 && end < low.count) ? 1 : 0)
        for i in start..<end where "ăâêôơư".contains(low[i]) { p = i }
        let marked = (String(w[p]) + String(tone)).precomposedStringWithCanonicalMapping
        w[p] = Character(marked)
        return String(w)
    }

    /// Trả về từ mới, hoặc nil nếu phím này chỉ là chữ thường.
    static func apply(_ word: String, _ key: String) -> String? {
        let k = key.lowercased()
        var tone: Unicode.Scalar?
        var scalars = String.UnicodeScalarView()
        for s in word.decomposedStringWithCanonicalMapping.unicodeScalars {
            if tones.values.contains(s) { tone = s } else { scalars.append(s) }
        }
        let base = String(scalars).precomposedStringWithCanonicalMapping
        var b = Array(base)
        let low = b.map(lower)
        guard let first = low.first else { return nil }

        if k == "d" {
            if first == "d" { b[0] = like("đ", b[0]); return place(String(b), tone) }
            if first == "đ" { b[0] = like("d", b[0]); return place(String(b), tone) + key }
            return nil
        }
        if !low.contains(where: { vowels.contains($0) }) { return nil }
        if let t = tones[k] { return t == tone ? base + key : place(base, t) }
        if k == "z" { return tone != nil ? base : nil }

        func eligible(_ c: Character) -> Int? {
            guard let i = low.lastIndex(of: c) else { return nil }
            let tail = low[(i + 1)...]
            let ok = tail.allSatisfy { !vowels.contains($0) } || (tail.count == 1 && "iuyo".contains(tail.first!))
            return ok ? i : nil
        }
        let hats: [String: Character] = ["a": "â", "e": "ê", "o": "ô"]
        if let hat = hats[k] {
            if let i = eligible(hat) { b[i] = like(Character(k), b[i]); return place(String(b), tone) + key }
            if let i = eligible(Character(k)) { b[i] = like(hat, b[i]); return place(String(b), tone) }
            return nil
        }
        if k == "w" {
            let n = low.count
            for i in 0..<max(n - 1, 0) where low[i] == "ư" && low[i + 1] == "o" {
                b[i + 1] = like("ơ", b[i + 1]); return place(String(b), tone)
            }
            let plain: [Character: Character] = ["ă": "a", "ơ": "o", "ư": "u"]
            if low.contains(where: { plain[$0] != nil }) {
                for i in 0..<n { if let p = plain[low[i]] { b[i] = like(p, b[i]) } }
                return place(String(b), tone) + key
            }
            for i in 0..<max(n - 1, 0) where low[i] == "u" && !(i > 0 && low[i - 1] == "q") {
                if low[i + 1] == "o" {
                    b[i] = like("ư", b[i]); b[i + 1] = like("ơ", b[i + 1]); return place(String(b), tone)
                }
                if low[i + 1] == "a" || low[i + 1] == "u" { b[i] = like("ư", b[i]); return place(String(b), tone) }
            }
            let marks: [Character: Character] = ["a": "ă", "o": "ơ", "u": "ư"]
            if let i = low.lastIndex(where: { marks[$0] != nil }) {
                b[i] = like(marks[low[i]]!, b[i]); return place(String(b), tone)
            }
        }
        return nil
    }
}
