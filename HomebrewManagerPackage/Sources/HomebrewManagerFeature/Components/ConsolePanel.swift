import AppKit
import SwiftUI

struct ConsolePanel: View {
    @Bindable var logStore: CommandLogStore
    var onCancel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        logStore.isConsoleExpanded.toggle()
                    }
                } label: {
                    Label(
                        logStore.isConsoleExpanded ? "Console" : "Show Console",
                        systemImage: logStore.isConsoleExpanded ? "chevron.down" : "chevron.right"
                    )
                    .font(.headline)
                }
                .buttonStyle(.plain)

                if logStore.isBusy {
                    ProgressView()
                        .controlSize(.small)
                        .padding(.leading, 4)
                    Text("Running…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if logStore.isBusy {
                    Button("Cancel", role: .destructive, action: onCancel)
                        .controlSize(.small)
                }

                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(logStore.combinedOutput, forType: .string)
                }
                .controlSize(.small)
                .disabled(logStore.entries.isEmpty)

                Button("Clear") {
                    logStore.clear()
                }
                .controlSize(.small)
                .disabled(logStore.entries.isEmpty || logStore.isBusy)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.bar)

            if logStore.isConsoleExpanded {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            if logStore.entries.isEmpty {
                                Text("Command output will appear here. Bulk read commands hide their JSON bodies.")
                                    .foregroundStyle(.secondary)
                                    .font(.system(.callout, design: .monospaced))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(12)
                            } else {
                                ForEach(logStore.entries) { entry in
                                    ConsoleEntryView(entry: entry)
                                        .id(entry.id)
                                }
                            }
                        }
                        .padding(8)
                    }
                    .background(Color(nsColor: .textBackgroundColor))
                    .onChange(of: logStore.scrollToken) { _, _ in
                        if let last = logStore.entries.last {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
                .frame(minHeight: 140, idealHeight: 180, maxHeight: 260)
            }
        }
        .background(.regularMaterial)
    }
}

private struct ConsoleEntryView: View {
    let entry: CommandLogEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("$ \(entry.command)")
                    .font(.system(.caption, design: .monospaced).weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Spacer()
                if entry.isRunning {
                    Text("running")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                } else if let code = entry.exitCode {
                    Text("exit \(code)")
                        .font(.caption2)
                        .foregroundStyle(code == 0 ? .green : .red)
                }
            }
            if entry.outputSuppressed && entry.output.isEmpty && entry.isRunning {
                Text("(running — output hidden)")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            } else if !entry.displayOutput.isEmpty {
                Text(entry.displayOutput)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let error = entry.errorMessage {
                Text(error)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.red)
            }
        }
        .padding(8)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
    }
}
