import Foundation

/// Regels voor spelersnamen: "Jan", "jan " en "JAN" zijn dezelfde speler.
enum Namen {
    static func sleutel(_ naam: String) -> String {
        naam.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// De naam die echt gebruikt wordt: een leeg veld is "Speler n" (`plek` telt vanaf 0).
    static func gebruikt(_ naam: String, plek: Int) -> String {
        let n = naam.trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? "Speler \(plek + 1)" : n
    }

    static func dubbel(_ namen: [String]) -> Bool {
        Set(namen.map(sleutel)).count != namen.count
    }

    /// Zonder lege en dubbele namen; de eerste schrijfwijze blijft.
    static func uniek(_ namen: [String]) -> [String] {
        var gezien = Set<String>()
        return namen.filter { n in
            let k = sleutel(n)
            return !k.isEmpty && gezien.insert(k).inserted
        }
    }

    /// Voorgevulde velden: eerst de bewaarde namen, daarna "Speler n"; nooit twee keer dezelfde.
    static func voorgevuld(_ bekend: [String], aantal: Int) -> [String] {
        var uit = Array(uniek(bekend).prefix(aantal))
        var gezien = Set(uit.map(sleutel))
        while uit.count < aantal {
            var naam = "Speler \(uit.count + 1)"
            var nummer = 1
            while gezien.contains(sleutel(naam)) {
                naam = "Speler \(nummer)"
                nummer += 1
            }
            gezien.insert(sleutel(naam))
            uit.append(naam)
        }
        return uit
    }
}
