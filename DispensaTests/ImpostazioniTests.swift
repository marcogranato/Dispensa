//
//  ImpostazioniTests.swift
//  DispensaTests
//

import Foundation
import SwiftData
import Testing
@testable import Dispensa

@MainActor
struct ImpostazioniTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let calendario = Calendar(identifier: .gregorian)

    init() throws {
        container = try creaContainerDiTest()
    }

    private func giorno(_ giorno: Int, ora: Int = 1) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: 11, day: giorno, hour: ora))!
    }

    @Test func ilPreavvisoEQuelloDellaDispensa() {
        let dispensa = Dispensa(nome: "Casa")
        let frigo = Struttura(nome: "Frigo", tipo: .frigorifero)
        let articolo = Articolo()
        context.insert(dispensa)
        context.insert(frigo)
        context.insert(articolo)
        frigo.dispensa = dispensa
        articolo.struttura = frigo
        articolo.dispensa = dispensa
        let oggi = giorno(8, ora: 23)
        articolo.dataScadenza = giorno(13)

        #expect(dispensa.giorniPreavviso == StatoScadenza.preavvisoPredefinito)
        #expect(articolo.statoScadenza(oggi: oggi, calendario: calendario) == .valido)
        dispensa.giorniPreavviso = 5
        #expect(articolo.statoScadenza(oggi: oggi, calendario: calendario) == .inScadenza)
        dispensa.giorniPreavviso = 0
        articolo.dataScadenza = giorno(9)
        #expect(articolo.statoScadenza(oggi: oggi, calendario: calendario) == .valido)
        articolo.dataScadenza = giorno(8)
        #expect(articolo.statoScadenza(oggi: oggi, calendario: calendario) == .inScadenza)
    }

    @Test func senzaDispensaValeIlPredefinito() {
        let articolo = Articolo()
        let oggi = giorno(8)
        articolo.dataScadenza = giorno(8 + StatoScadenza.preavvisoPredefinito)
        #expect(articolo.statoScadenza(oggi: oggi, calendario: calendario) == .inScadenza)
        // Un preavviso esplicito vince su quello della dispensa.
        #expect(articolo.statoScadenza(oggi: oggi, calendario: calendario, preavviso: 1) == .valido)
    }

    @Test func lOraSiSalvaInMinuti() {
        let data = ImpostazioniAvvisi.data(minuti: 9 * 60 + 30, giorno: giorno(8, ora: 15), calendario: calendario)
        #expect(calendario.component(.hour, from: data) == 9)
        #expect(calendario.component(.minute, from: data) == 30)
        #expect(calendario.isDate(data, inSameDayAs: giorno(8)))
        #expect(ImpostazioniAvvisi.minuti(di: data, calendario: calendario) == 570)
    }
}
