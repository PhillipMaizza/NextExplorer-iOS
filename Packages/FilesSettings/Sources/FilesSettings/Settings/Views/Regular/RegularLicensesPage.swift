#if os(iOS)
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    private enum Metrics {
        static let textWidth: CGFloat = 680
    }

    struct RegularLicensesPage: View {
        let onBack: () -> Void

        var body: some View {
            PadPushedPage(title: L10n.Licenses.navigationTitle, onBack: onBack) {
                FormPage {
                    FormGroup {
                        ForEach(OpenSourceLicense.all) { license in
                            NavigationLink {
                                RegularLicenseDetailPage(license: license)
                            } label: {
                                FormRow {
                                    Text(license.name)
                                } control: {
                                    HStack(spacing: .space8) {
                                        Text(license.licenseName).type(.body3(.regular), style: .secondary)
                                        DSChevron()
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private struct RegularLicenseDetailPage: View {
        let license: OpenSourceLicense
        @Environment(\.dismiss) private var dismiss

        var body: some View {
            PadPushedPage(title: license.name, subtitle: license.licenseName, onBack: { dismiss() }) {
                ScrollView {
                    Text(license.reflowedText)
                        .type(.body2(.regular), style: .secondary)
                        .textSelection(.enabled)
                        .frame(maxWidth: Metrics.textWidth, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, PaneInset.header)
                        .padding(.vertical, .space16)
                }
            }
        }
    }

    #Preview("Licenses") {
        NavigationStack {
            RegularLicensesPage(onBack: {})
        }
        .regularPalette()
    }
#endif
