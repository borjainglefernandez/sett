import SwiftUI
import SwiftData
import SettCore

/// The quick strip contains only equipped or earned choices. The gallery also
/// shows future rewards, grouped so four states of a patron stay together.
struct ChamberDomainStrip: View {
    @Environment(ProgressionStore.self) private var progression
    @Environment(\.modelContext) private var context
    @Binding var selection: String?
    var allowsDefault: Bool = false
    var circular: Bool = false
    @State private var showingGallery = false

    var body: some View {
        let unlocked = progression.unlockedRealmKeys
        let available = ChamberBackground.available(unlocked: unlocked)
        VStack(alignment: .leading, spacing: 4) {
            Button {
                showingGallery = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "square.grid.2x2")
                    Text("All realms")
                    Spacer()
                    Text("\(available.count) of \(ChamberBackground.allCases.count) unlocked")
                        .foregroundStyle(SettColor.ash)
                        .monospacedDigit()
                    Image(systemName: "chevron.right")
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(SettColor.heroCyan)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 12) {
                        if allowsDefault { thumb(nil) }
                        ForEach(available) { realm in
                            thumb(realm).id(realm.rawValue)
                        }
                    }
                    .padding(.vertical, 5)
                }
                .onChange(of: available.first { $0.rawValue == selection }?.id, initial: true) {
                    if let selection { proxy.scrollTo(selection, anchor: .center) }
                }
            }
            if let selection, let realm = available.first(where: { $0.rawValue == selection }) {
                Text(realm.title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(SettColor.bone)
            }
        }
        .task { progression.recomputeIfNeeded(context: context) }
        .sheet(isPresented: $showingGallery) {
            RealmGallery(selection: $selection)
        }
    }

    private func thumb(_ realm: ChamberBackground?) -> some View {
        let selected = selection == realm?.rawValue
        let width: CGFloat = circular ? 60 : 78
        let title = realm?.shortTitle ?? "Default"
        return Button {
            withAnimation(.snappy(duration: 0.15)) { selection = realm?.rawValue }
            Haptics.selection()
        } label: {
            VStack(spacing: 6) {
                Group {
                    if let realm {
                        RealmThumbnail(realm: realm)
                    } else {
                        SettColor.cardNested.overlay {
                            Image(systemName: "circle.dashed").foregroundStyle(SettColor.ash)
                        }
                    }
                }
                .frame(width: width, height: circular ? width : 116)
                .clipShape(RoundedRectangle(cornerRadius: circular ? width / 2 : 12))
                .overlay {
                    RoundedRectangle(cornerRadius: circular ? width / 2 : 12)
                        .strokeBorder(selected ? SettColor.heroCyan : SettColor.cardBorder,
                                      lineWidth: selected ? 2.5 : 1)
                }
                .overlay(alignment: circular ? .bottomTrailing : .topTrailing) {
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(SettColor.etch, SettColor.heroCyan)
                            .padding(circular ? 0 : 5)
                    }
                }
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(selected ? SettColor.bone : SettColor.ash)
                    .lineLimit(2, reservesSpace: true)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.center)
                    .frame(width: width)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(realm?.title ?? "Use default realm")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

private struct RealmGallery: View {
    @Environment(ProgressionStore.self) private var progression
    @Environment(\.dismiss) private var dismiss
    @Binding var selection: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    group("Starting realms", ChamberBackground.starters)
                    group("Journey", ChamberBackground.journey)
                    group("Special", ChamberBackground.special)
                    ForEach(CharacterKey.allCases, id: \.self) { patron in
                        group(patron.displayName, ChamberBackground.domains.filter { $0.patron == patron })
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
            .background(SettColor.screen)
            .navigationTitle("Realms")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private func group(_ name: String, _ realms: [ChamberBackground]) -> some View {
        Eyebrow(name.uppercased()).padding(.top, 12).accessibilityAddTraits(.isHeader)
        ForEach(realms) { realm in
            let earned = progression.unlockedRealmKeys.contains(realm.rawValue)
            let selected = earned && selection == realm.rawValue
            Button {
                guard earned, realm.hasArt else { return }
                selection = realm.rawValue
                Haptics.selection()
                dismiss()
            } label: {
                HStack(spacing: 12) {
                    RealmThumbnail(realm: realm)
                        .frame(width: 62, height: 78)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                        .saturation(earned ? 1 : 0.4)
                        .opacity(earned ? 1 : 0.65)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(realm.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(SettColor.bone)
                        Text(earned ? (selected ? "Selected" : "Select realm")
                                    : realm.unlockHint(config: progression.config))
                            .font(.caption)
                            .foregroundStyle(earned ? SettColor.heroCyan : SettColor.ash)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: selected ? "checkmark.circle.fill" : earned ? "circle" : "lock.fill")
                        .foregroundStyle(selected ? SettColor.heroCyan : SettColor.ash)
                        .accessibilityHidden(true)
                }
                .padding(10)
                .background(SettColor.card, in: RoundedRectangle(cornerRadius: 14))
                .overlay {
                    if selected {
                        RoundedRectangle(cornerRadius: 14).strokeBorder(SettColor.heroCyan, lineWidth: 1.5)
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(!earned)
            .accessibilityAddTraits(selected ? [.isSelected] : [])
        }
    }
}

/// Reuse the original picker assets. New patron and special illustrations
/// get a bounded, asynchronously prepared thumbnail only as they scroll in.
private struct RealmThumbnail: View {
    let realm: ChamberBackground
    @State private var image: UIImage?

    var body: some View {
        SettColor.cardNested.overlay {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            }
        }
        .clipped()
        .accessibilityHidden(true)
        .task(id: realm.id) {
            image = nil
            let prepared = await realm.pickerThumbnail()
            guard !Task.isCancelled else { return }
            image = prepared
        }
    }
}

extension ChamberBackground {
    @MainActor
    func pickerThumbnail() async -> UIImage? {
        if let thumbnailAssetName, let prepared = UIImage(named: thumbnailAssetName) {
            return prepared
        }
        guard let original = UIImage(named: assetName) else { return nil }
        return await original.byPreparingThumbnail(ofSize: CGSize(width: 360, height: 540))
    }
}
