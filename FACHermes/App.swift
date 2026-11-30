import SwiftUI
import UserNotifications

final class Delegado: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    // Con la app abierta la pantalla de alarma ya lo dice todo: sin banner encima
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([])
    }
}

@main
struct FACHermesApp: App {
    @UIApplicationDelegateAdaptor(Delegado.self) var delegado
    @StateObject private var estado = Estado()
    @Environment(\.scenePhase) private var fase

    var body: some Scene {
        WindowGroup {
            Raiz()
                .environmentObject(estado)
                .preferredColorScheme(.dark)
                .onAppear { estado.arrancar() }
                .onChange(of: fase) { _, nueva in
                    if nueva == .active {
                        Sonido.shared.mantenerVivo()
                        Task { await estado.revisar() }
                    }
                }
        }
    }
}

struct Raiz: View {
    @EnvironmentObject var e: Estado

    var body: some View {
        ZStack {
            Arpia.fondo.ignoresSafeArea()
            if e.desarrollador {
                Pestanas()
            } else {
                PantallaPortada()
            }
            if let a = e.enPantalla {
                PantallaAlarma(alarma: a, prueba: e.esPrueba, finalizada: e.finalizada) { e.entendido() }
                    .transition(.opacity)
                    .zIndex(10)
            }
            // Bloqueo total: sin archivo de acceso vigente no se ve nada más
            if let falta = e.faltaAcceso {
                PantallaArchivoAcceso(mensaje: falta)
                    .zIndex(15)
            }
            if let t = e.toast {
                VStack {
                    Spacer()
                    Text(t)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Color.black.opacity(0.85))
                        .clipShape(Capsule())
                        .padding(.bottom, 90)
                }
                .allowsHitTesting(false)
                .zIndex(20)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: e.enPantalla)
        .sheet(isPresented: $e.mostrarIngreso) { PantallaIngreso() }
    }
}

struct Pestanas: View {
    @EnvironmentObject var e: Estado

    var body: some View {
        TabView(selection: $e.pestana) {
            PantallaAtaques()
                .tabItem { Label("Ataques", systemImage: "light.beacon.max.fill") }
                .tag(Pestana.ataques)
            PantallaAdministracion()
                .tabItem { Label("Administración", systemImage: "gearshape.fill") }
                .tag(Pestana.admin)
            PantallaAcerca()
                .tabItem { Label("Acerca", systemImage: "info.circle.fill") }
                .tag(Pestana.acerca)
        }
        .tint(Arpia.cielo)
    }
}
