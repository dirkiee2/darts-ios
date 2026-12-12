import Foundation
import SwiftData

// Bevroren kopieën van de opslag zoals Dirks telefoon die kent. NIET aanpassen: ze bewijzen dat
// bestaande gegevens na een update nog open gaan. Alleen de velden en hun standaardwaarden zijn overgenomen.

/// Opslag van TestFlight-build 1 (commit 9dddaba): alleen `Uitslag`, zonder de latere velden.
enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Uitslag.self] }

    @Model
    final class Uitslag {
        var datum: Date
        var namen: [String]
        var winnaar: Int
        var sets: [Int]
        var legs: [Int]
        var gemiddeldes: [Double]
        var hoogste: [Int]
        var honderdTachtigs: [Int]
        var hoogsteUitgooi: [Int]
        var setsNodig: Int
        var legsPerSet: Int

        init(datum: Date, namen: [String], winnaar: Int, sets: [Int], legs: [Int], gemiddeldes: [Double],
             hoogste: [Int], honderdTachtigs: [Int], hoogsteUitgooi: [Int], setsNodig: Int, legsPerSet: Int) {
            self.datum = datum
            self.namen = namen
            self.winnaar = winnaar
            self.sets = sets
            self.legs = legs
            self.gemiddeldes = gemiddeldes
            self.hoogste = hoogste
            self.honderdTachtigs = honderdTachtigs
            self.hoogsteUitgooi = hoogsteUitgooi
            self.setsNodig = setsNodig
            self.legsPerSet = legsPerSet
        }
    }
}

/// Opslag van TestFlight-build 2 (commit 64395ac): `Uitslag` met de latere cijfers en `ToernooiUitslag`,
/// maar nog zonder `soort`, `marksPerRonde`, `bot` en zonder `OefenUitslag`.
enum SchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [Uitslag.self, ToernooiUitslag.self] }

    @Model
    final class Uitslag {
        var datum: Date
        var namen: [String]
        var winnaar: Int
        var sets: [Int]
        var legs: [Int]
        var gemiddeldes: [Double]
        var hoogste: [Int]
        var honderdTachtigs: [Int]
        var hoogsteUitgooi: [Int]
        var setsNodig: Int
        var legsPerSet: Int
        var startScore: Int = 501
        var doubleIn: Bool = false
        var eersteNegen: [Double] = []
        var honderdPlus: [Int] = []
        var honderdVeertigPlus: [Int] = []
        var besteLeg: [Int] = []
        var uitgooiKansen: [Int] = []
        var uitgooiBenut: [Int] = []
        var toernooiID: UUID? = nil
        var toernooiWedstrijd: Int? = nil

        init(datum: Date, namen: [String], winnaar: Int, sets: [Int], legs: [Int], gemiddeldes: [Double],
             hoogste: [Int], honderdTachtigs: [Int], hoogsteUitgooi: [Int], setsNodig: Int, legsPerSet: Int) {
            self.datum = datum
            self.namen = namen
            self.winnaar = winnaar
            self.sets = sets
            self.legs = legs
            self.gemiddeldes = gemiddeldes
            self.hoogste = hoogste
            self.honderdTachtigs = honderdTachtigs
            self.hoogsteUitgooi = hoogsteUitgooi
            self.setsNodig = setsNodig
            self.legsPerSet = legsPerSet
        }
    }

    @Model
    final class ToernooiUitslag {
        var id: UUID
        var datum: Date
        var namen: [String]
        var volgorde: [Int]
        var startScore: Int
        var pouleBestOf: Int = 3
        var naPoule: String = "finale"
        var knockoutBestOf: Int = 5
        var aantalWedstrijden: Int = 0

        init(id: UUID, datum: Date, namen: [String], volgorde: [Int], startScore: Int) {
            self.id = id
            self.datum = datum
            self.namen = namen
            self.volgorde = volgorde
            self.startScore = startScore
        }
    }
}
