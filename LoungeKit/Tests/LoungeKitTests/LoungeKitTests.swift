import XCTest
@testable import LoungeKit

final class LoungeKitTests: XCTestCase {
    var data: LoungeData!

    override func setUpWithError() throws {
        data = try LoungeData.bundled()
    }

    /// Builds a Date at a local wall-clock time in an airport's time zone.
    func local(_ airport: String, _ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = data.airports[airport]!.tz
        return cal.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
    }

    // MARK: data integrity

    func testBundledDataLoads() {
        XCTAssertEqual(Set(data.airports.keys), ["SFO", "JFK", "LGA", "EWR", "ORD", "DEN", "SLC", "LAX"])
        XCTAssertGreaterThan(data.lounges.count, 50)
    }

    func testEveryOpenLoungeIsReachableFromACheckpoint() {
        for lounge in data.lounges where lounge.status == .open {
            let airport = data.airports[lounge.airport]!
            let graph = WalkGraph(airport: airport)
            let reachable = airport.checkpoints.contains { graph.route(from: $0.id, to: lounge.node) != nil }
            XCTAssertTrue(reachable, "\(lounge.id) is not reachable")
        }
    }

    func testPlatinumIncludesPriorityPass() {
        let held = data.expand(["amex_platinum"])
        XCTAssertTrue(held.contains("priority_pass_select_amex"))
        XCTAssertTrue(data.expand(["delta_medallion_gold"]).contains("skyteam_elite_plus"))
        XCTAssertTrue(data.expand(["aa_executive_platinum"]).contains("oneworld_sapphire"))
    }

    // MARK: gates and routes

    func testGateParsing() {
        XCTAssertEqual(ParsedGate("D12"), ParsedGate("d 12"))
        XCTAssertEqual(ParsedGate("Gate C-74")?.number, 74)
        XCTAssertEqual(ParsedGate("148")?.prefix, "")
        XCTAssertEqual(ParsedGate("42A")?.number, 42)
        XCTAssertNil(ParsedGate("TBD"))
    }

    func testGateLookupUsesTerminalForBareNumbers() {
        let jfk = data.airports["JFK"]!
        XCTAssertEqual(jfk.node(forGate: "5", terminal: "1")?.id, "jfk_t1_gates")
        XCTAssertEqual(jfk.node(forGate: "5", terminal: "Terminal 8")?.id, "jfk_t8_b")
        XCTAssertEqual(data.airports["SFO"]!.node(forGate: "D12")?.id, "sfo_d_high")
    }

    func testSFORouteFromUnitedTerminal3ToTemporaryCenturion() throws {
        let graph = WalkGraph(airport: data.airports["SFO"]!)
        let route = try XCTUnwrap(graph.route(from: "sfo_chk_t3f", to: "sfo_l_centurion"))
        XCTAssertFalse(route.needsRescreening)
        XCTAssertTrue(route.changesTerminal)
        XCTAssertGreaterThan(route.minutes, 15)
        XCTAssertFalse(route.steps.isEmpty)
    }

    func testLGATerminalCToCenturionNeedsRescreening() throws {
        let graph = WalkGraph(airport: data.airports["LGA"]!)
        let route = try XCTUnwrap(graph.route(from: "lga_c_gates", to: "lga_l_centurion"))
        XCTAssertTrue(route.needsRescreening)
    }

    // MARK: access rules

    func testCenturionThreeHourWindowAndConnectionWindow() throws {
        let engine = AccessEngine(data: data, heldPrograms: ["amex_platinum"])
        let lounge = try XCTUnwrap(data.lounges.first { $0.id == "den_centurion" })
        let dep = local("DEN", 2027, 3, 10, 18, 0)
        let flight = FlightLeg(marketingCarrier: "UA", flightNumber: "1", origin: "DEN", destination: "SFO", scheduledDeparture: dep)
        let departing = try XCTUnwrap(engine.decide(lounge: lounge, flight: flight, context: .departing).option)
        XCTAssertEqual(departing.windowOpens, dep.addingTimeInterval(-3 * 3600))
        let connecting = try XCTUnwrap(engine.decide(lounge: lounge, flight: flight, context: .connecting).option)
        XCTAssertEqual(connecting.windowOpens, dep.addingTimeInterval(-5 * 3600))
    }

    func testSkyClubNeedsDeltaFlightAndNoBasicEconomy() throws {
        let engine = AccessEngine(data: data, heldPrograms: ["amex_platinum"])
        let lounge = try XCTUnwrap(data.lounges.first { $0.id == "jfk_sky_club_a" })
        let dep = local("JFK", 2027, 3, 10, 18, 0)
        var flight = FlightLeg(marketingCarrier: "UA", flightNumber: "1", origin: "JFK", destination: "SFO", scheduledDeparture: dep)
        XCTAssertNil(engine.decide(lounge: lounge, flight: flight, context: .departing).option)
        flight.marketingCarrier = "DL"
        XCTAssertNotNil(engine.decide(lounge: lounge, flight: flight, context: .departing).option)
        flight.cabin = .basicEconomy
        XCTAssertNil(engine.decide(lounge: lounge, flight: flight, context: .departing).option)
    }

    func testNoProgramMeansNotEligible() throws {
        let engine = AccessEngine(data: data, heldPrograms: [])
        let lounge = try XCTUnwrap(data.lounges.first { $0.id == "jfk_centurion" })
        let flight = FlightLeg(marketingCarrier: "DL", flightNumber: "1", origin: "JFK", destination: "SFO",
                               scheduledDeparture: local("JFK", 2027, 3, 10, 18, 0))
        XCTAssertNil(engine.decide(lounge: lounge, flight: flight, context: .departing).option)
    }

    func testStatusHolderGetsUnitedClubOnInternationalStarFlight() throws {
        let engine = AccessEngine(data: data, heldPrograms: ["united_premier_gold"])
        let lounge = try XCTUnwrap(data.lounges.first { $0.id == "sfo_united_club_g" })
        var flight = FlightLeg(marketingCarrier: "UA", flightNumber: "1", origin: "SFO", destination: "NRT",
                               scheduledDeparture: local("SFO", 2027, 3, 10, 12, 0), isInternational: true)
        XCTAssertNotNil(engine.decide(lounge: lounge, flight: flight, context: .departing).option)
        flight.isInternational = false
        XCTAssertNil(engine.decide(lounge: lounge, flight: flight, context: .departing).option)
    }

    // MARK: planner

    func testCenturionRanksFirstAtSFO() throws {
        let planner = Planner(data: data, heldPrograms: ["amex_platinum"])
        let dep = local("SFO", 2027, 3, 10, 18, 0)
        let flight = FlightLeg(marketingCarrier: "UA", flightNumber: "1", origin: "SFO", destination: "EWR",
                               scheduledDeparture: dep, boardingTime: dep.addingTimeInterval(-40 * 60),
                               departureTerminal: "3", departureGate: "F12")
        let plan = try XCTUnwrap(planner.plan(flight: flight, context: .departing, start: .node("sfo_chk_t3f"),
                                              now: local("SFO", 2027, 3, 10, 15, 30)))
        XCTAssertEqual(plan.options.first?.lounge.id, "sfo_centurion_t2")
        let c = plan.options[0]
        XCTAssertEqual(c.status, .usable)
        XCTAssertGreaterThan(c.usableMinutes, 30)
        XCTAssertTrue(plan.unavailable.contains { $0.lounge.id == "sfo_united_club_f" })
    }

    func testWindowNotOpenYetShowsOpensLater() throws {
        let planner = Planner(data: data, heldPrograms: ["amex_platinum"])
        let dep = local("DEN", 2027, 3, 10, 20, 0)
        let flight = FlightLeg(marketingCarrier: "UA", flightNumber: "1", origin: "DEN", destination: "SFO",
                               scheduledDeparture: dep, departureGate: "B40")
        let plan = try XCTUnwrap(planner.plan(flight: flight, context: .departing, start: .node("den_chk_main"),
                                              now: local("DEN", 2027, 3, 10, 15, 0)))
        let c = try XCTUnwrap(plan.options.first { $0.lounge.id == "den_centurion" })
        XCTAssertEqual(c.status, .opensLater(dep.addingTimeInterval(-3 * 3600)))
    }

    func testClosingTimeCapsUsableMinutes() throws {
        let planner = Planner(data: data, heldPrograms: ["amex_platinum"])
        // DEN Centurion closes 22:00; a 23:30 departure boards ~22:50.
        let dep = local("DEN", 2027, 3, 10, 23, 30)
        let flight = FlightLeg(marketingCarrier: "UA", flightNumber: "1", origin: "DEN", destination: "SFO",
                               scheduledDeparture: dep, departureGate: "C40")
        let plan = try XCTUnwrap(planner.plan(flight: flight, context: .departing, start: .node("den_chk_main"),
                                              now: local("DEN", 2027, 3, 10, 21, 0)))
        let c = try XCTUnwrap(plan.options.first { $0.lounge.id == "den_centurion" })
        XCTAssertLessThanOrEqual(c.usableMinutes, 60)
        XCTAssertGreaterThan(c.usableMinutes, 30)
    }

    func testPriorityPassBlackoutAtORDAirFrance() throws {
        let planner = Planner(data: data, heldPrograms: ["amex_platinum"])
        let dep = local("ORD", 2027, 3, 10, 15, 0)
        let flight = FlightLeg(marketingCarrier: "AF", flightNumber: "1", origin: "ORD", destination: "CDG",
                               scheduledDeparture: dep, boardingTime: dep.addingTimeInterval(-50 * 60),
                               departureTerminal: "5", departureGate: "M15", isInternational: true)
        let plan = try XCTUnwrap(planner.plan(flight: flight, context: .departing, start: .node("ord_chk_t5"),
                                              now: local("ORD", 2027, 3, 10, 12, 30)))
        let af = try XCTUnwrap(plan.options.first { $0.lounge.id == "ord_air_france" })
        XCTAssertEqual(af.status, .noTime) // 12:00–17:00 is closed to Priority Pass
        // Wingtips (Priority Pass, Terminal 5) has no blackout, so it ranks above Air France.
        let wingtips = try XCTUnwrap(plan.options.first { $0.lounge.id == "ord_wingtips" })
        if case .notEligible = wingtips.status { XCTFail("Wingtips should be eligible") }
        XCTAssertNotEqual(plan.options.first?.lounge.id, "ord_air_france")
    }

    func testDeltaFlightFromLGATerminalCFlagsRescreeningForCenturion() throws {
        let planner = Planner(data: data, heldPrograms: ["amex_platinum"])
        let dep = local("LGA", 2027, 3, 10, 18, 0)
        let flight = FlightLeg(marketingCarrier: "DL", flightNumber: "1", origin: "LGA", destination: "SFO",
                               scheduledDeparture: dep, departureTerminal: "C", departureGate: "C40")
        let plan = try XCTUnwrap(planner.plan(flight: flight, context: .departing, start: .node("lga_chk_c"),
                                              now: local("LGA", 2027, 3, 10, 15, 30)))
        let c = try XCTUnwrap(plan.options.first { $0.lounge.id == "lga_centurion" })
        XCTAssertTrue(c.warnings.contains { $0.contains("clear it again") })
        XCTAssertNotNil(plan.options.first { $0.lounge.id == "lga_sky_club" })
    }

    func testEstimatedBoardingTime() {
        let planner = Planner(data: data, heldPrograms: [])
        let dep = local("SFO", 2027, 3, 10, 18, 0)
        let f = FlightLeg(marketingCarrier: "UA", flightNumber: "1", origin: "SFO", destination: "EWR", scheduledDeparture: dep)
        let (b, est) = planner.boardingTime(for: f)
        XCTAssertTrue(est)
        XCTAssertEqual(b, dep.addingTimeInterval(-40 * 60))
    }

    func testLoungeSpecificWindowIsStricterThanProgram() throws {
        // The Club SFO lets Priority Pass in 2.5 h before departure, not 3 h.
        let engine = AccessEngine(data: data, heldPrograms: ["amex_platinum"])
        let lounge = try XCTUnwrap(data.lounges.first { $0.id == "sfo_club_sfo" })
        let dep = local("SFO", 2027, 3, 10, 18, 0)
        let flight = FlightLeg(marketingCarrier: "AS", flightNumber: "1", origin: "SFO", destination: "SEA", scheduledDeparture: dep)
        let o = try XCTUnwrap(engine.decide(lounge: lounge, flight: flight, context: .departing).option)
        XCTAssertEqual(o.windowOpens, dep.addingTimeInterval(-150 * 60))
    }

    func testCenturionLoungesHaveAmenities() {
        for l in data.lounges where l.networks.contains("centurion") && l.status == .open {
            XCTAssertEqual(l.amenities?.food, .premium, l.id)
            XCTAssertTrue(l.amenities?.items.contains("Showers") ?? false, l.id)
        }
    }

    func testOvernightHours() {
        // SFO United Club G: 07:00–01:15 next day.
        let tz = data.airports["SFO"]!.tz
        let from = local("SFO", 2027, 3, 10, 23, 30)
        let iv = HoursMath.intervals(for: [HoursRange(days: nil, open: "07:00", close: "01:15")],
                                     around: from, until: from.addingTimeInterval(3600), tz: tz)
        XCTAssertNotNil(HoursMath.firstSlot(in: iv, from: from, to: from.addingTimeInterval(3600)))
    }
}

final class RouteTrackerTests: XCTestCase {
    func node(_ id: String, _ lat: Double?, _ lon: Double?) -> AirportNode {
        AirportNode(id: id, name: id, kind: .hall, terminal: "1", gates: nil,
                    coordinate: lat.map { Coordinate(lat: $0, lon: lon!) }, level: nil)
    }

    func testSnapsToRouteAndCountsDown() throws {
        // Two 111 m legs going north then east.
        let a = node("a", 37.6000, -122.3800), b = node("b", 37.6010, -122.3800), c = node("c", 37.6010, -122.3787)
        let route = Route(steps: [RouteStep(from: a, to: b, minutes: 2, kind: .walk, note: nil),
                                  RouteStep(from: b, to: c, minutes: 2, kind: .walk, note: nil)])
        let t = try XCTUnwrap(RouteTracker(route: route))
        let start = t.progress(at: Coordinate(lat: 37.6000, lon: -122.3800))
        XCTAssertEqual(start.metersDone, 0, accuracy: 1)
        XCTAssertEqual(t.minutesLeft(start), 4, accuracy: 0.05)
        // A fix 10 m west of the first leg's midpoint snaps onto it.
        let mid = t.progress(at: Coordinate(lat: 37.6005, lon: -122.38011))
        XCTAssertEqual(mid.stepIndex, 0)
        XCTAssertEqual(mid.offRouteMeters, 10, accuracy: 2)
        XCTAssertEqual(mid.fraction, 0.25, accuracy: 0.03)
        XCTAssertFalse(mid.isOffRoute)
        let second = t.progress(at: Coordinate(lat: 37.6010, lon: -122.3793))
        XCTAssertEqual(second.stepIndex, 1)
        XCTAssertTrue(t.progress(at: Coordinate(lat: 37.6030, lon: -122.3800)).isOffRoute)
        // Dead reckoning: 150 m along is 39 m into the second leg.
        let walked = t.progress(alongMeters: 150)
        XCTAssertEqual(walked.stepIndex, 1)
        XCTAssertEqual(walked.snapped.lat, 37.6010, accuracy: 0.00001)
        XCTAssertEqual(t.progress(alongMeters: 9999).fraction, 1)
    }

    func testNoTrackerWithoutEndCoordinates() {
        let a = node("a", 37.6, -122.38), b = node("b", nil, nil)
        XCTAssertNil(RouteTracker(route: Route(steps: [RouteStep(from: a, to: b, minutes: 2, kind: .walk, note: nil)])))
    }

    func testEveryAirportHasACenter() throws {
        let data = try LoungeData.bundled()
        for a in data.airports.values { XCTAssertNotNil(a.center, a.code) }
    }
}

final class IndoorMatcherTests: XCTestCase {
    func testPlacesGateAreasLoungesAndCheckpoints() throws {
        var data = try LoungeData.bundled()
        let sfo = try XCTUnwrap(data.airports["SFO"])
        // Made-up positions shaped like real indoor-map labels.
        var f: [IndoorFeature] = []
        for n in 1...20 {
            f.append(IndoorFeature(kind: .gate, name: "D\(n)", coordinate: Coordinate(lat: 37.6160 + Double(n) * 0.0001, lon: -122.3830), level: 2, source: "test"))
        }
        f.append(IndoorFeature(kind: .lounge, name: "The Centurion Lounge", coordinate: Coordinate(lat: 37.6158, lon: -122.3840), source: "test"))
        f.append(IndoorFeature(kind: .lounge, name: "Gaslight Club", coordinate: Coordinate(lat: 37.6100, lon: -122.3900), source: "test"))
        f.append(IndoorFeature(kind: .security, name: "Security", coordinate: Coordinate(lat: 37.6157, lon: -122.3845), source: "test"))
        let placed = IndoorMatcher.place(airport: sfo, lounges: data.lounges, features: f)

        let low = try XCTUnwrap(placed["sfo_d_low"])
        XCTAssertEqual(low.coordinate.lat, 37.6165, accuracy: 0.00001) // middle of D1–D9
        XCTAssertEqual(low.level, 2)
        let centurion = try XCTUnwrap(data.lounges.first { $0.id == "sfo_centurion_t2" })
        XCTAssertEqual(placed[centurion.node]?.coordinate.lat ?? 0, 37.6158, accuracy: 0.00001)
        XCTAssertNotNil(placed["sfo_chk_t2"], "T2 checkpoint should snap to the nearby security area")
        XCTAssertNil(placed.values.first { $0.basis.contains("Gaslight") }, "a club that isn't a lounge must not match")

        data.applyPlacements(placed, airport: "SFO")
        XCTAssertNotNil(data.airports["SFO"]?.nodes.first { $0.id == "sfo_d_low" }?.coordinate)
        XCTAssertEqual(IndoorMatcher.gate("Gate D12", in: f)?.name, "D12")
    }

    func testNameScore() {
        XCTAssertGreaterThanOrEqual(IndoorMatcher.nameScore("Centurion Lounge", "The Centurion Lounge by American Express"), 1)
        XCTAssertLessThan(IndoorMatcher.nameScore("Delta Sky Club", "United Club"), 0.6)
        XCTAssertLessThan(IndoorMatcher.nameScore("United Club", "United Polaris Lounge"), 0.6)
        XCTAssertGreaterThanOrEqual(IndoorMatcher.nameScore("The Centurion Lounge (temporary)", "Centurion Lounge"), 0.6)
    }
}

final class BundledPlacementTests: XCTestCase {
    func testBundledOSMPlacesMostGateAreasAndKeyLounges() throws {
        let data = try LoungeData.bundled()
        for (code, a) in data.airports {
            let gateNodes = a.nodes.filter { $0.gates != nil }
            let placed = gateNodes.filter { $0.coordinate != nil }.count
            XCTAssertGreaterThanOrEqual(Double(placed), Double(gateNodes.count) * 0.6, "\(code): too few gate areas placed")
        }
        let sfo = try XCTUnwrap(data.airports["SFO"])
        let cent = try XCTUnwrap(sfo.nodes.first { $0.id == "sfo_l_centurion" }?.coordinate)
        // OSM puts the (temporary) Centurion in Terminal 2 by the D gates.
        XCTAssertEqual(cent.lat, 37.6174, accuracy: 0.001)
        XCTAssertEqual(cent.lon, -122.3828, accuracy: 0.001)
    }
}
