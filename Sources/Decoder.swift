import Foundation

let languages = [
  "ru": "Русский", "en": "English", "uk": "Українська",
]

struct Failure: LocalizedError {
  let message: String
  var errorDescription: String? { message }
}

final class StreamDecoder {
  let models: OpaquePointer
  let session: OpaquePointer
  private var committed = [String]()
  private var draft = [String]()
  init(language: String, resources: URL) throws {
    guard languages[language] != nil else {
      throw Failure(message: String(localized: "Unknown dictation language"))
    }
    var error = [CChar](repeating: 0, count: 512)
    guard
      let model = tinyasr_load_file(
        resources.appendingPathComponent("en-ru-uk.tzf").path,
        resources.appendingPathComponent("silero_vad.onnx").path, &error, 512)
    else {
      throw Failure(message: String(cString: error))
    }

    tinyasr_set_threads(model, 4)
    guard let instance = tinyasr_session_new(model, language, nil, 4, 0, &error, 512) else {
      tinyasr_free(model)
      throw Failure(message: String(cString: error))
    }
    models = model
    session = instance
  }
  deinit {
    tinyasr_session_free(session)
    tinyasr_free(models)
  }
  private struct Word: Decodable { let text: String }
  private struct Event: Decodable {
    let type: String
    let words, open, tail: [Word]?
  }
  private func consume(_ ptr: UnsafePointer<CChar>?) throws {
    guard let ptr else { throw Failure(message: String(localized: "Speech recognition failed")) }
    let events = try JSONDecoder().decode([Event].self, from: Data(bytes: ptr, count: strlen(ptr)))
    for event in events {
      switch event.type {
      case "commit":
        committed += (event.words ?? []).map(\.text)
        draft = []
      case "replace":
        committed = (event.words ?? []).map(\.text)
        draft = []
      case "partial": draft = ((event.open ?? []) + (event.tail ?? [])).map(\.text)
      default: break
      }
    }
  }
  var confirmed: String {
    committed.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
  }
  func push(_ audio: [Float], final: Bool = false) throws -> String {
    if !audio.isEmpty { try consume(tinyasr_session_push(session, audio, audio.count)) }
    if final {
      try consume(tinyasr_session_finish(session))
      draft = []
    }
    return (committed + draft).joined(separator: " ").trimmingCharacters(
      in: .whitespacesAndNewlines)
  }
}
