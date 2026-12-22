import Foundation
import Observation
import SwiftData
import SwiftUI

/// Een wijziging die niet bewaard kon worden op een plek zonder eindscherm: het beginscherm meldt het.
@MainActor @Observable
final class BewaarMelding {
    static let gedeeld = BewaarMelding()
    var wacht = false
}

/// De ene plek voor het bewaren van uitslagen, zodat een mislukte save nooit stil voorbijgaat.
@MainActor
enum Bewaren {
    enum BijFout {
        /// Op een eindscherm: alleen deze wijziging terugdraaien; het potje blijft open en het scherm meldt het.
        case terugdraaien
        /// Zonder eindscherm: de wijziging blijft in de context staan, zodat een volgende save hem meeneemt.
        case wachten
    }

    /// Het echte bewaren. Alleen tests zetten hier een mislukkende functie neer.
    static var save: (ModelContext) throws -> Void = { try $0.save() }

    /// Bewaart; lukt dat, dan staat ook alles wat nog wachtte vast.
    private static func bewaar(_ context: ModelContext) throws {
        try save(context)
        BewaarMelding.gedeeld.wacht = false
    }

    /// Nog eens proberen wat bleef wachten (app weer actief, of de knop op het beginscherm).
    @discardableResult
    static func probeerOpnieuw(_ context: ModelContext) -> Bool {
        do {
            if context.hasChanges { try save(context) }
            // Niets meer te bewaren: ook als het intussen vanzelf is gelukt.
            BewaarMelding.gedeeld.wacht = false
            return true
        } catch {
            return false
        }
    }

    /// Voert `wijzig` uit en bewaart. `false` als dat niet lukte.
    @discardableResult
    static func voer(_ context: ModelContext, bijFout: BijFout, _ wijzig: () throws -> Void) -> Bool {
        do {
            switch bijFout {
            case .terugdraaien:
                try draaiTerugBijFout(context, wijzig)
            case .wachten:
                try wijzig()
                try bewaar(context)
            }
            return true
        } catch {
            if bijFout == .wachten { BewaarMelding.gedeeld.wacht = true }
            return false
        }
    }

    /// Gooit bij een fout, met alleen de eigen wijziging teruggedraaid. Wat al wachtte wordt eerst bewaard
    /// (lukt dat niet, dan gebeurt er niets), zodat de rollback dat nooit weggooit.
    static func draaiTerugBijFout(_ context: ModelContext, _ wijzig: () throws -> Void) throws {
        if context.hasChanges { try bewaar(context) }
        do {
            try wijzig()
            try bewaar(context)
        } catch {
            context.rollback()
            throw error
        }
    }
}

extension EnvironmentValues {
    /// `false` als de opslag niet open ging en alles alleen in het geheugen staat.
    @Entry var opslagWerkt: Bool = true
}
