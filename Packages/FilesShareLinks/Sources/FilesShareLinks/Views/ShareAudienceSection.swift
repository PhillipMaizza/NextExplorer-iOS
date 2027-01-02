#if os(iOS)
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    struct ShareAudienceSection: View {
        let target: ShareTarget
        let peopleCount: Int
        let peoplePhase: DataPhase
        let onSelect: (ShareTarget) -> Void
        let onOpenPeople: () -> Void

        var body: some View {
            Section {
                EditShareChoices(
                    options: ShareTarget.allCases,
                    selection: target,
                    title: \.title,
                    hint: \.hint,
                    icon: \.icon,
                    onSelect: onSelect
                )
                if target == .users {
                    SharePeopleRow(count: peopleCount, isLoading: peoplePhase == .loading, onOpen: onOpenPeople)
                }
            } header: {
                DSFieldLabel(L10n.CreateShare.sectionWhoCanAccess).listTitleEdge()
            }
        }
    }

    private struct AudiencePreview: View {
        let target: ShareTarget
        var peoplePhase = DataPhase.loaded

        var body: some View {
            DSGroupedList {
                ShareAudienceSection(
                    target: target,
                    peopleCount: 2,
                    peoplePhase: peoplePhase,
                    onSelect: { _ in },
                    onOpenPeople: {}
                )
            }
            .sharedSheetList()
        }
    }

    #Preview("Anyone") {
        AudiencePreview(target: .anyone)
    }

    #Preview("People, dark") {
        AudiencePreview(target: .users)
            .preferredColorScheme(.dark)
    }

    #Preview("People, loading") {
        AudiencePreview(target: .users, peoplePhase: .loading)
    }
#endif
