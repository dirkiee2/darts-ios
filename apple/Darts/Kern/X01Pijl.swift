/// Vak 0 is mis, 25 is de buitenste bull en dubbel 25 is de bull van 50.
struct X01Pijl: Codable, Equatable, Sendable {
    let vak: Int
    let keer: Int

    init?(_ vak: Int, keer: Int) {
        switch vak {
        case 0 where keer == 1, 1...20 where (1...3).contains(keer), 25 where (1...2).contains(keer):
            self.vak = vak
            self.keer = keer
        default:
            return nil
        }
    }

    var isDubbel: Bool { keer == 2 }
    var tekst: String {
        if vak == 0 { return "Mis" }
        if vak == 25 { return isDubbel ? "Bull" : "25" }
        return (keer == 3 ? "T" : (isDubbel ? "D" : "")) + String(vak)
    }

    /// Bij double-in verbruiken de pijlen vóór de eerste dubbel wel een worp.
    static func totaal(_ reeks: [X01Pijl], isIn: Bool) -> Int {
        reeks.drop(while: { !isIn && !$0.isDubbel }).reduce(0) { $0 + $1.vak * $1.keer }
    }
}
