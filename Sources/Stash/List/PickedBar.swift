import SwiftUI

struct PickedBar: View {
    let count: Int
    @Binding var shown: Bool
    let clear: () -> Void

    var body: some View {
        HStack(spacing: Tok.Space.step8) {
            Button { shown.toggle() } label: {
                HStack(spacing: Tok.Space.step4) {
                    Image(systemName: "sparkles").font(.alfaSmall)
                    Text(shown ? "Auswahl des Assistenten · \(count)" : "Auswahl des Assistenten aus · \(count)")
                        .font(.alfaSmall)
                }
                .foregroundStyle(shown ? Tok.C.lane : Tok.C.ink2)
                .padding(.horizontal, Tok.Space.step8)
                .frame(height: Tok.Space.step28)
                .background(shown ? Tok.C.ink : Tok.C.well, in: Capsule())
            }
            .buttonStyle(.plain)
            .help(shown ? "Alle Artikel zeigen" : "Nur die Auswahl des Assistenten zeigen")
            Button(action: clear) {
                Image(systemName: "xmark").font(.alfaSmall).foregroundStyle(Tok.C.ink3)
            }
            .buttonStyle(.plain)
            .help("Auswahl verwerfen")
            Spacer(minLength: 0)
        }
    }
}
