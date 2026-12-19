import SwiftUI
import UIKit

/// Blad "Meedoen met een toernooi": toont de toernooien in de buurt; een tik doet mee.
struct MeedoenScherm: View {
    @Environment(BordenModel.self) private var borden
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    /// Wordt aangeroepen als er gekozen is, vlak voor het blad sluit.
    let gekozen: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if borden.gevonden.isEmpty { leeg } else { lijst }
                    if borden.netwerkGeweigerd { toestemming }
                }
                .padding()
            }
            .dartsAchtergrond()
            .navigationTitle("Meedoen met een toernooi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuleer") { dismiss() }
                        .accessibilityIdentifier("annuleerMeedoen")
                }
            }
        }
        .onAppear { borden.zoek() }
        .onDisappear { borden.stopZoeken() }
    }

    private var lijst: some View {
        VStack(alignment: .leading, spacing: 12) {
            Bovenkop("Toernooien in de buurt")
            ForEach(Array(borden.gevonden.enumerated()), id: \.element.id) { i, g in
                Button { kies(g) } label: { rij(g) }
                    .buttonStyle(DrukStijl())
                    .tint(.primary)
                    .accessibilityIdentifier("gevondenToernooi\(i)")
            }
        }
    }

    private func rij(_ g: GevondenToernooi) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "trophy").font(.title2).foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 3) {
                Text(g.omschrijving).font(.headline).lineLimit(2)
                Text("Tik om mee te doen").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .kaartStijl()
        .contentShape(Rectangle())
    }

    private var leeg: some View {
        VStack(spacing: 14) {
            ProgressView()
            Text("Geen toernooi gevonden. Zorg dat de andere telefoon het toernooi open heeft en in de buurt is.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .accessibilityIdentifier("meedoenLeeg")
    }

    private var toestemming: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Geef Darts toegang tot het lokale netwerk in Instellingen → Privacy → Lokaal netwerk")
                .font(.subheadline)
            Button("Open Instellingen") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .accessibilityIdentifier("openInstellingen")
        }
        .kaartStijl()
        .accessibilityIdentifier("meedoenToestemming")
    }

    private func kies(_ g: GevondenToernooi) {
        borden.meedoen(g)
        gekozen()
        dismiss()
    }
}

/// Het blad "Meedoen" op het beginscherm; na een keuze opent daarna het toernooischerm.
struct MeedoenBlad: ViewModifier {
    @Binding var toon: Bool
    @Binding var naVenster: Bool
    let openToernooi: () -> Void

    func body(content: Content) -> some View {
        content.sheet(isPresented: $toon, onDismiss: {
            if naVenster {
                naVenster = false
                openToernooi()
            }
        }) {
            MeedoenScherm(gekozen: { naVenster = true })
        }
    }
}
