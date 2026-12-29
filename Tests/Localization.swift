import Foundation

let app = Bundle(path: CommandLine.arguments[1])!
let root = app.resourceURL!
var keys = Set<String>()
for (language, start) in [("en", "Start Dictation"), ("ru", "Начать диктовку")] {
  let folder = root.appendingPathComponent(language + ".lproj")
  let bundle = Bundle(url: folder)!
  let data = try Data(contentsOf: folder.appendingPathComponent("Localizable.strings"))
  let strings = try PropertyListDecoder().decode([String: String].self, from: data)
  if language == "en" { keys = Set(strings.keys) }
  precondition(keys == Set(strings.keys))
  precondition(String(localized: "Start Dictation", bundle: bundle) == start)
  let info = bundle.localizedString(forKey: "NSMicrophoneUsageDescription", value: nil, table: "InfoPlist")
  precondition(info.contains("MacDictate"))
  for (key, value) in strings {
    precondition(!value.isEmpty)
    let welcome = key.contains("%1$@")
    if welcome {
      let text = String(format: value, "⌥D")
      precondition(text.components(separatedBy: "⌥D").count == 3)
    }
  }
  print(language, strings.count, "localized strings")
}
