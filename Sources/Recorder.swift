import AVFoundation

final class Recorder {
  private let engine = AVAudioEngine()
  private let lock = NSLock()
  private var samples = [Float]()
  private var total = 0
  private var level: Float = 0
  private var failed = false
  var meter: Float { lock.withLock { level } }
  var duration: Int { lock.withLock { total / 16000 } }

  func start() throws {
    let node = engine.inputNode
    let input = node.outputFormat(forBus: 0)
    guard input.sampleRate > 0, input.channelCount > 0,
      let output = AVAudioFormat(standardFormatWithSampleRate: 16000, channels: 1),
      let converter = AVAudioConverter(from: input, to: output)
    else {
      throw Failure(message: String(localized: "Microphone unavailable"))
    }
    node.installTap(onBus: 0, bufferSize: 2048, format: input) { [weak self] buffer, _ in
      guard let self else { return }
      self.lock.lock()
      defer { self.lock.unlock() }
      let size =
        AVAudioFrameCount(ceil(Double(buffer.frameLength) * 16000 / input.sampleRate)) + 128
      guard let out = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: size) else {
        self.failed = true
        return
      }
      var supplied = false
      var error: NSError?
      let status = converter.convert(to: out, error: &error) { _, flag in
        if supplied {
          flag.pointee = .noDataNow
          return nil
        }
        supplied = true
        flag.pointee = .haveData
        return buffer
      }
      guard status != .error, let channel = out.floatChannelData else {
        self.failed = true
        return
      }
      let data = UnsafeBufferPointer(start: channel[0], count: Int(out.frameLength))
      self.total += data.count
      self.samples.append(contentsOf: data)
      self.level = min(1, sqrt(data.reduce(0) { $0 + $1 * $1 } / Float(max(1, data.count))) * 12)
    }
    do { try engine.start() } catch {
      node.removeTap(onBus: 0)
      throw error
    }
  }

  func drain() -> [Float] {
    lock.withLock {
      defer { samples = [] }
      return samples
    }
  }

  func stop() throws -> [Float] {
    engine.stop()
    engine.inputNode.removeTap(onBus: 0)
    return try lock.withLock {
      if failed { throw Failure(message: String(localized: "Audio conversion failed")) }
      return samples
    }
  }
}
