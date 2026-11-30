import Foundation
import SwiftUI
import AVFoundation
import AudioToolbox
import UserNotifications
import UIKit

// MARK: - Sonido: sirena, vibración y audio silencioso (mantiene viva la vigilancia)

final class Sonido {
    static let shared = Sonido()
    private var silencio: AVAudioPlayer?
    private var sirena: AVAudioPlayer?
    private var vibrador: Timer?

    private func sesion(mezclar: Bool) {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .default, options: mezclar ? [.mixWithOthers] : [.duckOthers])
        try? s.setActive(true)
    }

    /// iOS congela las apps en segundo plano. Con un audio en silencio sonando
    /// en bucle la app sigue viva y revisa las alarmas cada 2 s, como Android.
    func mantenerVivo() {
        sesion(mezclar: true)
        if silencio == nil, let u = Bundle.main.url(forResource: "silencio", withExtension: "wav") {
            silencio = try? AVAudioPlayer(contentsOf: u)
            silencio?.numberOfLoops = -1
            silencio?.volume = 0
        }
        if silencio?.isPlaying != true { silencio?.play() }
    }

    func sonarSirena() {
        sesion(mezclar: false)
        if sirena == nil, let u = Bundle.main.url(forResource: "sirena", withExtension: "wav") {
            sirena = try? AVAudioPlayer(contentsOf: u)
            sirena?.numberOfLoops = -1
        }
        sirena?.volume = 1
        sirena?.currentTime = 0
        sirena?.play()
        vibrador?.invalidate()
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        vibrador = Timer.scheduledTimer(withTimeInterval: 1.4, repeats: true) { _ in
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        }
    }

    func callar() {
        sirena?.stop()
        vibrador?.invalidate()
        vibrador = nil
        mantenerVivo()
    }
}

// MARK: - Avisos (notificaciones locales)

enum Avisos {
    static func pedirPermiso() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func mostrar(_ a: Alarma) {
        let c = UNMutableNotificationContent()
        c.title = a.simulada ? "🟡 SIMULACRO · \(a.icono) \(a.titulo)" : "🚨 ALARMA REAL · \(a.icono) \(a.titulo)"
        c.body = [a.instruccion, "📍 " + ([a.zona, a.ubicacion].compactMap { $0 }.joined(separator: " · "))]
            .compactMap { $0 }.joined(separator: "\n")
        c.sound = UNNotificationSound(named: UNNotificationSoundName("sirena.wav"))
        c.interruptionLevel = .timeSensitive
        let p = UNNotificationRequest(identifier: "alarma-\(a.id)", content: c, trigger: nil)
        UNUserNotificationCenter.current().add(p)
    }

    static func quitar(_ id: Int) {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ["alarma-\(id)"])
    }
}

// MARK: - Estado de la app (lo que en Android es EstadoApp + VigilanciaService)

enum Pestana: Hashable { case ataques, admin, acerca }

@MainActor
final class Estado: ObservableObject {
    @Published var conectado: Bool? = nil
    @Published var alarmas: [Alarma] = []
    @Published var usuario: Usuario? = nil
    @Published var desarrollador: Bool = UserDefaults.standard.bool(forKey: "desarrollador") {
        didSet { UserDefaults.standard.set(desarrollador, forKey: "desarrollador") }
    }
    @Published var pestana: Pestana = .ataques
    @Published var enPantalla: Alarma? = nil
    @Published var esPrueba = false
    @Published var finalizada = false
    @Published var mostrarIngreso = false
    @Published var toast: String? = nil
    @Published var ultimaRevision: Date? = nil
    /// Mensaje del servidor cuando falta el archivo de acceso vigente: mientras
    /// no sea nil la app solo muestra la pantalla que lo pide (bloqueo total).
    @Published var faltaAcceso: String? = nil

    private var avisadas: Set<Int> = Set(UserDefaults.standard.array(forKey: "avisadas") as? [Int] ?? [])
    private var tarea: Task<Void, Never>?
    private var tareaToast: Task<Void, Never>?

    func arrancar() {
        Sonido.shared.mantenerVivo()
        Avisos.pedirPermiso()
        guard tarea == nil else { return }
        tarea = Task { [weak self] in
            while !Task.isCancelled {
                await self?.revisar()
                try? await Task.sleep(nanoseconds: 2_000_000_000)
            }
        }
        Task { await cargarUsuario() }
    }

    func puede(_ permiso: String) -> Bool { usuario?.puede(permiso) ?? false }

    func avisar(_ texto: String) {
        toast = texto
        tareaToast?.cancel()
        tareaToast = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if !Task.isCancelled { self?.toast = nil }
        }
    }

    // ------------------------------------------------------------ Vigilancia (cada 2 s)

    func revisar() async {
        do {
            let j = try await Red.obtener("/alarmas/activas", espera: 8)
            let lista = ((j["alarmas"] as? [[String: Any]]) ?? []).map { Alarma($0) }
            conectado = true
            ultimaRevision = Date()
            if faltaAcceso != nil { faltaAcceso = nil }
            if lista != alarmas { alarmas = lista }
            procesar(lista)
        } catch let s as ErrorServidor where s.falta == Llaves.acceso {
            conectado = true
            if faltaAcceso != s.mensaje { faltaAcceso = s.mensaje }
        } catch {
            conectado = false
        }
    }

    private func procesar(_ lista: [Alarma]) {
        let ids = Set(lista.map { $0.id })
        if let a = enPantalla, !esPrueba, !ids.contains(a.id), !finalizada {
            finalizada = true
            Sonido.shared.callar()
            Avisos.quitar(a.id)
        }
        guard enPantalla == nil else { return }
        let pendientes = lista.filter { !avisadas.contains($0.id) }
        if let nueva = pendientes.first(where: { !$0.simulada }) ?? pendientes.first {
            mostrar(nueva, prueba: false)
        }
    }

    func mostrar(_ a: Alarma, prueba: Bool) {
        mostrarIngreso = false
        esPrueba = prueba
        finalizada = false
        enPantalla = a
        Sonido.shared.sonarSirena()
        if UIApplication.shared.applicationState != .active { Avisos.mostrar(a) }
    }

    func entendido() {
        if let a = enPantalla, !esPrueba, a.id >= 0 {
            marcarAvisada(a.id)
            Avisos.quitar(a.id)
        }
        Sonido.shared.callar()
        enPantalla = nil
        esPrueba = false
        finalizada = false
    }

    func marcarAvisada(_ id: Int) {
        avisadas.insert(id)
        UserDefaults.standard.set(Array(avisadas), forKey: "avisadas")
    }

    func probar(simulada: Bool, enSegundos: Int = 0) {
        if enSegundos <= 0 {
            mostrar(Alarma.prueba(simulada: simulada), prueba: true)
            return
        }
        avisar("La alarma de prueba sonará en \(enSegundos) s: bloquea el teléfono")
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(enSegundos) * 1_000_000_000)
            let a = Alarma.prueba(simulada: simulada)
            self?.mostrar(a, prueba: true)
            Avisos.mostrar(a)
        }
    }

    // ------------------------------------------------------------ Sesión

    func cargarUsuario() async {
        do {
            let j = try await Red.obtener("/auth/yo")
            if (j["autenticado"] as? Bool) == true, let u = j["usuario"] as? [String: Any] {
                usuario = Usuario(u)
            } else {
                usuario = nil
            }
        } catch {
            // Sin conexión: se conserva lo que había
        }
    }

    func salir() async {
        _ = try? await Red.enviar("/auth/logout")
        Red.borrarCookies()
        usuario = nil
        avisar("Sesión cerrada")
    }
}
