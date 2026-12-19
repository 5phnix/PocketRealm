import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                Text("Settings")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                glassCard(title: "Rotation & Display") {
                    Picker("Screen Orientation", selection: $store.controlConfig.orientationMode) {
                        ForEach(OrientationMode.allCases) { mode in
                            Text(mode.shortTitle).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: store.controlConfig.orientationMode) { newValue in
                        if store.activeGame != nil {
                            AppDelegate.applyOrientation(newValue)
                        }
                    }

                    Text("Choose Auto Rotate to play in either Portrait or Landscape while holding your phone sideways.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }

                glassCard(title: "Controller Layout") {
                    Picker("Control Style", selection: $store.controlConfig.style) {
                        ForEach(ControlStyle.allCases) { style in
                            Text(style.shortTitle).tag(style)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("Directional Input", selection: $store.controlConfig.directionalStyle) {
                        ForEach(DirectionalStyle.allCases) { style in
                            Text(style.shortTitle).tag(style)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Button Opacity")
                                .font(.subheadline)
                            Spacer()
                            Text("\(Int(store.controlConfig.opacity * 100))%")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.white.opacity(0.7))
                        }
                        Slider(value: $store.controlConfig.opacity, in: 0.2...1.0)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Button Scale")
                                .font(.subheadline)
                            Spacer()
                            Text(String(format: "%.1fx", store.controlConfig.scale))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.white.opacity(0.7))
                        }
                        Slider(value: $store.controlConfig.scale, in: 0.7...1.4)
                    }

                    Toggle("Haptic Feedback", isOn: $store.controlConfig.hapticsEnabled)
                    Toggle("Show Extra Keys (Menu / Shift / F5)", isOn: $store.controlConfig.showExtraKeys)
                    Toggle("Auto-Fade Idle Controls", isOn: $store.controlConfig.autoFadeControls)
                    Toggle("Hide Pad on Bluetooth Controller", isOn: $store.controlConfig.hideOnController)

                    Button {
                        store.controlConfig.resetOffsets()
                    } label: {
                        Text("Reset Dragged Control Positions")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                    }
                }

                glassCard(title: "About ZRpg Play") {
                    HStack {
                        Text("Engines Supported")
                        Spacer()
                        Text("RPG Maker MZ / MV / HTML5")
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .font(.subheadline)

                    HStack {
                        Text("Tip")
                        Spacer()
                        Text("Drag controls live inside any game's Pause menu")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.65))
                            .multilineTextAlignment(.trailing)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 100)
        }
    }

    private func glassCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.92))

            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.16), lineWidth: 0.8))
    }
}
