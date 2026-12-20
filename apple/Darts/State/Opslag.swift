import Foundation
import SwiftData

/// Eén plek waar de bewaarde gegevens worden geopend, voor de app én voor de migratietest.
enum Opslag {
    /// Alle bewaarde soorten gegevens. Een nieuw `@Model` hoort hier ook bij.
    static var modellen: [any PersistentModel.Type] { [Uitslag.self, ToernooiUitslag.self, OefenUitslag.self] }

    static var schema: Schema { Schema(modellen) }

    // Altijd `cloudKitDatabase: .none`: de app heeft een iCloud-container (voor het back-upbestand in iCloud Drive),
    // en zonder deze regel zet SwiftData zelf CloudKit-sync aan. Dat weigert onze modellen en dan opent niets meer.

    /// Opent de opslag. Zonder `url` is dat de gewone plek van de app; mislukt het, dan volgt een fout.
    static func open(url: URL? = nil) throws -> ModelContainer {
        let instelling = url.map { ModelConfiguration(schema: schema, url: $0, cloudKitDatabase: .none) }
            ?? ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: instelling)
    }

    /// Alleen in het geheugen: voor de proefmodus en als terugval.
    static func inGeheugen() throws -> ModelContainer {
        try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true,
                                                                           cloudKitDatabase: .none))
    }

    /// Voor de app: lukt het openen niet, dan liever spelen zonder bewaren dan niet starten.
    static func openMetTerugval(url: URL? = nil) -> ModelContainer {
        do {
            return try open(url: url)
        } catch {
            // swiftlint:disable:next force_try
            return try! inGeheugen()
        }
    }
}
