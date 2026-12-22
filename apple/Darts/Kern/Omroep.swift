import Foundation

/// Bedenkt wat de stem na een beurt zegt. Zonder spraak zelf, zodat het op Linux te testen is.
enum Omroep {
    static func naBeurt(_ g: Gebeurtenis, score: Int, naam: String,
                        volgende: (naam: String, rest: Int)?, alleen: Bool,
                        volgendeIsBot: Bool = false) -> String {
        switch g {
        case .beurt:
            return deel(score: score) + rest(volgende, alleen: alleen, bot: volgendeIsBot)
        case .bust:
            return "Bust." + rest(volgende, alleen: alleen, bot: volgendeIsBot)
        case .legGewonnen:
            return alleen ? "Uitgegooid!" : "\(naam) wint de leg."
        case .setGewonnen:
            return alleen ? "Uitgegooid!" : "\(naam) wint de set."
        case .potjeGewonnen:
            return alleen ? "Uitgegooid!" : "\(naam) wint het potje."
        }
    }

    /// Bij Cricket zegt de stem alleen wie de leg of het potje wint; een gewone pijl blijft stil.
    static func cricket(_ g: Gebeurtenis, namen: [String]) -> String? {
        switch g {
        case .legGewonnen(let i):
            return namen.indices.contains(i) ? "\(namen[i]) wint de leg." : nil
        case .potjeGewonnen(let i):
            return namen.indices.contains(i) ? "\(namen[i]) wint het potje." : nil
        case .beurt, .bust, .setGewonnen:
            return nil
        }
    }

    /// Bij Killer zegt de stem alleen wie killer wordt, wie uit is en wie wint (een leven kwijt is te druk).
    static func killer(_ g: KillerGebeurtenis, namen: [String]) -> String? {
        switch g {
        case .killer(let i): return namen.indices.contains(i) ? "\(namen[i]) is killer" : nil
        case .uit(let i): return namen.indices.contains(i) ? "\(namen[i]) is uit" : nil
        case .gewonnen(let i): return namen.indices.contains(i) ? "\(namen[i]) wint" : nil
        case .levenKwijt, .niets: return nil
        }
    }

    private static func deel(score: Int) -> String {
        switch score {
        case 180: return "Honderdtachtig!"
        case 0: return "Geen score."
        default: return "\(score)."
        }
    }

    private static func rest(_ volgende: (naam: String, rest: Int)?, alleen: Bool, bot: Bool) -> String {
        guard let v = volgende, Uitgooi.kanUitgooien(v.rest) else { return "" }
        if bot { return " \(v.naam) staat op \(v.rest)." }
        return alleen ? " Je staat op \(v.rest)." : " \(v.naam), je staat op \(v.rest)."
    }
}
