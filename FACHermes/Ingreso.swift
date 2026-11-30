import SwiftUI

// Iniciar sesión (con verificación en dos pasos si el usuario la tiene).

struct PantallaIngreso: View {
    @EnvironmentObject var e: Estado
    @Environment(\.dismiss) private var cerrar
    @State private var usuario = ""
    @State private var clave = ""
    @State private var codigo = ""
    @State private var desafio: String? = nil
    @State private var error: String? = nil
    @State private var ocupado = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image("logo_hermes").resizable().scaledToFit().frame(width: 110, height: 110).clipShape(Circle())
                    .padding(.top, 30)
                Text("Iniciar sesión").font(.title2.weight(.bold))
                Text("Sistema de Alerta de Ataques a la Unidad").font(.caption).foregroundStyle(Arpia.textoSuave)

                if desafio == nil {
                    TextField("Usuario", text: $usuario)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .textContentType(.username)
                        .padding(12).background(Arpia.superficie).clipShape(RoundedRectangle(cornerRadius: 12))
                    SecureField("Contraseña", text: $clave)
                        .textContentType(.password)
                        .padding(12).background(Arpia.superficie).clipShape(RoundedRectangle(cornerRadius: 12))
                } else {
                    Text("Escribe el código de 6 dígitos de tu app de autenticación (o un código de respaldo).")
                        .font(.subheadline).foregroundStyle(Arpia.textoSuave).multilineTextAlignment(.center)
                    TextField("Código", text: $codigo)
                        .keyboardType(.numbersAndPunctuation)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .textContentType(.oneTimeCode)
                        .padding(12).background(Arpia.superficie).clipShape(RoundedRectangle(cornerRadius: 12))
                }
                if let error = error { Mensaje(texto: "❌ " + error, tipo: .error) }
                BotonPrincipal(texto: ocupado ? "Entrando…" : (desafio == nil ? "Entrar" : "Verificar"), icono: "key.fill") {
                    Task { await entrar() }
                }
                .disabled(ocupado)
                Button("Cancelar") { cerrar() }.foregroundStyle(Arpia.textoSuave)
            }
            .padding(24)
        }
        .background(Arpia.fondo.ignoresSafeArea())
    }

    private func entrar() async {
        ocupado = true
        defer { ocupado = false }
        error = nil
        do {
            let j: [String: Any]
            if let d = desafio {
                j = try await Red.enviar("/auth/login/2fa", ["desafio": d, "codigo": codigo.trimmingCharacters(in: .whitespaces)])
            } else {
                j = try await Red.enviar("/auth/login", ["usuario": usuario.trimmingCharacters(in: .whitespaces), "clave": clave])
                if (j["requiere_2fa"] as? Bool) == true {
                    desafio = texto(j, "desafio") ?? ""
                    return
                }
            }
            guard let u = j["usuario"] as? [String: Any] else {
                error = "Respuesta inesperada al iniciar sesión."
                return
            }
            e.usuario = Usuario(u)
            e.avisar("Hola, \(e.usuario?.nombreCorto ?? "")")
            cerrar()
        } catch {
            self.error = Red.explicar(error)
        }
    }
}
