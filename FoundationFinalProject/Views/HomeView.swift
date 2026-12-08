import SwiftUI

struct HomeView: View {
    @ObservedObject var viewModel: NotionViewModel
    @State private var randomGame: Game?

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 26) {
                Image("JogAjuda")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 44)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 6)

                if let message = viewModel.errorMessage {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundColor(.orange)
                        Text(message)
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                    .background(Color.cardDark)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding(.horizontal, 16)
                }

                if viewModel.isLoading && viewModel.games.isEmpty {
                    ProgressView("Carregando jogos...")
                        .tint(.white)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 60)
                }

                ForEach(GameSection.allCases) { category in
                    sectionView(title: category.rawValue, games: games(for: category))
                }

                Button {
                    randomGame = viewModel.games
                        .filter { $0.section != .emBreve }
                        .randomElement()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "shuffle")
                        Text("Sortear um jogo")
                            .font(.custom("Bragan", size: 18))
                            .fixedSize()
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .background(Color.activeGreen)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .padding(.horizontal, 16)
                .disabled(viewModel.games.allSatisfy { $0.section == .emBreve })
                .navigationDestination(item: $randomGame) { game in
                    GameDetailView(game: game)
                }

            }
            .padding(.bottom, 100)
        }
        .background(Color.appBackground.ignoresSafeArea())
    }

    private func games(for section: GameSection) -> [Game] {
        let matchingGames = viewModel.games.filter { $0.section == section }
        guard section == .populares else { return matchingGames }
        return Array(matchingGames.filter { $0.rating == 5.0 }.prefix(10))
    }

    @ViewBuilder
    private func sectionView(title: String, games: [Game]) -> some View {
        if !games.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(.custom("Bragan", size: 22))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(games) { game in
                            GameCardView(game: game)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
    }
}
