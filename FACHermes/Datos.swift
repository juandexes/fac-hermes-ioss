import Foundation

// Conversación con el servidor del Sistema de Alerta de Ataques (FastAPI, JSON).
// Mismas rutas que la app Android (Api.kt / Red.kt).

struct ErrorServidor: LocalizedError {
    let codigo: Int
    let mensaje: String
    /// Qué archivo llave pidió el servidor: "acceso" o "maestra" (ver Llaves.swift)
    var falta: String? = nil
    var errorDescription: String? { mensaje }
}

enum Red {
    static let servidorDeFabrica = "http://207.180.209.54:3003"

    static var base: String {
        get { UserDefaults.standard.string(forKey: "servidor") ?? servidorDeFabrica }
        set { UserDefaults.standard.set(newValue, forKey: "servidor") }
    }

    static let sesion: URLSession = {
        let c = URLSessionConfiguration.default
        c.httpCookieStorage = HTTPCookieStorage.shared
        c.httpCookieAcceptPolicy = .always
        c.httpShouldSetCookies = true
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        c.urlCache = nil
        c.timeoutIntervalForRequest = 20
        return URLSession(configuration: c)
    }()

    static func url(_ ruta: String) -> URL? {
        URL(string: base.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/" + ruta.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
    }

    static func pedir(_ metodo: String, _ ruta: String, cuerpo: [String: Any]? = nil, espera: TimeInterval = 15) async throws -> Any {
        guard let u = url(ruta) else { throw ErrorServidor(codigo: 0, mensaje: "Dirección del servidor no válida.") }
        var r = URLRequest(url: u, timeoutInterval: espera)
        r.httpMethod = metodo
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        r.setValue("HermesIOS/3.2", forHTTPHeaderField: "User-Agent")
        // Archivos llave: el de acceso en todo; el maestro, en lo que cambia algo
        if let t = Llaves.token(Llaves.acceso) { r.setValue(t, forHTTPHeaderField: "X-Hermes-Acceso") }
        if metodo != "GET", let t = Llaves.token(Llaves.maestra) { r.setValue(t, forHTTPHeaderField: "X-Hermes-Maestra") }
        if let cuerpo = cuerpo {
            r.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: cuerpo)
        }
        let (datos, respuesta) = try await sesion.data(for: r)
        let http = respuesta as? HTTPURLResponse
        let codigo = http?.statusCode ?? 0
        let json: Any = (try? JSONSerialization.jsonObject(with: datos, options: [.fragmentsAllowed])) ?? [String: Any]()
        if !(200..<300).contains(codigo) {
            throw ErrorServidor(codigo: codigo, mensaje: mensajeDeError(json, codigo),
                                falta: http?.value(forHTTPHeaderField: "x-hermes-falta"))
        }
        return json
    }

    static func obtener(_ ruta: String, espera: TimeInterval = 15) async throws -> [String: Any] {
        (try await pedir("GET", ruta, espera: espera)) as? [String: Any] ?? [:]
    }

    static func obtenerLista(_ ruta: String) async throws -> [[String: Any]] {
        (try await pedir("GET", ruta)) as? [[String: Any]] ?? []
    }

    @discardableResult
    static func enviar(_ ruta: String, _ cuerpo: [String: Any] = [:]) async throws -> [String: Any] {
        (try await pedir("POST", ruta, cuerpo: cuerpo)) as? [String: Any] ?? [:]
    }

    @discardableResult
    static func borrar(_ ruta: String) async throws -> [String: Any] {
        (try await pedir("DELETE", ruta)) as? [String: Any] ?? [:]
    }

    static func mensajeDeError(_ json: Any, _ codigo: Int) -> String {
        if let j = json as? [String: Any] {
            if let d = j["detail"] as? String, !d.isEmpty { return d }
            if j["detail"] is [Any] { return "Revisa los datos: hay campos que faltan o no son válidos." }
        }
        switch codigo {
        case 401: return "Inicia sesión para continuar."
        case 403: return "Tu usuario no tiene permiso para esto."
        case 404: return "El servidor no tiene esa función. ¿Es el sistema FAC Hermes actualizado?"
        case 500...599: return "El servidor tuvo un problema (\(codigo)). Intenta de nuevo."
        default: return "El servidor respondió con el código \(codigo)."
        }
    }

    static func explicar(_ e: Error) -> String {
        if let s = e as? ErrorServidor { return s.mensaje }
        if let u = e as? URLError {
            switch u.code {
            case .timedOut: return "El servidor no respondió a tiempo."
            case .cannotConnectToHost, .cannotFindHost: return "No se pudo conectar con el servidor."
            case .notConnectedToInternet: return "El teléfono no tiene internet."
            default: return u.localizedDescription
            }
        }
        return e.localizedDescription
    }

    /// Borra una cookie del servidor por su nombre (p. ej. la del archivo maestro).
    static func borrarCookie(_ nombre: String) {
        guard let u = url("/"), let cookies = HTTPCookieStorage.shared.cookies(for: u) else { return }
        cookies.filter { $0.name == nombre }.forEach { HTTPCookieStorage.shared.deleteCookie($0) }
    }

    /// Cierra la sesión también en el teléfono: borra las cookies del servidor.
    static func borrarCookies() {
        guard let u = url("/"), let cookies = HTTPCookieStorage.shared.cookies(for: u) else { return }
        cookies.forEach { HTTPCookieStorage.shared.deleteCookie($0) }
    }
}

// MARK: - Modelos (mismos nombres que el sistema web)

func texto(_ j: [String: Any], _ clave: String) -> String? {
    guard let s = j[clave] as? String else { return nil }
    return s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : s
}

func entero(_ j: [String: Any], _ clave: String) -> Int? {
    if let n = j[clave] as? Int { return n }
    if let n = j[clave] as? NSNumber { return n.intValue }
    if let s = j[clave] as? String { return Int(s) }
    return nil
}

func fechaDe(_ t: String?) -> Date? {
    guard let t = t, !t.isEmpty else { return nil }
    let iso = ISO8601DateFormatter()
    iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let d = iso.date(from: t) { return d }
    iso.formatOptions = [.withInternetDateTime]
    if let d = iso.date(from: t) { return d }
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = TimeZone(identifier: "UTC")
    let limpio = t.hasSuffix("Z") ? String(t.dropLast()) : t
    for patron in ["yyyy-MM-dd'T'HH:mm:ss.SSSSSS", "yyyy-MM-dd'T'HH:mm:ss.SSS", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm:ss"] {
        f.dateFormat = patron
        if let d = f.date(from: limpio) { return d }
    }
    return nil
}

func fechaHora(_ d: Date?) -> String {
    guard let d = d else { return "—" }
    let f = DateFormatter()
    f.locale = Locale(identifier: "es_CO")
    f.timeZone = TimeZone(identifier: "America/Bogota")
    f.dateFormat = "dd/MM/yyyy HH:mm"
    return f.string(from: d)
}

struct Alarma: Identifiable, Equatable {
    let id: Int
    let tipo: String
    let icono: String
    let titulo: String
    let zona: String
    let ubicacion: String?
    let descripcion: String?
    let instruccion: String?
    let activadaPor: String?
    let fecha: Date?
    let simulada: Bool

    init(id: Int, tipo: String, icono: String, titulo: String, zona: String, ubicacion: String?,
         descripcion: String?, instruccion: String?, activadaPor: String?, fecha: Date?, simulada: Bool) {
        self.id = id; self.tipo = tipo; self.icono = icono; self.titulo = titulo; self.zona = zona
        self.ubicacion = ubicacion; self.descripcion = descripcion; self.instruccion = instruccion
        self.activadaPor = activadaPor; self.fecha = fecha; self.simulada = simulada
    }

    init(_ j: [String: Any]) {
        id = entero(j, "id") ?? -1
        tipo = texto(j, "tipo") ?? ""
        icono = texto(j, "icono") ?? "🚨"
        var t = texto(j, "titulo") ?? "Alarma"
        for prefijo in ["SIMULACRO · ", "SIMULACRO - "] where t.hasPrefix(prefijo) { t = String(t.dropFirst(prefijo.count)) }
        titulo = t
        zona = texto(j, "zona") ?? "Todas las bases"
        ubicacion = texto(j, "ubicacion")
        descripcion = texto(j, "descripcion")
        instruccion = texto(j, "instruccion")
        activadaPor = texto(j, "activada_por")
        fecha = fechaDe(texto(j, "fecha"))
        simulada = (j["simulada"] as? Bool) ?? false
    }

    static func prueba(simulada: Bool) -> Alarma {
        Alarma(id: -1, tipo: "prueba", icono: simulada ? "🟡" : "🚨", titulo: "Prueba de la alarma del teléfono",
               zona: "Este teléfono", ubicacion: nil,
               descripcion: simulada ? "Así se ve un SIMULACRO en este teléfono." : "Así suena y se ve una alarma real del sistema.",
               instruccion: "Toca ENTENDIDO para apagarla.", activadaPor: nil, fecha: Date(), simulada: simulada)
    }
}

struct Usuario: Equatable {
    let usuario: String
    let nombreCorto: String
    let rango: String?
    let permisos: [String]
    let esRoot: Bool

    init(_ u: [String: Any]) {
        usuario = texto(u, "usuario") ?? ""
        nombreCorto = texto(u, "nombre_corto") ?? texto(u, "nombre") ?? texto(u, "usuario") ?? ""
        rango = texto(u, "rango")
        permisos = (u["permisos"] as? [String]) ?? []
        esRoot = (u["es_root"] as? Bool) ?? false
    }

    func puede(_ permiso: String) -> Bool { esRoot || permisos.contains(permiso) }
}

struct TipoAlarma: Identifiable {
    let clave: String
    let nombre: String
    let icono: String
    let instruccion: String
    let descripcion: String
    var id: String { clave }

    /// Los tipos tal como los define el servidor (alarmas.py), en su orden.
    static func leer(_ j: [String: Any]) -> [TipoAlarma] {
        guard let t = j["tipos"] as? [String: Any] else { return [] }
        let orden = ["ataque", "accidente", "dron", "desastre"]
        let claves = t.keys.sorted { a, b in
            let ia = orden.firstIndex(of: a) ?? 99, ib = orden.firstIndex(of: b) ?? 99
            return ia == ib ? a < b : ia < ib
        }
        return claves.compactMap { k in
            guard let o = t[k] as? [String: Any] else { return nil }
            return TipoAlarma(clave: k, nombre: texto(o, "nombre") ?? k, icono: texto(o, "icono") ?? "🚨",
                              instruccion: texto(o, "instruccion") ?? "", descripcion: texto(o, "descripcion") ?? "")
        }
    }
}
