//
//  CategorieChiuseTests.swift
//  DispensaTests
//

import Testing
@testable import Dispensa

@MainActor
struct CategorieChiuseTests {
    @Test func siApronoESiChiudono() {
        var chiuse = CategorieChiuse(testo: "")
        #expect(!chiuse.chiusa("bevande"))
        chiuse.cambia("bevande")
        #expect(chiuse.chiusa("bevande"))
        chiuse.cambia("bevande")
        #expect(!chiuse.chiusa("bevande"))
    }

    @Test func siRicordanoComeTesto() {
        var chiuse = CategorieChiuse(testo: "")
        chiuse.cambia("b")
        chiuse.cambia("senza-categoria")
        let riletto = CategorieChiuse(testo: chiuse.testo)
        #expect(riletto == chiuse)
        #expect(riletto.chiusa("b") && riletto.chiusa("senza-categoria"))
    }

    @Test func tutteInsieme() {
        var chiuse = CategorieChiuse(testo: "vecchia")
        // "Chiudi tutte" dimentica le sezioni che non ci sono più (es. una categoria eliminata).
        chiuse.chiudiTutte(["a", "b"])
        #expect(chiuse.id == ["a", "b"])
        chiuse.apriTutte()
        #expect(chiuse.id.isEmpty)
        #expect(chiuse.testo.isEmpty)
    }

    @Test func ogniDispensaHaLaSuaChiave() {
        let casa = Dispensa(nome: "Casa")
        let mare = Dispensa(nome: "Mare")
        #expect(CategorieChiuse.chiave(per: casa) != CategorieChiuse.chiave(per: mare))
    }
}
