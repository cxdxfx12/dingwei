import Foundation
import CoreLocation

/// GPX 文件解析器
struct GPXParser {
    struct ParsedRoute {
        let name: String
        let waypoints: [(Double, Double, Double?)] // (lat, lon, elevation?)
        var coordinateList: [CLLocationCoordinate2D] {
            waypoints.map { CLLocationCoordinate2D(latitude: $0.0, longitude: $0.1) }
        }
        var distance: CLLocationDistance {
            guard waypoints.count >= 2 else { return 0 }
            var total: CLLocationDistance = 0
            for i in 1..<waypoints.count {
                let a = CLLocation(latitude: waypoints[i-1].0, longitude: waypoints[i-1].1)
                let b = CLLocation(latitude: waypoints[i].0, longitude: waypoints[i].1)
                total += a.distance(from: b)
            }
            return total
        }
    }

    static func parse(_ data: Data) throws -> ParsedRoute {
        let parser = XMLGPXParser()
        parser.parse(data)
        guard let route = parser.result else {
            throw GPXError.invalidFormat
        }
        return route
    }

    static func parse(string: String) throws -> ParsedRoute {
        guard let data = string.data(using: .utf8) else {
            throw GPXError.encodingError
        }
        return try parse(data)
    }

    static func generate(name: String, waypoints: [CLLocationCoordinate2D]) -> String {
        var xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="LocationSim iOS"
             xmlns="http://www.topografix.com/GPX/1/1"
             xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
             xsi:schemaLocation="http://www.topografix.com/GPX/1/1
             http://www.topografix.com/GPX/1/1/gpx.xsd">
          <trk>
            <name>\(name)</name>
            <trkseg>

        """
        for (i, coord) in waypoints.enumerated() {
            xml += """
                  <trkpt lat="\(coord.latitude)" lon="\(coord.longitude)">
                    <name>WP\(i+1)</name>
                  </trkpt>

            """
        }
        xml += """
            </trkseg>
          </trk>
        </gpx>
        """
        return xml
    }

    enum GPXError: LocalizedError {
        case invalidFormat
        case encodingError

        var errorDescription: String? {
            switch self {
            case .invalidFormat: return "无效的 GPX 文件格式"
            case .encodingError: return "文件编码错误"
            }
        }
    }
}

// MARK: - XML 解析器
private class XMLGPXParser: NSObject, XMLParserDelegate {
    var result: GPXParser.ParsedRoute?
    private var routeName: String = "未命名路线"
    private var waypoints: [(Double, Double, Double?)] = []
    private var currentElement = ""
    private var currentLat: Double = 0
    private var currentLon: Double = 0
    private var currentEle: Double?
    private var currentName: String?

    func parse(_ data: Data) {
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()
    }

    func parser(_ parser: XMLParser,
                didStartElement elementName: String,
                namespaceURI: String?,
                qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        currentElement = elementName

        if elementName == "trkpt" || elementName == "rtept" || elementName == "wpt" {
            currentLat = Double(attributeDict["lat"] ?? "0") ?? 0
            currentLon = Double(attributeDict["lon"] ?? "0") ?? 0
            currentEle = nil
            currentName = nil
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        let text = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        switch currentElement {
        case "name":
            if currentName == nil { currentName = text }
        case "ele":
            currentEle = Double(text)
        default: break
        }
    }

    func parser(_ parser: XMLParser,
                didEndElement elementName: String,
                namespaceURI: String?,
                qualifiedName qName: String?) {
        if elementName == "trkpt" || elementName == "rtept" || elementName == "wpt" {
            waypoints.append((currentLat, currentLon, currentEle))
        } else if elementName == "trk" || elementName == "rte" {
            if let name = currentName { routeName = name }
        }
    }

    func parserDidEndDocument(_ parser: XMLParser) {
        guard !waypoints.isEmpty else { return }
        result = GPXParser.ParsedRoute(name: routeName, waypoints: waypoints)
    }
}
