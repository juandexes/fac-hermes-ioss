import SwiftUI

// Pestaña «Acerca del proyecto».

struct PantallaAcerca: View {
    @EnvironmentObject var e: Estado

    var body: some View {
        VStack(spacing: 0) {
            Encabezado(titulo: "Acerca del proyecto", subtitulo: "FAC · HERMES · Sistema de Alerta Temprana")
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 18) {
                        Spacer()
                        Image("logo_fac").resizable().scaledToFit().frame(height: 46)
                        Spacer()
                    }
                    HStack(spacing: 18) {
                        Spacer()
                        Image("escudo_cacom7").resizable().scaledToFit().frame(width: 72, height: 72).clipShape(Circle())
                        Image("logo_hermes").resizable().scaledToFit().frame(width: 92, height: 92).clipShape(Circle())
                        Image("logo_emavi").resizable().scaledToFit().frame(width: 72, height: 72).clipShape(Circle())
                        Spacer()
                    }

                    Tarjeta(acento: Arpia.cielo) {
                        Text("FAC Hermes").font(.title3.weight(.bold))
                        Text("Sistema de Alerta de Ataques a la Unidad").font(.subheadline.weight(.semibold))
                        Text("Cuando alguien autorizado da una alarma, todo el personal la recibe en segundos en su teléfono, con sirena y con la instrucción de qué hacer, y queda registro de todo.")
                            .font(.subheadline).foregroundStyle(Arpia.textoSuave)
                    }

                    Seccion(titulo: "Los cuatro tipos de alarma", icono: "light.beacon.max.fill")
                    filaTipo("⚔️", "Ataque a la unidad", "Hostigamiento, ataque armado, explosivos o intrusión hostil contra la base.")
                    filaTipo("✈️", "Accidente aéreo", "Accidente de una aeronave dentro de la base o en sus alrededores.")
                    filaTipo("🛸", "Ataque con dron", "Dron con explosivos o dron hostil sobrevolando o atacando la base.")
                    filaTipo("🏚️", "Desastre natural", "Sismo, inundación, deslizamiento, vendaval u otro desastre natural que afecta la base.")

                    Seccion(titulo: "Real y simulacro", icono: "circle.lefthalf.filled")
                    Tarjeta(acento: Arpia.rojo) {
                        Text("🔴 Rojo = alarma real").font(.subheadline.weight(.bold))
                        Text("Avisa a todo el personal de verdad: pantalla roja, sirena y, si están configurados, SMS, WhatsApp y llamada.")
                            .font(.caption).foregroundStyle(Arpia.textoSuave)
                    }
                    Tarjeta(acento: Arpia.amarillo) {
                        Text("🟡 Amarillo = simulacro (ejercicio)").font(.subheadline.weight(.bold))
                        Text("Sigue el mismo camino que una real, pero todo se ve en AMARILLO y dice SIMULACRO para que nadie lo confunda.")
                            .font(.caption).foregroundStyle(Arpia.textoSuave)
                    }

                    Seccion(titulo: "Ficha técnica", icono: "doc.text.fill")
                    Tarjeta {
                        dato("Institución", "Escuela Militar de Aviación «Marco Fidel Suárez» — EMAVI")
                        dato("Fuerza", "Fuerza Aeroespacial Colombiana")
                        dato("Unidad", "Comando Aéreo de Combate N.º 7 — Cali")
                        dato("Autor", "CD1 Rodríguez Candela Juan Esteban")
                        dato("App iOS", "Swift · SwiftUI · versión \(versionApp)")
                        dato("Servidor", "Python · FastAPI · SQLite")
                        dato("Seguridad", "PBKDF2-SHA256 · TOTP · cookie HttpOnly · privilegios por usuario")
                        dato("Conexión", e.conectado == true ? "🟢 Conectado a \(Red.base.replacingOccurrences(of: "http://", with: ""))" : "🔴 Sin conexión")
                    }

                    Text("Herramienta de apoyo: este sistema no reemplaza el plan de defensa de la unidad ni sus medios de alarma (sirenas, radio).")
                        .font(.caption).foregroundStyle(Arpia.textoTenue)
                    Spacer(minLength: 40)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
        }
        .background(Arpia.fondo)
    }

    private func filaTipo(_ icono: String, _ nombre: String, _ detalle: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(icono).font(.system(size: 30))
            VStack(alignment: .leading, spacing: 2) {
                Text(nombre).font(.subheadline.weight(.bold))
                Text(detalle).font(.caption).foregroundStyle(Arpia.textoSuave)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Arpia.superficie)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func dato(_ campo: String, _ valor: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(campo.uppercased()).font(.caption2.weight(.bold)).tracking(1).foregroundStyle(Arpia.textoTenue)
            Text(valor).font(.subheadline)
        }
    }
}
