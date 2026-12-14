import CoreFoundation
import Foundation

enum KeeperCommandResult: Sendable {
  case succeeded(String)
  case failed(String)
  var message: String {
    switch self {
    case .succeeded(let message), .failed(let message): return message
    }
  }
  var succeeded: Bool {
    if case .succeeded = self { return true }
    return false
  }
}
func executeKeeper(
  executable: URL, script: URL, arguments: [String], environment: [String: String]
) async -> KeeperCommandResult {
  let process = Process()
  let output = Pipe()
  let errors = Pipe()
  process.executableURL = executable
  process.arguments = [script.path] + arguments
  process.environment = environment
  process.standardOutput = output
  process.standardError = errors
  do {
    try process.run()
    let stderr = Task.detached { errors.fileHandleForReading.readDataToEndOfFile() }
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    let errorData = await stderr.value
    let finishedSuccessfully = process.terminationReason == .exit && process.terminationStatus == 0
    let resultData = !finishedSuccessfully && !errorData.isEmpty
      ? errorData : (data.isEmpty ? errorData : data)
    return interpretKeeperResult(resultData, finishedSuccessfully: finishedSuccessfully)
  } catch {
    return .failed(
      "The paired-phone helper could not run. Reopen the complete UniMagic app and check the paired phone."
    )
  }
}

func interpretKeeperResult(
  _ data: Data, finishedSuccessfully: Bool, now: Date = Date()
) -> KeeperCommandResult {
  guard let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
    return .failed(
      "The paired-phone helper returned an unreadable result. Check the phone is paired and try again."
    )
  }
  if let error = object["error"] as? String, !error.isEmpty {
    return .failed(String(error.prefix(500)))
  }
  let kind = object["kind"] as? String
  if finishedSuccessfully, kind == "healthy", let expiry = keeperTimestamp(object["expiresAt"]),
    expiry > now
  {
    return .succeeded(
      "Signing remains valid through " + expiry.formatted(date: .abbreviated, time: .omitted)
        + ".")
  }
  if finishedSuccessfully, kind == "renewed",
    let release = object["release"] as? [String: Any],
    let expiry = keeperTimestamp(release["expiresAt"]), expiry > now,
    let receipt = object["receipt"] as? String, !receipt.isEmpty,
    let verification = object["verification"] as? [String: Any],
    let installedURL = verification["installedURL"] as? String, !installedURL.isEmpty,
    installedURL == release["installedURL"] as? String,
    keeperTimestamp(verification["verifiedAt"]) != nil
  {
    return .succeeded(
      "The registered frozen iPhone release was renewed through "
        + expiry.formatted(date: .abbreviated, time: .omitted) + ".")
  }
  return .failed(
    "Signing renewal could not be verified. Check the paired-phone installation and try again.")
}

private func keeperTimestamp(_ value: Any?) -> Date? {
  guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
    number.doubleValue.isFinite, number.doubleValue > 0
  else { return nil }
  return Date(timeIntervalSince1970: number.doubleValue / 1000)
}
