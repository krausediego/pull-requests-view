import SwiftUI

struct Panel: View {
    let monitor: Monitor
    @ViewState private var filters = Filters()
    @ViewState private var preferences = false
    @ViewState private var copied = false
    @FocusState private var searching: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var hasRows: Bool { monitor.inbox?.requests.isEmpty == false }
    private var panelHeight: CGFloat {
        if preferences { return 440 }
        if hasRows { return 600 }
        if monitor.inbox != nil && monitor.failure == nil { return 252 }
        return 440
    }
    private var disconnected: Bool { monitor.failure == .disconnected || monitor.failure == .missingCLI }
    private var visible: [PullRequest] {
        guard let inbox = monitor.inbox else { return [] }
        return inbox.requests.filter { filters.matches($0, viewer: inbox.viewer) }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            rule
            Group {
                if preferences { settings }
                else if let inbox = monitor.inbox, hasRows { list(inbox) }
                else { status }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            rule
            footer
        }
        .font(.prLabel).foregroundStyle(Stone.ink).tint(Stone.accent)
        .frame(width: 380, height: panelHeight)
        .background(Stone.surface)
        .onDisappear {
            if !preferences { monitor.markSeen(visible) }
            searching = false
            copied = false
        }
        .onChange(of: monitor.inbox?.viewer) { filters = Filters() }
    }

    private var rule: some View { Rectangle().fill(Stone.border).frame(height: 1) }

    private var header: some View {
        HStack(spacing: 4) {
            if preferences {
                Button { preferences = false } label: { Icon("arrow-left") }
                    .help("Voltar").accessibilityLabel("Voltar")
            }
            Text(preferences ? "Preferências" : "Pull requests").font(.prTitle)
            Spacer()
            if !preferences && !disconnected {
                Button(action: monitor.refresh) {
                    TimelineView(.animation(paused: !monitor.refreshing || reduceMotion)) { context in
                        let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1)
                        Icon("refresh-cw").rotationEffect(.degrees(monitor.refreshing && !reduceMotion ? phase * 360 : 0))
                    }.frame(width: 16, height: 16)
                }
                .focusEffectDisabled().disabled(monitor.refreshing).keyboardShortcut("r")
                .help("Atualizar (⌘R)").accessibilityLabel("Atualizar")
            }
        }
        .buttonStyle(ControlStyle(kind: .icon))
        .padding(.leading, preferences ? 8 : 14).padding(.trailing, 10).frame(height: 50)
    }

    private func list(_ inbox: Inbox) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 2) {
                ForEach(Scope.allCases, id: \.self) { scope in
                    let selected = filters.scope == scope
                    Button { filters.scope = scope } label: {
                        HStack(spacing: 6) {
                            Text(scope.rawValue)
                            Text("\(inbox.count(scope))").font(.prMono)
                        }
                        .lineLimit(1).minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity).frame(height: 26)
                        .background(selected ? Stone.surface : .clear, in: RoundedRectangle(cornerRadius: 6))
                        .foregroundStyle(selected ? Stone.ink : Stone.secondary)
                        .contentShape(Rectangle())
                    }.accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(3).background(Stone.muted, in: RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, 12).padding(.top, 12)
            searchBox
            HStack(spacing: 6) {
                chip("Aprovadas", $filters.approved)
                chip("CI com falha", $filters.failed)
                chip("Sem rascunhos", $filters.hideDrafts)
                Spacer(minLength: 0)
            }.padding(.horizontal, 12)
            rule
            let rows = visible
            if rows.isEmpty {
                VStack(spacing: 12) {
                    message("search", Stone.secondary, "Nenhuma PR encontrada", "Tente outra busca ou ajuste os filtros.")
                    Button("Limpar filtros") { filters = Filters() }.buttonStyle(ControlStyle(kind: .outline))
                }.frame(maxHeight: .infinity)
            } else {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(rows) { pr in
                                RequestRow(pr: pr, viewer: inbox.viewer, unread: monitor.isNew(pr), now: context.date) {
                                    if NSWorkspace.shared.open(pr.url) { monitor.markSeen([pr]) }
                                }
                            }
                        }.padding(.horizontal, 6).padding(.bottom, 6)
                    }
                }
            }
        }.buttonStyle(.plain)
    }

    private var searchBox: some View {
        HStack(spacing: 8) {
            Button { searching = true } label: { Icon("search") }
                .keyboardShortcut("f").accessibilityLabel("Buscar")
            TextField("Buscar por título, repositório ou autor", text: $filters.query)
                .font(.custom("Inter", size: 13)).textFieldStyle(.plain).focused($searching)
                .foregroundStyle(Stone.ink).onExitCommand { filters.query = ""; searching = false }
            if searching || !filters.query.isEmpty {
                Button { filters.query = ""; searching = false } label: {
                    Text("esc").font(.prMono).padding(.horizontal, 5).frame(height: 18)
                        .background(Stone.muted, in: RoundedRectangle(cornerRadius: 4))
                }.accessibilityLabel("Limpar busca")
            }
        }
        .foregroundStyle(Stone.secondary).padding(.horizontal, 10).frame(height: 32)
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(searching ? Stone.input : Stone.border))
        .overlay(RoundedRectangle(cornerRadius: 7).inset(by: -1).stroke(searching ? Stone.accent.opacity(0.4) : .clear, lineWidth: 2))
        .padding(.horizontal, 12)
    }

    private func chip(_ title: String, _ active: Binding<Bool>) -> some View {
        Button { active.wrappedValue.toggle() } label: {
            HStack(spacing: 3) {
                if active.wrappedValue { Icon("check", 11) }
                Text(title).lineLimit(1).minimumScaleFactor(0.85)
            }
            .padding(.horizontal, 8).frame(height: 24)
            .foregroundStyle(active.wrappedValue ? Stone.surface : Stone.secondary)
            .background(active.wrappedValue ? Stone.primary : Stone.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(active.wrappedValue ? .clear : Stone.border))
            .contentShape(Capsule())
        }.accessibilityAddTraits(active.wrappedValue ? .isSelected : [])
    }

    @ViewBuilder private var status: some View {
        if monitor.inbox == nil && (monitor.refreshing || monitor.failure == nil) {
            VStack(alignment: .leading, spacing: 28) {
                ForEach(0..<3, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 8) {
                        placeholder([96,120,80][i], 10)
                        placeholder([260,220,280][i], 12)
                        HStack(spacing: 8) {
                            Circle().fill(Stone.muted).frame(width: 18, height: 18)
                            placeholder([80,64,90][i], 18)
                            placeholder([56,72,52][i], 18)
                        }
                    }
                }
                Spacer()
            }.padding(.top, 18).frame(width: 322, alignment: .leading).accessibilityLabel("Carregando")
        } else if disconnected {
            VStack(spacing: 16) {
                message("git-pull-request", Stone.accent, "Conecte sua conta do GitHub",
                        "Mostramos as PRs que você abriu, as que pedem sua revisão e as que mencionam você.")
                Button("Conectar ao GitHub") { preferences = true }.buttonStyle(ControlStyle(kind: .primary))
            }
        } else if monitor.failure != nil {
            VStack(spacing: 16) {
                message("circle-alert", Stone.error, "Não foi possível atualizar", failureMessage)
                HStack(spacing: 8) {
                    Button("Tentar novamente", action: monitor.refresh).buttonStyle(ControlStyle(kind: .outline))
                    Button("Preferências") { preferences = true }.buttonStyle(ControlStyle())
                }
            }
        } else {
            message("circle-check", Stone.success, "Tudo em dia", "Nenhuma PR aguarda você agora.")
        }
    }

    private func placeholder(_ width: CGFloat, _ height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 4).fill(Stone.muted).frame(width: width, height: height)
    }

    private func message(_ icon: String, _ color: Color, _ title: String, _ detail: String) -> some View {
        VStack(spacing: 8) {
            Icon(icon, 18).foregroundStyle(color).frame(width: 40, height: 40)
                .background(color.opacity(0.08), in: Circle())
            Text(title).font(.prBody)
            Text(detail).font(.custom("Inter", size: 12)).foregroundStyle(Stone.secondary)
                .multilineTextAlignment(.center).frame(maxWidth: 260).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var failureMessage: String {
        monitor.failure == .incomplete ? "A conta mudou durante a busca ou a consulta ultrapassou 1.000 PRs."
            : "Verifique sua conexão ou a autenticação do GitHub CLI."
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Conta do GitHub").font(.prBody)
            if let login = monitor.inbox?.viewer {
                Text("@\(login) · GitHub CLI").foregroundStyle(Stone.secondary)
            }
            if monitor.failure == .missingCLI {
                Text("Instale o GitHub CLI e execute gh auth login no Terminal.")
                Link("Baixar GitHub CLI", destination: URL(string: "https://cli.github.com/")!)
            } else if disconnected || monitor.failure != nil {
                Text(disconnected ? "Execute o comando no Terminal e volte para verificar a conexão." : failureMessage)
                    .foregroundStyle(Stone.secondary)
                Button(copied ? "Comando copiado" : "Copiar gh auth login") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString("gh auth login --hostname github.com --web", forType: .string)
                    copied = true
                }.buttonStyle(ControlStyle(kind: .outline))
            }
            Button("Verificar conexão") { preferences = false; monitor.refresh() }
                .buttonStyle(ControlStyle(kind: .primary)).disabled(monitor.refreshing)
            rule
            Picker("Atualizar a cada", selection: Binding(get: { monitor.minutes }, set: { monitor.interval = $0 })) {
                ForEach([1, 5, 15, 30], id: \.self) { Text("\($0) min").tag($0) }
            }.fixedSize()
            Spacer()
            Button("Encerrar PRBar") { NSApp.terminate(nil) }.keyboardShortcut("q")
                .buttonStyle(ControlStyle(kind: .outline))
        }.padding(20)
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Circle().fill(monitor.refreshing ? Stone.warning : disconnected ? Stone.secondary :
                          monitor.failure != nil ? Stone.error : Stone.success).frame(width: 6, height: 6)
            TimelineView(.periodic(from: .now, by: 30)) { context in
                Text(summary(context.date)).font(.prCaption).foregroundStyle(Stone.secondary)
            }
            Spacer()
            if !preferences {
                Button { preferences = true } label: { Icon("settings-2") }
                    .buttonStyle(ControlStyle(kind: .icon)).focusEffectDisabled().keyboardShortcut(",")
                    .help("Preferências (⌘,)").accessibilityLabel("Preferências")
            }
        }.padding(.leading, 12).padding(.trailing, 10).frame(height: 35)
    }

    private func summary(_ now: Date) -> String {
        if monitor.refreshing { return "Atualizando…" }
        if disconnected { return "Nenhuma conta conectada" }
        guard let updated = monitor.updated else { return monitor.failure == nil ? "Atualizando…" : "Falha ao atualizar" }
        let time = updated.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute())
        if monitor.failure != nil { return "Falha ao atualizar · última às \(time)" }
        let elapsed = age(updated, now)
        return "Atualizado \(elapsed == "agora" ? elapsed : "há " + elapsed) · \(time)"
    }
}
