import SwiftUI

// Pestaña «Ataques»: tres botones ROJOS (alarma real) y, al lado de cada uno,
// uno AMARILLO (simulacro). Un toque abre la confirmación; otro la activa.
// Debajo, las alarmas activas con «Finalizar». Igual que PantallaAlarmas.kt.

struct Pedido: Identifiable {
    let tipo: TipoAlarma
    let simulacro: Bool
    var id: String { tipo.clave + (simulacro ? "-sim" : "-real") }
}

struct PantallaAtaques: View {
    @EnvironmentObject var e: Estado
    @State private var tipos: [TipoAlarma]? = nil
    @State private var errorTipos: String? = nil
    @State private var zonaId: Int? = nil
    @State private var pedido: Pedido? = nil
    @State private var aviso: (String, TipoMensaje)? = nil
    @State private var ocupado = false
    @State private var porFinalizar: Alarma? = nil
    @State private var avisarFin = true
    // Archivo maestro: activar, simular y finalizar lo piden (además del privilegio)
    @State private var tieneMaestra = Llaves.tiene(Llaves.maestra)
    @State private var pedirMaestra: PedidoMaestra? = nil
    @State private var quitarMaestra = false
    private let sinMaestra = "Para activar o finalizar alarmas autorice este celular con el ARCHIVO MAESTRO (.hermes). Se carga una sola vez."

    var body: some View {
        let puedeReal = e.puede("alarmas")
        let puedeSimular = e.puede("simular")

        VStack(spacing: 0) {
            Encabezado(titulo: "Ataques a la unidad", subtitulo: "CACOM 7 · FAC · HERMES")
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    EscudoCacom()
                    EstadoActual(alarmas: e.alarmas)
                    if let av = aviso { Mensaje(texto: av.0, tipo: av.1) }

                    Seccion(titulo: "Dar la alarma", icono: "light.beacon.max.fill")
                    if e.usuario == nil {
                        Tarjeta(acento: Arpia.cielo) {
                            Text("Inicia sesión para dar la alarma").font(.headline)
                            Text("Las alarmas que se activen igual te llegan a este teléfono, con o sin sesión.")
                                .font(.caption).foregroundStyle(Arpia.textoSuave)
                            BotonPrincipal(texto: "Iniciar sesión", icono: "key.fill") { e.mostrarIngreso = true }
                        }
                    }
                    if e.usuario != nil && (puedeReal || puedeSimular) {
                        TarjetaArchivoMaestro(tiene: tieneMaestra,
                                              alCargar: { pedirMaestra = PedidoMaestra(mensaje: sinMaestra, reintento: {}) },
                                              alQuitar: { quitarMaestra = true })
                    }
                    if let tipos = tipos {
                        ForEach(tipos) { t in
                            FilaTipo(tipo: t,
                                     puedeReal: puedeReal && !ocupado,
                                     puedeSimular: puedeSimular && !ocupado,
                                     conSesion: e.usuario != nil,
                                     alReal: { abrirPedido(Pedido(tipo: t, simulacro: false)) },
                                     alSimular: { abrirPedido(Pedido(tipo: t, simulacro: true)) })
                        }
                    } else if let err = errorTipos {
                        Mensaje(texto: "Sin conexión con el servidor: \(err)", tipo: .error)
                    } else {
                        Text("Cargando…").foregroundStyle(Arpia.textoSuave)
                    }
                    Text("Rojo avisa a todo el personal de verdad. Amarillo es un simulacro (ejercicio): se ve en amarillo en todas las pantallas.")
                        .font(.caption).foregroundStyle(Arpia.textoTenue)

                    Seccion(titulo: "Alarmas activas", icono: "clock.fill")
                    if e.alarmas.isEmpty {
                        Tarjeta(acento: Arpia.exito) {
                            Text("✅ No hay alarmas activas.").font(.subheadline.weight(.semibold)).foregroundStyle(Arpia.exito)
                        }
                    } else {
                        if puedeReal {
                            Tarjeta {
                                Toggle("Avisar el fin por SMS/WhatsApp", isOn: $avisarFin).tint(Arpia.cielo)
                            }
                        }
                        ForEach(e.alarmas) { a in
                            TarjetaActiva(alarma: a, puedeFinalizar: puedeReal && !ocupado) {
                                if Llaves.tiene(Llaves.maestra) {
                                    porFinalizar = a
                                } else {
                                    pedirMaestra = PedidoMaestra(mensaje: sinMaestra) { porFinalizar = a }
                                }
                            }
                        }
                    }
                    Spacer(minLength: 40)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
            .refreshable { await cargar(); await e.revisar() }
        }
        .background(Arpia.fondo)
        .task { await cargar() }
        .sheet(item: $pedido) { p in
            DialogoActivar(pedido: p, ocupado: ocupado) { cercania, lugar in
                Task { await activar(p, cercania: cercania, lugar: lugar) }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $pedirMaestra) { p in
            DialogoArchivoMaestro(pedido: p) { borrado in
                tieneMaestra = true
                aviso = (borrado ? "🗝️ Celular autorizado. El archivo maestro se borró del teléfono."
                                 : "🗝️ Celular autorizado. Por seguridad, borra el archivo maestro del teléfono.", .ok)
                // Se repite lo que se quería hacer, cuando ya cerró esta hoja
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { p.reintento() }
            }
            .presentationDetents([.medium])
        }
        .alert("¿Quitar la autorización?", isPresented: $quitarMaestra) {
            Button("Quitar", role: .destructive) {
                Llaves.quitar(Llaves.maestra)
                tieneMaestra = false
                aviso = ("🗝️ Se quitó la autorización de este celular.", .aviso)
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Este celular ya no podrá activar ni finalizar alarmas hasta que se vuelva a cargar el archivo maestro.")
        }
        .alert("¿Finalizar esta alarma?", isPresented: Binding(get: { porFinalizar != nil }, set: { if !$0 { porFinalizar = nil } })) {
            Button("Finalizar", role: .destructive) {
                if let a = porFinalizar { Task { await finalizar(a) } }
                porFinalizar = nil
            }
            Button("Cancelar", role: .cancel) { porFinalizar = nil }
        } message: {
            Text("«\(porFinalizar?.titulo ?? "")» se quitará de todas las pantallas." + (avisarFin ? "\n\nSe avisará el fin por SMS/WhatsApp." : ""))
        }
    }

    /// Sin archivo maestro ni se abre la confirmación: primero el archivo.
    private func abrirPedido(_ p: Pedido) {
        if Llaves.tiene(Llaves.maestra) {
            pedido = p
        } else {
            pedirMaestra = PedidoMaestra(mensaje: sinMaestra) { pedido = p }
        }
    }

    /// El servidor pidió el archivo maestro (falta o fue reemplazado): se pide y se repite.
    private func pedirMaestraPorError(_ s: ErrorServidor, reintento: @escaping () -> Void) {
        Llaves.quitar(Llaves.maestra)
        tieneMaestra = false
        // Espera a que se cierre la hoja de confirmación antes de abrir otra
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            pedirMaestra = PedidoMaestra(mensaje: s.mensaje, reintento: reintento)
        }
    }

    private func cargar() async {
        do {
            tipos = TipoAlarma.leer(try await Red.obtener("/alarmas/tipos"))
            errorTipos = nil
        } catch {
            if tipos == nil { errorTipos = Red.explicar(error) }
        }
        if zonaId == nil, let zonas = try? await Red.obtenerLista("/zonas") {
            zonaId = zonas.compactMap { entero($0, "id") }.first
        }
    }

    private func activar(_ p: Pedido, cercania: String, lugar: String) async {
        ocupado = true
        defer { ocupado = false; pedido = nil }
        let l = lugar.trimmingCharacters(in: .whitespacesAndNewlines)
        let cuerpo: [String: Any] = [
            "tipo": p.tipo.clave,
            "zona_id": zonaId.map { $0 as Any } ?? NSNull(),
            "cercania": cercania,
            "ubicacion": l.isEmpty ? (NSNull() as Any) : (l as Any),
        ]
        do {
            let r = try await Red.enviar(p.simulacro ? "/simulaciones/alarma" : "/alarmas", cuerpo)
            // Quien la activó no necesita que su propio teléfono le salte encima
            if let a = r["alarma"] as? [String: Any], let id = entero(a, "id") { e.marcarAvisada(id) }
            aviso = ((p.simulacro ? "🟡 Simulacro «\(p.tipo.nombre)» activado." : "🚨 Alarma «\(p.tipo.nombre)» activada.")
                     + " Ya aparece en todas las pantallas.", p.simulacro ? .aviso : .ok)
            await e.revisar()
        } catch let s as ErrorServidor where s.falta == Llaves.maestra {
            pedirMaestraPorError(s) { pedido = p }
        } catch {
            aviso = ("❌ " + Red.explicar(error), .error)
        }
    }

    private func finalizar(_ a: Alarma) async {
        ocupado = true
        defer { ocupado = false }
        do {
            let r = try await Red.enviar("/alarmas/\(a.id)/finalizar", ["notificar": avisarFin])
            let n = entero(r, "avisos_fin") ?? 0
            aviso = ("✅ Alarma finalizada." + (n > 0 ? " Se avisó el fin a \(n) contacto(s)." : ""), .ok)
            await e.revisar()
        } catch let s as ErrorServidor where s.falta == Llaves.maestra {
            pedirMaestraPorError(s) { porFinalizar = a }
        } catch {
            aviso = ("❌ " + Red.explicar(error), .error)
        }
    }
}

/// Escudo (10 toques = salir del modo desarrollador y volver a la portada).
struct EscudoCacom: View {
    @EnvironmentObject var e: Estado
    @StateObject private var contador = ContadorToques()

    var body: some View {
        HStack(spacing: 14) {
            Image("escudo_cacom7").resizable().scaledToFit().frame(width: 64, height: 64)
                .onTapGesture {
                    let faltan = contador.tocar()
                    if faltan == 0 {
                        e.desarrollador = false
                        e.avisar("Modo desarrollador cerrado: vuelve la portada")
                    } else if faltan <= 5 {
                        e.avisar("Faltan \(faltan) toques para cerrar el modo desarrollador")
                    }
                }
            VStack(alignment: .leading, spacing: 2) {
                Text("Comando Aéreo de Combate N.º 7").font(.subheadline.weight(.bold))
                Text("Base Aérea Marco Fidel Suárez · Cali").font(.caption).foregroundStyle(Arpia.textoSuave)
            }
        }
    }
}

struct EstadoActual: View {
    let alarmas: [Alarma]
    @State private var pulso = false

    var body: some View {
        let reales = alarmas.filter { !$0.simulada }.count
        let sims = alarmas.count - reales
        Group {
            if reales > 0 {
                HStack {
                    PuntoVivo(color: .white, tamano: 10)
                    Text("🚨 \(reales) ALARMA(S) REAL(ES) ACTIVA(S)" + (sims > 0 ? " · 🟡 \(sims) simulacro(s)" : ""))
                        .font(.subheadline.weight(.black)).foregroundStyle(.white)
                    Spacer()
                }
                .padding(14)
                .background(pulso ? Arpia.rojo : Arpia.rojoOscuro)
            } else if sims > 0 {
                HStack {
                    Text("🟡 \(sims) SIMULACRO(S) ACTIVO(S)").font(.subheadline.weight(.black)).foregroundStyle(Arpia.tintaAmarilla)
                    Spacer()
                }
                .padding(14)
                .background(Arpia.amarillo)
            } else {
                HStack {
                    PuntoVivo(color: Arpia.exito, tamano: 8)
                    Text("Sin alarmas activas").font(.subheadline.weight(.bold)).foregroundStyle(Arpia.exito)
                    Spacer()
                }
                .padding(14)
                .background(Arpia.exito.opacity(0.14))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Arpia.exito.opacity(0.5), lineWidth: 1))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .onAppear {
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { pulso = true }
        }
    }
}

struct FilaTipo: View {
    let tipo: TipoAlarma
    let puedeReal: Bool
    let puedeSimular: Bool
    let conSesion: Bool
    let alReal: () -> Void
    let alSimular: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            // ROJO: alarma real
            Button(action: alReal) {
                HStack(spacing: 12) {
                    // Quieto; se anima mientras se mantiene el dedo encima (como Android)
                    if let dibujo = tipoIcono(tipo.clave, tipo.icono, tipo.nombre) {
                        IconoAlarma(tipo: dibujo, alPresionar: true).frame(width: 52, height: 52)
                    } else {
                        Text(tipo.icono).font(.system(size: 34))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tipo.nombre).font(.system(size: 18, weight: .black)).foregroundStyle(.white)
                            .multilineTextAlignment(.leading)
                        Text(puedeReal ? "ALARMA REAL" : (conSesion ? "🔒 Sin privilegio" : "🔒 Inicia sesión"))
                            .font(.system(size: 11, weight: .bold)).tracking(1)
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14).padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 82)
                .background(LinearGradient(colors: [Arpia.rojo, Arpia.rojoOscuro], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(Color.black.opacity(puedeReal ? 0 : 0.45))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(EstiloQueAnima())
            .disabled(!puedeReal)
            .layoutPriority(1)

            // AMARILLO: simulacro
            Button(action: alSimular) {
                VStack(spacing: 2) {
                    Text("🟡").font(.system(size: 18))
                    Text("Simulacro").font(.system(size: 15, weight: .black)).foregroundStyle(Arpia.tintaAmarilla)
                    if !puedeSimular { Text("🔒").font(.system(size: 11)) }
                }
                .padding(8)
                .frame(width: 104)
                .frame(maxHeight: .infinity)
                .background(LinearGradient(colors: [Arpia.amarillo, Arpia.amarilloOscuro], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(Color.black.opacity(puedeSimular ? 0 : 0.45))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .disabled(!puedeSimular)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct TarjetaActiva: View {
    let alarma: Alarma
    let puedeFinalizar: Bool
    let alFinalizar: () -> Void

    var body: some View {
        Tarjeta(acento: alarma.simulada ? Arpia.amarillo : Arpia.rojo) {
            Text((alarma.simulada ? "🟡 SIMULACRO · " : "🚨 ") + "\(alarma.icono) \(alarma.titulo)").font(.headline)
            Text("📍 " + [alarma.zona, alarma.ubicacion].compactMap { $0 }.joined(separator: " · ")).font(.subheadline)
            if let i = alarma.instruccion { Text(i).font(.subheadline.weight(.semibold)) }
            Text("🕐 " + fechaHora(alarma.fecha) + (alarma.activadaPor.map { " · por \($0)" } ?? ""))
                .font(.caption).foregroundStyle(Arpia.textoSuave)
            if puedeFinalizar {
                BotonSecundario(texto: "✅ Finalizar", accion: alFinalizar)
            }
        }
    }
}

struct DialogoActivar: View {
    let pedido: Pedido
    let ocupado: Bool
    let alConfirmar: (String, String) -> Void
    @Environment(\.dismiss) private var cerrar
    @State private var cercania = "dentro"
    @State private var lugar = ""

    var body: some View {
        let sim = pedido.simulacro
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(sim ? "🟡 SIMULACRO · EJERCICIO" : "🚨 ALARMA REAL")
                    .font(.system(size: 12, weight: .black)).tracking(2).foregroundStyle(.white.opacity(0.9))
                Text("\(pedido.tipo.icono) \(pedido.tipo.nombre)").font(.title2.weight(.black)).foregroundStyle(.white)
                Text(pedido.tipo.instruccion)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color(hex: 0x1B0A08))
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                Text("¿Dónde? (opcional)").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                Picker("¿Dónde?", selection: $cercania) {
                    Text("Dentro").tag("dentro")
                    Text("Perímetro").tag("perimetro")
                    Text("Cerca").tag("cerca")
                }
                .pickerStyle(.segmented)
                TextField("Lugar exacto (opcional): Hangar 3, guardia norte…", text: $lugar)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: lugar) { _, v in if v.count > 200 { lugar = String(v.prefix(200)) } }
                Button {
                    alConfirmar(cercania, lugar)
                } label: {
                    Text(ocupado ? "Activando…" : (sim ? "ACTIVAR SIMULACRO" : "ACTIVAR ALARMA"))
                        .font(.headline.weight(.black))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(sim ? Arpia.amarillo : Color.white)
                        .foregroundStyle(sim ? Arpia.tintaAmarilla : Arpia.rojoOscuro)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .disabled(ocupado)
                Button("Cancelar") { cerrar() }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .disabled(ocupado)
            }
            .padding(20)
        }
        .background((sim ? Color(hex: 0x4A3A00) : Arpia.rojoOscuro).ignoresSafeArea())
    }
}
