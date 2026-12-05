//
//  AvvisiScadenza.swift
//  Dispensa
//

import Foundation
import UserNotifications

/// Un riepilogo giornaliero di una dispensa: gli articoli che quel giorno entrano nel preavviso
/// e quelli che scadono. Si calcola senza toccare il sistema, così si può verificare nei test.
struct AvvisoScadenza: Equatable {
    let dispensa: UUID
    /// Giorno e ora in cui mostrare l'avviso.
    let data: Date
    let titolo: String
    let testo: String

    /// Unico per dispensa e giorno: riprogrammando, un avviso con lo stesso identificativo sostituisce il vecchio.
    var identificativo: String {
        let componenti = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: data)
        return "\(AvvisiScadenza.prefisso)\(dispensa.uuidString).\(componenti.year ?? 0)-\(componenti.month ?? 0)-\(componenti.day ?? 0)"
    }
}

enum AvvisiScadenza {
    /// Quanti giorni si programmano in anticipo (iOS tiene al massimo 64 avvisi in attesa).
    static let giorniProgrammati = 14
    static let massimoAvvisi = 64
    /// Gli avvisi di scadenza hanno identificativi che iniziano così (per toglierli senza toccare altri avvisi).
    static let prefisso = "scadenze."
    /// La chiave, nelle informazioni dell'avviso, con l'`id` della dispensa.
    static let chiaveDispensa = "dispensa"
    /// Quanti nomi elencare prima di "e altri N".
    static let nomiMassimi = 4

    /// I riepiloghi dei prossimi `giorniProgrammati` giorni, in ordine di data. `minuti`: l'ora dell'avviso
    /// in minuti dalla mezzanotte. Un giorno senza novità non ha avviso; se oggi l'ora è passata si parte da domani.
    static func calcola(
        dispense: [Dispensa],
        minuti: Int,
        oggi: Date = .now,
        calendario: Calendar = .current,
        locale: Locale = .current
    ) -> [AvvisoScadenza] {
        let inizio = calendario.startOfDay(for: oggi)
        var avvisi: [AvvisoScadenza] = []
        for dispensa in dispense {
            let preavviso = dispensa.giorniPreavviso
            // Gli articoli presenti con scadenza, per giorno di scadenza.
            var perGiorno: [Date: [Articolo]] = [:]
            for articolo in dispensa.articoli ?? [] where articolo.stato == .attivo {
                if let scadenza = articolo.dataScadenza {
                    perGiorno[calendario.startOfDay(for: scadenza), default: []].append(articolo)
                }
            }
            for scarto in 0..<giorniProgrammati {
                guard let giorno = calendario.date(byAdding: .day, value: scarto, to: inizio) else { continue }
                let data = ImpostazioniAvvisi.data(minuti: minuti, giorno: giorno, calendario: calendario)
                guard data > oggi else { continue }
                let scadonoOggi = perGiorno[giorno] ?? []
                // Con preavviso 0 entrare in scadenza e scadere sono lo stesso giorno: basta "Scade oggi".
                var entrano: [Articolo] = []
                if preavviso > 0, let fine = calendario.date(byAdding: .day, value: preavviso, to: giorno) {
                    entrano = perGiorno[fine] ?? []
                }
                guard !scadonoOggi.isEmpty || !entrano.isEmpty else { continue }
                avvisi.append(AvvisoScadenza(
                    dispensa: dispensa.id,
                    data: data,
                    titolo: titolo(dispensa: dispensa.nome, articoli: scadonoOggi.count + entrano.count),
                    testo: testo(scadonoOggi: scadonoOggi, entrano: entrano, preavviso: preavviso, locale: locale)
                ))
            }
        }
        return Array(avvisi.sorted { $0.data < $1.data }.prefix(massimoAvvisi))
    }

    static func titolo(dispensa: String, articoli: Int) -> String {
        articoli == 1
            ? String(localized: "\(dispensa): 1 articolo in scadenza")
            : String(localized: "\(dispensa): \(articoli) articoli in scadenza")
    }

    static func testo(scadonoOggi: [Articolo], entrano: [Articolo], preavviso: Int, locale: Locale) -> String {
        var frasi: [String] = []
        if !scadonoOggi.isEmpty {
            let nomi = elenco(scadonoOggi, locale: locale)
            frasi.append(scadonoOggi.count == 1
                ? String(localized: "Scade oggi: \(nomi).")
                : String(localized: "Scadono oggi: \(nomi)."))
        }
        if !entrano.isEmpty {
            let nomi = elenco(entrano, locale: locale)
            frasi.append(preavviso == 1
                ? String(localized: "Domani: \(nomi).")
                : String(localized: "Tra \(preavviso) giorni: \(nomi)."))
        }
        return frasi.joined(separator: " ")
    }

    /// "Latte, Yogurt e Gran Cereale ×2": le confezioni dello stesso prodotto sono una voce sola;
    /// oltre `nomiMassimi` voci, "… e altri 3".
    static func elenco(_ articoli: [Articolo], locale: Locale) -> String {
        let voci = RaggruppamentoArticoli.raggruppa(articoli)
            .map { gruppo in
                let nome = gruppo.articoli[0].nomeVisualizzato
                return gruppo.multiplo ? "\(nome) ×\(gruppo.confezioni)" : nome
            }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        var mostrate = voci
        if voci.count > nomiMassimi {
            mostrate = Array(voci.prefix(nomiMassimi - 1))
            mostrate.append(String(localized: "altri \(voci.count - mostrate.count)"))
        }
        return mostrate.formatted(.list(type: .and).locale(locale))
    }

    /// Toglie gli avvisi di scadenza programmati e, se gli avvisi sono attivi e permessi, li ricrea
    /// dai dati attuali. Si chiama all'apertura, al passaggio in secondo piano e cambiando le impostazioni.
    static func programma(dispense: [Dispensa]) async {
        let centro = UNUserNotificationCenter.current()
        let impostazioni = UserDefaults.standard
        let attivi = impostazioni.bool(forKey: ImpostazioniAvvisi.chiaveAttivi)
        let minuti = impostazioni.object(forKey: ImpostazioniAvvisi.chiaveOra) as? Int ?? ImpostazioniAvvisi.oraPredefinita
        // Calcolati subito, prima di qualunque attesa, con i dati di adesso.
        let avvisi = attivi ? calcola(dispense: dispense, minuti: minuti) : []

        let vecchi = await centro.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(prefisso) }
        centro.removePendingNotificationRequests(withIdentifiers: vecchi)
        guard attivi, await ImpostazioniAvvisi.permesso() == .concesso else { return }

        let calendario = Calendar.current
        for avviso in avvisi {
            let contenuto = UNMutableNotificationContent()
            contenuto.title = avviso.titolo
            contenuto.body = avviso.testo
            contenuto.sound = .default
            contenuto.threadIdentifier = avviso.dispensa.uuidString
            contenuto.userInfo = [chiaveDispensa: avviso.dispensa.uuidString]
            let quando = calendario.dateComponents([.year, .month, .day, .hour, .minute], from: avviso.data)
            let richiesta = UNNotificationRequest(
                identifier: avviso.identificativo,
                content: contenuto,
                trigger: UNCalendarNotificationTrigger(dateMatching: quando, repeats: false)
            )
            try? await centro.add(richiesta)
        }
    }
}
