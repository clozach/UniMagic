import AppKit
import Carbon

/// ⌃⌘Space opens the picker from any app, for as long as UniMagic is running.
@MainActor final class InvocationShortcut {
  private let invoke: () -> Void
  private var key: EventHotKeyRef?
  private var handler: EventHandlerRef?
  init(invoke: @escaping () -> Void) { self.invoke = invoke }

  func start() {
    var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    let callback: EventHandlerUPP = { _, _, context in
      guard let context else { return OSStatus(eventNotHandledErr) }
      let owner = Unmanaged<InvocationShortcut>.fromOpaque(context).takeUnretainedValue()
      MainActor.assumeIsolated { owner.invoke() }
      return noErr
    }
    InstallEventHandler(GetApplicationEventTarget(), callback, 1, &event, Unmanaged.passUnretained(self).toOpaque(), &handler)
    let result = RegisterEventHotKey(
      UInt32(kVK_Space), UInt32(controlKey | cmdKey), EventHotKeyID(signature: 0x554D4147, id: 1),
      GetApplicationEventTarget(), 0, &key)
    if result != noErr { NSLog("UniMagic could not register Control-Command-Space (status %d).", result) }
  }

  func stop() {
    if let key { UnregisterEventHotKey(key) }
    if let handler { RemoveEventHandler(handler) }
    key = nil
    handler = nil
  }
}
