import AVFoundation
import VideoToolbox
import CoreGraphics
import Foundation

final class Footage {
  let take: Take
  private let asset: AVURLAsset
  private var stream: Stream?
  private var held: (index: Int, image: CGImage)?

  private struct Stream {
    let reader: AVAssetReader
    let output: AVAssetReaderTrackOutput
  }

  private enum Reading {
    static let skipAhead = 90
  }

  init(folder: URL) {
    take = decodeFile(folder.appendingPathComponent("take.json"))
    asset = AVURLAsset(url: folder.appendingPathComponent(take.video.file))
  }

  private func index(of buffer: CMSampleBuffer) -> Int {
    Int((CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(buffer)) * take.video.fps).rounded())
  }

  private func open(at index: Int) -> Stream {
    stream?.reader.cancelReading()
    guard let track = asset.tracks(withMediaType: .video).first else { fatalError("take \(take.id) has no video track") }
    do {
      let fresh = try AVAssetReader(asset: asset)
      let output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
      output.alwaysCopiesSampleData = false
      fresh.add(output)
      fresh.timeRange = CMTimeRange(start: CMTime(value: CMTimeValue(index), timescale: CMTimeScale(take.video.fps)), duration: .positiveInfinity)
      fresh.startReading()
      return Stream(reader: fresh, output: output)
    } catch { fatalError("take \(take.id) cannot be read: \(error)") }
  }

  private func picture(_ buffer: CMSampleBuffer) -> CGImage {
    var image: CGImage?
    if let pixels = CMSampleBufferGetImageBuffer(buffer) { VTCreateCGImageFromCVPixelBuffer(pixels, options: nil, imageOut: &image) }
    guard let image else { fatalError("take \(take.id) gave an unreadable frame") }
    return image
  }

  func frame(at seconds: Double) -> (index: Int, image: CGImage) {
    let wanted = min(take.video.frames - 1, max(0, Int((seconds * take.video.fps).rounded(.down))))
    if let held, held.index == wanted { return held }
    let reading: Stream
    if let stream, let held, wanted >= held.index, wanted <= held.index + Reading.skipAhead {
      reading = stream
    } else {
      reading = open(at: wanted)
      stream = reading
    }
    while let buffer = reading.output.copyNextSampleBuffer() {
      let found = index(of: buffer)
      if found > wanted { fatalError("take \(take.id) has no frame \(wanted); its next is \(found). The stage needs every frame of a steady \(take.video.fps) frames a second: encode the take again at that rate") }
      if found == wanted {
        let fresh = (index: wanted, image: picture(buffer))
        held = fresh
        return fresh
      }
    }
    fatalError("take \(take.id) ends before frame \(wanted), though its record counts \(take.video.frames) frames; write the take's real frame count into its record")
  }
}

struct Clip: Decodable {
  let take: String
  let from: Double
  let speed: Double
  let until: Double

  private static let fastest = 2.5

  func check(_ video: Take.Video) {
    guard speed > 0, speed <= Clip.fastest else { fatalError("clip of take \(take) plays at \(speed)×; the film allows more than 0 and at most \(Clip.fastest)×") }
    guard from >= 0, from < until else { fatalError("clip of take \(take) runs from \(from) to \(until); it must start at 0 or later and end after it starts") }
    guard until <= video.last else { fatalError("clip of take \(take) ends at \(until), after the recording's last frame at \(video.last)") }
  }

  func time(_ local: Double) -> Double { min(until, from + max(0, local) * speed) }

  func film(_ local: Double, start: Double) -> Double { start + (local - from) / speed }

  func plays(_ span: ClosedRange<Double>) -> Bool { span.lowerBound >= from && span.upperBound <= until }
}
