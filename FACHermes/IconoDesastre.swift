import SwiftUI

// Ícono animado de «Desastre natural» (sismo): la casa tiembla, el suelo se
// abre en una grieta y el poste de luz se hunde y se va de lado. Mismo dibujo
// y tiempos que la app Android (IconosAlarma.kt) y la web (js/iconos-alarma.js),
// en una cuadrícula de 200 × 200 que se escala al tamaño que se le dé.
//
// Ciclo de 3 s:
//   0,00–0,14  calma: casa, poste con cables y el suelo entero
//   0,14–0,62  sismo: todo tiembla, la casa se mece y los cables se sacuden
//   0,20–0,44  el suelo se abre en una grieta y caen piedritas en ella
//   0,26–0,56  el poste se hunde en la grieta y se va de lado
//   0,84–0,98  todo vuelve a su sitio para repetir
// Con animar = false se dibuja un cuadro quieto que ya cuenta la escena.

/// ¿Esta alarma es de tipo «Desastre natural»? (por la clave, el ícono o el nombre)
func esDesastre(_ tipo: String?, _ icono: String?, _ titulo: String?) -> Bool {
    if tipo?.hasPrefix("desastre") == true { return true }
    if icono?.unicodeScalars.first?.value == 0x1F3DA { return true }   // 🏚
    let n = (titulo ?? "").lowercased()
    return n.contains("desastre") || n.contains("sismo") || n.contains("terremoto")
}

struct IconoDesastre: View {
    var animar = true

    var body: some View {
        TimelineView(.animation(paused: !animar)) { linea in
            Canvas { ctx, size in
                let t = animar
                    ? CGFloat(linea.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3.0) / 3.0)
                    : 0.7
                let s = min(size.width, size.height) / 200
                ctx.translateBy(x: (size.width - 200 * s) / 2, y: (size.height - 200 * s) / 2)
                ctx.scaleBy(x: s, y: s)
                DibujoDesastre.dibujar(ctx, t: t)
            }
        }
        .accessibilityHidden(true)
    }
}

private enum DibujoDesastre {
    static let noche = Color(hex: 0x14216B)          // contorno (azul noche, como el dibujo original)
    static let pared = Color(hex: 0xFFCB52)
    static let fronton = Color(hex: 0xFF9A1F)
    static let puerta = Color(hex: 0x6F64F2)
    static let techo = Color(hex: 0xE4477F)
    static let tierra = Color(hex: 0xDA6F5A)
    static let tierraOscura = Color(hex: 0xB9533F)
    static let pasto = Color(hex: 0xB5DD5C)
    static let pastoOscuro = Color(hex: 0x93B92A)
    static let hueco = Color(hex: 0x5A2430)
    static let poste = Color(hex: 0xC3CEFA)
    static let posteSombra = Color(hex: 0x8FA3F0)
    static let cruceta = Color(hex: 0xE0E6FF)
    static let cable = Color(hex: 0x7D6BF2)
    static let grosor: CGFloat = 5

    static let grietaX: CGFloat = 136                // centro de la grieta
    static let grietaIzq: [(CGFloat, CGFloat)] = [(0, -16), (0.25, -8), (0.42, -13), (0.7, -4)]   // (hondura, ancho)
    static let grietaDer: [(CGFloat, CGFloat)] = [(0.72, 5), (0.45, 13), (0.2, 8), (0, 15)]

    static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    static func poligono(_ puntos: [CGPoint]) -> Path {
        var p = Path()
        p.addLines(puntos)
        p.closeSubpath()
        return p
    }

    static let rutaCasa = poligono([pt(40, 121), pt(40, 80), pt(69, 51), pt(98, 80), pt(98, 121)])
    static let rutaFronton = poligono([pt(40, 94), pt(40, 80), pt(69, 51), pt(98, 80), pt(98, 94)])
    static let rutaPuerta = poligono([pt(59, 121), pt(59, 94), pt(79, 94), pt(79, 121)])
    static let rutaTecho = poligono([pt(18, 86), pt(69, 36), pt(120, 86), pt(112, 94), pt(69, 52), pt(26, 94)])
    static let rutaSombraSuelo: Path = {
        var p = Path()
        p.move(to: pt(15, 128))
        p.addLine(to: pt(60, 128))
        p.addQuadCurve(to: pt(96, 183), control: pt(68, 160))
        p.addLine(to: pt(15, 183))
        p.closeSubpath()
        return p
    }()
    static let rutaPasto: Path = {
        var p = Path()
        p.move(to: pt(15, 121))
        p.addLine(to: pt(185, 121))
        p.addLine(to: pt(185, 133))
        var x: CGFloat = 185
        while x > 15.5 {
            p.addQuadCurve(to: pt(x - 17, 133), control: pt(x - 8.5, 141))
            x -= 17
        }
        p.closeSubpath()
        return p
    }()
    static let rutaPoste = Path(CGRect(x: -7, y: -134, width: 14, height: 134))
    // Cables: punta de la cruceta (en el poste) → otro extremo (detrás de la casa o fuera del cuadro)
    static let cables: [(CGPoint, CGPoint)] = [
        (pt(-26, -122), pt(84, 56)),
        (pt(-22, -108), pt(88, 72)),
        (pt(22, -122), pt(206, 66)),
        (pt(20, -108), pt(206, 82)),
    ]
    static let crucetas: [(CGFloat, CGFloat, CGFloat)] = [(-122, -26, 22), (-108, -22, 20)]   // (y, desde, hasta)

    static func tramo(_ t: CGFloat, _ a: CGFloat, _ b: CGFloat) -> CGFloat { min(1, max(0, (t - a) / (b - a))) }
    static func suave(_ x: CGFloat) -> CGFloat { x * x * (3 - 2 * x) }

    /// Arco de circunferencia (ángulos en grados, en el sentido de las agujas del reloj).
    static func arco(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ desde: CGFloat, _ hasta: CGFloat) -> Path {
        var p = Path()
        for i in 0...16 {
            let a = (desde + (hasta - desde) * CGFloat(i) / 16) * .pi / 180
            let q = pt(cx + cos(a) * r, cy + sin(a) * r)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        return p
    }

    static func pieza(_ c: inout GraphicsContext, _ p: Path, _ relleno: Color?, trazo: CGFloat = grosor) {
        if let r = relleno { c.fill(p, with: .color(r)) }
        if trazo > 0 {
            c.stroke(p, with: .color(noche), style: StrokeStyle(lineWidth: trazo, lineCap: .round, lineJoin: .round))
        }
    }

    /// Puntos de la grieta (k: 0 cerrada, 1 abierta): baja por la izquierda y sube por la derecha.
    static func puntosGrieta(_ k: CGFloat) -> [CGPoint] {
        let hondo = 42 * k
        let p = { (f: CGFloat, dx: CGFloat) in pt(grietaX + dx * k, 121 + hondo * f) }
        return grietaIzq.map { p($0.0, $0.1) } + [pt(grietaX, 121 + hondo)] + grietaDer.map { p($0.0, $0.1) }
    }

    static func dibujar(_ ctx: GraphicsContext, t: CGFloat) {
        let pi = CGFloat.pi
        let sismo = sin(pi * tramo(t, 0.14, 0.62))
        let vuelve = 1 - suave(tramo(t, 0.84, 0.98))
        let k = suave(tramo(t, 0.2, 0.44)) * vuelve
        let cae: CGFloat = 11 * suave(tramo(t, 0.26, 0.56)) * vuelve
        let tiembla: CGFloat = 3 * sismo * sin(t * pi * 16)
        let angulo: CGFloat = 7 + cae + tiembla
        let pivote = pt(grietaX, 150 + 6 * k)
        let co = cos(angulo * pi / 180), si = sin(angulo * pi / 180)
        func enPoste(_ q: CGPoint) -> CGPoint {
            pt(pivote.x + q.x * co - q.y * si, pivote.y + q.x * si + q.y * co)
        }
        let vaiven = 6 * sismo * sin(t * pi * 14)
        let grieta = puntosGrieta(k)
        let rutaGrieta = poligono(grieta)

        var c = ctx
        c.translateBy(x: 2.6 * sismo * sin(t * pi * 26), y: sismo * sin(t * pi * 34))

        // Marcas de vibración a los lados
        if sismo > 0.01 {
            var v = c
            v.opacity = sismo
            let raya = StrokeStyle(lineWidth: 4, lineCap: .round)
            for r: CGFloat in [54, 64] { v.stroke(arco(69, 88, r, 160, 200), with: .color(noche), style: raya) }
            for r: CGFloat in [36, 46] { v.stroke(arco(150, 102, r, -20, 20), with: .color(noche), style: raya) }
        }

        // Cables (van detrás de la casa)
        for (punta, fin) in cables {
            let ini = enPoste(punta)
            var p = Path()
            p.move(to: ini)
            p.addQuadCurve(to: fin, control: pt((ini.x + fin.x) / 2, max(ini.y, fin.y) + 10 + vaiven))
            c.stroke(p, with: .color(cable), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }

        // Casa: se mece sobre su base
        do {
            var h = c
            h.translateBy(x: 69, y: 121)
            h.rotate(by: .degrees(Double(2.5 * sismo * sin(t * pi * 18))))
            h.translateBy(x: -69, y: -121)
            pieza(&h, rutaCasa, pared, trazo: 0)
            pieza(&h, rutaFronton, fronton, trazo: 0)
            pieza(&h, rutaCasa, nil)
            pieza(&h, rutaPuerta, puerta)
            pieza(&h, rutaTecho, techo)
        }

        // Suelo: tierra, sombra, pasto y la grieta
        c.fill(Path(CGRect(x: 15, y: 121, width: 170, height: 62)), with: .color(tierra))
        pieza(&c, rutaSombraSuelo, tierraOscura, trazo: 0)
        pieza(&c, rutaPasto, pasto, trazo: 0)
        do {
            var g = c
            g.clip(to: rutaPasto)
            g.fill(Path(CGRect(x: 15, y: 115, width: 45, height: 30)), with: .color(pastoOscuro))
        }
        if k > 0.01 { pieza(&c, rutaGrieta, hueco, trazo: 0) }

        // Piedritas que caen en la grieta
        for (i, dx) in [CGFloat(-12), 9, -4].enumerated() {
            let d = 0.06 * CGFloat(i)
            let f = tramo(t, 0.24 + d, 0.5 + d)
            let alfa = tramo(t, 0.24 + d, 0.27 + d) * (1 - tramo(t, 0.44 + d, 0.5 + d))
            if alfa <= 0 { continue }
            var p = c
            p.opacity = alfa
            let centro = pt(grietaX + dx * (1 - 0.7 * f), 118 + f * f * 36 * k)
            let piedra = Path(ellipseIn: CGRect(x: centro.x - 3.2, y: centro.y - 3.2, width: 6.4, height: 6.4))
            p.fill(piedra, with: .color(tierraOscura))
            p.stroke(piedra, with: .color(noche), lineWidth: 2.5)
        }

        // Poste: se ve sobre el suelo y dentro de la grieta (lo demás queda enterrado)
        do {
            var p = c
            var visible = Path(CGRect(x: -20, y: -20, width: 240, height: 141))
            visible.addPath(rutaGrieta)
            p.clip(to: visible)
            p.translateBy(x: pivote.x, y: pivote.y)
            p.rotate(by: .degrees(Double(angulo)))
            pieza(&p, rutaPoste, poste, trazo: 0)
            p.fill(Path(CGRect(x: 1, y: -62, width: 6, height: 62)), with: .color(posteSombra))
            pieza(&p, rutaPoste, nil)
            for (y, x1, x2) in crucetas {
                var l = Path()
                l.move(to: pt(x1, y))
                l.addLine(to: pt(x2, y))
                p.stroke(l, with: .color(noche), style: StrokeStyle(lineWidth: 8, lineCap: .round))
                p.stroke(l, with: .color(cruceta), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
        }

        // Contorno del suelo, con la muesca de la grieta
        var borde = Path()
        borde.move(to: grieta[grieta.count - 1])
        for q in [pt(185, 121), pt(185, 183), pt(15, 183), pt(15, 121)] + grieta { borde.addLine(to: q) }
        borde.closeSubpath()
        pieza(&c, borde, nil)
    }
}
