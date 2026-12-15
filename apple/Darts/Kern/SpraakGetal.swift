import Foundation

/// Wat er uit een gesproken zin gehaald is: een score of "terug".
enum SpraakOpdracht: Equatable, Sendable {
    case score(Int)
    case terug
}

/// Leest een score (0…180) of een commando uit herkende spraak. Zonder SwiftUI, dus op Linux te testen.
enum SpraakGetal {
    private static let eenheden: [String: Int] = [
        "nul": 0, "een": 1, "twee": 2, "drie": 3, "vier": 4, "vijf": 5, "zes": 6, "zeven": 7, "acht": 8, "negen": 9,
    ]
    private static let tienen: [String: Int] = [
        "twintig": 20, "dertig": 30, "veertig": 40, "vijftig": 50, "zestig": 60,
        "zeventig": 70, "tachtig": 80, "negentig": 90,
    ]
    private static let teens: [String: Int] = [
        "tien": 10, "elf": 11, "twaalf": 12, "dertien": 13, "veertien": 14, "vijftien": 15,
        "zestien": 16, "zeventien": 17, "achttien": 18, "negentien": 19,
    ]
    /// Alleen als de hele zin dit ene woord is (eventueel met "punten"): dan telt het als 0.
    private static let nul: Set<String> = ["niks", "niets", "geen", "mis"]
    /// Alleen als de hele zin dit woord is (eventueel met "maar" of "even"): dan telt het als terug.
    private static let terug: Set<String> = ["terug", "ongedaan"]
    private static let terugVulling: Set<String> = ["maar", "even"]
    /// Woorden die naast een getal mogen staan zonder dat de zin ongeldig wordt.
    private static let vulwoorden: Set<String> = ["punten", "punt", "ja", "dat", "is", "was", "gooi", "score", "eh", "uh"]

    private enum Deel {
        case getal(Int)
        case en
        case vul
        case vreemd   // een woord dat geen getal of vulwoord is: waarschijnlijk geen score
        case ongeldig // cijfers die geen getal vormen
    }

    static func lees(_ tekst: String) -> SpraakOpdracht? {
        let los = tokens(tekst)
        if let c = commando(los) { return c }
        let delen = groepeerCijfers(los).flatMap(delen(van:))
        if delen.contains(where: { if case .vreemd = $0 { return true } else { return false } }) { return nil }
        var uitkomst: SpraakOpdracht?
        var lopend: Int?
        var enWacht = false

        func sluit() {
            if let g = lopend { uitkomst = (0...180).contains(g) ? .score(g) : nil }
            lopend = nil
            enWacht = false
        }

        for deel in delen {
            switch deel {
            case .en:
                enWacht = lopend != nil
            case .getal(let v):
                if let g = lopend {
                    let rest = g % 100
                    if enWacht, (1...9).contains(rest), v >= 20, v % 10 == 0, v < 100 {
                        lopend = g + v
                    } else if enWacht, g >= 100, g % 100 == 0, v < 100 {
                        lopend = g + v
                    } else if !enWacht, g == 100, v < 100 {
                        lopend = g + v
                    } else if !enWacht, g == 1, v == 100 {
                        lopend = 100
                    } else {
                        sluit()
                        lopend = v
                    }
                } else {
                    lopend = v
                }
                enWacht = false
            case .vul, .vreemd:
                sluit()
            case .ongeldig:
                sluit()
                uitkomst = nil
            }
        }
        sluit()
        return uitkomst
    }

    // MARK: Opdelen

    /// "terug" of "geen" enzovoort tellen alleen als de hele zin uit dat ene woord bestaat.
    private static func commando(_ tokens: [String]) -> SpraakOpdracht? {
        let zonderPunten = tokens.filter { $0 != "punten" && $0 != "punt" }
        if zonderPunten.count == 1, nul.contains(zonderPunten[0]) { return .score(0) }
        let terugWoorden = tokens.filter { terug.contains($0) }
        if terugWoorden.count == 1, tokens.allSatisfy({ terug.contains($0) || terugVulling.contains($0) }) {
            return .terug
        }
        return nil
    }

    /// Kleine letters, zonder accenten of leestekens.
    private static func tokens(_ tekst: String) -> [String] {
        let schoon = tekst.lowercased().folding(options: [.diacriticInsensitive], locale: Locale(identifier: "nl_NL"))
        var uit = ""
        for ch in schoon { uit.append(ch.isLetter || ch.isNumber ? ch : " ") }
        return uit.split(separator: " ").map(String.init)
    }

    /// Losse cijfergroepen achter elkaar ("1 80") zijn geen getal: samenvoegen tot één onleesbaar stuk.
    private static func groepeerCijfers(_ tokens: [String]) -> [String] {
        var uit: [String] = []
        var vorigeCijfers = false
        for t in tokens {
            let cijfers = t.allSatisfy { $0.isNumber }
            if cijfers && vorigeCijfers { uit[uit.count - 1] = "99999999999999999999" } else { uit.append(t) }
            vorigeCijfers = cijfers
        }
        return uit
    }

    private static func delen(van token: String) -> [Deel] {
        if token.allSatisfy({ $0.isNumber }) {
            return [Int(token).map { Deel.getal($0) } ?? .ongeldig]
        }
        if token == "en" { return [.en] }
        if let w = woord(token) { return [.getal(w)] }
        // "tweeen" (herkend voor "twee en"): eenheid met "en" erachter.
        if token.hasSuffix("en"), let w = eenheden[String(token.dropLast(2))], w > 0 {
            return [.getal(w), .en]
        }
        return vulwoorden.contains(token) ? [.vul] : [.vreemd]
    }

    /// Een heel getalwoord: "zestig", "eenentwintig", "honderdvijfenveertig".
    private static func woord(_ w: String) -> Int? {
        if w.hasPrefix("honderd") {
            var rest = String(w.dropFirst(7))
            // "honderdeneen": de "en" tussen honderd en de eenheid.
            if rest.count > 2, rest.hasPrefix("en") { rest.removeFirst(2) }
            if rest.isEmpty { return 100 }
            if let r = onderHonderd(rest), r > 0 { return 100 + r }
            return nil
        }
        return onderHonderd(w)
    }

    private static func onderHonderd(_ w: String) -> Int? {
        if let v = eenheden[w] ?? teens[w] ?? tienen[w] { return v }
        for (eenheid, e) in eenheden where e > 0 && w.hasPrefix(eenheid + "en") {
            if let t = tienen[String(w.dropFirst(eenheid.count + 2))] { return t + e }
        }
        return nil
    }
}
