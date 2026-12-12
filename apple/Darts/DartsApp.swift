import SwiftUI
import SwiftData

@main
struct DartsApp: App {
    @State private var model: SpelModel
    @State private var cricketModel: CricketModel
    @State private var toernooiModel: ToernooiModel
    private let voorkeuren: Voorkeuren
    private let container: ModelContainer

    init() {
        if let modus = Proef.modus {
            let opslag = Proef.opslag()
            voorkeuren = Voorkeuren(opslag: opslag)
            let model = SpelModel(opslag: opslag)
            let toernooiModel = ToernooiModel(opslag: opslag)
            if let t = Proef.toernooi(modus) { toernooiModel.begin(t) }
            _toernooiModel = State(initialValue: toernooiModel)
            if Proef.isBotModus(modus) {
                model.wachtijd = .seconds(3600)
                model.zichttijd = .seconds(3600)
            }
            let botWacht = UserDefaults.standard.integer(forKey: "dartsBotWacht")
            if botWacht > 0 { model.wachtijd = .milliseconds(botWacht) }
            model.zet(Proef.spel(modus))
            if modus == "bot" || modus == "bot-uitgooi" { model.toonBotBeurt(pijlen: Proef.botBeurt, score: 85) }
            _model = State(initialValue: model)
            let cricketModel = CricketModel(opslag: opslag)
            cricketModel.zet(Proef.cricket(modus))
            let keer = UserDefaults.standard.integer(forKey: "dartsKeer")
            if (2...3).contains(keer) { cricketModel.keer = keer }
            _cricketModel = State(initialValue: cricketModel)
            // swiftlint:disable:next force_try
            container = try! ModelContainer(for: Uitslag.self, ToernooiUitslag.self, OefenUitslag.self,
                                            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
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
            _toernooiModel = State(initialValue: ToernooiModel())
            do {
                container = try ModelContainer(for: Uitslag.self, ToernooiUitslag.self, OefenUitslag.self)
            } catch {
                // Kan de opslag niet openen: liever zonder bewaren spelen dan niet starten.
                // swiftlint:disable:next force_try
                container = try! ModelContainer(for: Uitslag.self, ToernooiUitslag.self, OefenUitslag.self,
                                                configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            StartScherm(voorkeuren: voorkeuren)
                .environment(model)
                .environment(cricketModel)
                .environment(toernooiModel)
                .environment(\.locale, Opmaak.nl)
        }
        .modelContainer(container)
    }
}
