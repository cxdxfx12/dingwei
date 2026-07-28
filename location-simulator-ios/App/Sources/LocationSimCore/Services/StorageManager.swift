import Foundation

/// 本地持久化存储 (UserDefaults + JSON)
final class StorageManager {
    static let shared = StorageManager()

    private let favoritesKey = "locationsim_favorites"
    private let routesKey = "locationsim_routes"
    private let configKey = "locationsim_config"
    private let lastLocationKey = "locationsim_last_location"

    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    // MARK: - 收藏地点
    func loadFavorites() -> [FavoriteLocation] {
        guard let data = UserDefaults.standard.data(forKey: favoritesKey) else {
            return defaultFavorites()
        }
        do {
            return try decoder.decode([FavoriteLocation].self, from: data)
        } catch {
            print("[Storage] Failed to load favorites: \(error)")
            return []
        }
    }

    func saveFavorites(_ favorites: [FavoriteLocation]) {
        do {
            let data = try encoder.encode(favorites)
            UserDefaults.standard.set(data, forKey: favoritesKey)
        } catch {
            print("[Storage] Failed to save favorites: \(error)")
        }
    }

    func addFavorite(_ fav: FavoriteLocation) -> [FavoriteLocation] {
        var list = loadFavorites()
        list.append(fav)
        saveFavorites(list)
        return list
    }

    func removeFavorite(id: String) -> [FavoriteLocation] {
        var list = loadFavorites()
        list.removeAll { $0.id == id }
        saveFavorites(list)
        return list
    }

    // MARK: - 路线
    func loadRoutes() -> [SimulatedRoute] {
        guard let data = UserDefaults.standard.data(forKey: routesKey) else { return [] }
        do {
            return try decoder.decode([SimulatedRoute].self, from: data)
        } catch {
            print("[Storage] Failed to load routes: \(error)")
            return []
        }
    }

    func saveRoutes(_ routes: [SimulatedRoute]) {
        do {
            let data = try encoder.encode(routes)
            UserDefaults.standard.set(data, forKey: routesKey)
        } catch {
            print("[Storage] Failed to save routes: \(error)")
        }
    }

    // MARK: - 配置
    func loadConfig() -> SimulationConfig {
        guard let data = UserDefaults.standard.data(forKey: configKey) else {
            return SimulationConfig()
        }
        do {
            return try decoder.decode(SimulationConfig.self, from: data)
        } catch {
            return SimulationConfig()
        }
    }

    func saveConfig(_ config: SimulationConfig) {
        do {
            let data = try encoder.encode(config)
            UserDefaults.standard.set(data, forKey: configKey)
        } catch {
            print("[Storage] Failed to save config: \(error)")
        }
    }

    // MARK: - 最后位置
    func saveLastLocation(lat: Double, lon: Double) {
        let dict: [String: Double] = ["lat": lat, "lon": lon]
        UserDefaults.standard.set(dict, forKey: lastLocationKey)
    }

    func loadLastLocation() -> (Double, Double)? {
        guard let dict = UserDefaults.standard.dictionary(forKey: lastLocationKey) as? [String: Double],
              let lat = dict["lat"], let lon = dict["lon"] else {
            return nil
        }
        return (lat, lon)
    }

    // MARK: - 默认收藏
    private func defaultFavorites() -> [FavoriteLocation] {
        [
            FavoriteLocation(name: "🏛 天安门广场", latitude: 39.9087, longitude: 116.3975),
            FavoriteLocation(name: "🗼 东京塔", latitude: 35.6586, longitude: 139.7454),
            FavoriteLocation(name: "🗽 时代广场", latitude: 40.7580, longitude: -73.9855),
            FavoriteLocation(name: "🗼 埃菲尔铁塔", latitude: 48.8584, longitude: 2.2945),
            FavoriteLocation(name: "🌉 金门大桥", latitude: 37.8199, longitude: -122.4783),
        ]
    }
}
