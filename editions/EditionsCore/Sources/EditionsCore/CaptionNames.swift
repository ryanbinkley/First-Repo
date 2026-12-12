import Foundation

/// The people a caption names (the owner, Dec. 7, 2026: "Anyone who's named in the caption needs to be shown";
/// feedback #57, #66, #67, #70). AP style puts a person's title before their name ("Gov.-elect Jane Doe",
/// "Commissioner of Fish and Game Pat Example") and says where they stand after it ("Jane Doe, right," or
/// "Pat Example is at right"); a caption that lists people "from left" names them in that order.
extension PhotoAnalysis {
    /// A person a caption names, and where it says they stand, if it does ("left", "far right", "center").
    public struct Named: Hashable, Sendable {
        public var name: String
        public var place: String?

        public init(_ name: String, place: String? = nil) {
            self.name = name
            self.place = place
        }
    }

    /// The people the caption names, in its order, each once: two or more capitalized words together, after
    /// any title, that aren't a place, an organization, a group of people or a date. A name after "photo by"
    /// or "provided by" is the photographer's, not someone in the photo.
    public static func captionNames(_ caption: String) -> [Named] {
        let ns = caption as NSString
        var out: [Named] = []
        for run in runs(words(caption)) {
            guard let words = name(run), !words.contains(where: \.quoted), let first = words.first,
                  let last = words.last else { continue }
            let before: Int = max(0, first.start - 30)
            let lead: String = ns.substring(with: NSRange(location: before, length: first.start - before))
            if creditWords.firstMatch(lead) != nil { continue }
            let full: String = words.map(\.text).joined(separator: " ")
            if out.contains(where: { $0.name.lowercased() == full.lowercased() }) { continue }
            let after: String = ns.substring(with: NSRange(location: last.end, length: min(40, ns.length - last.end)))
            var place: String?
            for p in placeAfter {
                if let m = p.firstMatch(after), m.numberOfRanges > 1 {
                    place = (after as NSString).substring(with: m.range(at: 1)).lowercased()
                    break
                }
            }
            out.append(Named(full, place: place))
        }
        return out
    }

    /// The side a caption reads its people out from ("From left, Jane Doe, …"): "left" or "right"; nil if it
    /// doesn't say.
    public static func captionOrder(_ caption: String) -> String? {
        guard let m = orderWords.firstMatch(caption) else { return nil }
        let words: String = (caption as NSString).substring(with: m.range).lowercased()
        // "From left", or "left to right": the first word that says a side.
        if words.hasPrefix("from") { return words.hasSuffix("left") ? "left" : "right" }
        return words.hasPrefix("left") ? "left" : "right"
    }

    // MARK: - Reading the words

    /// A word of the caption, its punctuation off: where it is (UTF-16 offsets) and whether a name can't go on
    /// past it (a comma, the end of a sentence, a possessive).
    struct Word {
        var text: String
        var start: Int
        var end: Int
        var breaks: Bool
        /// Inside a quotation of more than one word: a title ("The Long Made-Up Night"), not a name (feedback #85).
        var quoted: Bool = false
    }

    static func words(_ caption: String) -> [Word] {
        let ns = caption as NSString
        var out: [Word] = []
        var inQuote = false
        for m in wordPattern.matches(caption) {
            var a: Int = m.range.location, b: Int = m.range.location + m.range.length
            var breaks = false
            var opens = false, closes = false
            while a < b, leading.contains(ns.character(at: a)) {
                if doubleQuotes.contains(ns.character(at: a)) { opens = true }
                a += 1
            }
            while b > a {
                let c: unichar = ns.character(at: b - 1)
                if doubleQuotes.contains(c) { closes = true }
                if breaking.contains(c) {
                    breaks = true
                } else if apostrophes.contains(c), b - 2 >= a, esses.contains(ns.character(at: b - 2)) {
                    // A plural's possessive: "the Seawolves’ Pat Example".
                    breaks = true
                    b -= 1
                    break
                } else if !quotes.contains(c) {
                    break
                }
                b -= 1
            }
            var text: String = ns.substring(with: NSRange(location: a, length: b - a))
            if text.hasSuffix(".") {
                // "Sen." and "U.S." go on; "Pate." ends a sentence.
                let stem = String(text.dropLast())
                let lower: String = stem.lowercased()
                let short: Bool = abbreviations.contains(lower) || (stem.count == 1 && stem.first?.isLetter == true)
                    || stem.contains(".") || lower.hasSuffix("-elect")
                if !short {
                    breaks = true
                    b -= 1
                    text = stem
                }
            }
            if text.hasSuffix("'s") || text.hasSuffix("’s") {
                breaks = true
                b -= 2
                text = String(text.dropLast(2))
            }
            let quoted: Bool = inQuote || (opens && !closes)
            if opens && !closes { inQuote = true }
            if closes { inQuote = false }
            out.append(Word(text: text, start: a, end: b, breaks: breaks, quoted: quoted))
        }
        return out
    }

    /// Capitalized words together, each run ending where a name can't go on.
    static func runs(_ words: [Word]) -> [[Word]] {
        var out: [[Word]] = []
        var current: [Word] = []
        for w in words {
            if w.text.first?.isUppercase == true {
                current.append(w)
                if w.breaks {
                    out.append(current)
                    current = []
                }
            } else if !current.isEmpty {
                out.append(current)
                current = []
            }
        }
        if !current.isEmpty { out.append(current) }
        return out
    }

    /// The name in a run of capitalized words, if it's one: the words after its last title, less leading words
    /// like "The" or "From", and after an organization's last word ("Community Services Pat Example").
    static func name(_ run: [Word]) -> [Word]? {
        var words: [Word] = run
        if let t = words.lastIndex(where: { titles.contains(plain($0.text)) || $0.text.lowercased().hasSuffix("-elect") }) {
            words = Array(words[(t + 1)...])
        }
        while let w = words.first, leadWords.contains(plain(w.text)) { words.removeFirst() }
        guard words.count >= 2, let first = words.first else { return nil }
        let lower: [String] = words.map { plain($0.text) }
        if lower.contains(where: { dateWords.contains($0) }) { return nil }
        if placeWords.contains(plain(first.text)) { return nil }
        if words.contains(where: { acronym($0.text) }) { return nil }
        if let k = lower.lastIndex(where: { groupWords.contains($0) }) {
            if k == lower.count - 1 { return nil }
            words = Array(words[(k + 1)...])
        }
        return words.count >= 2 ? words : nil
    }

    static func plain(_ word: String) -> String {
        var w: Substring = Substring(word)
        while w.hasSuffix(".") { w = w.dropLast() }
        return w.lowercased()
    }

    static func acronym(_ word: String) -> Bool {
        word.unicodeScalars.count >= 2 && word.unicodeScalars.allSatisfy { $0.value >= 65 && $0.value <= 90 }
    }

    private static let wordPattern = Pattern(#"\S+"#)
    private static let leading: Set<unichar> = Set("(\"“‘'[".utf16)
    private static let breaking: Set<unichar> = Set(",;:!?)]".utf16)
    private static let quotes: Set<unichar> = Set("\"”’'“‘".utf16)
    private static let doubleQuotes: Set<unichar> = Set("\"“”".utf16)
    private static let apostrophes: Set<unichar> = Set("'’".utf16)
    private static let esses: Set<unichar> = Set("sS".utf16)

    private static let creditWords = Pattern(
        #"\b(?:provided|courtesy|photo|photos|photographed|submitted|taken|shot)\s+(?:by|of)\s+$"#, [.caseInsensitive])
    private static let orderWords = Pattern(#"\b(from left|from the left|left to right|from right|from the right|right to left)\b"#,
                                            [.caseInsensitive])
    /// Where the caption says a person stands, right after their name: "Jane Doe, right,", "Jane Doe (left)",
    /// "Jane Doe is at right", "Jane Doe, at left,".
    private static let placeAfter: [Pattern] = [
        Pattern(#"^\s*(?:,|\()\s*(far left|far right|left|right|center|centre)\b\s*(?:,|\)|\.|;|$)"#, [.caseInsensitive]),
        Pattern(#"^\s+(?:is|stands|sits|was|are)\s+(?:at|on the|to the)\s+(far left|far right|left|right|center|centre)\b"#,
                [.caseInsensitive]),
        Pattern(#"^\s*,\s*(?:at|on the)\s+(far left|far right|left|right)\b"#, [.caseInsensitive]),
    ]

    private static func set(_ words: String) -> Set<String> {
        Set(words.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init))
    }

    /// Titles before a name ("Gov.", "Commissioner", "Justice"…); the name is what comes after the last one.
    static let titles: Set<String> = set("""
        gov governor lt sen senator sens rep reps representative rev reverend dr doctor mr mrs ms mx prof professor \
        judge justice chief commissioner mayor president secretary director superintendent chair chairman chairwoman \
        chairperson speaker coach capt captain sgt sergeant officer detective det col colonel gen general maj major cpl \
        corporal pvt adm admiral cmdr commander lieutenant trooper pastor father bishop rabbi imam attorney sheriff \
        deputy ambassador delegate del chancellor principal manager leader councilmember councilwoman councilman \
        assemblymember assemblywoman assemblyman ceo founder elder
        """)
    /// Abbreviations that don't end a sentence.
    static let abbreviations: Set<String> = titles.union(set("u.s jr sr st mt ft no vs inc co corp jan feb mar apr aug sep sept oct nov dec d.c"))
    /// The last word of an organization, a place, an event or a group of people: a run that ends with one isn't a
    /// person, and a person's name comes after one ("Community Services Pat Example").
    static let groupWords: Set<String> = set("""
        symposium center centre court museum arena fellowship cohort policy airport school academy university college \
        department dept council assembly association foundation corporation corp company co inc llc party committee \
        commission board services service agency office club church cathedral hospital clinic library park river lake \
        creek street st road rd avenue ave highway hwy building hall island islands bay mountain mountains valley \
        borough city county state states nation nations village institute society network project program team \
        conference convention festival games game race market station base range refuge preserve monument house \
        senate legislature capitol administration authority coalition alliance union federation tribe tribes fund bank \
        group times news press daily commentary encounter day week peninsula inlet sound glacier field stadium gym pool \
        theater theatre gallery lodge hotel inn restaurant cafe store mall plaza square trail way drive boulevard blvd \
        lane harbor port beach point district region area zone campus airlines railroad railway guard army navy force \
        corps police troopers patrol symphony orchestra choir band cup championship tournament classic series league \
        summit forum meeting hearing ceremony parade rally act bill law plan report award awards prize medal \
        corrections affairs health education safety transportation resources development fisheries wildlife natives \
        native alaskans americans democrats republicans veterans slope
        """)
    /// First words of a place's name ("Fort", "Mount", "North").
    static let placeWords: Set<String> = set("""
        fort mount mt lake port camp cape point saint st north south east west northern southern eastern western upper \
        lower greater
        """)
    /// Words that start a sentence before a name ("From", "The", "Former"), dropped from the front of a run.
    static let leadWords: Set<String> = set("""
        the a an this that these those his her their its our my from at in on during after before with as for by of to \
        inside outside behind near when while then now here there former late new incoming outgoing acting interim \
        retired both and or but if it he she they we i you members member students residents volunteers visitors fans \
        supporters officials people children family friends staff crews workers
        """)
    static let dateWords: Set<String> = set("""
        monday tuesday wednesday thursday friday saturday sunday january february march april may june july august \
        september october november december jan feb mar apr jun jul aug sep sept oct nov dec
        """)
}
