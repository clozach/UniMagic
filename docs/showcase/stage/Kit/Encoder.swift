import AppKit
import CoreImage

func writeStill(_ reel: Reel, _ image: CIImage, to url: URL) {
  guard let cg = reel.context.createCGImage(image, from: CGRect(origin: .zero, size: reel.size), format: .RGBA8, colorSpace: reel.sRGB),
        let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else { fatalError("could not encode \(url.path)") }
  do { try data.write(to: url) } catch { fatalError("could not write \(url.path): \(error)") }
}

struct Encoder {
  let process: Process
  let pipe: Pipe
}

func startEncoder(_ film: Look.Film, quality: Int, effort: String, to url: URL) -> Encoder {
  let process = Process()
  process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
  process.arguments = ["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "bgra", "-s", "\(film.width)x\(film.height)", "-r", "\(film.framesPerSecond)", "-i", "-",
                       "-an", "-c:v", "libx264", "-preset", effort, "-crf", "\(quality)", "-pix_fmt", "yuv420p", "-movflags", "+faststart", url.path]
  let pipe = Pipe()
  process.standardInput = pipe
  do { try process.run() } catch { fatalError("ffmpeg did not start: \(error)") }
  return Encoder(process: process, pipe: pipe)
}

func feed(_ encoder: Encoder, _ reel: Reel, _ image: CIImage, buffer: inout [UInt8]) {
  reel.context.render(image, toBitmap: &buffer, rowBytes: reel.film.width * Pixel.bytes, bounds: CGRect(origin: .zero, size: reel.size), format: .BGRA8, colorSpace: reel.sRGB)
  encoder.pipe.fileHandleForWriting.write(Data(buffer))
}

func finish(_ encoder: Encoder) {
  do { try encoder.pipe.fileHandleForWriting.close() } catch { fatalError("could not close the encoder: \(error)") }
  encoder.process.waitUntilExit()
  if encoder.process.terminationStatus != 0 { fatalError("ffmpeg failed") }
}
