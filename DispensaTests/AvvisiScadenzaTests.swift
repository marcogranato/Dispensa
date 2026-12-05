//
//  AvvisiScadenzaTests.swift
//  DispensaTests
//

import Foundation
import SwiftData
import Testing
@testable import Dispensa

@MainActor
struct AvvisiScadenzaTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let dispensa: Dispensa
    let frigo: Struttura
    let calendario = Calendar(identifier: .gregorian)
    let italiano = Locale(identifier: "it_IT")
    /// Un "oggi" fisso, alle 8: l'avviso delle 9 di oggi è ancora da mostrare.
    let oggi: Date
    let nove = 9 * 60

    init() throws {
        container = try creaContainerDiTest()
        dispensa = Dispensa(nome: "Casa")
        frigo = Struttura(nome: "Frigo", tipo: .frigorifero)
        container.mainContext.insert(dispensa)
        container.mainContext.insert(frigo)
        frigo.dispensa = dispensa
        oggi = calendario.date(from: DateComponents(year: 2026, month: 11, day: 8, hour: 8))!
    }

    private func giorno(_ scarto: Int) -> Date {
        calendario.date(byAdding: .day, value: scarto, to: calendario.startOfDay(for: oggi))!
    }

    @discardableResult
    private func articolo(_ prodotto: Prodotto, scade scarto: Int?) -> Articolo {
        let articolo = Articolo()
        context.insert(articolo)
        articolo.prodotto = prodotto
        articolo.struttura = frigo
        articolo.dispensa = dispensa
        articolo.dataScadenza = scarto.map { giorno($0).addingTimeInterval(3600 * 12) }
        return articolo
    }

    private func prodotto(_ nome: String) -> Prodotto {
        let prodotto = Prodotto(nome: nome)
        context.insert(prodotto)
        prodotto.dispensa = dispensa
        return prodotto
    }

    private func calcola(oggi: Date? = nil) -> [AvvisoScadenza] {
        AvvisiScadenza.calcola(dispense: [dispensa], minuti: nove, oggi: oggi ?? self.oggi, calendario: calendario, locale: italiano)
    }

    @Test func unAvvisoQuandoEntraNelPreavvisoEUnoQuandoScade() {
        articolo(prodotto("Latte"), scade: 5)
        let avvisi = calcola()
        // Preavviso 3: avviso al giorno 2 ("tra 3 giorni") e al giorno 5 ("scade oggi").
        #expect(avvisi.map(\.data) == [giorno(2), giorno(5)].map { $0.addingTimeInterval(9 * 3600) })
        #expect(avvisi[0].titolo == "Casa: 1 articolo in scadenza")
        #expect(avvisi[0].testo == "Tra 3 giorni: Latte.")
        #expect(avvisi[1].testo == "Scade oggi: Latte.")
        #expect(avvisi.allSatisfy { $0.dispensa == dispensa.id })
    }

    @Test func unSoloRiepilogoAlGiorno() {
        articolo(prodotto("Latte"), scade: 1)
        let cereali = prodotto("Gran Cereale")
        articolo(cereali, scade: 4)
        articolo(cereali, scade: 4)
        articolo(prodotto("Yogurt"), scade: 4)
        // Giorno 1: scade il latte ed entrano in preavviso cereali e yogurt.
        let avviso = calcola().first { $0.data == giorno(1).addingTimeInterval(9 * 3600) }
        #expect(avviso?.titolo == "Casa: 4 articoli in scadenza")
        #expect(avviso?.testo == "Scade oggi: Latte. Tra 3 giorni: Gran Cereale ×2 e Yogurt.")
    }

    @Test func nienteAvvisoNeiGiorniSenzaNovita() {
        articolo(prodotto("Pasta"), scade: nil)
        articolo(prodotto("Riso"), scade: 40)
        #expect(calcola().isEmpty)
    }

    @Test func conPreavvisoZeroSoloScadeOggi() {
        dispensa.giorniPreavviso = 0
        articolo(prodotto("Latte"), scade: 2)
        let avvisi = calcola()
        #expect(avvisi.count == 1)
        #expect(avvisi.first?.testo == "Scade oggi: Latte.")
    }

    @Test func conPreavvisoUnoDiceDomani() {
        dispensa.giorniPreavviso = 1
        articolo(prodotto("Latte"), scade: 2)
        #expect(calcola().first?.testo == "Domani: Latte.")
    }

    @Test func seLOraEPassataSiParteDaDomani() {
        articolo(prodotto("Latte"), scade: 0)
        articolo(prodotto("Yogurt"), scade: 1)
        // Alle 8: oggi scade il latte, domani lo yogurt.
        #expect(calcola().map(\.testo) == ["Scade oggi: Latte.", "Scade oggi: Yogurt."])
        // Alle 10 l'avviso delle 9 di oggi è passato: resta quello di domani.
        let dopoLeNove = calendario.date(byAdding: .hour, value: 2, to: oggi)!
        #expect(calcola(oggi: dopoLeNove).map(\.data) == [giorno(1).addingTimeInterval(9 * 3600)])
    }

    @Test func soloArticoliPresentiEntroIQuattordiciGiorni() {
        let latte = articolo(prodotto("Latte"), scade: 5)
        latte.dataUscita = oggi
        latte.partiRimaste = 0
        latte.stato = .consumato
        articolo(prodotto("Yogurt"), scade: AvvisiScadenza.giorniProgrammati + 3)
        // Lo yogurt entra in preavviso proprio al giorno 14, che non si programma ancora.
        #expect(calcola().isEmpty)
    }

    @Test func troppiNomiSiAccorciano() {
        for nome in ["A", "B", "C", "D", "E", "F"] {
            articolo(prodotto(nome), scade: 0)
        }
        #expect(calcola().first?.testo == "Scadono oggi: A, B, C e altri 3.")
    }

    @Test func identificativoPerDispensaEGiorno() {
        articolo(prodotto("Latte"), scade: 5)
        let avvisi = calcola()
        #expect(Set(avvisi.map(\.identificativo)).count == avvisi.count)
        #expect(avvisi.allSatisfy { $0.identificativo.hasPrefix(AvvisiScadenza.prefisso + dispensa.id.uuidString) })
    }
}
