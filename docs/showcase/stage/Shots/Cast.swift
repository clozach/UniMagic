import SceneKit

struct Beats: Decodable {
  let journey: Journey
  let opening: Opening
  let browse: Browse
  let teach: Teach
  let typing: Typing
  let spelling: Spelling
  let mac: Mac
  let finale: Finale
}

private enum Beat {
  static let browse = "browse"
  static let teach = "teach"
  static let typing = "typing"
}

struct Cast {
  let updates: [Update]
  let night: (Double) -> Double
}

func cast(_ stage: Stage) -> Cast {
  let beats = stage.board.beats
  let rail = stage.board.rail
  let specs = [(Beat.browse, beats.browse.station), (Beat.teach, beats.teach.station), (Beat.typing, beats.typing.station)]
  let stations = specs.map { name, spec in (name, makeStation(stage, name: name, spec)) }
  let found = Dictionary(uniqueKeysWithValues: stations.map { ($0.0, $0.1.station) })
  let timeline = Timeline(moments: stations.map { $0.1.station.moments }.reduce(into: [:]) { $0.merge($1) { first, _ in first } },
                          anchors: stations.map { $0.1.station.anchors }.reduce(into: [:]) { $0.merge($1) { first, _ in first } })
  let ride = makeRide(stage, beats.journey, timeline) { landing in FinaleClock(beats.finale, landing: landing).puffs }
  let ends = ride.landing(stage.board.ends.hop) + stage.board.ends.after
  guard abs(ends - stage.board.seconds) <= stage.board.ends.slack else {
    fatalError("the storyboard says the film is \(stage.board.seconds) s long, but its last hop lands at \(ride.landing(stage.board.ends.hop)) s and the film ends \(stage.board.ends.after) s later, at \(ends) s; set seconds to that")
  }
  checkTies(rail, landing: ride.landing, leaving: ride.leaving, ends: ends, slack: stage.board.ends.slack)
  func station(_ name: String) -> Station {
    guard let station = found[name] else { fatalError("the film has no station named \(name)") }
    return station
  }
  var updates = stations.map { $0.1.update } + [ride.update]
  updates += stations.map { entrance(stage, $0.1.station, ride) }
  updates += opening(stage, beats.opening, timeline)
  updates += browse(stage, beats.browse, station(Beat.browse), ride, timeline)
  updates += teach(stage, beats.teach, station(Beat.teach), ride, timeline)
  updates += typing(stage, beats.typing, station(Beat.typing), timeline)
  updates += spelling(stage, beats.spelling, found, ride, timeline)
  updates += mac(stage, beats.mac, ride)
  updates += finale(stage, beats.finale, ride, rail: rail)
  return Cast(updates: updates, night: ride.night)
}
