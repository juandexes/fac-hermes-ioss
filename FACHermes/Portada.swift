import SwiftUI

// Portada: SOLO los logos, la versión y el estado de la alarma. Todo lo demás
// (dar la alarma, administración, acerca y modo desarrollador) aparece al tocar
// 10 veces seguidas el escudo del CACOM 7. Igual que PantallaPortada.kt.

let versionApp: String = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "2.7"

struct PantallaPortada: View {
    @EnvironmentObject var e: Estado
    @StateObject private var contador = ContadorToques()

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Arpia.fondo.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 26) {
                    Image("logo_fac").resizable().scaledToFit().frame(height: 74)
                    HStack(spacing: 28) {
                        Image("escudo_cacom7").resizable().scaledToFit()
                            .frame(width: 124, height: 124).clipShape(Circle())
                            .contentShape(Circle())
                            .onTapGesture { tocarEscudo() }
                        Image("logo_emavi").resizable().scaledToFit()
                            .frame(width: 124, height: 124).clipShape(Circle())
                    }
                    Image("logo_hermes").resizable().scaledToFit()
                        .frame(width: 150, height: 150).clipShape(Circle())
                    EstadoDeLaAlarma()
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 56)
                .frame(maxWidth: .infinity)
            }
            Text("v\(versionApp)")
                .font(.caption.weight(.bold))
                .foregroundStyle(Arpia.textoSuave)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Arpia.borde, lineWidth: 1))
                .padding(14)
        }
    }

    private func tocarEscudo() {
        let faltan = contador.tocar()
        if faltan == 0 {
            e.desarrollador = true
            e.pestana = .ataques
            e.avisar("🛠️ Modo desarrollador activado")
        } else if faltan <= 5 {
            e.avisar("Faltan \(faltan) toques para el modo desarrollador")
        }
    }
}

/// «ESTADO DE LA ALARMA»: conectado / desconectado, y la alarma si hay una.
struct EstadoDeLaAlarma: View {
    @EnvironmentObject var e: Estado
    @State private var brillo = false

    var body: some View {
        let real = e.alarmas.first { !$0.simulada }
        let sim = e.alarmas.first { $0.simulada }
        let (titulo, detalle, color): (String, String, Color) = {
            if e.conectado == false { return ("DESCONECTADO", "Sin conexión con el servidor. Reintentando…", Color(hex: 0x9AA0A6)) }
            if let r = real { return ("🚨 ALARMA ACTIVA", "\(r.icono) \(r.titulo)", Color(hex: 0xDC2626)) }
            if let s = sim { return ("🟡 SIMULACRO ACTIVO", "\(s.icono) \(s.titulo)", Color(hex: 0xFACC15)) }
            if e.conectado == true { return ("CONECTADO", "Sin alarmas activas", Arpia.exito) }
            return ("CONECTANDO…", "Buscando el servidor del sistema", Arpia.textoSuave)
        }()
        let fuerte = real != nil || sim != nil

        VStack(spacing: 4) {
            Text("ESTADO DE LA ALARMA").font(.caption.weight(.bold)).tracking(2).foregroundStyle(Arpia.textoSuave)
            HStack(spacing: 8) {
                PuntoVivo(color: color, tamano: 10, latiendo: e.conectado != false)
                Text(titulo).font(.system(size: 22, weight: .black)).tracking(1).foregroundStyle(color)
            }
            // Ícono animado de la alarma activa (como en Android)
            if let a = real ?? sim, let dibujo = tipoIcono(a.tipo, a.icono, a.titulo) {
                IconoAlarma(tipo: dibujo, color: color).frame(width: 110, height: 110)
            }
            Text(detalle).font(.subheadline).foregroundStyle(Arpia.texto).multilineTextAlignment(.center)
        }
        .frame(maxWidth: 420)
        .padding(.horizontal, 18).padding(.vertical, 14)
        .background(color.opacity(brillo ? (fuerte ? 0.35 : 0.18) : 0.10))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(color, lineWidth: 1.5))
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { brillo = true }
        }
    }
}
