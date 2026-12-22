import SwiftUI
import SwiftData

@main
struct DartsApp: App {
    @State private var model: SpelModel
    @State private var cricketModel: CricketModel
    @State private var killerModel: KillerModel
    @State private var toernooiModel: ToernooiModel
    @State private var bordenModel: BordenModel
    @State private var bordenBewaarder = BordenUitslagBewaarder()
    @State private var icloud: ICloudSync
    @Environment(\.scenePhase) private var scenePhase
    /// Alleen in proefmodus: houdt het nep-net en de nagebootste telefoons in leven.
    private let bordenProef: BordenProef?
    /// `false` als de opslag niet open ging en we alleen in het geheugen werken.
    private let opslagWerkt: Bool
    private let voorkeuren: Voorkeuren
    private let container: ModelContainer

    init() {
        if let modus = Proef.modus {
            let opslag = Proef.opslag()
            voorkeuren = Voorkeuren(opslag: opslag)
            let model = SpelModel(opslag: opslag, tikRust: .zero, wisRust: .zero)
            let toernooiModel = ToernooiModel(opslag: opslag)
            if let t = Proef.toernooi(modus) { toernooiModel.begin(t) }
            _toernooiModel = State(initialValue: toernooiModel)
            let bordenProef = BordenProef(modus: modus, scherm: UserDefaults.standard.string(forKey: "dartsScherm"),
                                          opslag: opslag, toernooi: toernooiModel)
            self.bordenProef = bordenProef
            _bordenModel = State(initialValue: bordenProef.model)
            if Proef.isBotModus(modus) {
                model.wachtijd = .seconds(3600)
                model.zichttijd = .seconds(3600)
            }
            let botWacht = UserDefaults.standard.integer(forKey: "dartsBotWacht")
            if botWacht > 0 { model.wachtijd = .milliseconds(botWacht) }
            model.zet(Proef.spel(modus))
            if let eigen = bordenProef.eigenPotje { model.zet(eigen.spel, toernooiWedstrijd: eigen.wedstrijd) }
            if UserDefaults.standard.bool(forKey: "dartsFinish") {
                model.zetScoreInvoer(.finish)
                if modus == "twee" { model.gooiPijl(20, keer: 3) }
            } else if UserDefaults.standard.bool(forKey: "dartsPerPijl") {
                model.zetPerPijl(true)
                if modus == "twee" {
                    model.gooiPijl(20, keer: 3)
                    model.gooiPijl(20, keer: 3)
                    model.keer = 2
                }
            }
            if modus == "bot" || modus == "bot-uitgooi" { model.toonBotBeurt(pijlen: Proef.botBeurt, score: 85) }
            _model = State(initialValue: model)
            let cricketModel = CricketModel(opslag: opslag)
            if modus == "cricket-bot-denkt" {
                cricketModel.wachtijd = .seconds(3600)
                cricketModel.pijlWacht = .seconds(3600)
                cricketModel.zichttijd = .seconds(3600)
            }
            // 0 mag (Dartbot gooit meteen); negatieve waarden tellen niet mee.
            if UserDefaults.standard.object(forKey: "dartsBotWacht") != nil, botWacht >= 0 {
                cricketModel.wachtijd = .milliseconds(botWacht)
                cricketModel.pijlWacht = .milliseconds(min(botWacht, 700))
            }
            cricketModel.zet(Proef.cricket(modus))
            let keer = UserDefaults.standard.integer(forKey: "dartsKeer")
            if (2...3).contains(keer) { cricketModel.keer = keer }
            _cricketModel = State(initialValue: cricketModel)
            let killerModel = KillerModel(opslag: opslag)
            killerModel.zet(Proef.killer(modus))
            _killerModel = State(initialValue: killerModel)
            // Proefmodus raakt iCloud nooit: een eigen opslag en een sync die niets doet.
            _icloud = State(initialValue: ICloudSync(opslag: Verwijderd.standaard, actief: false))
            // swiftlint:disable:next force_try
            container = try! Opslag.inGeheugen()
            opslagWerkt = true
            if modus != "leeg" {
                for u in Proef.uitslagen() { container.mainContext.insert(u) }
                for u in Proef.cricketUitslagen() { container.mainContext.insert(u) }
                for o in Proef.oefenUitslagen() { container.mainContext.insert(o) }
                if modus == "twee", let t = Proef.toernooiUitslag(datum: Date(timeIntervalSince1970: 1_796_000_000 - 43_200)) {
                    container.mainContext.insert(t)
                }
            }
        } else {
            let voorkeuren = Voorkeuren()
            let stem = Stem(aan: voorkeuren.stem)
            self.voorkeuren = voorkeuren
            _model = State(initialValue: SpelModel(stem: stem))
            _cricketModel = State(initialValue: CricketModel(stem: stem))
            _killerModel = State(initialValue: KillerModel(stem: stem))
            let toernooiModel = ToernooiModel()
            _toernooiModel = State(initialValue: toernooiModel)
            // Het echte netwerk wordt pas aangemaakt als een toernooi op meerdere borden begint of hervat wordt.
            let borden = BordenModel(opslag: .standard, toernooi: toernooiModel,
                                     maakLeider: { NetwerkLeider() }, maakDeelnemer: { NetwerkDeelnemer() })
            borden.hervat()
            _bordenModel = State(initialValue: borden)
            bordenProef = nil
            let opslagContainer = Opslag.openMetTerugval()
            container = opslagContainer
            // Viel het openen terug op alleen geheugen, dan blijft iCloud uit: anders overschrijft een bijna lege
            // opslag het enige exemplaar buiten de telefoon.
            let echt = opslagContainer.configurations.first?.isStoredInMemoryOnly != true
            opslagWerkt = echt
            let icloud = ICloudSync(opslag: Verwijderd.standaard, actief: echt)
            _icloud = State(initialValue: icloud)
            if echt { icloud.start(context: opslagContainer.mainContext) }
        }
    }

    var body: some Scene {
        WindowGroup {
            StartScherm(voorkeuren: voorkeuren)
                .environment(model)
                .environment(cricketModel)
                .environment(killerModel)
                .environment(toernooiModel)
                .environment(bordenModel)
                .environment(bordenBewaarder)
                .environment(icloud)
                .environment(\.opslagWerkt, opslagWerkt)
                .environment(\.locale, Opmaak.nl)
                .onChange(of: scenePhase) { _, nieuw in
                    if nieuw == .active {
                        Bewaren.probeerOpnieuw(container.mainContext)
                        icloud.appActief()
                    }
                    if nieuw == .background { icloud.appAchtergrond() }
                }
        }
        .modelContainer(container)
    }
}
