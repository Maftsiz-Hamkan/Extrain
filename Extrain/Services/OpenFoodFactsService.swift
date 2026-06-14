//
//  OpenFoodFactsService.swift
//  Extrain
//
//  Looks up a product by barcode on the public Open Food Facts database.
//  https://world.openfoodfacts.org
//

import Foundation

struct OFFProduct: Sendable {
    var name: String
    var brand: String?
    var caloriesPer100g: Double?
    var caloriesPerServing: Double?
    var proteinPer100g: Double?
    var proteinPerServing: Double?
    var carbsPer100g: Double?
    var carbsPerServing: Double?
    var fatPer100g: Double?
    var fatPerServing: Double?
    var servingSize: String?
    /// The recommended serving amount in `unit` (e.g. 330 for a 330 ml can).
    var servingQuantity: Double?
    /// Base measurement unit reported by Open Food Facts, normalized to "g" or
    /// "ml" (nil when unknown).
    var unit: String?

    var displayName: String {
        if let brand, !brand.isEmpty {
            return "\(name) (\(brand))"
        }
        return name
    }
}

enum OpenFoodFactsError: LocalizedError {
    case notFound
    case network

    var errorDescription: String? {
        switch self {
        case .notFound: return "No product found for that barcode."
        case .network: return "Couldn't reach Open Food Facts. Check your connection."
        }
    }
}

enum OpenFoodFactsService {

    /// Fetches a product by its barcode. Returns `nil` when the product isn't in
    /// the database; throws `OpenFoodFactsError.network` on connection issues.
    static func fetchProduct(barcode: String) async throws -> OFFProduct? {
        let trimmed = barcode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let url = URL(string: "https://world.openfoodfacts.org/api/v0/product/\(trimmed).json")
        else { return nil }

        var request = URLRequest(url: url)
        // Open Food Facts asks API clients to identify themselves.
        request.setValue("ExTrain/1.0 (iOS; contact: app@extrain.example)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15

        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            let response = try JSONDecoder().decode(OFFResponse.self, from: data)
            guard response.status == 1, let product = response.product else {
                return nil
            }
            let name = product.productName?.trimmingCharacters(in: .whitespaces)
            guard let name, !name.isEmpty else { return nil }
            return OFFProduct(
                name: name,
                brand: product.brands?.split(separator: ",").first.map { String($0).trimmingCharacters(in: .whitespaces) },
                caloriesPer100g: product.nutriments?.energyKcal100g,
                caloriesPerServing: product.nutriments?.energyKcalServing,
                proteinPer100g: product.nutriments?.proteins100g,
                proteinPerServing: product.nutriments?.proteinsServing,
                carbsPer100g: product.nutriments?.carbohydrates100g,
                carbsPerServing: product.nutriments?.carbohydratesServing,
                fatPer100g: product.nutriments?.fat100g,
                fatPerServing: product.nutriments?.fatServing,
                servingSize: product.servingSize,
                servingQuantity: product.servingQuantityValue,
                unit: normalizedUnit(
                    product.productQuantityUnit,
                    product.servingQuantityUnit,
                    product.servingSize,
                    product.quantity
                )
            )
        } catch is DecodingError {
            return nil
        } catch {
            throw OpenFoodFactsError.network
        }
    }

    /// Normalizes Open Food Facts unit hints to "g" or "ml" (liquids).
    /// Tries explicit unit fields first, then parses free-text size strings.
    private static func normalizedUnit(_ candidates: String?...) -> String? {
        for candidate in candidates {
            guard let raw = candidate?.lowercased() else { continue }
            if raw.contains("ml") || raw.contains("cl") || raw.contains("liter") || raw.contains("litre")
                || raw.range(of: #"(^|\d|\s)l(\b|$)"#, options: .regularExpression) != nil {
                return "ml"
            }
            if raw.contains("kg") || raw.contains("mg") || raw.contains("g") {
                return "g"
            }
        }
        return nil
    }
}

// MARK: - DTOs

private struct OFFResponse: Decodable {
    let status: Int
    let product: OFFProductDTO?

    enum CodingKeys: String, CodingKey {
        case status
        case product
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // `status` can come back as an Int or, rarely, a String.
        if let intValue = try? container.decode(Int.self, forKey: .status) {
            status = intValue
        } else if let stringValue = try? container.decode(String.self, forKey: .status), let intValue = Int(stringValue) {
            status = intValue
        } else {
            status = 0
        }
        product = try? container.decode(OFFProductDTO.self, forKey: .product)
    }
}

private struct OFFProductDTO: Decodable {
    let productName: String?
    let brands: String?
    let servingSize: String?
    let quantity: String?
    let productQuantityUnit: String?
    let servingQuantityUnit: String?
    let servingQuantityValue: Double?
    let nutriments: OFFNutriments?

    enum CodingKeys: String, CodingKey {
        case productName = "product_name"
        case brands
        case servingSize = "serving_size"
        case quantity
        case productQuantityUnit = "product_quantity_unit"
        case servingQuantityUnit = "serving_quantity_unit"
        case servingQuantity = "serving_quantity"
        case nutriments
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        productName = try? c.decode(String.self, forKey: .productName)
        brands = try? c.decode(String.self, forKey: .brands)
        servingSize = try? c.decode(String.self, forKey: .servingSize)
        quantity = try? c.decode(String.self, forKey: .quantity)
        productQuantityUnit = try? c.decode(String.self, forKey: .productQuantityUnit)
        servingQuantityUnit = try? c.decode(String.self, forKey: .servingQuantityUnit)
        nutriments = try? c.decode(OFFNutriments.self, forKey: .nutriments)
        // `serving_quantity` is usually a number, occasionally a string.
        if let d = try? c.decode(Double.self, forKey: .servingQuantity) {
            servingQuantityValue = d
        } else if let s = try? c.decode(String.self, forKey: .servingQuantity), let d = Double(s) {
            servingQuantityValue = d
        } else {
            servingQuantityValue = nil
        }
    }
}

/// Open Food Facts nutriment values are sometimes numbers and sometimes strings,
/// so decode each tolerantly.
private struct OFFNutriments: Decodable {
    let energyKcal100g: Double?
    let energyKcalServing: Double?
    let proteins100g: Double?
    let proteinsServing: Double?
    let carbohydrates100g: Double?
    let carbohydratesServing: Double?
    let fat100g: Double?
    let fatServing: Double?

    private struct DynamicKey: CodingKey {
        var stringValue: String
        var intValue: Int?
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { return nil }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicKey.self)
        energyKcal100g = OFFNutriments.number(container, "energy-kcal_100g")
        energyKcalServing = OFFNutriments.number(container, "energy-kcal_serving")
        proteins100g = OFFNutriments.number(container, "proteins_100g")
        proteinsServing = OFFNutriments.number(container, "proteins_serving")
        carbohydrates100g = OFFNutriments.number(container, "carbohydrates_100g")
        carbohydratesServing = OFFNutriments.number(container, "carbohydrates_serving")
        fat100g = OFFNutriments.number(container, "fat_100g")
        fatServing = OFFNutriments.number(container, "fat_serving")
    }

    private static func number(_ container: KeyedDecodingContainer<DynamicKey>, _ key: String) -> Double? {
        guard let codingKey = DynamicKey(stringValue: key) else { return nil }
        if let value = try? container.decode(Double.self, forKey: codingKey) { return value }
        if let string = try? container.decode(String.self, forKey: codingKey), let value = Double(string) { return value }
        return nil
    }
}
