import AVFoundation
import SwiftUI

struct ContentView: View {
    @ObservedObject var tacho: Tacho
    @ObservedObject var pip: PiPController

    private var denied: Bool {
        tacho.authorization == .denied || tacho.authorization == .restricted || !tacho.precise
    }

    var body: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 0)

            SpeedLayerView(pip: pip)
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color(uiColor: Palette.surface), lineWidth: 2)
                )

            Text(pip.isActive ? "Kleines Fenster ist aktiv" : tacho.status)
                .font(.callout)
                .foregroundColor(Color(uiColor: Palette.muted))
                .frame(minHeight: 24)

            Spacer(minLength: 0)

            Picker("Einheit", selection: $tacho.useMph) {
                Text("km/h").tag(false)
                Text("mph").tag(true)
            }
            .pickerStyle(.segmented)

            Stepper(value: $tacho.limit, in: 0...200, step: 10) {
                Text(tacho.limit == 0 ? "Warnung aus" : "Rot über \(tacho.limit) \(tacho.useMph ? "mph" : "km/h")")
            }

            if denied {
                button("Standort in den Einstellungen erlauben", primary: true) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            } else {
                button("Mit Apple Karten starten", primary: true) { pip.start(openMaps: true) }
                    .disabled(!pip.isPossible)
                    .opacity(pip.isPossible ? 1 : 0.5)
            }
            button(pip.isActive ? "Kleines Fenster schließen" : "Nur kleines Fenster", primary: false) {
                if pip.isActive { pip.stop() } else { pip.start(openMaps: false) }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundColor(Color(uiColor: Palette.ink))
        .background(Color(uiColor: Palette.background).ignoresSafeArea())
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .alert("Hinweis", isPresented: Binding(get: { pip.message != nil },
                                               set: { if !$0 { pip.message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(pip.message ?? "")
        }
    }

    private func button(_ title: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(primary ? .headline : .body)
                .frame(maxWidth: .infinity, minHeight: 54)
                .foregroundColor(Color(uiColor: primary ? Palette.background : Palette.ink))
                .background(Color(uiColor: primary ? Palette.go : Palette.surface))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}

/// Zeigt dieselbe Bildebene, aus der das PiP-Fenster entsteht.
struct SpeedLayerView: UIViewRepresentable {
    let pip: PiPController

    func makeUIView(context: Context) -> HostView {
        let view = HostView()
        view.pip = pip
        view.backgroundColor = Palette.background
        view.layer.addSublayer(pip.layer)
        return view
    }

    func updateUIView(_ uiView: HostView, context: Context) {}

    final class HostView: UIView {
        var pip: PiPController?

        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            pip?.layer.frame = bounds
            CATransaction.commit()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            DispatchQueue.main.async { [weak self] in self?.pip?.prepare() }
        }
    }
}
