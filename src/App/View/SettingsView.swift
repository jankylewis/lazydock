import LazyDockCore
import ServiceManagement
import SwiftUI

/// The settings hub, laid out like System Settings > Desktop & Dock.
struct SettingsView: View {
    @ObservedObject var model: DockModel
    let resetPosition: () -> Void

    var body: some View {
        Form {
            Section("Size") {
                sliderRow("Icon size", value: $model.iconSize,
                          range: DockGeometry.minIconSize...DockGeometry.maxIconSize)
                Toggle("Magnification", isOn: $model.magnify)
                sliderRow("Magnified size", value: $model.largeSize, range: 16...DockModel.maxLargeSize)
                    .disabled(!model.magnify)
            }
            Section("Position") {
                Picker("Orientation", selection: $model.vertical) {
                    Text("Vertical").tag(true)
                    Text("Horizontal").tag(false)
                }
                .pickerStyle(.segmented)
                Toggle("Lock position and size", isOn: $model.locked)
                Button("Reset position on this display", action: resetPosition)
                hint("Drag the dock's background to move it anywhere, onto any display. Drag a corner to resize it.")
            }
            Section("Appearance") {
                Toggle("Show indicators for open applications", isOn: $model.showIndicators)
            }
            Section("macOS Dock") {
                HStack {
                    Button("Hide macOS Dock") { SystemDock.hide() }
                    Button("Show macOS Dock") { SystemDock.restore() }
                }
                Button("Copy layout from macOS Dock") { model.importNativeLayout() }
                hint("Copies apps, spacers, size, magnification and orientation. Replaces LazyDock's pinned items.")
            }
            Section("General") {
                Toggle("Open LazyDock at login", isOn: Binding(
                    get: { SMAppService.mainApp.status == .enabled },
                    set: { on in Self.setLogin(on) }))
                LabeledContent("Badges and window lists") {
                    if AXBridge.isTrusted {
                        Text("Allowed").foregroundStyle(.secondary)
                    } else {
                        Button("Allow in Accessibility…") { AXBridge.requestTrust() }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func sliderRow(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        LabeledContent(title) {
            HStack {
                Text("Small").font(.caption).foregroundStyle(.secondary)
                Slider(value: value, in: range, step: 1)
                Text("Large").font(.caption).foregroundStyle(.secondary)
                Text("\(Int(value.wrappedValue)) pt").monospacedDigit().frame(width: 52, alignment: .trailing)
            }
        }
    }

    private func hint(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(.secondary)
    }

    private static func setLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("LazyDock: open at login change failed: \(error.localizedDescription)")
        }
    }
}
