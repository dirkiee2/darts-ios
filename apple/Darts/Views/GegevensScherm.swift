import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Back-up en iCloud: je uitslagen meenemen naar een andere telefoon.
struct GegevensScherm: View {
    @Environment(\.modelContext) private var context
    @AppStorage("darts.icloud") private var icloud = true
    /// Task 3 geeft hier de echte waarde van iCloud door; tot dan staat er de rustige uitleg.
    var status: ICloudStatus = .nietIngelogd
    @State private var exportURL: URL?
    @State private var kiesBestand = false
    @State private var uitkomst: Gegevens.ImportUitkomst?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                icloudKaart
                bestandKaart
                if let uitkomst { uitkomstKaart(uitkomst) }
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
        .task { await maakExport() }
        .fileImporter(isPresented: $kiesBestand, allowedContentTypes: [.json]) { resultaat in
            leesBestand(resultaat)
        }
    }

    private var statusTekst: String? {
        icloud ? status.tekst : ICloudStatus.uit.tekst
    }

    private var icloudKaart: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("Bewaar in iCloud", isOn: $icloud)
                .font(.headline)
                .accessibilityIdentifier("icloudSchakelaar")
            Text("Je uitslagen staan op al je apparaten met hetzelfde Apple ID.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let statusTekst {
                Text(statusTekst)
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
            Button { kiesBestand = true } label: {
                Label("Zet een back-up terug", systemImage: "square.and.arrow.down")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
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
        let backup = Gegevens.backup(context: context, opslag: Verwijderd.standaard)
        let naam = "Darts back-up \(Opmaak.bestandsdatum(.now)).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(naam)
        let gelukt = await Task.detached(priority: .userInitiated) { () -> Bool in
            guard let data = try? BackupCodec.codeer(backup) else { return false }
            return (try? data.write(to: url, options: .atomic)) != nil
        }.value
        exportURL = gelukt ? url : nil
    }

    private func leesBestand(_ resultaat: Result<URL, Error>) {
        guard case .success(let url) = resultaat else {
            uitkomst = Gegevens.ImportUitkomst(tekst: "Dit bestand is geen back-up van Darts.", gelukt: false)
            return
        }
        let toegang = url.startAccessingSecurityScopedResource()
        defer { if toegang { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else {
            uitkomst = Gegevens.ImportUitkomst(tekst: "Dit bestand is geen back-up van Darts.", gelukt: false)
            return
        }
        uitkomst = Gegevens.importeerUitkomst(data, context: context, opslag: Verwijderd.standaard)
        Task { await maakExport() }
    }
}
