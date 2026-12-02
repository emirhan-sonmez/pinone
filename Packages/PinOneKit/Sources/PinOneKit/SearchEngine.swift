import Foundation

public enum SearchMatchKind: Int, Sendable, Comparable, Hashable {
    case exact = 0
    case exactMarking = 1
    case prefix = 2
    case suffixStripped = 3
    case typo = 4
    case substring = 5

    public var isClearLead: Bool {
        switch self {
        case .exact, .exactMarking, .suffixStripped:
            return true
        case .prefix, .typo, .substring:
            return false
        }
    }

    public static func < (lhs: SearchMatchKind, rhs: SearchMatchKind) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public struct SearchResult: Sendable, Hashable, Identifiable {
    public let entry: IndexEntry
    public let matchKind: SearchMatchKind
    public let matchedText: String
    public let editDistance: Int

    public var id: String { entry.id }

    public init(entry: IndexEntry, matchKind: SearchMatchKind, matchedText: String, editDistance: Int = 0) {
        self.entry = entry
        self.matchKind = matchKind
        self.matchedText = matchedText
        self.editDistance = editDistance
    }
}

public enum SearchNormalizer {
    public static func normalize(_ text: String) -> String {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(text.utf8.count)
        for byte in text.utf8 {
            if byte == 32 || byte == 9 || byte == 10 || byte == 13 || byte == 45 || byte == 95 || byte == 47 || byte == 46 {
                continue
            }
            if byte >= 97 && byte <= 122 {
                bytes.append(byte - 32)
            } else {
                bytes.append(byte)
            }
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    static func asciiBytes(_ normalized: String) -> [UInt8] {
        Array(normalized.utf8)
    }

    static func characterMask(_ bytes: [UInt8]) -> UInt64 {
        var mask: UInt64 = 0
        for byte in bytes {
            if byte >= 65 && byte <= 90 {
                mask |= UInt64(1) << UInt64(byte - 65)
            } else if byte >= 48 && byte <= 57 {
                mask |= UInt64(1) << UInt64(26 + (byte - 48))
            } else {
                mask |= UInt64(1) << 36
            }
        }
        return mask
    }

    static func bigramKey(_ first: UInt8, _ second: UInt8) -> UInt16 {
        (UInt16(first) << 8) | UInt16(second)
    }

    static func strippedSuffixCandidates(rawQuery: String, normalized: String) -> [String] {
        let dashedSuffixes = [
            "-REEL", "-NOPB", "-PBF", "-TR", "-G1", "-G4", "-E4", "-E3",
            "-PU", "-AU", "-MU", "-ND", "-LF", "-13", "-7", "-T", "-R", "-N", "-P"
        ]
        let compactSuffixes = [
            "KTTR", "DNTR", "DBVR", "DGKR", "DCKR", "PWPR", "DDAR", "DRGR", "DRLR", "DGNR",
            "NOPB", "REEL", "TRG1", "DBV", "DGK", "DCK", "PWP", "PWR", "NSR", "PSR", "DGN",
            "DDA", "DRG", "DRE", "DRL", "PBF", "T1G", "T3G", "R2G", "LFT", "EMP",
            "DR", "DT", "WT", "TR", "PU", "AU", "MU", "SN", "SO", "MX", "PW", "DG", "DB",
            "NS", "PS", "G1", "G4", "E4", "E3", "LF", "RL", "RP", "KT", "DN", "13", "TP", "TB", "TC", "TE",
            "N", "P", "D", "R", "T", "7", "G", "L", "S", "M", "C", "I", "E"
        ]

        var visited: Set<String> = [normalized]
        var queue: [(String, Int)] = []
        var results: [String] = []

        var rawUpper = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        var didStripDash = true
        while didStripDash {
            didStripDash = false
            for suffix in dashedSuffixes {
                if rawUpper.hasSuffix(suffix) && rawUpper.count - suffix.count >= 3 {
                    rawUpper.removeLast(suffix.count)
                    let norm = normalize(rawUpper)
                    if norm.count >= 3 && visited.insert(norm).inserted {
                        results.append(norm)
                        queue.append((norm, 1))
                    }
                    didStripDash = true
                    break
                }
            }
        }

        queue.insert((normalized, 0), at: 0)
        var head = 0
        while head < queue.count && results.count < 28 {
            let (current, depth) = queue[head]
            head += 1
            if depth >= 3 {
                continue
            }
            for suffix in compactSuffixes {
                let remaining = current.count - suffix.count
                if remaining >= 3 && current.hasSuffix(suffix) {
                    let candidate = String(current.dropLast(suffix.count))
                    if visited.insert(candidate).inserted {
                        results.append(candidate)
                        queue.append((candidate, depth + 1))
                        if results.count >= 28 {
                            break
                        }
                    }
                }
            }
        }

        return results
    }
}

public struct SearchEngine: Sendable {
    private struct IndexedTerm: Sendable {
        let normalized: String
        let raw: String
        let bytes: [UInt8]
        let mask: UInt64
        let entryIndex: Int
        let isMarking: Bool
    }

    private struct CandidateHit {
        var kind: SearchMatchKind
        var editDistance: Int
        var matchedText: String
    }

    private let entries: [IndexEntry]
    private let sortedTerms: [IndexedTerm]
    private let exactNameAlias: [String: [(Int, String)]]
    private let exactMarkings: [String: [(Int, String)]]
    private let termsByLength: [[Int]]
    private let maxIndexedLength: Int
    private let bigramIndex: [UInt16: [Int]]

    public init(entries: [IndexEntry]) {
        self.entries = entries

        var rawTerms: [IndexedTerm] = []
        rawTerms.reserveCapacity(entries.count * 3)

        var exactNameMap: [String: [(Int, String)]] = [:]
        exactNameMap.reserveCapacity(entries.count * 2)

        var exactMarkMap: [String: [(Int, String)]] = [:]
        exactMarkMap.reserveCapacity(entries.count)

        for (index, entry) in entries.enumerated() {
            var seenForEntry: Set<String> = []

            func addTerm(_ raw: String, isMarking: Bool) {
                let norm = SearchNormalizer.normalize(raw)
                guard !norm.isEmpty else { return }
                if isMarking {
                    exactMarkMap[norm, default: []].append((index, raw))
                } else {
                    exactNameMap[norm, default: []].append((index, raw))
                }
                let dedupeKey = isMarking ? "M:\(norm)" : "N:\(norm)"
                if seenForEntry.insert(dedupeKey).inserted {
                    let bytes = SearchNormalizer.asciiBytes(norm)
                    let mask = SearchNormalizer.characterMask(bytes)
                    rawTerms.append(
                        IndexedTerm(
                            normalized: norm,
                            raw: raw,
                            bytes: bytes,
                            mask: mask,
                            entryIndex: index,
                            isMarking: isMarking
                        )
                    )
                }
            }

            addTerm(entry.name, isMarking: false)
            if entry.name.contains("/") {
                let parts = entry.name.split(separator: "/")
                if let first = parts.first, first.count >= 3 {
                    addTerm(String(first), isMarking: false)
                }
            }
            for alias in entry.aliases {
                addTerm(alias, isMarking: false)
            }
            for marking in entry.markings {
                addTerm(marking, isMarking: true)
            }
        }

        let sorted = rawTerms.sorted { lhs, rhs in
            if lhs.normalized != rhs.normalized {
                return lhs.normalized < rhs.normalized
            }
            return lhs.entryIndex < rhs.entryIndex
        }

        var maxLen = 0
        for term in sorted {
            if term.bytes.count > maxLen {
                maxLen = term.bytes.count
            }
        }

        var byLength = Array(repeating: [Int](), count: maxLen + 1)
        var bigrams: [UInt16: [Int]] = [:]
        bigrams.reserveCapacity(1024)

        for (termIndex, term) in sorted.enumerated() {
            let len = term.bytes.count
            byLength[len].append(termIndex)
            if len >= 2 {
                var lastAdded: UInt16 = 0
                var hasLast = false
                for offset in 0..<(len - 1) {
                    let key = SearchNormalizer.bigramKey(term.bytes[offset], term.bytes[offset + 1])
                    if hasLast && key == lastAdded {
                        continue
                    }
                    lastAdded = key
                    hasLast = true
                    if bigrams[key]?.last != termIndex {
                        bigrams[key, default: []].append(termIndex)
                    }
                }
            }
        }

        self.sortedTerms = sorted
        self.exactNameAlias = exactNameMap
        self.exactMarkings = exactMarkMap
        self.termsByLength = byLength
        self.maxIndexedLength = maxLen
        self.bigramIndex = bigrams
    }

    public func search(_ query: String, limit: Int = 50) -> [SearchResult] {
        let normalized = SearchNormalizer.normalize(query)
        guard !normalized.isEmpty, limit > 0 else { return [] }

        let queryBytes = SearchNormalizer.asciiBytes(normalized)
        let queryLength = queryBytes.count
        let queryMask = SearchNormalizer.characterMask(queryBytes)

        var bestHits: [Int: CandidateHit] = [:]
        bestHits.reserveCapacity(64)

        func record(entryIndex: Int, kind: SearchMatchKind, editDistance: Int, matchedText: String) {
            if let existing = bestHits[entryIndex] {
                if kind < existing.kind || (kind == existing.kind && editDistance < existing.editDistance) {
                    bestHits[entryIndex] = CandidateHit(kind: kind, editDistance: editDistance, matchedText: matchedText)
                }
            } else {
                bestHits[entryIndex] = CandidateHit(kind: kind, editDistance: editDistance, matchedText: matchedText)
            }
        }

        if let exactMatches = exactNameAlias[normalized] {
            for (entryIndex, raw) in exactMatches {
                record(entryIndex: entryIndex, kind: .exact, editDistance: 0, matchedText: raw)
            }
        }

        if let markingMatches = exactMarkings[normalized] {
            for (entryIndex, raw) in markingMatches {
                record(entryIndex: entryIndex, kind: .exactMarking, editDistance: 0, matchedText: raw)
            }
        }

        collectPrefixMatches(normalized: normalized, queryBytes: queryBytes, record: record)

        if queryLength >= 4 {
            let strippedRoots = SearchNormalizer.strippedSuffixCandidates(rawQuery: query, normalized: normalized)
            for root in strippedRoots {
                if let matches = exactNameAlias[root] {
                    for (entryIndex, raw) in matches {
                        record(entryIndex: entryIndex, kind: .suffixStripped, editDistance: 0, matchedText: raw)
                    }
                }
            }
        }

        if queryLength >= 3 {
            let maxDistance = queryLength <= 5 ? 1 : 2
            collectTypoMatches(
                queryBytes: queryBytes,
                queryMask: queryMask,
                maxDistance: maxDistance,
                bestHits: bestHits,
                record: record
            )
        }

        if queryLength >= 2 {
            collectSubstringMatches(
                queryBytes: queryBytes,
                bestHits: bestHits,
                record: record
            )
        }

        var results: [SearchResult] = []
        results.reserveCapacity(bestHits.count)
        for (entryIndex, hit) in bestHits {
            results.append(
                SearchResult(
                    entry: entries[entryIndex],
                    matchKind: hit.kind,
                    matchedText: hit.matchedText,
                    editDistance: hit.editDistance
                )
            )
        }

        results.sort { lhs, rhs in
            if lhs.matchKind != rhs.matchKind {
                return lhs.matchKind < rhs.matchKind
            }
            if lhs.editDistance != rhs.editDistance {
                return lhs.editDistance < rhs.editDistance
            }
            if lhs.entry.popularity != rhs.entry.popularity {
                return lhs.entry.popularity > rhs.entry.popularity
            }
            if lhs.entry.name.count != rhs.entry.name.count {
                return lhs.entry.name.count < rhs.entry.name.count
            }
            return lhs.entry.id < rhs.entry.id
        }

        if results.count > limit {
            return Array(results.prefix(limit))
        }
        return results
    }

    private func collectPrefixMatches(
        normalized: String,
        queryBytes: [UInt8],
        record: (Int, SearchMatchKind, Int, String) -> Void
    ) {
        var low = 0
        var high = sortedTerms.count
        while low < high {
            let mid = low + (high - low) / 2
            if sortedTerms[mid].normalized < normalized {
                low = mid + 1
            } else {
                high = mid
            }
        }

        let qLen = queryBytes.count
        var cursor = low
        while cursor < sortedTerms.count {
            let term = sortedTerms[cursor]
            if !hasPrefixBytes(term.bytes, prefix: queryBytes, prefixLength: qLen) {
                break
            }
            if term.bytes.count > qLen {
                record(term.entryIndex, .prefix, 0, term.raw)
            }
            cursor += 1
        }
    }

    private func collectTypoMatches(
        queryBytes: [UInt8],
        queryMask: UInt64,
        maxDistance: Int,
        bestHits: [Int: CandidateHit],
        record: (Int, SearchMatchKind, Int, String) -> Void
    ) {
        let qLen = queryBytes.count
        let minLen = max(1, qLen - maxDistance)
        let maxLen = min(maxIndexedLength, qLen + maxDistance)
        guard minLen <= maxLen else { return }

        var rowPrevPrev = Array(repeating: 0, count: maxLen + 1)
        var rowPrev = Array(repeating: 0, count: maxLen + 1)
        var rowCurr = Array(repeating: 0, count: maxLen + 1)

        for length in minLen...maxLen {
            let bucket = termsByLength[length]
            for termIndex in bucket {
                let term = sortedTerms[termIndex]
                if let existing = bestHits[term.entryIndex], existing.kind < .typo {
                    continue
                }
                let missingInTarget = (queryMask & ~term.mask).nonzeroBitCount
                if missingInTarget > maxDistance {
                    continue
                }
                let extraInTarget = (term.mask & ~queryMask).nonzeroBitCount
                if extraInTarget > maxDistance {
                    continue
                }
                if let dist = Self.damerauLevenshteinBounded(
                    queryBytes,
                    term.bytes,
                    maxDistance: maxDistance,
                    rowPrevPrev: &rowPrevPrev,
                    rowPrev: &rowPrev,
                    rowCurr: &rowCurr
                ), dist > 0 {
                    record(term.entryIndex, .typo, dist, term.raw)
                }
            }
        }
    }

    private func collectSubstringMatches(
        queryBytes: [UInt8],
        bestHits: [Int: CandidateHit],
        record: (Int, SearchMatchKind, Int, String) -> Void
    ) {
        let qLen = queryBytes.count
        var rarestList: [Int]?
        var secondRarestList: [Int]?

        for offset in 0..<(qLen - 1) {
            let key = SearchNormalizer.bigramKey(queryBytes[offset], queryBytes[offset + 1])
            guard let list = bigramIndex[key] else {
                return
            }
            if rarestList == nil || list.count < rarestList!.count {
                secondRarestList = rarestList
                rarestList = list
            } else if secondRarestList == nil || list.count < secondRarestList!.count {
                secondRarestList = list
            }
        }

        guard let primary = rarestList else { return }

        if let secondary = secondRarestList, primary.count > 64 {
            var i = 0
            var j = 0
            while i < primary.count && j < secondary.count {
                let a = primary[i]
                let b = secondary[j]
                if a == b {
                    let term = sortedTerms[a]
                    if bestHits[term.entryIndex] == nil && containsSubsequenceBytes(term.bytes, needle: queryBytes) {
                        record(term.entryIndex, .substring, 0, term.raw)
                    }
                    i += 1
                    j += 1
                } else if a < b {
                    i += 1
                } else {
                    j += 1
                }
            }
        } else {
            for termIndex in primary {
                let term = sortedTerms[termIndex]
                if bestHits[term.entryIndex] != nil {
                    continue
                }
                if containsSubsequenceBytes(term.bytes, needle: queryBytes) {
                    record(term.entryIndex, .substring, 0, term.raw)
                }
            }
        }
    }

    private func hasPrefixBytes(_ haystack: [UInt8], prefix: [UInt8], prefixLength: Int) -> Bool {
        if haystack.count < prefixLength {
            return false
        }
        for i in 0..<prefixLength {
            if haystack[i] != prefix[i] {
                return false
            }
        }
        return true
    }

    private func containsSubsequenceBytes(_ haystack: [UInt8], needle: [UInt8]) -> Bool {
        let hCount = haystack.count
        let nCount = needle.count
        if nCount > hCount {
            return false
        }
        let firstByte = needle[0]
        let lastStart = hCount - nCount
        var start = 0
        while start <= lastStart {
            if haystack[start] == firstByte {
                var matched = true
                var offset = 1
                while offset < nCount {
                    if haystack[start + offset] != needle[offset] {
                        matched = false
                        break
                    }
                    offset += 1
                }
                if matched {
                    return true
                }
            }
            start += 1
        }
        return false
    }

    public static func damerauLevenshtein(_ lhs: String, _ rhs: String, maxDistance: Int) -> Int? {
        let a = SearchNormalizer.asciiBytes(SearchNormalizer.normalize(lhs))
        let b = SearchNormalizer.asciiBytes(SearchNormalizer.normalize(rhs))
        var r0 = Array(repeating: 0, count: b.count + 1)
        var r1 = Array(repeating: 0, count: b.count + 1)
        var r2 = Array(repeating: 0, count: b.count + 1)
        return damerauLevenshteinBounded(a, b, maxDistance: maxDistance, rowPrevPrev: &r0, rowPrev: &r1, rowCurr: &r2)
    }

    private static func damerauLevenshteinBounded(
        _ a: [UInt8],
        _ b: [UInt8],
        maxDistance: Int,
        rowPrevPrev: inout [Int],
        rowPrev: inout [Int],
        rowCurr: inout [Int]
    ) -> Int? {
        let m = a.count
        let n = b.count
        if abs(m - n) > maxDistance {
            return nil
        }
        if m == 0 {
            return n <= maxDistance ? n : nil
        }
        if n == 0 {
            return m <= maxDistance ? m : nil
        }

        let sentinel = maxDistance + 1
        for j in 0...n {
            rowPrev[j] = j
            rowPrevPrev[j] = sentinel
        }

        for i in 1...m {
            rowCurr[0] = i
            let bandStart = max(1, i - maxDistance)
            let bandEnd = min(n, i + maxDistance)

            if bandStart > 1 {
                rowCurr[bandStart - 1] = sentinel
            }
            if bandEnd < n {
                rowCurr[bandEnd + 1] = sentinel
            }

            var rowMin = sentinel
            let ai = a[i - 1]

            for j in bandStart...bandEnd {
                let cost = ai == b[j - 1] ? 0 : 1
                let del = rowPrev[j] + 1
                let ins = rowCurr[j - 1] + 1
                let sub = rowPrev[j - 1] + cost
                var best = del < ins ? del : ins
                if sub < best {
                    best = sub
                }
                if i > 1 && j > 1 && ai == b[j - 2] && a[i - 2] == b[j - 1] {
                    let trans = rowPrevPrev[j - 2] + 1
                    if trans < best {
                        best = trans
                    }
                }
                rowCurr[j] = best
                if best < rowMin {
                    rowMin = best
                }
            }

            if rowMin > maxDistance {
                return nil
            }

            swap(&rowPrevPrev, &rowPrev)
            swap(&rowPrev, &rowCurr)
        }

        let result = rowPrev[n]
        return result <= maxDistance ? result : nil
    }
}
