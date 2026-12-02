//
//  CategorieChiuse.swift
//  Dispensa
//

import Foundation

/// Le sezioni chiuse della scheda Prodotti (una per categoria principale, più "Senza categoria").
/// Sono una preferenza del dispositivo, separata dalle viste salvate: si ricordano come testo
/// (gli `id` dei gruppi separati da virgole), con una chiave diversa per ogni dispensa.
struct CategorieChiuse: Equatable {
    private(set) var id: Set<String>

    init(testo: String) {
        id = Set(testo.split(separator: ",").map(String.init))
    }

    /// Il testo da salvare.
    var testo: String { id.sorted().joined(separator: ",") }

    func chiusa(_ gruppo: String) -> Bool { id.contains(gruppo) }

    /// Apre la sezione se è chiusa, la chiude se è aperta.
    mutating func cambia(_ gruppo: String) {
        if id.remove(gruppo) == nil {
            id.insert(gruppo)
        }
    }

    /// Chiude esattamente queste sezioni: così si dimenticano anche le categorie eliminate.
    mutating func chiudiTutte(_ gruppi: [String]) {
        id = Set(gruppi)
    }

    mutating func apriTutte() {
        id = []
    }

    /// La chiave delle preferenze per una dispensa.
    static func chiave(per dispensa: Dispensa) -> String {
        "categorieChiuse.\(dispensa.id.uuidString)"
    }
}
