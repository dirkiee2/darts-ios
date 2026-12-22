import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Back-up en iCloud: je uitslagen meenemen naar een andere telefoon.
struct GegevensScherm: View {
    @Environment(\.modelContext) private var context
    @Environment(ICloudSync.self) private var sync
    @Environment(\.opslagWerkt) private var opslagWerkt
    @State private var exportURL: URL?
    @State private var exportMislukt = false
    @State private var bezigMetImport = false
    @State private var kiesBestand = false
    @State private var uitkomst: Gegevens.ImportUitkomst?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !opslagWerkt { GeenOpslagKaart() }
                icloudKaart
                    .disabled(!opslagWerkt)
                bestandKaart
                    .disabled(!opslagWerkt)
                if bezigMetImport { ProgressView().frame(maxWidth: .infinity) }
                if let uitkomst { uitkomstKaart(uitkomst) }
                if exportMislukt {
                    Text("Back-upbestand maken lukte niet.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                        .accessibilityIdentifier("exportMislukt")
                }
                Text("Bij een nieuwe iPhone gaan je uitslagen ook mee met de gewone iPhone-back-up.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
            .padding()
        }
        .dartsAchtergrond()
        .navigationTitle("Back-up en iCloud")
        .navigationBarTitleDisplayMode(.inline)
        .task { if opslagWerkt { await maakExport() } }
        .fileImporter(isPresented: $kiesBestand, allowedContentTypes: [.json]) { resultaat in
            leesBestand(resultaat)
        }
    }

    private var statusTekst: String? {
        opslagWerkt && sync.aan ? sync.status.tekst : ICloudStatus.uit.tekst
    }

    private var icloudKaart: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("Bewaar in iCloud", isOn: Binding(get: { opslagWerkt && sync.aan }, set: { sync.zetAan($0) }))
                .font(.headline)
                .accessibilityIdentifier("icloudSchakelaar")
            Text(opslagWerkt && sync.aan ? "Je uitslagen staan op al je apparaten met hetzelfde Apple Account."
                          : "Je uitslagen blijven alleen op deze iPhone.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let statusTekst {
                Label {
                    Text(statusTekst)
                } icon: {
                    Image(systemName: sync.status.icoon)
                        .foregroundStyle(sync.status.goed ? Color.accentColor : Color.secondary)
                }
                .font(.subheadline.weight(.medium))
                .accessibilityIdentifier("icloudStatus")
            }
        }
        .kaartStijl()
    }

    private var bestandKaart: some View {
        VStack(alignment: .leading, spacing: 12) {
            Bovenkop("Met een bestand")
            Text("Maak een back-upbestand om je uitslagen te bewaren of naar een andere telefoon te sturen.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            exportKnop
                .disabled(bezigMetImport)
            Button { kiesBestand = true } label: {
                Label("Zet een back-up terug", systemImage: "square.and.arrow.down")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .disabled(bezigMetImport)
            .accessibilityIdentifier("importKnop")
        }
        .kaartStijl()
    }

    @ViewBuilder
    private var exportKnop: some View {
        if let exportURL {
            ShareLink(item: exportURL) { exportLabel }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .tint(Color.knopGroen)
                .accessibilityIdentifier("exportKnop")
        } else {
            Button {} label: { exportLabel }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .tint(Color.knopGroen)
                .disabled(true)
                .accessibilityIdentifier("exportKnop")
        }
    }

    private var exportLabel: some View {
        Label("Maak een back-upbestand", systemImage: "square.and.arrow.up")
            .font(.headline)
            .frame(maxWidth: .infinity)
    }

    private func uitkomstKaart(_ u: Gegevens.ImportUitkomst) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: u.gelukt ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(u.gelukt ? Color.accentColor : Color.orange)
                .accessibilityHidden(true)
            Text(u.tekst)
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .kaartStijl()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("importMelding")
    }

    /// Schrijft het bestand klaar voor het deelblad. Het zware werk (coderen en schrijven) gebeurt niet op de hoofdlijn.
    private func maakExport() async {
        guard let backup = try? Gegevens.backup(context: context, opslag: Verwijderd.standaard) else {
            exportURL = nil
            exportMislukt = true
            return
        }
        let naam = "Darts back-up \(Opmaak.bestandsdatum(.now)).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(naam)
        let gelukt = await Task.detached(priority: .userInitiated) { () -> Bool in
            guard let data = try? BackupCodec.codeer(backup) else { return false }
            return (try? data.write(to: url, options: .atomic)) != nil
        }.value
        exportURL = gelukt ? url : nil
        exportMislukt = !gelukt
    }

    private func leesBestand(_ resultaat: Result<URL, Error>) {
        guard case .success(let url) = resultaat else {
            uitkomst = Gegevens.ImportUitkomst(tekst: "Dit bestand kon niet worden geopend.", gelukt: false)
            return
        }
        bezigMetImport = true
        uitkomst = nil
        Task {
            // Lezen en decoderen buiten de hoofdlijn; alleen het toepassen gebeurt hier.
            let gelezen = await Task.detached { BestandLezer.lees(url) }.value
            switch gelezen {
            case .backup(let bestand):
                uitkomst = Gegevens.importeerUitkomst(bestand, context: context, opslag: Verwijderd.standaard)
                if uitkomst?.gelukt == true { sync.gewijzigd() }
            case .nietGeopend:
                uitkomst = Gegevens.ImportUitkomst(tekst: "Dit bestand kon niet worden geopend.", gelukt: false)
            case .nieuweVersie:
                uitkomst = Gegevens.ImportUitkomst(tekst: "Deze back-up komt uit een nieuwere versie van Darts.",
                                                   gelukt: false)
            case .onleesbaar:
                uitkomst = Gegevens.ImportUitkomst(tekst: "Dit bestand is geen back-up van Darts.", gelukt: false)
            }
            bezigMetImport = false
            await maakExport()
        }
    }
}

/// Wat het lezen van een gekozen bestand opleverde.
private enum Gelezen: Sendable {
    case backup(Backup)
    case nietGeopend
    case nieuweVersie
    case onleesbaar
}

private enum BestandLezer {
    static func lees(_ url: URL) -> Gelezen {
        let toegang = url.startAccessingSecurityScopedResource()
        defer { if toegang { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return .nietGeopend }
        do {
            return .backup(try BackupCodec.decodeer(data))
        } catch BackupFout.andereVersie {
            return .nieuweVersie
        } catch {
            return .onleesbaar
        }
    }
}
