import AVFoundation

let resources = URL(fileURLWithPath: CommandLine.arguments[1])
let wav = try AVAudioFile(forReading: URL(fileURLWithPath: CommandLine.arguments[2]))
let buffer = AVAudioPCMBuffer(
  pcmFormat: wav.processingFormat, frameCapacity: AVAudioFrameCount(wav.length))!
try wav.read(into: buffer)
let samples = Array(
  UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
for lang in languages.keys.sorted() {

  let decoder = try StreamDecoder(language: lang, resources: resources)
  let input = lang == "ru" ? samples : [Float](repeating: 0, count: 16000)
  var previous = ""
  for i in stride(from: 0, to: input.count, by: 3200) {
    let partial = try decoder.push(Array(input[i..<min(input.count, i + 3200)]))
    if partial != previous {
      print(partial)
      previous = partial
    }
  }
  let result = try decoder.push([], final: true)
  print(lang, result)
  precondition(
    lang == "ru" ? (!previous.isEmpty && result.lowercased().contains("погода")) : result.isEmpty)
}
