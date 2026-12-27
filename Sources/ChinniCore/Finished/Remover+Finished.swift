import Foundation

/// Finished worktrees do not wait in the Trash: what is in them is on GitHub, and the Trash would keep the very space that is missing.
/// This is the only way past it for a worktree, and it believes nobody: everything is looked at once more, right before.
extension Remover {
    public enum FinishedError: Error, Equatable, LocalizedError {
        /// Files that are nowhere else. Nothing was touched.
        case onlyHere([FinishedWork.OnlyHere])
        case notFinished
        public var errorDescription: String? {
            switch self {
            case .onlyHere(let f): tr("Faqat şu yerda bor: \(f.first?.path ?? "")")
            case .notFinished: tr("Işi hali tugamagan")
            }
        }
    }

    /// Erases one worktree for good and says what is left of it on the shelf. `evenOnlyHere` is the answer to a question about these very files.
    public func eraseFinished(_ work: FinishedWork, _ way: FinishedWay, evenOnlyHere: Bool = false, shelf: WorktreeShelf, meter: EraseMeter? = nil) throws -> GoneWorktree {
        guard let git, let stage = work.stage else { throw FinishedError.notFinished }
        try SafetyGuard(workspace).check(finished: work)
        Self.erasing.lock()
        defer { Self.erasing.unlock() }
        OpenFiles.anew()
        let judge = FinishedJudge(workspace, git: git, github: nil)
        let now = judge.judge(work)
        if now.isFinished, !now.onlyHere.isEmpty, !(evenOnlyHere && way == .asked) { throw FinishedError.onlyHere(now.onlyHere) }
        guard now.isFinished, now.stage == stage, way.allows(now, evenOnlyHere: evenOnlyHere) else { throw FinishedError.notFinished }
        let repository = URL(filePath: work.repository)
        var gone = try shelf.keep(now, try OwnFiles.read(work.url, repository: repository, git: git), way: way)
        do {
            // Laying aside took a moment. Whoever has come back in it finds everything as it was.
            let last = judge.judge(work)
            guard last.isFinished, way.allows(last, evenOnlyHere: evenOnlyHere), last.small == now.small, last.onlyHere == now.onlyHere else { throw FinishedError.notFinished }
        } catch { shelf.drop(gone.id); throw error }
        try erase(work.url, meter)
        try settle(&gone, shelf)
        return gone
    }

    /// What a crash or a lost battery cut in two: the yes was given and the files are laid aside, so the rest goes as well.
    public func finishLeft(_ shelf: WorktreeShelf) {
        Self.erasing.lock()
        defer { Self.erasing.unlock() }
        for var g in shelf.all() where g.state == .going {
            let url = URL(filePath: g.path)
            if !Self.isGone(url) {
                // Another folder has taken its place, or it is inhabited again: then it is nobody's leftover.
                guard g.mark != nil, FileMark(url) == g.mark, WorktreeScanner.isAgentMade(SafetyGuard.canonical(url)), SafetyGuard.isInside(SafetyGuard.canonical(url), workspace.home),
                      Programs.now().inside(url).isEmpty else { g.state = .back; try? shelf.save(g); continue }
                guard (try? erase(url, nil)) != nil else { continue }
            }
            try? settle(&g, shelf)
        }
    }

    private func erase(_ url: URL, _ meter: EraseMeter?) throws {
        do { try Eraser.remove(url, meter) } catch {
            if Self.isGone(url) { return }
            Freezer.unlock(url)
            do { try Eraser.remove(url, meter) } catch { if !Self.isGone(url) { throw SafetyError.noPermission } }
        }
    }
    private func settle(_ g: inout GoneWorktree, _ shelf: WorktreeShelf) throws {
        // Git would delete what stands there, so there must be nothing. The branch stays.
        if Self.isGone(URL(filePath: g.path)) { _ = try? git?.run(["worktree", "remove", g.path], in: URL(filePath: g.repository)) }
        g.state = .gone
        g.at = .now
        try shelf.save(g)
    }

    /// Opens it again where it was, with its own files. What tools make, `node_modules` and the like, they make anew.
    public func bringBack(_ gone: GoneWorktree, shelf: WorktreeShelf) throws {
        guard let git, let g = shelf.load(gone.id), g.state == .gone else { throw SafetyError.missing }
        let url = URL(filePath: g.path), repository = URL(filePath: g.repository)
        guard Self.isGone(url) else { throw SafetyError.placeTaken }
        guard SafetyGuard.isInside(url, workspace.home), !url.pathComponents.contains(".."), WorktreeScanner.isAgentMade(url) else { throw SafetyError.outsideAllowedArea }
        guard FileManager.default.fileExists(atPath: repository.path + "/.git") else { throw SafetyError.missing }
        Self.erasing.lock()
        defer { Self.erasing.unlock() }
        func has(_ what: String) -> Bool { (try? git.run(["rev-parse", "-q", "--verify", what], in: repository)) != nil }
        func add(_ words: [String]) throws { try git.run(["worktree", "add", "-q"] + words, in: repository, timeout: 900) }
        if !has(g.head + "^{commit}"), let n = g.pull {
            // The branch was deleted and git has tidied up. GitHub keeps the commits of every pull request.
            for remote in ((try? git.run(["remote"], in: repository)) ?? "").split(separator: "\n") where !has(g.head + "^{commit}") {
                _ = try? git.run(["fetch", "-q", "--no-tags", String(remote), "refs/pull/\(n)/head"], in: repository, timeout: 300)
            }
        }
        do {
            if let b = g.branch {
                if has("refs/heads/" + b) {
                    // It may be open somewhere else by now. Then the commit alone is opened.
                    do { try add([url.path, b]) } catch { try add(["--detach", url.path, g.head]) }
                } else { try add(["-b", b, url.path, g.head]) }
            } else { try add(["--detach", url.path, g.head]) }
        } catch { throw SafetyError.toolFailed }
        // It is there again, also when one of its files could not be put back. Those stay laid aside.
        var back = g
        back.state = .back
        try shelf.save(back)
        try shelf.putFiles(of: g)
    }
}

extension SafetyGuard {
    /// A linked worktree in the home folder, in a place where agents make theirs. Those a person has made are not touched, finished or not.
    func check(finished w: FinishedWork) throws {
        try check(CleanItem(url: w.url, kind: .worktree(repository: URL(filePath: w.repository)), name: w.name, group: "", size: 0, verdict: .safe))
        guard WorktreeScanner.isAgentMade(Self.canonical(w.url)) else { throw SafetyError.protectedPlace }
    }
}
