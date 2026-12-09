import SwiftUI

// Select SwiftUI's original State property wrapper explicitly. New SDKs also export a State
// macro whose plugin is absent from some Command Line Tools installations. The wrapper keeps
// the app's macOS 13-compatible behavior and does not require that compiler plugin.
typealias ViewState<Value> = SwiftUI.State<Value>
