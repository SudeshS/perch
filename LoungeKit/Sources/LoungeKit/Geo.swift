import Foundation

/// A latitude/longitude pair. Kept free of CoreLocation so the engine builds and tests on Linux.
public struct Coordinate: Codable, Hashable, Sendable {
    public var lat: Double
    public var lon: Double

    public init(lat: Double, lon: Double) {
        self.lat = lat
        self.lon = lon
    }

    /// Great-circle distance in meters.
    public func distance(to o: Coordinate) -> Double {
        let r = 6_371_000.0
        let dLat = (o.lat - lat) * .pi / 180, dLon = (o.lon - lon) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat * .pi / 180) * cos(o.lat * .pi / 180) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * r * asin(min(1, sqrt(a)))
    }
}

extension Route {
    /// The route as a line on the map: every node along it that has a coordinate.
    /// Nil when the start or the end has no coordinate, since a partial line would mislead.
    public var polyline: [Coordinate]? {
        guard let first = steps.first?.from, let last = steps.last?.to,
              first.coordinate != nil, last.coordinate != nil else { return nil }
        var pts: [Coordinate] = []
        for n in [first] + steps.map(\.to) {
            if let c = n.coordinate, pts.last != c { pts.append(c) }
        }
        return pts.count >= 2 ? pts : nil
    }
}

/// Where the walker is along a route, after snapping their GPS fix to the route line.
public struct RouteProgress: Hashable, Sendable {
    /// The point on the route nearest the fix.
    public var snapped: Coordinate
    /// Meters walked along the route.
    public var metersDone: Double
    public var metersTotal: Double
    /// How far the fix is from the route line, in meters. Large values mean off route or a poor fix.
    public var offRouteMeters: Double
    /// Index into `Route.steps` of the step being walked.
    public var stepIndex: Int

    public var fraction: Double { metersTotal > 0 ? min(1, metersDone / metersTotal) : 1 }
    public var isOffRoute: Bool { offRouteMeters > 60 }
}

/// Snaps live positions to a route so the blue dot and the "minutes left" follow the real walk.
public struct RouteTracker: Sendable {
    public let route: Route
    private let points: [Coordinate]
    /// For each polyline point, the step that ends there.
    private let stepAtPoint: [Int]
    private let cumulative: [Double]

    public init?(route: Route) {
        guard route.polyline != nil, let first = route.steps.first?.from.coordinate else { return nil }
        self.route = route
        var pts = [first], map = [0]
        for (s, step) in route.steps.enumerated() {
            if let c = step.to.coordinate, c != pts.last { pts.append(c); map.append(s) }
        }
        points = pts
        stepAtPoint = map
        var cum: [Double] = [0]
        for k in 1..<points.count { cum.append(cum[k - 1] + points[k - 1].distance(to: points[k])) }
        cumulative = cum
    }

    public func progress(at fix: Coordinate) -> RouteProgress {
        // Local flat projection in meters around the fix; fine at airport scale.
        let mPerLat = 111_320.0, mPerLon = 111_320.0 * cos(fix.lat * .pi / 180)
        func xy(_ c: Coordinate) -> (Double, Double) { ((c.lon - fix.lon) * mPerLon, (c.lat - fix.lat) * mPerLat) }

        var best = (dist: Double.infinity, along: 0.0, seg: 0, t: 0.0)
        for k in 0..<(points.count - 1) {
            let (ax, ay) = xy(points[k]), (bx, by) = xy(points[k + 1])
            let dx = bx - ax, dy = by - ay
            let len2 = dx * dx + dy * dy
            let t = len2 > 0 ? max(0, min(1, -(ax * dx + ay * dy) / len2)) : 0
            let px = ax + t * dx, py = ay + t * dy
            let d = (px * px + py * py).squareRoot()
            if d < best.dist {
                best = (d, cumulative[k] + t * (cumulative[k + 1] - cumulative[k]), k, t)
            }
        }
        let a = points[best.seg], b = points[best.seg + 1]
        let snapped = Coordinate(lat: a.lat + (b.lat - a.lat) * best.t, lon: a.lon + (b.lon - a.lon) * best.t)
        return RouteProgress(snapped: snapped, metersDone: best.along, metersTotal: cumulative.last ?? 0,
                             offRouteMeters: best.dist, stepIndex: min(stepAtPoint[best.seg + 1], route.steps.count - 1))
    }

    /// The point a given distance along the route; used when steps, not GPS, move the dot.
    public func progress(alongMeters m: Double) -> RouteProgress {
        let total = cumulative.last ?? 0
        let d = max(0, min(total, m))
        var k = 0
        while k < points.count - 2, cumulative[k + 1] < d { k += 1 }
        let segLen = cumulative[k + 1] - cumulative[k]
        let t = segLen > 0 ? (d - cumulative[k]) / segLen : 0
        let a = points[k], b = points[k + 1]
        return RouteProgress(snapped: Coordinate(lat: a.lat + (b.lat - a.lat) * t, lon: a.lon + (b.lon - a.lon) * t),
                             metersDone: d, metersTotal: total, offRouteMeters: 0,
                             stepIndex: min(stepAtPoint[k + 1], route.steps.count - 1))
    }

    /// Minutes left, scaling the graph's estimate by the share of the distance still to walk.
    public func minutesLeft(_ p: RouteProgress) -> Double {
        route.minutes * (1 - p.fraction)
    }
}
