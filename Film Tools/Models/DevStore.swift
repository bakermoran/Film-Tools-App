import Foundation
import Observation

/// A film that has development data. Built from the recipes, so it needn't be in the reciprocity database.
struct DevFilm: Identifiable, Hashable {
    var brand: String
    var stock: String
    var iso: Int
    var hasCustom: Bool
    var hasCommunity: Bool

    var id: String { "\(brand)|\(stock)" }
    var name: String { "\(brand) \(stock)" }
}

struct DevFilmGroup: Identifiable {
    let brand: String
    let films: [DevFilm]
    var id: String { brand }
}

/// The bundled developing database plus the user's own recipes and developers. Mirrors `FilmStore`.
@Observable
final class DevStore {
    private(set) var bundledDevelopers: [Developer] = []
    private(set) var bundledRecipes: [DevRecipe] = []
    private(set) var customDevelopers: [Developer] = []
    private(set) var customRecipes: [DevRecipe] = []
    private(set) var curves: [TempCurve] = []
    private(set) var agitations: [AgitationPattern] = []
    private(set) var processes: [ColorProcess] = []
    private(set) var loadError: String?

    @ObservationIgnored private let customRecipesURL: URL
    @ObservationIgnored private let customDevelopersURL: URL

    struct Bundled {
        var developers: Data?
        var recipes: Data?
        var curves: Data?
        var agitation: Data?
        var processes: Data?
    }

    static let defaultCustomRecipesURL = URL.documentsDirectory.appending(path: "custom-dev-times.json")
    static let defaultCustomDevelopersURL = URL.documentsDirectory.appending(path: "custom-developers.json")

    static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }

    static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    init(bundled: Bundled,
         customRecipesURL: URL = DevStore.defaultCustomRecipesURL,
         customDevelopersURL: URL = DevStore.defaultCustomDevelopersURL) {
        self.customRecipesURL = customRecipesURL
        self.customDevelopersURL = customDevelopersURL

        let decoder = Self.decoder
        func load<T: Decodable>(_ data: Data?, _ name: String) -> [T] {
            guard let data else { return [] }
            do {
                return try decoder.decode([T].self, from: data)
            } catch {
                loadError = String(localized: "Couldn't read the developing database (\(name)): \(error.localizedDescription)")
                return []
            }
        }
        bundledDevelopers = load(bundled.developers, "developers")
        bundledRecipes = load(bundled.recipes, "dev-times")
        curves = load(bundled.curves, "temp-curves")
        agitations = load(bundled.agitation, "agitation")
        processes = load(bundled.processes, "processes")

        if let data = try? Data(contentsOf: customDevelopersURL),
           let developers = try? decoder.decode([Developer].self, from: data) {
            customDevelopers = developers.map { var d = $0; d.isCustom = true; return d }
        }
        if let data = try? Data(contentsOf: customRecipesURL),
           let recipes = try? decoder.decode([DevRecipe].self, from: data) {
            customRecipes = recipes.map { var r = $0; r.isCustom = true; return r }
        }
    }

    convenience init(bundle: Bundle = .main) {
        func data(_ name: String) -> Data? {
            bundle.url(forResource: name, withExtension: "json").flatMap { try? Data(contentsOf: $0) }
        }
        self.init(bundled: Bundled(developers: data("developers"), recipes: data("dev-times"),
                                   curves: data("temp-curves"), agitation: data("agitation"),
                                   processes: data("processes")))
    }

    // MARK: Lookups

    var developers: [Developer] { bundledDevelopers + customDevelopers }
    var recipes: [DevRecipe] { bundledRecipes + customRecipes }

    func developer(id: String) -> Developer? { developers.first { $0.id == id } }
    func curve(id: String?) -> TempCurve? { curves.first { $0.id == id } }
    func agitation(id: String?) -> AgitationPattern? { agitations.first { $0.id == id } }
    func process(id: String) -> ColorProcess? { processes.first { $0.id == id } }

    var films: [DevFilm] {
        Dictionary(grouping: recipes, by: \.filmID).values.compactMap { rows in
            guard let first = rows.first else { return nil }
            return DevFilm(brand: first.brand, stock: first.stock, iso: first.iso,
                           hasCustom: rows.contains(where: \.isCustom),
                           hasCommunity: rows.allSatisfy(\.isCommunity))
        }
    }

    func film(id: String) -> DevFilm? { films.first { $0.id == id } }

    func groupedFilms(matching query: String = "") -> [DevFilmGroup] {
        let q = query.trimmingCharacters(in: .whitespaces)
        let matches = q.isEmpty ? films : films.filter {
            $0.name.localizedCaseInsensitiveContains(q) || String($0.iso) == q
        }
        return Dictionary(grouping: matches, by: \.brand)
            .map { DevFilmGroup(brand: $0.key, films: $0.value.sorted { $0.stock.localizedStandardCompare($1.stock) == .orderedAscending }) }
            .sorted { $0.brand.localizedCaseInsensitiveCompare($1.brand) == .orderedAscending }
    }

    /// Developers with data for a film, by brand then name.
    func developers(forFilm filmID: String) -> [Developer] {
        let ids = Set(recipes.filter { $0.filmID == filmID }.map(\.developer))
        return developers.filter { ids.contains($0.id) }
            .sorted { a, b in
                let brand = a.brand.localizedCaseInsensitiveCompare(b.brand)
                return brand == .orderedSame
                    ? a.name.localizedStandardCompare(b.name) == .orderedAscending
                    : brand == .orderedAscending
            }
    }

    /// Dilutions with data, in the order the developer lists them.
    func dilutions(film filmID: String, developer: String) -> [String] {
        let available = Set(recipes.filter { $0.filmID == filmID && $0.developer == developer }.map(\.dilution))
        let order = self.developer(id: developer)?.dilutions ?? []
        return order.filter(available.contains) + available.subtracting(order).sorted()
    }

    func rows(film filmID: String, developer: String, dilution: String) -> [DevRecipe] {
        recipes.filter { $0.filmID == filmID && $0.developer == developer && $0.dilution == dilution }
    }

    /// Every EI published for a combination, at any temperature.
    func publishedEIs(film filmID: String, developer: String, dilution: String) -> [Int] {
        Set(rows(film: filmID, developer: developer, dilution: dilution).flatMap { $0.times.map(\.ei) }).sorted()
    }

    func result(film filmID: String, developer: String, dilution: String, ei: Int, tempC: Double) -> Result<DevResult, DevUnavailable> {
        let rows = rows(film: filmID, developer: developer, dilution: dilution)
        return Develop.result(rows: rows, ei: ei, tempC: tempC, curve: curve(for: rows))
    }

    /// The rows' own curve if they name one, else their developer's.
    func curve(for rows: [DevRecipe]) -> TempCurve? {
        curve(id: rows.lazy.compactMap(\.tempCurve).first ?? rows.first.flatMap { developer(id: $0.developer)?.tempCurve })
    }

    /// The recipe's agitation, else its developer's.
    func agitation(for recipe: DevRecipe) -> AgitationPattern? {
        agitation(id: recipe.agitation ?? developer(id: recipe.developer)?.agitation)
    }

    // MARK: Custom data

    func addCustom(_ recipe: DevRecipe) throws {
        var recipe = recipe
        recipe.isCustom = true
        customRecipes.removeAll { $0.id == recipe.id }
        customRecipes.append(recipe)
        try save(customRecipes, to: customRecipesURL)
    }

    func deleteCustomRecipe(id: String) throws {
        customRecipes.removeAll { $0.id == id }
        try save(customRecipes, to: customRecipesURL)
    }

    func addCustom(_ developer: Developer) throws {
        var developer = developer
        developer.isCustom = true
        customDevelopers.append(developer)
        try save(customDevelopers, to: customDevelopersURL)
    }

    func deleteCustomDeveloper(id: String) throws {
        customDevelopers.removeAll { $0.id == id }
        try save(customDevelopers, to: customDevelopersURL)
    }

    func containsDeveloper(brand: String, name: String) -> Bool {
        developers.contains { $0.brand.caseInsensitiveCompare(brand) == .orderedSame
            && $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    private func save<T: Encodable>(_ value: T, to url: URL) throws {
        try Self.encoder.encode(value).write(to: url, options: .atomic)
    }
}
