import SwiftUI

// Íconos animados de los 4 tipos de alarma. Los mismos dibujos y tiempos que
// la app Android (IconosAlarma.kt y DronAnimado.kt) y la web
// (js/iconos-alarma.js), en una cuadrícula de 200 × 200:
//   ataque     tres balas que entran disparadas y salen; aviso rojo que late
//   accidente  avión que cae contra el cerro: explosión, esquirlas y humo
//   dron       el dron abre la pinza y suelta la bomba
//   desastre   sismo: la casa tiembla, el suelo se abre (IconoDesastre.swift)
// Con animar = false se dibuja un cuadro quieto que ya cuenta la escena.

enum TipoIcono {
    case ataque, accidente, dron, desastre

    /// Duración de un ciclo, en segundos.
    var segundos: Double {
        switch self {
        case .ataque: return 2.4
        case .accidente: return 2.8
        case .dron: return 2.6
        case .desastre: return 3.0
        }
    }

    /// Cuadro que se ve cuando está quieto.
    var fijo: CGFloat {
        switch self {
        case .ataque: return 0.5
        case .accidente: return 0.6
        case .dron: return 0.2
        case .desastre: return 0.7
        }
    }
}

/// Qué ícono le toca a una alarma (por la clave del tipo, el emoji o el nombre).
func tipoIcono(_ tipo: String?, _ icono: String?, _ titulo: String?) -> TipoIcono? {
    if esDesastre(tipo, icono, titulo) { return .desastre }
    let k = tipo ?? ""
    let primero = icono?.unicodeScalars.first?.value
    let n = (titulo ?? "").lowercased()
    if k.hasPrefix("dron") || primero == 0x1F6F8 || n.contains("dron") { return .dron }            // 🛸
    if k.hasPrefix("accidente") || primero == 0x2708 || n.contains("accidente") { return .accidente } // ✈
    if k.hasPrefix("ataque") || primero == 0x2694 || n.contains("ataque") { return .ataque }         // ⚔
    return nil
}

// ------------------------------------------------------------------ Animar al mantener presionado

private struct ClaveBotonPresionado: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Si el botón que contiene al ícono está presionado (ver EstiloQueAnima).
    var botonPresionado: Bool {
        get { self[ClaveBotonPresionado.self] }
        set { self[ClaveBotonPresionado.self] = newValue }
    }
}

/// Estilo de botón que avisa a su ícono cuando se mantiene el dedo encima
/// (como el «hover» de la web y el botón de Android): el ícono se anima.
struct EstiloQueAnima: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .environment(\.botonPresionado, configuration.isPressed)
            .opacity(configuration.isPressed ? 0.9 : 1)
    }
}

// ------------------------------------------------------------------ Vista

struct IconoAlarma: View {
    let tipo: TipoIcono
    /// Color del dron (silueta de un solo color); los demás traen sus colores.
    var color: Color = .white
    var animar = true
    /// Solo se mueve mientras se mantiene presionado el botón que lo contiene.
    var alPresionar = false

    @Environment(\.botonPresionado) private var presionado
    @State private var inicio: Date? = nil

    var body: some View {
        let mueve = animar && (!alPresionar || presionado)
        TimelineView(.animation(paused: !mueve)) { linea in
            Canvas { ctx, size in
                let ahora = linea.date.timeIntervalSinceReferenceDate
                let t: CGFloat
                if mueve {
                    // Arranca desde el cuadro quieto, sin salto
                    let desde = inicio?.timeIntervalSinceReferenceDate ?? 0
                    let vueltas = (ahora - desde) / tipo.segundos + Double(inicio == nil ? 0 : tipo.fijo)
                    t = CGFloat(vueltas.truncatingRemainder(dividingBy: 1))
                } else {
                    t = tipo.fijo
                }
                let s = min(size.width, size.height) / 200
                ctx.translateBy(x: (size.width - 200 * s) / 2, y: (size.height - 200 * s) / 2)
                ctx.scaleBy(x: s, y: s)
                switch tipo {
                case .ataque:
                    DibujosAlarma.ataque(ctx, t)
                case .accidente:
                    DibujosAlarma.accidente(ctx, t)
                case .dron:
                    let giro = mueve ? CGFloat(ahora.truncatingRemainder(dividingBy: 0.15) / 0.15) * 2 * .pi : 0.6
                    DibujosAlarma.dron(ctx, t, giro: giro, color: color)
                case .desastre:
                    DibujoDesastre.dibujar(ctx, t: t)
                }
            }
        }
        .onChange(of: mueve, initial: true) { _, ahora in
            inicio = ahora && alPresionar ? Date() : nil
        }
        .accessibilityHidden(true)
    }
}

// ------------------------------------------------------------------ Rutas SVG

/// Lee una ruta SVG con comandos absolutos (M L H V Q C A Z), como las de la web.
enum RutaSVG {
    static func leer(_ d: String) -> Path {
        var fichas: [String] = []
        var actual = ""
        func cerrarFicha() {
            if !actual.isEmpty { fichas.append(actual); actual = "" }
        }
        for ch in d {
            if ch.isLetter {
                cerrarFicha()
                fichas.append(String(ch))
            } else if ch == "-" {
                cerrarFicha()
                actual.append(ch)
            } else if ch == " " || ch == "," {
                cerrarFicha()
            } else {
                actual.append(ch)
            }
        }
        cerrarFicha()

        var p = Path()
        var i = 0
        var comando = "M"
        var punto = CGPoint.zero
        var inicio = CGPoint.zero
        func numero() -> CGFloat {
            defer { i += 1 }
            return i < fichas.count ? CGFloat(Double(fichas[i]) ?? 0) : 0
        }
        while i < fichas.count {
            if let letra = fichas[i].first, letra.isLetter {
                comando = fichas[i]
                i += 1
                if comando == "Z" {
                    p.closeSubpath()
                    punto = inicio
                    continue
                }
            }
            switch comando {
            case "M":
                let x = numero(), y = numero()
                punto = CGPoint(x: x, y: y)
                inicio = punto
                p.move(to: punto)
                comando = "L"
            case "L":
                let x = numero(), y = numero()
                punto = CGPoint(x: x, y: y)
                p.addLine(to: punto)
            case "H":
                punto = CGPoint(x: numero(), y: punto.y)
                p.addLine(to: punto)
            case "V":
                punto = CGPoint(x: punto.x, y: numero())
                p.addLine(to: punto)
            case "Q":
                let cx = numero(), cy = numero(), x = numero(), y = numero()
                punto = CGPoint(x: x, y: y)
                p.addQuadCurve(to: punto, control: CGPoint(x: cx, y: cy))
            case "C":
                let c1x = numero(), c1y = numero(), c2x = numero(), c2y = numero(), x = numero(), y = numero()
                punto = CGPoint(x: x, y: y)
                p.addCurve(to: punto, control1: CGPoint(x: c1x, y: c1y), control2: CGPoint(x: c2x, y: c2y))
            case "A":
                let r = numero()
                _ = numero()   // radio vertical (aquí siempre igual al horizontal)
                _ = numero()   // rotación (siempre 0)
                let grande = numero() != 0
                let barrido = numero() != 0
                let x = numero(), y = numero()
                let destino = CGPoint(x: x, y: y)
                arco(&p, desde: punto, hasta: destino, radio: r, grande: grande, barrido: barrido)
                punto = destino
            default:
                i += 1
            }
        }
        return p
    }

    /// Arco circular de SVG, en tramos rectos cortos (mismo sentido que en la web).
    private static func arco(_ p: inout Path, desde a: CGPoint, hasta b: CGPoint, radio: CGFloat, grande: Bool, barrido: Bool) {
        let x1 = (a.x - b.x) / 2, y1 = (a.y - b.y) / 2
        var r = abs(radio)
        guard r > 0 else { p.addLine(to: b); return }
        let lambda = (x1 * x1 + y1 * y1) / (r * r)
        if lambda > 1 { r *= lambda.squareRoot() }
        let numerador = r * r * (r * r - y1 * y1 - x1 * x1)
        let denominador = r * r * (y1 * y1 + x1 * x1)
        var coef = denominador == 0 ? 0 : max(0, numerador / denominador).squareRoot()
        if grande == barrido { coef = -coef }
        let cx1 = coef * y1, cy1 = -coef * x1
        let cx = cx1 + (a.x + b.x) / 2, cy = cy1 + (a.y + b.y) / 2
        let t1 = atan2((y1 - cy1) / r, (x1 - cx1) / r)
        var dt = atan2((-y1 - cy1) / r, (-x1 - cx1) / r) - t1
        if !barrido && dt > 0 { dt -= 2 * .pi }
        if barrido && dt < 0 { dt += 2 * .pi }
        let pasos = 14
        for k in 1...pasos {
            let t = t1 + dt * CGFloat(k) / CGFloat(pasos)
            p.addLine(to: CGPoint(x: cx + r * cos(t), y: cy + r * sin(t)))
        }
    }
}

// ------------------------------------------------------------------ Dibujos

enum DibujosAlarma {
    static let contorno = Color(hex: 0x2B1D1A)
    static let grosor: CGFloat = 5

    static func tramo(_ t: CGFloat, _ a: CGFloat, _ b: CGFloat) -> CGFloat { min(1, max(0, (t - a) / (b - a))) }
    static func suave(_ x: CGFloat) -> CGFloat { x * x * (3 - 2 * x) }
    static func rad(_ g: CGFloat) -> CGFloat { g * .pi / 180 }
    static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    static func girar(_ c: inout GraphicsContext, _ grados: CGFloat, _ px: CGFloat, _ py: CGFloat) {
        c.translateBy(x: px, y: py)
        c.rotate(by: .degrees(Double(grados)))
        c.translateBy(x: -px, y: -py)
    }

    /// Relleno con contorno oscuro (el estilo de los íconos de ataque y accidente).
    static func figura(_ c: GraphicsContext, _ ruta: Path, _ relleno: Color, _ alfa: CGFloat = 1, _ trazo: CGFloat = grosor) {
        guard alfa > 0 else { return }
        var k = c
        k.opacity = k.opacity * Double(alfa)
        k.fill(ruta, with: .color(relleno))
        k.stroke(ruta, with: .color(contorno), style: StrokeStyle(lineWidth: trazo, lineCap: .round, lineJoin: .round))
    }

    static func linea(_ c: GraphicsContext, _ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat,
                      _ color: Color, _ ancho: CGFloat, _ alfa: CGFloat = 1) {
        guard alfa > 0 else { return }
        var k = c
        k.opacity = k.opacity * Double(alfa)
        var p = Path()
        p.move(to: pt(x1, y1))
        p.addLine(to: pt(x2, y2))
        k.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: ancho, lineCap: .round))
    }

    static func circulo(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat,
                        relleno: Color? = nil, trazo: CGFloat? = nil, guiones: [CGFloat] = []) {
        let p = Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        if let f = relleno { c.fill(p, with: .color(f)) }
        if let g = trazo {
            c.stroke(p, with: .color(contorno), style: StrokeStyle(lineWidth: g, lineCap: .round, dash: guiones))
        }
    }

    // ---------------------------------------------------------------- Ataque a la unidad

    static let balaBase = RutaSVG.leer("M-38 -10 H-31 V-6 H-28 V6 H-31 V10 H-38 Z")
    static let balaCasquillo = RutaSVG.leer("M-29 -9 H8 Q12 -9 12 -5 V5 Q12 9 8 9 H-29 Z")
    static let balaPunta = RutaSVG.leer("M12 -7 C24 -7 32 -3 39 0 C32 3 24 7 12 7 Z")
    static let centrosBalas: [CGPoint] = [CGPoint(x: 62, y: 104), CGPoint(x: 96, y: 138), CGPoint(x: 132, y: 166)]
    static let laton = Color(hex: 0xD4A86A)
    static let cobre = Color(hex: 0xB8733A)
    static let rojoAviso = Color(hex: 0xE5484D)
    static let crema = Color(hex: 0xF3ECDD)

    static func ataque(_ c: GraphicsContext, _ t: CGFloat) {
        circulo(c, 108, 118, 66, relleno: crema)
        circulo(c, 34, 60, 5, relleno: contorno)
        circulo(c, 158, 178, 7, trazo: 4)

        // Aviso: anillo punteado que gira y círculo rojo que late
        var anillo = c
        anillo.translateBy(x: 150, y: 58)
        anillo.rotate(by: .degrees(Double(360 * t)))
        circulo(anillo, 0, 0, 35, trazo: 4.5, guiones: [11, 9])

        let late = 1 + 0.12 * max(0, sin(t * .pi * 4))
        var aviso = c
        aviso.translateBy(x: 150, y: 58)
        aviso.scaleBy(x: late, y: late)
        aviso.translateBy(x: -150, y: -58)
        circulo(aviso, 150, 58, 24, relleno: rojoAviso, trazo: grosor)
        linea(aviso, 150, 46, 150, 61, .white, 6)
        circulo(aviso, 150, 70, 3.6, relleno: .white)

        // Balas: entran disparadas (en escalera), se quedan y salen
        for (i, centro) in centrosBalas.enumerated() {
            let d = 0.07 * CGFloat(i)
            let entra = suave(tramo(t, d, d + 0.2))
            let sale = tramo(t, 0.72 + d, 0.86 + d)
            let avance = -46 * (1 - entra) + 60 * sale * sale
            let alfa = entra * (1 - sale)
            if alfa <= 0 { continue }
            var k = c
            k.translateBy(x: centro.x, y: centro.y)
            k.rotate(by: .degrees(-40))
            k.translateBy(x: avance, y: 0)
            if (entra > 0.02 && entra < 0.98) || (sale > 0.02 && sale < 0.98) {
                linea(k, -62, -5, -46, -5, contorno, 4, alfa)
                linea(k, -68, 5, -48, 5, contorno, 4, alfa)
            }
            figura(k, balaBase, laton, alfa)
            figura(k, balaCasquillo, laton, alfa)
            figura(k, balaPunta, cobre, alfa)
            linea(k, -19, -3.5, -2, -3.5, .white, 4, alfa * 0.9)
        }
    }

    // ---------------------------------------------------------------- Accidente aéreo

    static let cerro = RutaSVG.leer("M8 188 L60 138 Q68 130 76 138 L100 160 L190 64 V188 Z")
    static let arbol = RutaSVG.leer("M40 116 L54 136 H47 L58 152 H48 L60 168 H20 L32 152 H22 L33 136 H26 Z")
    static let fuselaje = RutaSVG.leer("M-46 -7 C-20 -11 22 -11 34 -7 C45 -3 47 4 38 7 C20 10 -20 9 -46 5 Z")
    static let cola = RutaSVG.leer("M-42 -6 L-50 -28 L-38 -26 L-24 -8 Z")
    static let ala = RutaSVG.leer("M-8 3 L-24 20 L-12 20 L14 4 Z")
    static let ventanas = RutaSVG.leer("M0 -4 H18 A3 3 0 0 1 18 2 H0 A3 3 0 0 1 0 -4 Z")
    static let nubeRuta = RutaSVG.leer("M-18 6 A10 10 0 0 1 -12 -8 A13 13 0 0 1 10 -12 A11 11 0 0 1 20 4 A8 8 0 0 1 14 12 H-12 A7 7 0 0 1 -18 6 Z")
    static let estallido: Path = {
        var p = Path()
        for i in 0..<16 {
            let r: CGFloat = i % 2 == 0 ? 30 : 13
            let a = (CGFloat(i) * 22.5 - 90) * .pi / 180
            let q = CGPoint(x: 152 + cos(a) * r, y: 104 + sin(a) * r)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
        return p
    }()
    static let inicioVuelo = CGPoint(x: 5, y: 49)
    static let finVuelo = CGPoint(x: 107, y: 90.5)

    static func nube(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ escala: CGFloat, _ alfa: CGFloat) {
        guard alfa > 0 else { return }
        var k = c
        k.translateBy(x: x, y: y)
        k.scaleBy(x: escala, y: escala)
        figura(k, nubeRuta, Color(hex: 0xBFC2CB), alfa, grosor / escala)
    }

    static func accidente(_ c0: GraphicsContext, _ t: CGFloat) {
        // Sacudón al chocar
        let sacude: CGFloat = (t >= 0.5 && t <= 0.62) ? sin(t * 90) * 1.8 * (1 - tramo(t, 0.5, 0.62)) : 0
        var c = c0
        c.translateBy(x: sacude, y: 0)

        figura(c, cerro, Color(hex: 0xE7D6CF))
        linea(c, 40, 168, 40, 186, contorno, grosor)
        figura(c, arbol, Color(hex: 0xA3D65C))

        // Humo del choque: sube, crece y se disipa
        let h1 = tramo(t, 0.52, 1)
        nube(c, 140 - 10 * h1, 92 - 50 * h1, 0.4 + 0.7 * h1, tramo(t, 0.52, 0.6) * (1 - tramo(t, 0.75, 1)))
        let h2 = tramo(t, 0.58, 1)
        nube(c, 166 + 6 * h2, 84 - 54 * h2, 0.3 + 0.6 * h2, tramo(t, 0.58, 0.66) * (1 - tramo(t, 0.8, 1)))

        // Estela de humo que deja el avión al caer
        for (desde, p) in [(CGFloat(0.17), CGFloat(0.35)), (0.34, 0.7)] {
            let edad = tramo(t, desde, 0.85)
            let alfa = tramo(t, desde, desde + 0.05) * (1 - edad)
            let x = inicioVuelo.x + (finVuelo.x - inicioVuelo.x) * p - 8
            let y = inicioVuelo.y + (finVuelo.y - inicioVuelo.y) * p - 6 - 18 * edad
            nube(c, x, y, 0.45 + 0.3 * edad, alfa)
        }

        // Avión: entra, cae en línea recta contra el cerro y se esconde tras la explosión
        let vuelo = tramo(t, 0, 0.5)
        let alfaAvion = tramo(t, 0, 0.08) * (1 - tramo(t, 0.6, 0.7))
        if alfaAvion > 0 {
            var k = c
            k.translateBy(x: inicioVuelo.x + (finVuelo.x - inicioVuelo.x) * vuelo,
                          y: inicioVuelo.y + (finVuelo.y - inicioVuelo.y) * vuelo)
            k.rotate(by: .degrees(22))
            figura(k, cola, Color(hex: 0x4EA1F5), alfaAvion)
            figura(k, fuselaje, Color(hex: 0x93C9FF), alfaAvion)
            figura(k, ventanas, Color(hex: 0x4EA1F5), alfaAvion, 3)
            figura(k, ala, Color(hex: 0x4EA1F5), alfaAvion)
        }

        // Explosión y esquirlas
        let sube = suave(tramo(t, 0.48, 0.56))
        let alfaFuego = sube * (1 - tramo(t, 0.8, 0.9))
        if alfaFuego > 0 {
            let e = sube * (1 + 0.08 * sin(t * 60))
            var k = c
            k.translateBy(x: 152, y: 104)
            k.rotate(by: .degrees(Double(10 * sin(t * 20))))
            k.scaleBy(x: e, y: e)
            k.translateBy(x: -152, y: -104)
            figura(k, estallido, Color(hex: 0xFFE27A), alfaFuego)
            for i in 0..<6 {
                let a = rad(200 + CGFloat(i) * 32)
                let r1 = 36 + 10 * sube
                let r2 = r1 + 10
                linea(c, 152 + cos(a) * r1, 104 + sin(a) * r1, 152 + cos(a) * r2, 104 + sin(a) * r2, contorno, grosor, alfaFuego)
            }
        }
    }

    // ---------------------------------------------------------------- Ataque con dron
    // Silueta de un solo color con detalles calados (se ve el fondo a través).

    static func trazoDron(_ c: GraphicsContext, _ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat,
                          _ ancho: CGFloat, _ color: Color, cap: CGLineCap = .round, calar: Bool = false) {
        var k = c
        if calar { k.blendMode = .destinationOut }
        var p = Path()
        p.move(to: pt(x1, y1))
        p.addLine(to: pt(x2, y2))
        k.stroke(p, with: .color(calar ? .black : color), style: StrokeStyle(lineWidth: ancho, lineCap: cap))
    }

    static func bomba(_ c: GraphicsContext, _ color: Color) {
        var aletas = Path()
        aletas.addLines([pt(92, 76), pt(108, 76), pt(105, 90), pt(95, 90)])
        aletas.closeSubpath()
        c.fill(aletas, with: .color(color))
        trazoDron(c, 100, 78, 100, 89, 1.6, color, cap: .butt, calar: true)
        c.fill(Path(roundedRect: CGRect(x: 91, y: 88, width: 18, height: 36), cornerRadius: 9), with: .color(color))
        c.fill(Path(CGRect(x: 91, y: 88, width: 18, height: 10)), with: .color(color))
        trazoDron(c, 92, 113, 108, 113, 1.8, color, calar: true)
    }

    static func cuerpoDron(_ c: GraphicsContext, _ giro: CGFloat, _ t: CGFloat, _ color: Color) {
        trazoDron(c, 84, 52, 40, 40, 7, color)
        trazoDron(c, 116, 52, 160, 40, 7, color)
        for x: CGFloat in [40, 160] {
            c.fill(Path(roundedRect: CGRect(x: x - 7, y: 32, width: 14, height: 12), cornerRadius: 3), with: .color(color))
            trazoDron(c, x, 33, x, 26, 3, color, cap: .butt)
            // Disco borroso de la hélice y la pala que gira (vista de frente)
            var disco = c
            disco.opacity = disco.opacity * 0.22
            disco.fill(Path(ellipseIn: CGRect(x: x - 31, y: 23, width: 62, height: 6)), with: .color(color))
            let ancho = 30 * abs(cos(giro + (x > 100 ? 1.1 : 0))) + 3
            c.fill(Path(ellipseIn: CGRect(x: x - ancho, y: 24, width: ancho * 2, height: 4)), with: .color(color))
            c.fill(Path(ellipseIn: CGRect(x: x - 3.5, y: 22.5, width: 7, height: 7)), with: .color(color))
        }
        // Casco hexagonal con domo
        var casco = Path()
        casco.addLines([pt(80, 50), pt(88, 41), pt(112, 41), pt(120, 50), pt(114, 62), pt(86, 62)])
        casco.closeSubpath()
        c.fill(casco, with: .color(color))
        var domo = Path()
        domo.move(to: pt(88, 41))
        for i in 0...16 {
            let a = CGFloat.pi + CGFloat.pi * CGFloat(i) / 16
            domo.addLine(to: pt(100 + 12 * cos(a), 41 + 9 * sin(a)))
        }
        domo.closeSubpath()
        c.fill(domo, with: .color(color))
        // Detalles calados: franja y luz frontal que parpadea
        trazoDron(c, 90, 55, 110, 55, 2, color, calar: true)
        var luz = c
        luz.blendMode = .destinationOut
        luz.fill(Path(ellipseIn: CGRect(x: 96.8, y: 43.8, width: 6.4, height: 6.4)), with: .color(.black))
        if (t * 6).truncatingRemainder(dividingBy: 1) < 0.5 {
            c.fill(Path(ellipseIn: CGRect(x: 97.6, y: 44.6, width: 4.8, height: 4.8)), with: .color(Color(hex: 0xFF3B30)))
        }
    }

    static func pinza(_ c: GraphicsContext, _ abierta: CGFloat, _ color: Color) {
        c.fill(Path(roundedRect: CGRect(x: 94, y: 60, width: 12, height: 8), cornerRadius: 2), with: .color(color))
        var brazo = Path()
        brazo.move(to: pt(97, 66))
        brazo.addLine(to: pt(87, 78))
        brazo.addLine(to: pt(87, 93))
        brazo.addLine(to: pt(91, 98))
        let estilo = StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round)
        let angulo = 26 * abierta
        var izquierdo = c
        girar(&izquierdo, angulo, 97, 66)
        izquierdo.stroke(brazo, with: .color(color), style: estilo)
        var derecho = c
        derecho.translateBy(x: 200, y: 0)
        derecho.scaleBy(x: -1, y: 1)
        girar(&derecho, angulo, 97, 66)
        derecho.stroke(brazo, with: .color(color), style: estilo)
    }

    static func dron(_ c0: GraphicsContext, _ t: CGFloat, giro: CGFloat, color: Color) {
        // Capa propia: lo calado solo atraviesa el dron, no lo que haya detrás
        c0.drawLayer { c in
            let acento = Color(hex: 0xFF5A3C)
            let flota = sin(t * .pi * 4) * 3
            let ladeo = sin(t * .pi * 2) * 2.5
            let abierta = suave(tramo(t, 0.36, 0.44)) * (1 - suave(tramo(t, 0.86, 0.94)))

            // Onda de impacto abajo, con chispas
            let onda = tramo(t, 0.78, 1)
            if onda > 0 {
                let a = 1 - onda
                let rx = 8 + 52 * onda
                let ry = 2.5 + 8 * onda
                var k = c
                k.opacity = Double(a)
                k.stroke(Path(ellipseIn: CGRect(x: 100 - rx, y: 186 - ry, width: rx * 2, height: ry * 2)),
                         with: .color(acento), lineWidth: 4 * a + 1)
                for i in 0..<6 {
                    let ang = rad(200 + CGFloat(i) * 28)
                    let r1 = 6 + 30 * onda
                    let r2 = r1 + 10 * a
                    trazoDron(k, 100 + cos(ang) * r1, 184 + sin(ang) * r1 * 0.6,
                              100 + cos(ang) * r2, 184 + sin(ang) * r2 * 0.6, 3, acento)
                }
            }

            // La bomba: en la pinza, cae acelerando y se desvanece; luego aparece otra
            let caida = tramo(t, 0.40, 0.80)
            let aparece = tramo(t, 0.88, 0.98)
            let enPinza = t < 0.40 || t >= 0.88
            let alfa: CGFloat = t >= 0.88 ? aparece : (caida > 0 ? 1 - tramo(t, 0.72, 0.80) : 1)
            let bombaY = enPinza ? flota : flota * (1 - caida) + 70 * caida * caida
            if alfa > 0 {
                var k = c
                k.opacity = Double(alfa)
                k.translateBy(x: 0, y: bombaY)
                girar(&k, enPinza ? 0 : 8 * caida, 100, 100)
                bomba(k, color)
                if caida >= 0.05 && caida <= 0.9 {
                    let la = min(1, max(0, 1 - abs(caida - 0.45) * 2))
                    var l = c
                    l.opacity = Double(la * 0.9)
                    for (dx, largo) in [(CGFloat(-5), CGFloat(14)), (0, 22), (5, 10)] {
                        trazoDron(l, 100 + dx, 74 + bombaY - largo, 100 + dx, 74 + bombaY - 2, 2, color)
                    }
                }
            }

            // El dron: flota y se ladea un poco
            var k = c
            k.translateBy(x: 0, y: flota)
            girar(&k, ladeo, 100, 52)
            cuerpoDron(k, giro, t, color)
            pinza(k, abierta, color)
        }
    }
}
