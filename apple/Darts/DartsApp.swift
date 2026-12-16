import SwiftUI
import SwiftData

@main
struct DartsApp: App {
    @State private var model: SpelModel
    @State private var cricketModel: CricketModel
    @State private var killerModel: KillerModel
    @State private var toernooiModel: ToernooiModel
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
            if Proef.isBotModus(modus) {
                model.wachtijd = .seconds(3600)
                model.zichttijd = .seconds(3600)
            }
            let botWacht = UserDefaults.standard.integer(forKey: "dartsBotWacht")
            if botWacht > 0 { model.wachtijd = .milliseconds(botWacht) }
            model.zet(Proef.spel(modus))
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
            // swiftlint:disable:next force_try
            container = try! Opslag.inGeheugen()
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
            _toernooiModel = State(initialValue: ToernooiModel())
            container = Opslag.openMetTerugval()
        }
    }

    var body: some Scene {
        WindowGroup {
            StartScherm(voorkeuren: voorkeuren)
                .environment(model)
                .environment(cricketModel)
                .environment(killerModel)
                .environment(toernooiModel)
                .environment(\.locale, Opmaak.nl)
        }
        .modelContainer(container)
    }
}
