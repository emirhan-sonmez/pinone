import Foundation

public extension CategoryCatalog {
    static func naturalNameLessThan(_ lhs: String, _ rhs: String) -> Bool {
        compareNatural(lhs, rhs) < 0
    }

    static func compareNatural(_ lhs: String, _ rhs: String) -> Int {
        let a = lhs.utf8
        let b = rhs.utf8
        var i = a.startIndex
        var j = b.startIndex
        let aEnd = a.endIndex
        let bEnd = b.endIndex

        while i < aEnd && j < bEnd {
            let ca = a[i]
            let cb = b[j]
            let aDigit = ca >= 48 && ca <= 57
            let bDigit = cb >= 48 && cb <= 57

            if aDigit && bDigit {
                var aZeroEnd = i
                while aZeroEnd < aEnd && a[aZeroEnd] == 48 {
                    aZeroEnd = a.index(after: aZeroEnd)
                }
                var aNumEnd = aZeroEnd
                while aNumEnd < aEnd && a[aNumEnd] >= 48 && a[aNumEnd] <= 57 {
                    aNumEnd = a.index(after: aNumEnd)
                }

                var bZeroEnd = j
                while bZeroEnd < bEnd && b[bZeroEnd] == 48 {
                    bZeroEnd = b.index(after: bZeroEnd)
                }
                var bNumEnd = bZeroEnd
                while bNumEnd < bEnd && b[bNumEnd] >= 48 && b[bNumEnd] <= 57 {
                    bNumEnd = b.index(after: bNumEnd)
                }

                let aSigLen = a.distance(from: aZeroEnd, to: aNumEnd)
                let bSigLen = b.distance(from: bZeroEnd, to: bNumEnd)
                if aSigLen != bSigLen {
                    return aSigLen < bSigLen ? -1 : 1
                }

                var ai = aZeroEnd
                var bi = bZeroEnd
                while ai < aNumEnd {
                    let da = a[ai]
                    let db = b[bi]
                    if da != db {
                        return da < db ? -1 : 1
                    }
                    ai = a.index(after: ai)
                    bi = b.index(after: bi)
                }

                i = aNumEnd
                j = bNumEnd
            } else {
                let la = (ca >= 65 && ca <= 90) ? (ca + 32) : ca
                let lb = (cb >= 65 && cb <= 90) ? (cb + 32) : cb
                if la != lb {
                    return la < lb ? -1 : 1
                }
                i = a.index(after: i)
                j = b.index(after: j)
            }
        }

        if i < aEnd { return 1 }
        if j < bEnd { return -1 }

        if lhs != rhs {
            return lhs < rhs ? -1 : 1
        }
        return 0
    }
}

extension CategoryCatalog {
    private struct NaturalKey {
        let hi: UInt64
        let lo: UInt64
        let popularity: Int
        let index: Int
    }

    static func sortEntries(_ entries: inout [IndexEntry], by order: PartSortOrder) {
        let count = entries.count
        guard count > 1 else { return }

        let keys = UnsafeMutablePointer<NaturalKey>.allocate(capacity: count)
        let aux = UnsafeMutablePointer<NaturalKey>.allocate(capacity: count)
        defer {
            keys.deallocate()
            aux.deallocate()
        }

        entries.withUnsafeBufferPointer { entriesBuf in
            guard let eBase = entriesBuf.baseAddress else { return }
            var idx = 0
            while idx < count {
                keys[idx] = makeNaturalKey(for: eBase[idx].name, popularity: eBase[idx].popularity, index: idx)
                idx += 1
            }

            let byPopularity = (order == .popularity)
            var src = keys
            var dst = aux
            var width = 1

            while width < count {
                var left = 0
                while left < count {
                    let mid = left + width < count ? left + width : count
                    let rightEnd = left + width * 2
                    let right = rightEnd < count ? rightEnd : count
                    var i = left
                    var j = mid
                    var k = left

                    while i < mid && j < right {
                        let a = src[i]
                        let b = src[j]
                        let aFirst: Bool
                        if byPopularity && a.popularity != b.popularity {
                            aFirst = a.popularity > b.popularity
                        } else if a.hi != b.hi {
                            aFirst = a.hi < b.hi
                        } else if a.lo != b.lo {
                            aFirst = a.lo < b.lo
                        } else {
                            let cmp = compareNatural(eBase[a.index].name, eBase[b.index].name)
                            aFirst = cmp != 0 ? (cmp < 0) : (eBase[a.index].id <= eBase[b.index].id)
                        }
                        if aFirst {
                            dst[k] = a
                            i += 1
                        } else {
                            dst[k] = b
                            j += 1
                        }
                        k += 1
                    }
                    while i < mid {
                        dst[k] = src[i]
                        i += 1
                        k += 1
                    }
                    while j < right {
                        dst[k] = src[j]
                        j += 1
                        k += 1
                    }
                    left = right
                }
                swap(&src, &dst)
                width *= 2
            }

            if src != keys {
                keys.update(from: src, count: count)
            }
        }

        var reordered: [IndexEntry] = []
        reordered.reserveCapacity(count)
        entries.withUnsafeBufferPointer { entriesBuf in
            guard let eBase = entriesBuf.baseAddress else { return }
            var idx = 0
            while idx < count {
                reordered.append(eBase[keys[idx].index])
                idx += 1
            }
        }
        entries = reordered
    }

    static func lowercasedASCIIBytes(_ text: String) -> [UInt8] {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(text.utf8.count)
        for b in text.utf8 {
            bytes.append((b >= 65 && b <= 90) ? (b + 32) : b)
        }
        return bytes
    }

    static func matchesQuery(
        _ entry: IndexEntry,
        queryLowerBytes: [UInt8],
        normalizedQueryBytes: [UInt8]
    ) -> Bool {
        if containsCaseInsensitive(entry.name, needleLower: queryLowerBytes) { return true }
        if containsCaseInsensitive(entry.manufacturer, needleLower: queryLowerBytes) { return true }
        if containsCaseInsensitive(entry.summary, needleLower: queryLowerBytes) { return true }
        for pkg in entry.packages where containsCaseInsensitive(pkg, needleLower: queryLowerBytes) {
            return true
        }
        for alias in entry.aliases where containsCaseInsensitive(alias, needleLower: queryLowerBytes) {
            return true
        }
        for marking in entry.markings where containsCaseInsensitive(marking, needleLower: queryLowerBytes) {
            return true
        }
        if !normalizedQueryBytes.isEmpty {
            if containsNormalized(entry.name, needleUpper: normalizedQueryBytes) { return true }
            for pkg in entry.packages where containsNormalized(pkg, needleUpper: normalizedQueryBytes) {
                return true
            }
            for alias in entry.aliases where containsNormalized(alias, needleUpper: normalizedQueryBytes) {
                return true
            }
            for marking in entry.markings where containsNormalized(marking, needleUpper: normalizedQueryBytes) {
                return true
            }
        }
        return false
    }

    private static func makeNaturalKey(for name: String, popularity: Int, index: Int) -> NaturalKey {
        if let key = name.utf8.withContiguousStorageIfAvailable({ buf -> NaturalKey in
            packNaturalKey(bytes: buf, popularity: popularity, index: index)
        }) {
            return key
        }
        let copy = Array(name.utf8)
        return copy.withUnsafeBufferPointer { buf in
            packNaturalKey(bytes: buf, popularity: popularity, index: index)
        }
    }

    private static func packNaturalKey(
        bytes: UnsafeBufferPointer<UInt8>,
        popularity: Int,
        index: Int
    ) -> NaturalKey {
        let count = bytes.count
        guard count > 0, let ptr = bytes.baseAddress else {
            return NaturalKey(hi: 0, lo: 0, popularity: popularity, index: index)
        }
        var hi: UInt64 = 0
        var lo: UInt64 = 0
        var pos = 0
        var i = 0

        while i < count && pos < 16 {
            let b = ptr[i]
            if b == 0 {
                break
            }
            if b >= 48 && b <= 57 {
                if pos < 8 {
                    hi |= UInt64(48) << UInt64((7 - pos) * 8)
                } else {
                    lo |= UInt64(48) << UInt64((15 - pos) * 8)
                }
                pos += 1
                if pos > 12 {
                    break
                }
                var value: UInt64 = 0
                var overflow = false
                while i < count {
                    let d = ptr[i]
                    if d < 48 || d > 57 {
                        break
                    }
                    if !overflow {
                        value = value * 10 + UInt64(d - 48)
                        if value >= 0xFFFF_FFFF {
                            value = 0xFFFF_FFFF
                            overflow = true
                        }
                    }
                    i += 1
                }
                let v32 = value & 0xFFFF_FFFF
                if pos <= 4 {
                    hi |= v32 << UInt64((4 - pos) * 8)
                } else if pos >= 8 {
                    lo |= v32 << UInt64((12 - pos) * 8)
                } else {
                    let hiBits = (8 - pos) * 8
                    let loBits = 32 - hiBits
                    hi |= v32 >> UInt64(loBits)
                    lo |= v32 << UInt64(64 - loBits)
                }
                pos += 4
                if overflow {
                    break
                }
            } else {
                let lb = (b >= 65 && b <= 90) ? (b + 32) : b
                if pos < 8 {
                    hi |= UInt64(lb) << UInt64((7 - pos) * 8)
                } else {
                    lo |= UInt64(lb) << UInt64((15 - pos) * 8)
                }
                pos += 1
                i += 1
            }
        }

        return NaturalKey(hi: hi, lo: lo, popularity: popularity, index: index)
    }

    private static func containsCaseInsensitive(_ haystack: String, needleLower: [UInt8]) -> Bool {
        let needleCount = needleLower.count
        guard needleCount > 0 else { return true }
        let utf8 = haystack.utf8
        let haystackCount = utf8.count
        guard haystackCount >= needleCount else { return false }

        let first = needleLower[0]
        var start = utf8.startIndex
        let end = utf8.endIndex
        var remaining = haystackCount

        while remaining >= needleCount {
            let b = utf8[start]
            let lb = (b >= 65 && b <= 90) ? (b + 32) : b
            if lb == first {
                var h = utf8.index(after: start)
                var n = 1
                var matched = true
                while n < needleCount {
                    let hb = utf8[h]
                    let lhb = (hb >= 65 && hb <= 90) ? (hb + 32) : hb
                    if lhb != needleLower[n] {
                        matched = false
                        break
                    }
                    h = utf8.index(after: h)
                    n += 1
                }
                if matched {
                    return true
                }
            }
            start = utf8.index(after: start)
            remaining -= 1
            if start == end { break }
        }
        return false
    }

    private static func containsNormalized(_ haystack: String, needleUpper: [UInt8]) -> Bool {
        let needleCount = needleUpper.count
        guard needleCount > 0 else { return true }
        let normalized = SearchNormalizer.normalize(haystack)
        let utf8 = normalized.utf8
        let hCount = utf8.count
        guard hCount >= needleCount else { return false }

        let first = needleUpper[0]
        var start = utf8.startIndex
        var remaining = hCount

        while remaining >= needleCount {
            if utf8[start] == first {
                var h = utf8.index(after: start)
                var n = 1
                var matched = true
                while n < needleCount {
                    if utf8[h] != needleUpper[n] {
                        matched = false
                        break
                    }
                    h = utf8.index(after: h)
                    n += 1
                }
                if matched {
                    return true
                }
            }
            start = utf8.index(after: start)
            remaining -= 1
        }
        return false
    }
}
