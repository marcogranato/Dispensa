//
//  ElencoProdottiView.swift
//  Dispensa
//

import SwiftUI
import SwiftData

/// Catalogo dei prodotti di una dispensa diviso per categoria, con ricerca, filtri e ordinamento.
struct ElencoProdottiView: View {
    @Environment(\.apriNellaPila) private var apri
    let dispensa: Dispensa

    @State private var ricerca = ""
    @State private var stato: StatoProdotti
    @State private var mostraNuovoProdotto = false
    @State private var prodottoInModifica: Prodotto?
    @State private var prodottoDaEliminare: Prodotto?
    /// Le categorie chiuse (`CategorieChiuse`), ricordate sul dispositivo per questa dispensa.
    @AppStorage private var testoChiuse: String

    init(dispensa: Dispensa) {
        self.dispensa = dispensa
        // L'elenco si apre con la vista predefinita, se c'è.
        _stato = State(initialValue: StatoProdotti.prodotti.conPredefinita(in: dispensa))
        _testoChiuse = AppStorage(wrappedValue: "", CategorieChiuse.chiave(per: dispensa))
    }

    private var chiuse: CategorieChiuse {
        get { CategorieChiuse(testo: testoChiuse) }
        nonmutating set { testoChiuse = newValue.testo }
    }

    /// Mentre si cerca o si filtra le categorie sono tutte aperte, così nessun risultato resta nascosto.
    private var tutteAperte: Bool {
        !stato.filtro.vuoto || !ricerca.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        // Ricerca e raggruppamento in Services/RicercaProdotti.swift, filtri in FiltriProdotti.swift,
        // ordine in OrdinamentoElenchi.swift.
        let gruppi = dispensa.gruppiDiProdotti(cercando: ricerca, filtro: stato.filtro, ordine: stato.ordine)
        List {
            if stato.mostraRiga, !gruppi.isEmpty {
                RigaFiltriAttivi(stato: $stato, dispensa: dispensa)
            }
            ForEach(gruppi) { gruppo in
                let chiusa = !tutteAperte && chiuse.chiusa(gruppo.id)
                Section {
                    if !chiusa {
                        ForEach(gruppo.prodotti) { prodotto in
                            riga(prodotto)
                        }
                    }
                } header: {
                    intestazione(gruppo, chiusa: chiusa)
                }
            }
        }
        .navigationTitle("Prodotti")
        .menuVista($stato, dispensa: dispensa) {
            FiltriProdottiView(dispensa: dispensa, filtro: $stato.filtro)
        } altreVoci: {
            if !tutteAperte, gruppi.count > 1 {
                Button("Apri tutte le categorie", systemImage: "chevron.down.2") {
                    withAnimation { chiuse.apriTutte() }
                }
                .disabled(chiuse.id.isEmpty)
                Button("Chiudi tutte le categorie", systemImage: "chevron.up.2") {
                    withAnimation { chiuse.chiudiTutte(gruppi.map(\.id)) }
                }
            }
        }
        .searchable(text: $ricerca, prompt: Text("Nome, marca, categoria, #etichetta o codice"))
        .overlay {
            if dispensa.prodotti?.isEmpty ?? true {
                ContentUnavailableView {
                    Label("Nessun prodotto", systemImage: "carrot")
                } description: {
                    Text("I prodotti sono le schede riutilizzabili (nome, marca, confezione) degli articoli che metti in dispensa.")
                } actions: {
                    Button("Aggiungi un prodotto") { mostraNuovoProdotto = true }
                        .buttonStyle(.borderedProminent)
                }
            } else if gruppi.isEmpty {
                if stato.filtro.vuoto || !ricerca.trimmingCharacters(in: .whitespaces).isEmpty {
                    ContentUnavailableView.search(text: ricerca)
                } else {
                    NessunRisultatoConFiltri(titolo: "Nessun prodotto con questi filtri", stato: $stato, dispensa: dispensa)
                }
            }
        }
        .toolbar {
#if os(macOS)
            ToolbarItem {
                pulsanteCategorie
            }
            ToolbarItem {
                pulsanteEtichette
            }
#else
            // Su iPhone la barra non ha posto per tutti i pulsanti: "Filtri" e "+" finirebbero in "Altro".
            ToolbarItem {
                Menu("Categorie ed etichette", systemImage: "list.bullet.indent") {
                    pulsanteCategorie
                    pulsanteEtichette
                }
            }
#endif
            ToolbarItem(placement: .primaryAction) {
                Button("Nuovo prodotto", systemImage: "plus") { mostraNuovoProdotto = true }
            }
        }
        .sheet(isPresented: $mostraNuovoProdotto) {
            ProdottoFormView(dispensa: dispensa)
        }
        .sheet(item: $prodottoInModifica) { prodotto in
            ProdottoFormView(dispensa: dispensa, prodotto: prodotto)
        }
        .eliminazioneProdotto($prodottoDaEliminare)
    }

    private var pulsanteCategorie: some View {
        Button("Categorie", systemImage: "list.bullet.indent") { apri?(ElencoCategorie(dispensa: dispensa)) }
    }

    private var pulsanteEtichette: some View {
        Button("Etichette", systemImage: "number") { apri?(ElencoEtichette(dispensa: dispensa)) }
    }

    /// Titolo della sezione: emoji e nome della categoria principale, o "Senza categoria".
    /// Un tocco apre o chiude la sezione; chiusa, mostra quanti prodotti contiene.
    /// Mentre si cerca o si filtra è solo un titolo (le sezioni sono tutte aperte).
    @ViewBuilder
    private func intestazione(_ gruppo: GruppoProdotti, chiusa: Bool) -> some View {
        if tutteAperte {
            titolo(gruppo.categoria)
        } else {
            Button {
                withAnimation { chiuse.cambia(gruppo.id) }
            } label: {
                HStack(spacing: 6) {
                    titolo(gruppo.categoria)
                    if chiusa {
                        Text("· \(gruppo.prodotti.count)")
                            .monospacedDigit()
                    }
                    Spacer()
                    Image(systemName: "chevron.down")
                        .rotationEffect(.degrees(chiusa ? -90 : 0))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(chiusa ? Text("Chiusa, \(gruppo.prodotti.count) prodotti") : Text("Aperta"))
            .accessibilityHint(chiusa ? Text("Mostra i prodotti") : Text("Nasconde i prodotti"))
        }
    }

    private func titolo(_ categoria: Categoria?) -> some View {
        HStack(spacing: 6) {
            if let categoria {
                if let emoji = categoria.iconaEffettiva {
                    Text(emoji)
                        .accessibilityHidden(true)
                }
                Text(categoria.nome)
            } else {
                Text("Senza categoria")
            }
        }
    }

    private func riga(_ prodotto: Prodotto) -> some View {
        let presenti = prodotto.numeroArticoliPresenti
        let dettagli = [
            prodotto.marca,
            // La sezione dice già la categoria principale: qui serve solo la parte sotto.
            prodotto.percorsoSottocategoria,
            Formattazione.confezione(
                parti: prodotto.partiPerConfezione,
                quantitaPerParte: prodotto.quantitaPerParte,
                unita: prodotto.unita
            ),
        ].compactMap { $0 }

        // Il click apre la scheda del prodotto; la modifica è nel menu contestuale o nella scheda.
        return RigaNavigabile(valore: prodotto) {
            HStack(spacing: 12) {
                IconaProdottoView(icona: prodotto.iconaEffettiva, miniatura: prodotto.miniatura)
                VStack(alignment: .leading) {
                    Text(prodotto.nome)
                        .foregroundStyle(.primary)
                    if !dettagli.isEmpty {
                        Text(dettagli.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    let etichette = prodotto.etichetteOrdinate
                    if !etichette.isEmpty {
                        GettoniEtichetteView(etichette: etichette)
                    }
                }
                Spacer()
                Text(presenti, format: .number)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .accessibilityLabel(Text("Articoli presenti: \(presenti)"))
            }
        }
        .contextMenu {
            pulsanteModifica(prodotto)
            pulsanteElimina(prodotto)
        }
        .swipeActions {
            pulsanteElimina(prodotto)
            pulsanteModifica(prodotto)
        }
    }

    private func pulsanteModifica(_ prodotto: Prodotto) -> some View {
        Button("Modifica", systemImage: "pencil") { prodottoInModifica = prodotto }
            .tint(.accentColor)
    }

    private func pulsanteElimina(_ prodotto: Prodotto) -> some View {
        Button("Elimina", systemImage: "trash", role: .destructive) { prodottoDaEliminare = prodotto }
    }
}

#Preview {
    let dispensa = try! ModelContainer.anteprima.mainContext.fetch(FetchDescriptor<Dispensa>(sortBy: [SortDescriptor(\.nome)])).first!
    PilaDiNavigazione {
        ElencoProdottiView(dispensa: dispensa)
    }
    .modelContainer(.anteprima)
}
