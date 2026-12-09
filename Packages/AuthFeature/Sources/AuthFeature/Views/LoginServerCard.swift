#if os(iOS)
    import CoreModels
    import DesignSystem
    import SwiftUI

    struct LoginServerCard: View {
        let branding: Branding?
        let host: String
        let serverURL: URL?
        @Environment(\.regularInsetFill) private var insetFill

        var body: some View {
            HStack(spacing: .space12) {
                LoginServerLogo(
                    branding: branding,
                    serverURL: serverURL,
                    size: .size40,
                    radius: .radiusControl,
                    monogramType: .body1(.semibold)
                )
                VStack(alignment: .leading, spacing: .space2) {
                    if let branding {
                        Text(branding.appName)
                            .type(.body1(.semibold))
                            .lineLimit(1)
                    }
                    Text(host)
                        .type(hostType, style: hostStyle)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.space12)
            .background(
                RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
                    .fill(insetFill)
            )
            .accessibilityElement(children: .combine)
        }

        private var hostType: Typography.TextType {
            branding == nil ? .body1(.semibold) : .body3(.regular)
        }

        private var hostStyle: Typography.TextStyle {
            branding == nil ? .primaryOnSurface : .secondary
        }
    }

    #Preview("Server cards") {
        VStack(spacing: .space16) {
            LoginServerCard(branding: Branding(appName: "Family Cloud"), host: SampleServer.filesHost, serverURL: nil)
            LoginServerCard(branding: nil, host: "nextexplorer-storage.family-home.example.com", serverURL: nil)
        }
        .padding(.space24)
        .background(Color.regularCard)
    }
#endif
