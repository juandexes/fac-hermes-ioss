import SwiftUI
import WebKit

// Pestaña «Administración»: sesión, personal y sistema, y el modo
// desarrollador (pruebas de la alarma y servidor). Las pantallas de gestión
// (dispositivos, usuarios, páginas, términos) son las del sistema, abiertas
// dentro de la app con la misma sesión.

struct Opcion: Identifiable {
    let titulo: String
    let detalle: String
    let icono: String
    let color: Color
    let pagina: String
    var permiso: String? = nil
    var soloRoot = false
    var id: String { pagina }
}

struct PantallaAdministracion: View {
    @EnvironmentObject var e: Estado
    @State private var abierta: Opcion? = nil
    @State private var confirmarBorrado = false
    @State private var aviso: (String, TipoMensaje)? = nil
    @State private var servidor = Red.base

    private let opciones: [Opcion] = [
        Opcion(titulo: "Dispositivos y contactos", detalle: "Quién recibe las alarmas y por qué canal", icono: "iphone.radiowaves.left.and.right", color: Arpia.cielo, pagina: "dispositivos.html", permiso: "dispositivos"),
        Opcion(titulo: "Usuarios y privilegios", detalle: "Crear usuarios, rangos y permisos", icono: "person.3.fill", color: Arpia.dorado, pagina: "usuarios.html", soloRoot: true),
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Encabezado(titulo: "Administración", subtitulo: "Sesión, personal y sistema")
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if let av = aviso { Mensaje(texto: av.0, tipo: av.1) }
                        Seccion(titulo: "Sesión", icono: "person.crop.circle")
                        sesion

                        Seccion(titulo: "Administración", icono: "gearshape.fill")
                        ForEach(opciones) { o in
                            let bloqueo = bloqueoDe(o)
                            FilaModulo(titulo: o.titulo, detalle: o.detalle, icono: o.icono, color: o.color, bloqueo: bloqueo) {
                                if bloqueo == "Inicia sesión" { e.mostrarIngreso = true } else if bloqueo == nil { abierta = o }
                            }
                        }
                        FilaModulo(titulo: "Borrar simulacros", detalle: "Quita todas las alarmas de simulacro (las reales no)",
                                   icono: "trash.fill", color: Arpia.aviso,
                                   bloqueo: e.usuario == nil ? "Inicia sesión" : (e.puede("simular") ? nil : "Sin privilegio")) {
                            if e.usuario == nil { e.mostrarIngreso = true } else { confirmarBorrado = true }
                        }

                        Seccion(titulo: "Modo desarrollador", icono: "hammer.fill")
                        desarrollador

                        // Créditos del proyecto (lo único que quedó de «Acerca del proyecto»)
                        Seccion(titulo: "Créditos", icono: "person.text.rectangle")
                        Tarjeta {
                            Text("FAC · HERMES · Sistema de Alerta Temprana").font(.subheadline.weight(.bold))
                            Text("Diseño, desarrollo y documentación: CD1 Juan Esteban Rodríguez Candela")
                                .font(.caption).foregroundStyle(Arpia.dorado)
                            Text("Escuela Militar de Aviación «Marco Fidel Suárez» (EMAVI) · Comando Aéreo de Combate N.º 7 · 2026")
                                .font(.caption).foregroundStyle(Arpia.textoSuave)
                        }

                        Text("Servidor: \(Red.base.replacingOccurrences(of: "http://", with: "")) · v\(versionApp)")
                            .font(.caption.monospaced()).foregroundStyle(Arpia.textoTenue)
                        Spacer(minLength: 40)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
            }
            .background(Arpia.fondo)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $abierta) { o in
                PaginaWeb(ruta: o.pagina)
                    .navigationTitle(o.titulo)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar(.visible, for: .navigationBar)
                    .ignoresSafeArea(edges: .bottom)
            }
            .alert("¿Borrar todos los simulacros?", isPresented: $confirmarBorrado) {
                Button("Borrar", role: .destructive) { Task { await borrarSimulacros() } }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Se quitan todas las alarmas de simulacro. Las alarmas reales no se tocan.")
            }
        }
    }

    @ViewBuilder private var sesion: some View {
        if let u = e.usuario {
            Tarjeta(acento: Arpia.exito) {
                Text("\(u.rango.map { $0 + " " } ?? "")\(u.nombreCorto)").font(.headline)
                Text(u.esRoot ? "Administrador · todos los privilegios" :
                        (u.permisos.isEmpty ? "Sin privilegios" : "Privilegios: " + u.permisos.joined(separator: ", ")))
                    .font(.caption).foregroundStyle(Arpia.textoSuave)
                BotonSecundario(texto: "Cerrar sesión", icono: "rectangle.portrait.and.arrow.right", color: Arpia.critico) {
                    Task { await e.salir() }
                }
            }
        } else {
            Tarjeta(acento: Arpia.cielo) {
                Text("Iniciar sesión").font(.headline)
                Text("Para dar alarmas y administrar el sistema.").font(.caption).foregroundStyle(Arpia.textoSuave)
                BotonPrincipal(texto: "Iniciar sesión", icono: "key.fill") { e.mostrarIngreso = true }
            }
        }
    }

    @ViewBuilder private var desarrollador: some View {
        Tarjeta(acento: Arpia.dorado) {
            HStack {
                PuntoVivo(color: e.conectado == true ? Arpia.exito : Arpia.critico, tamano: 8, latiendo: e.conectado == true)
                Text(e.conectado == true ? "Vigilancia activa: revisa cada 2 s" : "Sin conexión con el servidor")
                    .font(.subheadline.weight(.semibold))
            }
            if let r = e.ultimaRevision {
                Text("Última revisión: \(r.formatted(date: .omitted, time: .standard))")
                    .font(.caption).foregroundStyle(Arpia.textoSuave)
            }
            Text("La app mantiene la vigilancia aunque el teléfono esté bloqueado. No la cierres deslizándola hacia arriba.")
                .font(.caption).foregroundStyle(Arpia.textoSuave)
            HStack(spacing: 10) {
                Button { e.probar(simulada: false) } label: {
                    Text("🚨 Probar roja").font(.subheadline.weight(.bold)).frame(maxWidth: .infinity).padding(.vertical, 11)
                        .background(Arpia.rojo).foregroundStyle(.white).clipShape(RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain)
                Button { e.probar(simulada: true) } label: {
                    Text("🟡 Probar amarilla").font(.subheadline.weight(.bold)).frame(maxWidth: .infinity).padding(.vertical, 11)
                        .background(Arpia.amarillo).foregroundStyle(Arpia.tintaAmarilla).clipShape(RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain)
            }
            BotonSecundario(texto: "Probar con el teléfono bloqueado (10 s)", icono: "lock.iphone") {
                e.probar(simulada: false, enSegundos: 10)
            }
            Text("Servidor").font(.caption.weight(.bold)).foregroundStyle(Arpia.textoSuave)
            HStack {
                TextField("http://…", text: $servidor)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .keyboardType(.URL)
                    .padding(10).background(Arpia.elevada).clipShape(RoundedRectangle(cornerRadius: 10))
                Button("Guardar") { guardarServidor() }.fontWeight(.bold)
            }
            Button("Servidor de la unidad") { servidor = Red.servidorDeFabrica; guardarServidor() }
                .font(.caption)
            BotonSecundario(texto: "Salir del modo desarrollador", icono: "xmark.circle", color: Arpia.textoSuave) {
                e.desarrollador = false
                e.avisar("Modo desarrollador cerrado: vuelve la portada")
            }
        }
    }

    private func bloqueoDe(_ o: Opcion) -> String? {
        guard let u = e.usuario else { return "Inicia sesión" }
        if o.soloRoot && !u.esRoot { return "Solo root" }
        if let p = o.permiso, !u.puede(p) { return "Sin privilegio" }
        return nil
    }

    private func guardarServidor() {
        var t = servidor.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: " ", with: "")
        if t.isEmpty { return }
        if !t.lowercased().hasPrefix("http://") && !t.lowercased().hasPrefix("https://") { t = "http://" + t }
        while t.hasSuffix("/") { t.removeLast() }
        Red.base = t
        servidor = t
        e.avisar("Servidor guardado")
        Task { await e.revisar(); await e.cargarUsuario() }
    }

    private func borrarSimulacros() async {
        do {
            let r = try await Red.borrar("/simulaciones")
            let n = entero(r, "borradas") ?? entero(r, "borrados") ?? 0
            aviso = ("🧹 Simulacros borrados" + (n > 0 ? " (\(n))." : "."), .ok)
            await e.revisar()
        } catch {
            aviso = ("❌ " + Red.explicar(error), .error)
        }
    }
}

extension Opcion: Hashable {
    static func == (a: Opcion, b: Opcion) -> Bool { a.pagina == b.pagina }
    func hash(into h: inout Hasher) { h.combine(pagina) }
}

struct FilaModulo: View {
    let titulo: String
    let detalle: String
    let icono: String
    let color: Color
    let bloqueo: String?
    let alTocar: () -> Void

    var body: some View {
        Button(action: alTocar) {
            HStack(spacing: 12) {
                Image(systemName: icono)
                    .font(.system(size: 18))
                    .foregroundStyle(color)
                    .frame(width: 40, height: 40)
                    .background(color.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 2) {
                    Text(titulo).font(.subheadline.weight(.semibold)).foregroundStyle(Arpia.texto)
                    Text(detalle).font(.caption).foregroundStyle(Arpia.textoSuave).multilineTextAlignment(.leading)
                }
                Spacer()
                if let b = bloqueo {
                    Text("🔒 \(b)").font(.caption2.monospaced()).foregroundStyle(Arpia.textoTenue)
                } else {
                    Image(systemName: "chevron.right").foregroundStyle(Arpia.textoTenue)
                }
            }
            .padding(12)
            .background(Arpia.superficie)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Arpia.borde, lineWidth: 1))
            .opacity(bloqueo == "Sin privilegio" || bloqueo == "Solo root" ? 0.6 : 1)
        }
        .buttonStyle(.plain)
    }
}

/// Página del sistema dentro de la app, con la sesión de la app.
struct PaginaWeb: UIViewRepresentable {
    let ruta: String

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = UIColor(red: 4 / 255, green: 12 / 255, blue: 29 / 255, alpha: 1)
        web.scrollView.backgroundColor = web.backgroundColor
        web.allowsBackForwardNavigationGestures = true
        let almacen = config.websiteDataStore.httpCookieStore
        let cookies = Red.url("/").flatMap { HTTPCookieStorage.shared.cookies(for: $0) } ?? []
        let grupo = DispatchGroup()
        for c in cookies {
            grupo.enter()
            almacen.setCookie(c) { grupo.leave() }
        }
        grupo.notify(queue: .main) {
            if let u = Red.url(ruta) { web.load(URLRequest(url: u)) }
        }
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
