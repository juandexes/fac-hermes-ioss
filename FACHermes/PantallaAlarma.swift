import SwiftUI

// Pantalla de alarma: ROJA si es real, AMARILLA si es simulacro. Suena la
// sirena y vibra hasta que alguien toca ENTENDIDO. Si la alarma se finaliza
// en el sistema, se calla sola y lo dice. Igual que AlarmaActivity.kt.

struct PantallaAlarma: View {
    let alarma: Alarma
    let prueba: Bool
    let finalizada: Bool
    let alEntender: () -> Void
    @State private var pulso = false

    var body: some View {
        let amarilla = alarma.simulada
        let tinta: Color = amarilla ? Color(hex: 0x1F1600) : .white
        let oscuro = amarilla ? Color(hex: 0xA16207) : Color(hex: 0x7A1712)
        let claro = amarilla ? Color(hex: 0xFDE047) : Color(hex: 0xC0261C)

        ZStack {
            (pulso && !finalizada ? claro : oscuro).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    Text(finalizada ? "ALARMA FINALIZADA" : (amarilla ? "SIMULACRO · EJERCICIO" : "ALARMA REAL"))
                        .font(.system(size: 15, weight: .black)).tracking(3)
                        .foregroundStyle(tinta.opacity(0.9))
                        .padding(.top, 30)
                    if !prueba, let dibujo = tipoIcono(alarma.tipo, alarma.icono, alarma.titulo) {
                        IconoAlarma(tipo: dibujo, color: tinta, animar: !finalizada).frame(width: 170, height: 170)
                    } else {
                        Text(alarma.icono).font(.system(size: 96))
                            .scaleEffect(pulso && !finalizada ? 1.12 : 1)
                    }
                    Text(alarma.titulo)
                        .font(.system(size: 30, weight: .black))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(tinta)
                    if amarilla {
                        Text("SIMULACRO")
                            .font(.system(size: 44, weight: .black)).tracking(4)
                            .foregroundStyle(tinta)
                    }
                    if let i = alarma.instruccion {
                        Text(i)
                            .font(.system(size: 19, weight: .bold))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Color(hex: 0x1B0A08))
                            .padding(16)
                            .frame(maxWidth: .infinity)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    VStack(spacing: 6) {
                        Text("📍 " + [alarma.zona, alarma.ubicacion].compactMap { $0 }.joined(separator: " · "))
                            .font(.headline)
                        if let d = alarma.descripcion { Text(d).font(.subheadline) }
                        Text("🕐 " + fechaHora(alarma.fecha) + (alarma.activadaPor.map { " · por \($0)" } ?? ""))
                            .font(.footnote)
                            .opacity(0.85)
                    }
                    .multilineTextAlignment(.center)
                    .foregroundStyle(tinta)

                    if finalizada {
                        Text("✅ Esta alarma ya se finalizó en el sistema.")
                            .font(.headline)
                            .foregroundStyle(tinta)
                            .padding(12)
                            .frame(maxWidth: .infinity)
                            .background(Color.black.opacity(0.25))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    if prueba {
                        Text("PRUEBA del teléfono: no es una alarma del sistema.")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(tinta.opacity(0.85))
                    }

                    Button(action: alEntender) {
                        Text(finalizada ? "CERRAR" : "ENTENDIDO")
                            .font(.system(size: 24, weight: .black)).tracking(2)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                            .background(amarilla ? Color(hex: 0x1F1600) : Color.white)
                            .foregroundStyle(amarilla ? Color(hex: 0xFDE047) : Color(hex: 0x7A1712))
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 8)
                    .padding(.bottom, 30)
                }
                .padding(.horizontal, 22)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { pulso = true }
        }
    }
}
