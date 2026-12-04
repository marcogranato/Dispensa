//
//  ImpostazioniAvvisi.swift
//  Dispensa
//

import Foundation
import UserNotifications

/// Le impostazioni degli avvisi di scadenza che valgono per il dispositivo (non per la dispensa):
/// avvisi attivi e ora del riepilogo, salvati nelle preferenze dell'app (`@AppStorage`).
enum ImpostazioniAvvisi {
    static let chiaveAttivi = "avvisiAttivi"
    /// L'ora del riepilogo, in minuti dalla mezzanotte.
    static let chiaveOra = "oraAvvisi"
    /// 9:00.
    static let oraPredefinita = 9 * 60

    /// Il giorno di `riferimento` all'ora salvata (per il selettore dell'ora).
    static func data(minuti: Int, giorno riferimento: Date = .now, calendario: Calendar = .current) -> Date {
        let inizio = calendario.startOfDay(for: riferimento)
        return calendario.date(bySettingHour: minuti / 60, minute: minuti % 60, second: 0, of: inizio) ?? inizio
    }

    /// I minuti dalla mezzanotte di un'ora scelta.
    static func minuti(di data: Date, calendario: Calendar = .current) -> Int {
        let componenti = calendario.dateComponents([.hour, .minute], from: data)
        return (componenti.hour ?? 0) * 60 + (componenti.minute ?? 0)
    }

    /// Se il sistema permette all'app di mostrare avvisi.
    enum Permesso {
        case daChiedere
        case concesso
        case negato
    }

    static func permesso() async -> Permesso {
        let impostazioni = await UNUserNotificationCenter.current().notificationSettings()
        switch impostazioni.authorizationStatus {
        case .notDetermined: return .daChiedere
        case .denied: return .negato
        default: return .concesso
        }
    }

    /// Chiede il permesso (solo la prima volta il sistema mostra la domanda). Restituisce se è concesso.
    static func chiediPermesso() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }
}
