import Foundation

struct DeskTokens: Decodable {
  struct Cap: Decodable {
    let colour: String
    let roughness: Double
    let gap: Double
    let taper: Double
    let corner: Double
    let edge: Double
    let height: Double
    let dish: Double
    let sunk: Double
    let glow: Double
  }

  struct Legend: Decodable {
    let ink: String
    let weight: Double
    let letterSize: Double
    let symbolSize: Double
    let wordSize: Double
    let inset: Double
    let pixels: Int
  }

  struct Travel: Decodable {
    let rise: Double
    let depth: Double
  }

  struct Housing: Decodable {
    let colour: String
    let roughness: Double
    let clearance: Double
    let corner: Double
    let chamfer: Double
    let well: String
    let wellRoughness: Double
  }

  struct Panel: Decodable {
    let cornerPixels: Double
    let depth: Double
    let rim: Double
    let chamfer: Double
    let edge: String
    let roughness: Double
    let lift: Double
  }

  struct Mesh: Decodable {
    let columns: AtLeastOne
    let wallRows: AtLeastOne
    let edgeRows: AtLeastOne
    let topRows: AtLeastOne
    let arcShare: Double
    let floorGap: Double
    let leastRadius: Double
    let flatness: Double
    let cornerSegments: AtLeastOne
  }

  let cap: Cap
  let legend: Legend
  let travel: Travel
  let housing: Housing
  let panel: Panel
  let mesh: Mesh
}
