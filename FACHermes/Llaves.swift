import SwiftUI
import UniformTypeIdentifiers

// Archivos llave .hermes (ver llaves.py en el servidor). Igual que Llaves.kt en Android.
//
//   ACCESO   sin él vigente el servidor no responde nada, ni alarmas: la app
//            se tapa entera y lo pide (PantallaArchivoAcceso).
//   MAESTRA  autoriza ESTE celular (una vez) para activar, simular y
//            finalizar alarmas, además de la sesión con privilegio. El
//            servidor anota el equipo y devuelve su credencial; el archivo
//            se borra del teléfono. Vale hasta que se genere otro maestro.
//
// El servidor comprueba el archivo y devuelve su «token» cifrado: eso se
// guarda en el teléfono y viaja en las cabeceras X-Hermes-Acceso / X-Hermes-Maestra.

enum Llaves {
    static let acceso = "acceso"
    static let maestra = "maestra"

    static func token(_ clase: String) -> String? {
        UserDefaults.standard.string(forKey: "llave_\(clase)")
    }

    static func tiene(_ clase: String) -> Bool { token(clase) != nil }

    /// Lee el archivo elegido, lo comprueba en el servidor y, si es de la clase
    /// esperada y está vigente, guarda lo que devuelve el servidor. El archivo
    /// maestro se borra después (el celular ya quedó autorizado). Devuelve si se borró.
    @discardableResult
    static func cargar(url: URL, clase: String) async throws -> Bool {
        let permiso = url.startAccessingSecurityScopedResource()
        defer { if permiso { url.stopAccessingSecurityScopedResource() } }
        let datos = try Data(contentsOf: url)
        guard datos.count <= 20_000, let texto = String(data: datos, encoding: .utf8) else {
            throw ErrorServidor(codigo: 0, mensaje: "Ese no es un archivo .hermes.")
        }
        let r = try await Red.enviar("/llaves/cargar", ["texto": texto, "clase": clase])
        guard let t = r["token"] as? String, !t.isEmpty else {
            throw ErrorServidor(codigo: 0, mensaje: "El servidor no devolvió el archivo.")
        }
        UserDefaults.standard.set(t, forKey: "llave_\(clase)")
        guard clase == maestra else { return false }
        return (try? FileManager.default.removeItem(at: url)) != nil
    }

    static func quitar(_ clase: String) {
        UserDefaults.standard.removeObject(forKey: "llave_\(clase)")
        // El servidor también deja una cookie al cargarlo: se borra para que deje de valer aquí
        Red.borrarCookie("hermes_\(clase)")
    }
}

/// Botón que abre el selector de archivos de iOS y carga el .hermes elegido.
struct ElegirArchivoHermes: View {
    let clase: String
    let alCargar: (Bool) -> Void      // recibe si el archivo se borró del teléfono
    @State private var abrir = false
    @State private var ocupado = false
    @State private var error: String? = nil

    var body: some View {
        VStack(spacing: 10) {
            BotonPrincipal(texto: ocupado ? "Comprobando…" : "Elegir el archivo .hermes", icono: "folder.fill") {
                if !ocupado { abrir = true }
            }
            if let e = error { Mensaje(texto: e, tipo: .error) }
        }
        // Los .hermes no tienen tipo conocido: se muestran todos los archivos
        .fileImporter(isPresented: $abrir, allowedContentTypes: [.item]) { resultado in
            guard case .success(let url) = resultado else { return }
            ocupado = true
            error = nil
            Task { @MainActor in
                do {
                    let borrado = try await Llaves.cargar(url: url, clase: clase)
                    ocupado = false
                    alCargar(borrado)
                } catch let fallo {
                    ocupado = false
                    error = "❌ " + Red.explicar(fallo)
                }
            }
        }
    }
}

/// Tapa toda la app hasta que se cargue el archivo de acceso vigente.
struct PantallaArchivoAcceso: View {
    @EnvironmentObject var e: Estado
    let mensaje: String

    var body: some View {
        ZStack {
            Arpia.fondo.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    Text("FAC HERMES · SEGURIDAD")
                        .font(.system(size: 12, weight: .black)).tracking(2)
                        .foregroundStyle(Arpia.textoSuave)
                        .padding(.top, 60)
                    Text("🔐").font(.system(size: 64))
                    Text("Archivo de acceso del personal")
                        .font(.title2.weight(.black)).foregroundStyle(Arpia.texto)
                        .multilineTextAlignment(.center)
                    Text(mensaje)
                        .font(.body.weight(.semibold)).foregroundStyle(Arpia.texto)
                        .multilineTextAlignment(.center)
                    Text("Lo entrega el administrador del sistema (archivo .hermes). Mientras no esté cargado y vigente, esta app no funciona: tampoco llegan las alarmas.")
                        .font(.footnote).foregroundStyle(Arpia.textoSuave)
                        .multilineTextAlignment(.center)
                    ElegirArchivoHermes(clase: Llaves.acceso) { _ in
                        e.faltaAcceso = nil
                        e.avisar("✅ Archivo de acceso cargado")
                        Task { await e.revisar(); await e.cargarUsuario() }
                    }
                    Text(Red.base).font(.caption2.monospaced()).foregroundStyle(Arpia.textoTenue)
                }
                .frame(maxWidth: 460)
                .padding(24)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

/// Lo que espera el archivo maestro para continuar (activar o finalizar).
struct PedidoMaestra: Identifiable {
    let id = UUID()
    let mensaje: String
    let reintento: () -> Void
}

struct DialogoArchivoMaestro: View {
    let pedido: PedidoMaestra
    let alCargar: (Bool) -> Void
    @Environment(\.dismiss) private var cerrar

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("🗝️ Autorizar este celular").font(.title2.weight(.black)).foregroundStyle(.white)
            Text(pedido.mensaje).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
            Text("Se carga una sola vez: el celular queda autorizado hasta que se genere otro archivo maestro, y el archivo se borra del teléfono.")
                .font(.caption).foregroundStyle(.white.opacity(0.8))
            ElegirArchivoHermes(clase: Llaves.maestra) { borrado in
                cerrar()
                alCargar(borrado)
            }
            Button("Cancelar") { cerrar() }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
        }
        .padding(20)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Arpia.rojoOscuro.ignoresSafeArea())
    }
}

/// Tarjeta de la pestaña Ataques: si este celular tiene el archivo maestro, con «Cargar» o «Quitar».
struct TarjetaArchivoMaestro: View {
    let tiene: Bool
    let alCargar: () -> Void
    let alQuitar: () -> Void

    var body: some View {
        Tarjeta(acento: tiene ? Arpia.exito : Arpia.aviso) {
            Text(tiene ? "🗝️ Celular autorizado (archivo maestro)" : "🗝️ Celular sin autorizar")
                .font(.subheadline.weight(.bold))
            Text(tiene ? "Con tu usuario puedes activar y finalizar alarmas desde aquí, hasta que se genere otro archivo maestro."
                       : "Para activar o finalizar alarmas autoriza este celular con el archivo maestro (.hermes). Se carga una sola vez.")
                .font(.caption).foregroundStyle(Arpia.textoSuave)
            if tiene {
                BotonSecundario(texto: "Quitar autorización", icono: "trash", color: Arpia.critico, accion: alQuitar)
            } else {
                BotonPrincipal(texto: "Autorizar con archivo maestro", icono: "key.fill", accion: alCargar)
            }
        }
    }
}
