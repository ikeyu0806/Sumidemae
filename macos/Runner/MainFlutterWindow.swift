import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var probe: SystemProbe?
  private var windowChannel: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    self.setContentSize(NSSize(width: 1040, height: 720))
    self.center()
    self.minSize = NSSize(width: 720, height: 480)
    self.setFrameAutosaveName("SumidemaeMain")

    // Sumidemae draws its own title area on washi, like Temae.
    self.titleVisibility = .hidden
    self.titlebarAppearsTransparent = true
    self.styleMask.insert(.fullSizeContentView)
    self.isOpaque = true
    self.backgroundColor = NSColor(srgbRed: 0xEB / 255, green: 0xE5 / 255, blue: 0xD8 / 255, alpha: 1)

    RegisterGeneratedPlugins(registry: flutterViewController)
    let messenger = flutterViewController.engine.binaryMessenger
    probe = SystemProbe(messenger: messenger)
    setUpWindowChannel(messenger)

    super.awakeFromNib()
  }

  private func setUpWindowChannel(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "dev.ikeyu.sumidemae/window", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "startDrag":
        if let event = NSApp.currentEvent ?? self?.currentEvent {
          self?.performDrag(with: event)
        }
        result(nil)
      case "zoom":
        self?.zoom(nil)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    windowChannel = channel
  }
}
