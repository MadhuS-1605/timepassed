import UIKit
import Capacitor

/// Registers the app's local (non-npm) Capacitor plugins.
class MainViewController: CAPBridgeViewController {
    override open func capacitorDidLoad() {
        bridge?.registerPluginInstance(SharedDefaultsPlugin())
        bridge?.registerPluginInstance(LiveActivityPlugin())
    }
}
