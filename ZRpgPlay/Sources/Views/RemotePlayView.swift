import SwiftUI

struct RemotePlayView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("zrpg.remote.host") private var hostIP: String = "192.168.1.100"
    @AppStorage("zrpg.remote.mode") private var streamMode: String = "Chiaki (PS4/PS5)"
    @AppStorage("zrpg.remote.recentHosts") private var recentHostsRaw: String = ""
    @State private var statusText: String = "Enter your PS4/PS5 or Sunshine PC IP to launch Remote Play."

    private var recentHosts: [String] {
        recentHostsRaw.split(separator: ",").map(String.init).filter { !$0.isEmpty }
    }

    private var trimmedHostIP: String {
        hostIP.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Protocol", selection: $streamMode) {
                        Text("Chiaki (PS4/PS5)").tag("Chiaki (PS4/PS5)")
                        Text("Moonlight / Sunshine (PC)").tag("Moonlight / Sunshine (PC)")
                    }
                    .accessibilityLabel("Remote play protocol")
                    .accessibilityHint("Chooses between Chiaki and Moonlight streaming protocols")
                    TextField("Host IP (e.g. 192.168.1.100)", text: $hostIP)
                        .accessibilityLabel("Remote play host IP")
                        .accessibilityHint("Enter your PS4, PS5, or PC IP address")
                        .textContentType(.URL)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .submitLabel(.done)
                    if !recentHosts.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(recentHosts, id: \.self) { saved in
                                    Button(saved) {
                                        hostIP = saved
                                    }
                                    .lineLimit(1)
                                    .accessibilityHint("Sets host IP to \(saved)")
                                    .font(.caption2.monospaced().weight(.semibold))
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                                Button {
                                    recentHostsRaw = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .padding(4)
                                        .contentShape(Circle())
                                }
                                .buttonStyle(TactilePressStyle(scale: 0.92))
                                .accessibilityLabel("Clear Recent Hosts")
                                .accessibilityHint("Removes all saved remote play host IP addresses")
                            }
                        }
                    }
                } header: {
                    Text("Stream Target")
                        .lineLimit(1)
                        .accessibilityAddTraits(.isHeader)
                }

                Section("Launch") {
                    Button {
                        let cleanHost = trimmedHostIP
                        if !cleanHost.isEmpty {
                            var updated = recentHosts.filter { $0 != cleanHost }
                            updated.insert(cleanHost, at: 0)
                            recentHostsRaw = updated.prefix(5).joined(separator: ",")
                        }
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
                        let cleanHost = trimmedHostIP
                        Label(cleanHost.isEmpty ? "Connect to Host" : "Connect to \(cleanHost)", systemImage: "play.tv.fill")
                            .fontWeight(.semibold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .disabled(trimmedHostIP.isEmpty)
                    .accessibilityLabel("Connect to remote play host")
                    .accessibilityHint("Opens the selected remote play companion app")
                }

                Section("Companion Apps") {
                    if let moonlightURL = URL(string: "https://apps.apple.com/app/moonlight-game-streaming/id1000551566") {
                        Link(destination: moonlightURL) {
                            Label("Get Moonlight on App Store", systemImage: "arrow.up.right.square")
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .contentShape(Rectangle())
                        }
                        .accessibilityHint("Opens the App Store page for Moonlight Game Streaming")
                    }
                }

                Section("Status") {
                    Text(statusText)
                        .font(.caption)
                        .lineLimit(3)
                        .foregroundStyle(.secondary)
                        .accessibilityAddTraits(.updatesFrequently)
                }
            }
            .navigationTitle("PS4 / PC Remote Play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .buttonStyle(TactilePressStyle(scale: 0.94))
                        .accessibilityHint("Closes Remote Play settings")
                }
            }
        }
    }
}
