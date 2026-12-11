import Foundation
import SceneKit

struct LandingRamp: Decodable {
  let lands: String
  let delay: Double
  let over: Double
  let power: Double
}

struct Veil: Decodable {
  let opens: Double
  let closes: Double
  let power: Double

  func levels(seconds: Double) -> [Level] {
    [Level(at: 0, value: 1), Level(at: opens, value: 0), Level(at: seconds - closes, value: 0), Level(at: seconds, value: 1)]
  }
}

struct Ending: Decodable {
  let hop: String
  let after: Double
  let slack: Double
}

struct Board: Decodable {
  let seconds: Double
  let ends: Ending
  let rail: Rail
  let night: LandingRamp
  let veil: Veil
  let beats: Beats

  static func load(_ url: URL) -> Board {
    let board: Board = decodeFile(url)
    guard board.veil.opens >= 0, board.veil.closes >= 0, board.veil.opens + board.veil.closes <= board.seconds else {
      fatalError("\(url.lastPathComponent): the veil opens over \(board.veil.opens) s and closes over \(board.veil.closes) s, which does not fit in the film's \(board.seconds) s")
    }
    return board
  }
}

struct Stage {
  let world: World
  let board: Board
  let takes: URL
  let census: Census

  var look: Look { world.look }

  func solid(_ text: String, style: SolidStyle, for user: String) -> SCNNode {
    faceSolid(world, text, face: census.outlineFont(of: text, for: user), style: style)
  }

  func solid(_ text: String, style: String, for user: String) -> SCNNode { solid(text, style: world.style(style), for: user) }

  func footage(_ id: String) -> Footage { Footage(folder: takes.appendingPathComponent(id)) }

  func frameStart(_ time: Double) -> Double {
    let rate = look.film.framesPerSecond
    return (time * rate + Stage.frameNudge).rounded(.down) / rate
  }

  private static let frameNudge = 1e-6
}

typealias Update = (Double) -> Void
