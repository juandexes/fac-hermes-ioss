import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

// Paleta del sistema web (css/tokens.css), igual que Tema.kt de Android.
enum Arpia {
    static let fondo = Color(hex: 0x040C1D)
    static let superficie = Color(hex: 0x0F1B30)
    static let elevada = Color(hex: 0x16243A)
    static let borde = Color(hex: 0x233E4D)
    static let primario = Color(hex: 0x3566CC)
    static let cielo = Color(hex: 0x54B1DC)
    static let texto = Color(hex: 0xF0F6FC)
    static let textoSuave = Color(hex: 0xA1A5A9)
    static let textoTenue = Color(hex: 0x6A737C)
    static let dorado = Color(hex: 0xFBBF24)
    static let exito = Color(hex: 0x10B981)
    static let aviso = Color(hex: 0xF59E0B)
    static let critico = Color(hex: 0xEF4444)

    static let rojo = Color(hex: 0xDC2626)
    static let rojoOscuro = Color(hex: 0x7F1D1D)
    static let amarillo = Color(hex: 0xFACC15)
    static let amarilloOscuro = Color(hex: 0xEAB308)
    static let tintaAmarilla = Color(hex: 0x1F1600)
}

/// Punto que late (conectado / alarma).
struct PuntoVivo: View {
    let color: Color
    var tamano: CGFloat = 10
    var latiendo = true
    @State private var grande = false

    var body: some View {
        ZStack {
            Circle().fill(color.opacity(0.35))
                .frame(width: tamano * 2, height: tamano * 2)
                .scaleEffect(latiendo && grande ? 1 : 0.5)
                .opacity(latiendo && grande ? 0 : 1)
            Circle().fill(color).frame(width: tamano, height: tamano)
        }
        .frame(width: tamano * 2, height: tamano * 2)
        .onAppear {
            withAnimation(.easeOut(duration: 1.2).repeatForever(autoreverses: false)) { grande = true }
        }
    }
}

struct Tarjeta<Contenido: View>: View {
    var acento: Color? = nil
    @ViewBuilder var contenido: () -> Contenido

    var body: some View {
        VStack(alignment: .leading, spacing: 8) { contenido() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Arpia.superficie)
            .overlay(alignment: .leading) {
                if let acento = acento { Rectangle().fill(acento).frame(width: 4) }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Arpia.borde, lineWidth: 1))
    }
}

struct Seccion: View {
    let titulo: String
    let icono: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icono).foregroundStyle(Arpia.cielo)
            Text(titulo.uppercased()).font(.caption.weight(.bold)).tracking(1.5).foregroundStyle(Arpia.textoSuave)
            Rectangle().fill(Arpia.borde).frame(height: 1)
        }
        .padding(.top, 6)
    }
}

enum TipoMensaje { case ok, aviso, error }

struct Mensaje: View {
    let texto: String
    let tipo: TipoMensaje
    var body: some View {
        let color: Color = tipo == .ok ? Arpia.exito : (tipo == .aviso ? Arpia.aviso : Arpia.critico)
        Text(texto)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Arpia.texto)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(color.opacity(0.16))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.6), lineWidth: 1))
    }
}

struct BotonPrincipal: View {
    let texto: String
    var icono: String? = nil
    let accion: () -> Void
    var body: some View {
        Button(action: accion) {
            HStack {
                if let icono = icono { Image(systemName: icono) }
                Text(texto).fontWeight(.bold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Arpia.cielo)
            .foregroundStyle(Arpia.fondo)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

struct BotonSecundario: View {
    let texto: String
    var icono: String? = nil
    var color: Color = Arpia.cielo
    let accion: () -> Void
    var body: some View {
        Button(action: accion) {
            HStack {
                if let icono = icono { Image(systemName: icono) }
                Text(texto).fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .foregroundStyle(color)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.7), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

/// Encabezado de cada pestaña, como Pantalla(...) en Android.
struct Encabezado: View {
    let titulo: String
    let subtitulo: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(titulo).font(.title2.weight(.bold)).foregroundStyle(Arpia.texto)
            Text(subtitulo).font(.caption).foregroundStyle(Arpia.textoSuave)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(hex: 0x0A1A36))
    }
}

/// Cuenta los 10 toques seguidos del escudo del CACOM 7.
final class ContadorToques: ObservableObject {
    private var toques = 0
    private var ultimo = Date.distantPast

    /// Devuelve cuántos faltan (0 = se completó).
    func tocar(total: Int = 10) -> Int {
        let ahora = Date()
        toques = ahora.timeIntervalSince(ultimo) < 1.5 ? toques + 1 : 1
        ultimo = ahora
        let faltan = total - toques
        if faltan <= 0 { toques = 0; return 0 }
        return faltan
    }
}
