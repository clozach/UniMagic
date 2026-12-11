import AppKit
import Foundation
import SceneKit

enum Job {
  case film(from: Double?, to: Double?, quality: Int?, effort: String?)
  case stills([Double])
}

struct Order {
  let look: URL
  let board: URL
  let takes: URL
  let out: URL
  let samples: Int?
  let job: Job
}

private enum Defaults {
  static let places = 4
  static let filmFlags: Set<String> = ["--from", "--to", "--quality", "--effort"]
  static let sharedFlags: Set<String> = ["--samples"]
  static let stillsFlag = "--stills"
  static let usage = "usage: stage <look.json> <storyboard.json> <takes folder> <out.mp4 or stills folder> [--from s] [--to s] [--samples n] [--stills t,t,…] [--quality crf] [--effort preset]"
}

private func refuse(_ why: String) -> Never { fatalError("\(why)\n\(Defaults.usage)") }

private func number<T: LosslessStringConvertible>(_ flags: [String: String], _ name: String) -> T? {
  guard let text = flags[name] else { return nil }
  guard let value = T(text) else { refuse("\(name) needs a number, not \(text)") }
  return value
}

func readOrder(_ arguments: [String]) -> Order {
  guard arguments.count >= Defaults.places else { refuse("four paths are needed") }
  let rest = Array(arguments.dropFirst(Defaults.places))
  guard rest.count.isMultiple(of: 2) else { refuse("every flag needs a value") }
  let pairs = stride(from: 0, to: rest.count, by: 2).map { (rest[$0], rest[$0 + 1]) }
  let known = Defaults.filmFlags.union(Defaults.sharedFlags).union([Defaults.stillsFlag])
  for (name, _) in pairs where !known.contains(name) { refuse("unknown flag \(name)") }
  guard Set(pairs.map(\.0)).count == pairs.count else { refuse("a flag is given twice") }
  let flags = Dictionary(uniqueKeysWithValues: pairs)
  let job: Job
  if let list = flags[Defaults.stillsFlag] {
    if let extra = pairs.map(\.0).first(where: Defaults.filmFlags.contains) { refuse("\(extra) does not go with \(Defaults.stillsFlag)") }
    let times = list.split(separator: ",").map { text -> Double in
      guard let time = Double(text) else { refuse("\(Defaults.stillsFlag) needs times, not \(text)") }
      return time
    }
    guard !times.isEmpty else { refuse("\(Defaults.stillsFlag) needs at least one time") }
    job = .stills(times)
  } else {
    job = .film(from: number(flags, "--from"), to: number(flags, "--to"), quality: number(flags, "--quality"), effort: flags["--effort"])
  }
  let samples: Int? = number(flags, "--samples")
  if let samples, samples < 1 { refuse("--samples needs a whole number of at least 1, not \(samples)") }
  return Order(look: URL(fileURLWithPath: arguments[0]), board: URL(fileURLWithPath: arguments[1]), takes: URL(fileURLWithPath: arguments[2]), out: URL(fileURLWithPath: arguments[3]),
               samples: samples, job: job)
}

let order = readOrder(Array(CommandLine.arguments.dropFirst()))
let world = makeWorld(Look.load(order.look), Tokens(folder: order.look.deletingLastPathComponent().appendingPathComponent("tokens")))
let stage = Stage(world: world, board: Board.load(order.board), takes: order.takes, census: Census(takes: order.takes))
let film = world.look.film
checkRail(stage.board.rail, seconds: stage.board.seconds, framesPerSecond: film.framesPerSecond)
let show = cast(stage)
let reel = makeReel(world)
let samples = order.samples ?? film.samples.count

func frameFinish(_ stage: Stage, _ show: Cast, index: Int) -> Finish {
  let look = stage.look
  let board = stage.board
  let time = Double(index) / look.film.framesPerSecond
  return Finish(vignette: vignette(look, night: show.night(time)), veil: level(board.veil.levels(seconds: board.seconds), at: time, power: board.veil.power), veilColour: look.colour(look.veil))
}

func frameUpdate(_ stage: Stage, _ show: Cast, time: Double) {
  applyMood(stage.world, night: show.night(time))
  place(stage.world, pose(stage.board.rail, at: time, lens: stage.look.lens))
  show.updates.forEach { $0(time) }
}

let started = Date()
switch order.job {
case .film(let from, let to, let quality, let effort):
  let first = Int(((from ?? 0) * film.framesPerSecond).rounded())
  let last = Int(((to ?? stage.board.seconds) * film.framesPerSecond).rounded())
  guard first < last else { refuse("--from must come before --to") }
  let encoder = startEncoder(film, quality: quality ?? film.quality, effort: effort ?? film.effort, to: order.out)
  var buffer = [UInt8](repeating: 0, count: film.width * film.height * Pixel.bytes)
  for index in first..<last {
    autoreleasepool { feed(encoder, reel, exposeFrame(reel, index: index, samples: samples, finish: frameFinish(stage, show, index: index), update: { frameUpdate(stage, show, time: $0) }), buffer: &buffer) }
  }
  finish(encoder)
  print("frames \(last - first) seconds \(Date().timeIntervalSince(started))")
case .stills(let times):
  do { try FileManager.default.createDirectory(at: order.out, withIntermediateDirectories: true) } catch { fatalError("could not make \(order.out.path): \(error)") }
  for time in times {
    autoreleasepool {
      let index = Int((time * film.framesPerSecond).rounded())
      writeStill(reel, exposeFrame(reel, index: index, samples: samples, finish: frameFinish(stage, show, index: index), update: { frameUpdate(stage, show, time: $0) }), to: order.out.appendingPathComponent(String(format: "still-%06.2f.png", time)))
    }
  }
  print("stills \(times.count) seconds \(Date().timeIntervalSince(started))")
}
print("solids \(solidTally(world.glyphs).line)")
