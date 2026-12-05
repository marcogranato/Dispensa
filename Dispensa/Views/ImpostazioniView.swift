//
//  ImpostazioniView.swift
//  Dispensa
//

import SwiftUI
import SwiftData
#if os(iOS)
import UIKit
#endif

/// Impostazioni dell'app: gli avvisi di scadenza (di questo dispositivo) e i giorni di preavviso
/// (della dispensa aperta). Su iPhone e iPad si apre dal menu della dispensa, sul Mac nella finestra Impostazioni (⌘,).
struct ImpostazioniView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \Dispensa.nome) private var dispense: [Dispensa]
    @AppStorage("dispensaCorrente") private var idDispensaCorrente = ""
    @AppStorage(ImpostazioniAvvisi.chiaveAttivi) private var avvisiAttivi = false
    @AppStorage(ImpostazioniAvvisi.chiaveOra) private var oraAvvisi = ImpostazioniAvvisi.oraPredefinita
    @State private var permesso: ImpostazioniAvvisi.Permesso?

    /// La dispensa aperta (come in `RootView`).
    private var dispensa: Dispensa? {
        dispense.first { $0.id.uuidString == idDispensaCorrente } ?? dispense.first
    }

    var body: some View {
#if os(macOS)
        modulo
            .frame(width: 460)
            .fixedSize(horizontal: false, vertical: true)
#else
        NavigationStack {
            modulo
                .navigationTitle("Impostazioni")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Fine") { dismiss() }
                    }
                }
        }
#endif
    }

    private var modulo: some View {
        Form {
            sezioneAvvisi
            if let dispensa {
                SezionePreavviso(dispensa: dispensa)
            }
        }
        .formStyle(.grouped)
        .task { permesso = await ImpostazioniAvvisi.permesso() }
        .onChange(of: scenePhase) { _, fase in
            // Tornando dalle Impostazioni di sistema il permesso può essere cambiato.
            if fase == .active {
                Task { permesso = await ImpostazioniAvvisi.permesso() }
            }
        }
        // Cambiando un'impostazione gli avvisi programmati si rifanno subito.
        .onChange(of: avvisiAttivi) { riprogramma() }
        .onChange(of: oraAvvisi) { riprogramma() }
        .onChange(of: dispensa?.giorniPreavviso) { riprogramma() }
    }

    private var sezioneAvvisi: some View {
        Section {
            Toggle("Avvisi di scadenza", isOn: Binding(get: { avvisiAttivi }, set: cambiaAvvisi))
            if avvisiAttivi {
                DatePicker(
                    "Ora dell'avviso",
                    selection: Binding(
                        get: { ImpostazioniAvvisi.data(minuti: oraAvvisi) },
                        set: { oraAvvisi = ImpostazioniAvvisi.minuti(di: $0) }
                    ),
                    displayedComponents: .hourAndMinute
                )
            }
            if permesso == .negato {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Gli avvisi di Dispensa sono disattivati nelle impostazioni di sistema.", systemImage: "bell.slash")
                        .foregroundStyle(.secondary)
                    Button("Apri le impostazioni di sistema", action: apriImpostazioniDiSistema)
                }
            }
        } header: {
            Text("Avvisi")
        } footer: {
            Text("Un riepilogo al giorno, all'ora scelta, quando degli articoli entrano in scadenza o scadono. Vale per questo dispositivo.")
        }
    }

    private func riprogramma() {
        Task { await AvvisiScadenza.programma(dispense: dispense) }
    }

    /// Accendendo gli avvisi si chiede il permesso; se il sistema lo nega restano spenti.
    private func cambiaAvvisi(_ attivi: Bool) {
        guard attivi else {
            avvisiAttivi = false
            return
        }
        Task {
            let concesso = await ImpostazioniAvvisi.chiediPermesso()
            avvisiAttivi = concesso
            permesso = await ImpostazioniAvvisi.permesso()
        }
    }

    private func apriImpostazioniDiSistema() {
#if os(iOS)
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            openURL(url)
        }
#else
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            openURL(url)
        }
#endif
    }
}

/// I giorni di preavviso della dispensa: cambiano il colore arancione, il filtro "In scadenza" e gli avvisi.
private struct SezionePreavviso: View {
    @Bindable var dispensa: Dispensa

    private var testoGiorni: String {
        switch dispensa.giorniPreavviso {
        case 0: String(localized: "Solo il giorno stesso")
        case 1: String(localized: "1 giorno prima")
        case let giorni: String(localized: "\(giorni) giorni prima")
        }
    }

    var body: some View {
        Section {
            Stepper(value: $dispensa.giorniPreavviso, in: StatoScadenza.intervalloPreavviso) {
                LabeledContent("In scadenza", value: testoGiorni)
            }
        } header: {
            Text("Dispensa «\(dispensa.nome)»")
        } footer: {
            Text("Un articolo è in scadenza (arancione) quando mancano questi giorni o meno. Vale per tutta la dispensa.")
        }
    }
}

#Preview {
    ImpostazioniView()
        .modelContainer(.anteprima)
}
