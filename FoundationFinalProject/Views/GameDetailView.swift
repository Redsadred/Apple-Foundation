import SwiftUI

struct GameDetailView: View {
    let game: Game
    @Environment(\.dismiss) private var dismiss
    @State private var isDescriptionExpanded = false
    @State private var sharePreviewImage: Image?
    @State private var isPurchaseSheetPresented = false
    
    // Estados para o zoom centralizado da imagem
    @State private var selectedScreenshotURL: String?
    @State private var zoomScale: CGFloat = 1.0
    
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        return formatter
    }()
    
    // Define se a sinopse é longa o suficiente para precisar do botão "..."
    private var isLongDescription: Bool {
        game.description.count > 160
    }
    
    // Verifica se a data de lançamento é futura
    private var isUpcomingRelease: Bool {
        if game.section == .emBreve {
            return true
        }
        
        let trimmed = game.releaseDate.trimmingCharacters(in: .whitespacesAndNewlines)
        let lowercased = trimmed.lowercased()
        
        if lowercased.contains("breve") || lowercased.contains("soon") || lowercased == "tba" {
            return true
        }
        
        let formats = ["dd/MMM/yyyy", "dd/MM/yyyy", "yyyy-MM-dd", "dd-MM-yyyy", "d 'de' MMMM 'de' yyyy"]
        
        for format in formats {
            Self.dateFormatter.dateFormat = format
            if let releaseDate = Self.dateFormatter.date(from: lowercased) ?? Self.dateFormatter.date(from: trimmed) {
                return Calendar.current.startOfDay(for: releaseDate) > Calendar.current.startOfDay(for: Date())
            }
        }
        
        return false
    }
    
    // Opções válidas para a sheet "Onde comprar"
    private var purchaseOptions: [(id: String, name: String, url: URL)] {
        let validPlatforms: [(id: String, name: String, url: URL)] = game.platforms.compactMap { platform in
            guard let url = sanitizeURL(platform.url), platformURLMatches(url, platformName: platform.name) else { return nil }
            return (id: platform.id, name: platformDisplayName(for: platform.name), url: url)
        }
        
        if !validPlatforms.isEmpty {
            return validPlatforms
        }
        
        if game.platforms.isEmpty, let storeURL = sanitizeURL(game.storeURL) {
            return [(id: "store", name: "Abrir loja", url: storeURL)]
        }
        
        return []
    }
    
    // Preview usado na folha de compartilhamento (Nome + Imagem ao lado)
    private var sharePreview: SharePreview<Image, Never> {
        if let sharePreviewImage {
            return SharePreview(game.fullTitle, image: sharePreviewImage)
        } else {
            return SharePreview(game.fullTitle, image: Image(systemName: "gamecontroller.fill"))
        }
    }
    
    var body: some View {
        ZStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    headerBar
                    
                    Text(game.fullTitle)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.top, 18)
                    
                    screenshotsCarousel
                    ratingAndPurchaseRow
                    synopsisSection
                    detailsSection
                }
                .padding(.bottom, 100)
            }
            .background(Color.appBackground.ignoresSafeArea())
            
            if let zoomedURL = selectedScreenshotURL {
                zoomOverlay(urlString: zoomedURL)
            }
        }
        .navigationBarHidden(true)
        .sheet(isPresented: $isPurchaseSheetPresented) {
            purchaseSheet
        }
        .task {
            await loadSharePreviewImage()
        }
    }
    
    // MARK: - Subviews
    
    private var headerBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.black)
                    .frame(width: 40, height: 40)
                    .background(Color.pillBackground)
                    .clipShape(Circle())
            }

            Spacer()
            
            if let shareURL = sanitizeURL(game.storeURL) {
                ShareLink(
                    item: shareURL,
                    subject: Text(game.fullTitle),
                    message: Text("Confira \(game.fullTitle)!"),
                    preview: sharePreview
                ) {
                    shareIconButton
                }
            } else {
                ShareLink(
                    item: "\(game.fullTitle)\n\n\(game.description)",
                    preview: sharePreview
                ) {
                    shareIconButton
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
    
    private var screenshotsCarousel: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(Array(game.screenshotsURL.enumerated()), id: \.offset) { _, urlString in
                    let cleanURL = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
                    
                    AsyncImage(url: sanitizeURL(cleanURL)) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().scaledToFill()
                        default:
                            Color.cardDark
                        }
                    }
                    .frame(width: 280, height: 170)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .contentShape(Rectangle())
                    .onTapGesture {
                        zoomScale = 1.0
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            selectedScreenshotURL = cleanURL
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.top, 18)
    }
    
    private var ratingAndPurchaseRow: some View {
        HStack(spacing: 12) {
            if isUpcomingRelease {
                Text("Em Breve")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.cyan)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.cyan.opacity(0.15))
                    .clipShape(Capsule())
            } else {
                HStack(spacing: 6) {
                    Image(systemName: "star.fill")
                        .foregroundColor(.yellow)
                    Text(String(format: "%.1f", game.rating))
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }
            }
            
            Text(game.ageRating)
                .font(.system(size: 13, weight: .heavy))
                .foregroundColor(.white)
                .frame(width: 28, height: 28)
                .background(ageRatingColor(for: game.ageRating))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            
            Button {
                isPurchaseSheetPresented = true
            } label: {
                Text("Onde comprar")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 26)
                    .padding(.vertical, 12)
                    .background(Color.cardDark)
                    .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 42)
    }
    
    private var synopsisSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Informações gerais:")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.white)

            Text(game.description)
                .font(.system(size: 16))
                .foregroundColor(.white.opacity(0.9))
                .lineSpacing(5)
                .lineLimit(isDescriptionExpanded ? nil : 4)
            
            if isLongDescription {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isDescriptionExpanded.toggle()
                    }
                } label: {
                    Text(isDescriptionExpanded ? "ver menos" : "...")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.cyan)
                        .padding(.top, 2)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
    }
    
    private var detailsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Detalhes do jogo:")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.white)

            entityInfoRow(label: "Desenvolvedor:", entities: game.developerLinks, fallback: game.developer)
            entityInfoRow(label: "Distribuidora:", entities: game.publisherLinks, fallback: game.publisher)
            infoRow(label: "Data de lançamento:", value: game.releaseDate, isLink: false)
        }
        .padding(.horizontal, 16)
        .padding(.top, 24)
    }
    
    private func zoomOverlay(urlString: String) -> some View {
        ZStack {
            Color.black.opacity(0.88)
                .ignoresSafeArea()
                .onTapGesture {
                    closeZoom()
                }
            
            AsyncImage(url: sanitizeURL(urlString)) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .padding(.horizontal, 16)
                        .scaleEffect(zoomScale)
                        .gesture(
                            MagnificationGesture()
                                .onChanged { value in
                                    zoomScale = max(1.0, min(value, 3.0))
                                }
                                .onEnded { _ in
                                    withAnimation(.spring()) {
                                        zoomScale = 1.0
                                    }
                                }
                        )
                case .empty:
                    ProgressView()
                        .tint(.white)
                default:
                    Image(systemName: "photo")
                        .font(.system(size: 40))
                        .foregroundColor(.gray)
                }
            }
            
            VStack {
                HStack {
                    Spacer()
                    Button {
                        closeZoom()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.black)
                            .frame(width: 38, height: 38)
                            .background(Color.pillBackground)
                            .clipShape(Circle())
                    }
                    .padding(.trailing, 20)
                    .padding(.top, 16)
                }
                Spacer()
            }
        }
        .transition(.opacity.combined(with: .scale(scale: 0.92)))
        .zIndex(10)
    }

    private var purchaseSheet: some View {
        NavigationStack {
            Group {
                if purchaseOptions.isEmpty {
                    Text("Nenhum link de compra disponível.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(purchaseOptions, id: \.id) { option in
                        Link(destination: option.url) {
                            HStack {
                                platformIcon(for: option.name)

                                Text(option.name)
                                    .font(.system(size: 20, weight: .semibold))

                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 20, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                            .contentShape(Rectangle())
                        }
                    }
                }
            }
            .navigationTitle("Onde comprar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fechar") {
                        isPurchaseSheetPresented = false
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
    
    // MARK: - Helpers
    
    private func sanitizeURL(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return URL(string: trimmed)
        } else {
            return URL(string: "https://\(trimmed)")
        }
    }

    @ViewBuilder
    private func platformIcon(for platformName: String) -> some View {
        let name = platformName.lowercased()
        if name.contains("playstation") || name.hasPrefix("ps ") || name == "ps4" || name == "ps5" {
            Image(systemName: "playstation.logo")
                .font(.system(size: 34, weight: .regular))
                .frame(width: 48, height: 44)
                .foregroundStyle(.primary)
        } else if name.contains("xbox") {
            Image(systemName: "xbox.logo")
                .font(.system(size: 34, weight: .regular))
                .frame(width: 48, height: 44)
                .foregroundStyle(.primary)
        } else if name.contains("nintendo") || name.contains("switch") {
            HStack(spacing: 3) {
                RoundedRectangle(cornerRadius: 9)
                    .frame(width: 17, height: 34)
                    .overlay(alignment: .top) {
                        Circle().fill(.white).frame(width: 5, height: 5).padding(.top, 7)
                    }
                RoundedRectangle(cornerRadius: 9)
                    .frame(width: 17, height: 34)
                    .overlay(alignment: .bottom) {
                        Circle().fill(.white).frame(width: 5, height: 5).padding(.bottom, 7)
                    }
            }
            .frame(width: 48, height: 44)
            .foregroundStyle(.primary)
        } else if name.contains("steam") {
            Image("SteamLogo")
                .resizable()
                .renderingMode(.template)
                .scaledToFit()
                .frame(width: 40, height: 38)
                .frame(width: 48, height: 44)
                .foregroundStyle(.primary)
        } else {
            Image(systemName: "gamecontroller.fill")
                .font(.system(size: 30, weight: .regular))
                .frame(width: 48, height: 44)
                .foregroundStyle(.primary)
        }
    }

    private func platformDisplayName(for platformName: String) -> String {
        let name = platformName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if name.hasPrefix("steam") { return "Steam" }
        if name.hasPrefix("playstation") || name.hasPrefix("ps ") || name == "ps4" || name == "ps5" {
            return "PlayStation"
        }
        if name.hasPrefix("nintendo") || name.hasPrefix("switch") { return "Nintendo Switch" }
        if name.hasPrefix("xbox") { return "Xbox" }
        return platformName
    }

    private func platformURLMatches(_ url: URL, platformName: String) -> Bool {
        let name = platformName.lowercased()
        let host = (url.host ?? "").lowercased()

        if name.hasPrefix("steam") { return host.contains("steampowered.com") }
        if name.hasPrefix("playstation") || name.hasPrefix("ps ") || name == "ps4" || name == "ps5" {
            return host.contains("playstation.com")
        }
        if name.hasPrefix("nintendo") || name.hasPrefix("switch") { return host.contains("nintendo.com") }
        if name.hasPrefix("xbox") { return host.contains("xbox.com") }
        return true
    }
    
    private func closeZoom() {
        withAnimation(.easeOut(duration: 0.2)) {
            selectedScreenshotURL = nil
            zoomScale = 1.0
        }
    }
    
    private func loadSharePreviewImage() async {
        let cleanURL = game.thumbnailURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanURL.isEmpty else { return }
        
        if cleanURL.hasPrefix("http"), let url = URL(string: cleanURL) {
            if let (data, _) = try? await URLSession.shared.data(from: url),
               let uiImage = UIImage(data: data) {
                sharePreviewImage = Image(uiImage: uiImage)
            }
        } else {
            sharePreviewImage = Image(cleanURL)
        }
    }
    
    private var shareIconButton: some View {
        Image(systemName: "square.and.arrow.up")
            .font(.system(size: 17, weight: .bold))
            .foregroundColor(.black)
            .frame(width: 40, height: 40)
            .background(Color.pillBackground)
            .clipShape(Circle())
    }
    
    private func infoRow(label: String, value: String, isLink: Bool) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.gray)
            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(isLink ? .cyan : .gray)
                .underline(isLink)
        }
    }

    private func entityInfoRow(label: String, entities: [LinkedEntity], fallback: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(label)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.gray)

            if entities.isEmpty {
                Text(fallback)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.gray)
            } else {
                ForEach(entities.indices, id: \.self) { index in
                    let entity = entities[index]
                    if index > 0 {
                        Text(", ").foregroundColor(.gray)
                    }
                    if let url = sanitizeURL(entity.url) {
                        Link(entity.name, destination: url)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.cyan)
                            .underline()
                    } else {
                        Text(entity.name)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.gray)
                    }
                }
            }
        }
    }
    
    private func ageRatingColor(for rating: String) -> Color {
        switch rating.uppercased() {
        case "L", "LIVRE": return .green
        case "10": return .blue
        case "12": return .yellow
        case "14": return .orange
        case "16": return .red
        case "18": return .black
        default: return .orange
        }
    }
}
