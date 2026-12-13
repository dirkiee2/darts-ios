import Foundation

/// Eén pijl: wat hij scoort en hoe je hem schrijft ("T20", "D16", "Bull", "25", "7").
struct Pijl: Equatable, Hashable, Sendable {
    let waarde: Int
    let tekst: String
    /// Hoe graag we deze pijl als aanloop gebruiken (lager = liever).
    let straf: Double
    let isDubbel: Bool
}

/// Uitgooi-tips voor 501 met double-out.
enum Uitgooi {
    /// Alle mogelijke pijlen.
    static let allePijlen: [Pijl] = {
        var p: [Pijl] = []
        for n in 1...20 {
            p.append(Pijl(waarde: n, tekst: "\(n)", straf: 0.5, isDubbel: false))
            p.append(Pijl(waarde: n * 2, tekst: "D\(n)", straf: 2.5 + dubbelStraf(n), isDubbel: true))
            p.append(Pijl(waarde: n * 3, tekst: "T\(n)", straf: 1 + Double(20 - n) * 0.05, isDubbel: false))
        }
        p.append(Pijl(waarde: 25, tekst: "25", straf: 1.5, isDubbel: false))
        p.append(Pijl(waarde: 50, tekst: "Bull", straf: 2, isDubbel: true))
        return p
    }()

    /// Voorkeur voor de dubbel waarmee je uitgooit (lager = liever).
    static func dubbelStraf(_ n: Int) -> Double {
        let voorkeur = [20, 16, 18, 10, 12, 8, 14, 6, 4, 2]
        if let i = voorkeur.firstIndex(of: n) { return Double(i) * 0.1 }
        return n == 1 ? 1.5 : 1.0
    }

    private static func eindStraf(_ p: Pijl) -> Double {
        p.waarde == 50 ? 1.2 : dubbelStraf(p.waarde / 2)
    }

    private static let afsluiters: [Pijl] = allePijlen.filter(\.isDubbel)
    private static let perWaarde: [Int: [Pijl]] = Dictionary(grouping: allePijlen, by: \.waarde)

    /// Beste route per rest (2...170), of `nil` als er geen uitgooi is.
    private static let tabel: [Int: [Pijl]] = {
        var t: [Int: [Pijl]] = [:]
        for rest in 2...170 {
            var beste: (pijlen: Int, straf: Double, route: [Pijl])?
            func overweeg(_ route: [Pijl]) {
                let straf = route.dropLast().reduce(0) { $0 + $1.straf } + eindStraf(route.last!)
                if let b = beste, b.pijlen < route.count || (b.pijlen == route.count && b.straf <= straf) { return }
                beste = (route.count, straf, route)
            }
            for d in afsluiters {
                if d.waarde == rest { overweeg([d]) }
                for a in allePijlen where a.waarde + d.waarde == rest { overweeg([a, d]) }
                for a in allePijlen {
                    for b in perWaarde[rest - a.waarde - d.waarde] ?? [] { overweeg([a, b, d]) }
                }
            }
            if let b = beste {
                // aanloop met de hoogste pijl eerst (T20 T19 D12, niet T19 T20 D12)
                let aanloop = b.route.dropLast().sorted { $0.waarde > $1.waarde }
                t[rest] = aanloop + [b.route.last!]
            }
        }
        return t
    }()

    /// Route als tekst, bijvoorbeeld `["T20", "T20", "Bull"]` voor 170.
    static func route(_ rest: Int) -> [String]? {
        tabel[rest]?.map(\.tekst)
    }

    enum Advies: Equatable {
        case finish([String])
        case klaarzetten(pijl: String, laatOver: Int)
    }

    /// Na elke worp telt zowel de nieuwe rest als het aantal nog beschikbare pijlen.
    static func advies(_ rest: Int, over: Int) -> Advies? {
        guard (1...3).contains(over), (2...170).contains(rest) else { return nil }
        if let route = tabel[rest], route.count <= over {
            return .finish(route.map(\.tekst))
        }
        guard over < 3 else { return nil }
        // Geen finish meer deze beurt. Laat met de volgende pijl een haalbare rest staan.
        if let eerste = tabel[rest]?.first {
            return .klaarzetten(pijl: eerste.tekst, laatOver: rest - eerste.waarde)
        }
        // Op een niet-uitgooibare rest zoals 159 kan een hoge treble de volgende beurt helpen.
        if let pijl = allePijlen.filter({ kanUitgooien(rest - $0.waarde) }).max(by: { $0.waarde < $1.waarde }) {
            return .klaarzetten(pijl: pijl.tekst, laatOver: rest - pijl.waarde)
        }
        return nil
    }

    /// Kan deze rest in één beurt (hooguit drie pijlen, laatste een dubbel) uitgegooid worden?
    static func kanUitgooien(_ rest: Int) -> Bool {
        tabel[rest] != nil
    }

    /// Minste aantal pijlen om deze rest uit te gooien.
    static func minstePijlen(_ rest: Int) -> Int? {
        tabel[rest]?.count
    }

    /// Alle totalen die je met drie pijlen kunt gooien (0...180, zonder 163, 166, 169, 172, 173, 175, 176, 178, 179).
    static let mogelijkeTotalen: Set<Int> = {
        let waarden = Set([0] + allePijlen.map(\.waarde))
        var s = Set<Int>()
        for a in waarden { for b in waarden { for c in waarden { s.insert(a + b + c) } } }
        return s
    }()

    /// Totalen die kunnen als je nog niet "in" bent (double-in): de eerste pijl die scoort is een dubbel of de Bull,
    /// daarna nog hooguit twee pijlen. 0 hoort er ook bij (de dubbel gemist).
    static let mogelijkeDoubleInTotalen: Set<Int> = {
        let open = Set([0] + allePijlen.map(\.waarde))
        var s: Set<Int> = [0]
        for d in allePijlen where d.isDubbel {
            for a in open { for b in open { s.insert(d.waarde + a + b) } }
        }
        return s
    }()
}
