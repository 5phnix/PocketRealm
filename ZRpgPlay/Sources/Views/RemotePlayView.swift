import SwiftUI

struct RemotePlayView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("zrpg.remote.host") private var hostIP: String = "192.168.1.100"
    @AppStorage("zrpg.remote.mode") private var streamMode: String = "Chiaki (PS4/PS5)"
    @State private var statusText: String = "Enter your PS4/PS5 or Sunshine PC IP to launch Remote Play."

    var body: some View {
        NavigationStack {
            Form {
                Section("Stream Target") {
                    Picker("Protocol", selection: $streamMode) {
                        Text("Chiaki (PS4/PS5)").tag("Chiaki (PS4/PS5)")
                        Text("Moonlight / Sunshine (PC)").tag("Moonlight / Sunshine (PC)")
                    }
                    TextField("Host IP (e.g. 192.168.1.100)", text: $hostIP)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }

                Section("Launch") {
                    Button {
                        let cleanHost = hostIP.trimmingCharacters(in: .whitespacesAndNewlines)
                        let scheme = streamMode.contains("Chiaki") ? "chiaki://" : "moonlight://"
                        if !cleanHost.isEmpty,
                           let url = URL(string: "\(scheme)\(cleanHost)"),
                           UIApplication.shared.canOpenURL(url) {
                            UIApplication.shared.open(url)
                            statusText = "Launching \(streamMode)…"
                        } else {
                            statusText = cleanHost.isEmpty
                                ? "Enter a valid host IP address first."
                                : "Install Chiaki or Moonlight on iOS for 60 FPS hardware-decoded PS4/PC streaming."
                        }
                    } label: {
                        Label("Connect to \(hostIP.trimmingCharacters(in: .whitespacesAndNewlines))", systemImage: "play.tv.fill")
                            .fontWeight(.semibold)
                    }
                }

                Section("Status") {
                    Text(statusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("PS4 / PC Remote Play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
