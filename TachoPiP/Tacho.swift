import Combine
import CoreLocation
import UIKit

/// Liest das Tempo vom GPS und versorgt die Anzeige.
final class Tacho: NSObject, ObservableObject, CLLocationManagerDelegate {
    let pip = PiPController()

    @Published private(set) var status = ""
    @Published private(set) var authorization: CLAuthorizationStatus = .notDetermined
    @Published private(set) var precise = true
    @Published var useMph: Bool {
        didSet { UserDefaults.standard.set(useMph, forKey: "mph"); render() }
    }
    @Published var limit: Int {
        didSet { UserDefaults.standard.set(limit, forKey: "limit"); render() }
    }

    private let manager = CLLocationManager()
    private var metersPerSecond: Double?
    private var lastFix = Date.distantPast
    private var timer: Timer?
    private var inBackground = false

    override init() {
        useMph = UserDefaults.standard.bool(forKey: "mph")
        limit = UserDefaults.standard.integer(forKey: "limit")
        super.init()

        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = kCLDistanceFilterNone
        manager.activityType = .automotiveNavigation
        manager.pausesLocationUpdatesAutomatically = false

        pip.onStop = { [weak self] in
            // Fenster geschlossen, waehrend eine andere App vorne ist: GPS aus, Akku schonen
            guard let self = self, self.inBackground else { return }
            self.stopGps()
        }

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(didEnterBackground),
                           name: UIApplication.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(willEnterForeground),
                           name: UIApplication.willEnterForegroundNotification, object: nil)
        startTimer()
    }

    // MARK: App-Zustand

    @objc private func didEnterBackground() {
        inBackground = true
        // Kurz warten, weil das kleine Fenster beim Verlassen der App erst startet
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self = self, self.inBackground, !self.pip.isActive else { return }
            self.stopGps()
        }
    }

    @objc private func willEnterForeground() {
        inBackground = false
        pip.stop()
        startGps()
        startTimer()
    }

    private func startTimer() {
        guard timer == nil else { return }
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.render() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        render()
    }

    // MARK: Standort

    var isAuthorized: Bool {
        authorization == .authorizedWhenInUse || authorization == .authorizedAlways
    }

    private func startGps() {
        guard isAuthorized else { return }
        manager.allowsBackgroundLocationUpdates = true
        manager.startUpdatingLocation()
    }

    private func stopGps() {
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        metersPerSecond = nil
        timer?.invalidate()
        timer = nil
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorization = manager.authorizationStatus
        precise = manager.accuracyAuthorization == .fullAccuracy
        if authorization == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else {
            startGps()
        }
        render()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // Negative Werte bedeuten: kein gueltiges Tempo
        guard let fix = locations.last, fix.speed >= 0,
              abs(fix.timestamp.timeIntervalSinceNow) < 5 else { return }
        metersPerSecond = fix.speed
        lastFix = Date()
        render()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Voruebergehender Ausfall, die Anzeige wechselt nach 5 Sekunden auf "--"
    }

    // MARK: Anzeige

    private func render() {
        if Date().timeIntervalSince(lastFix) > 5 { metersPerSecond = nil }
        let value = SpeedMath.display(metersPerSecond, mph: useMph)

        let text: String
        if authorization == .denied || authorization == .restricted {
            text = "Standortfreigabe fehlt"
        } else if !precise {
            text = "Genauer Standort ist aus"
        } else if value == nil {
            text = "Suche GPS-Signal"
        } else {
            text = ""
        }
        if text != status { status = text }

        pip.show(SpeedFrame(value: value, unit: useMph ? "mph" : "km/h",
                            alert: limit > 0 && (value ?? 0) > limit))
    }
}

enum SpeedMath {
    /// Anzeigewert; GPS-Rauschen im Stand (unter 1,5 km/h) wird zu 0.
    static func display(_ metersPerSecond: Double?, mph: Bool) -> Int? {
        guard let speed = metersPerSecond, speed >= 0 else { return nil }
        let kmh = speed * 3.6
        if kmh < 1.5 { return 0 }
        return Int((mph ? kmh / 1.609344 : kmh).rounded())
    }
}
