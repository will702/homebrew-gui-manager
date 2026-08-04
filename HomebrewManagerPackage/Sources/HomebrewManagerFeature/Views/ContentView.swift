import SwiftUI

public struct ContentView: View {
    @State private var model = AppModel()

    public init() {}

    public var body: some View {
        AppShellView(model: model)
    }
}

#Preview {
    ContentView()
}
