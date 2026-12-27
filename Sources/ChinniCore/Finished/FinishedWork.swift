import Foundation

/// A worktree an agent opened, and how far its work has come. Measured by what is on GitHub, never by days.
public struct FinishedWork: Sendable, Equatable, Codable, Identifiable {
    public enum Stage: Int, Sendable, Codable, Comparable {
        /// Every commit is on GitHub, with a pull request.
        case sent
        case merged
        public static func < (a: Stage, b: Stage) -> Bool { a.rawValue < b.rawValue }
    }
    /// Why it stays. Whatever is not known for sure is a reason too.
    public enum Stay: Sendable, Equatable, Codable {
        case working, locked, unsaved(Int), onlyCommits(Int), unfinishedMerge, nested, noPull, unreadable
    }
    /// A file or a folder that is nowhere else and too large to be laid aside in passing.
    public struct OnlyHere: Sendable, Equatable, Codable {
        public let path: String, size: Int64, isFolder: Bool
        public init(path: String, size: Int64, isFolder: Bool = false) { self.path = path; self.size = size; self.isFolder = isFolder }
    }

    public var id: String { path }
    public let path: String, repository: String
    public let branch: String?, head: String
    public var pull: Pull?
    public var stage: Stage?
    public var stay: Stay?
    /// Something was committed in this very folder. Not so in one that was opened only to look, or brought back.
    public var hasBegun = true
    public var presence = Presence.nobody
    public var lastTouched = Date.distantPast
    public var onlyHere: [OnlyHere] = []
    /// How many small files will be laid aside.
    public var small = 0
    /// What comes back when it alone goes. nil until measured.
    public var size: Int64?

    public var url: URL { URL(filePath: path) }
    public var name: String { url.lastPathComponent }
    public var project: String { (repository as NSString).lastPathComponent }
    /// Nothing of it would be lost, as far as this Mac and GitHub can say.
    public var isFinished: Bool { stage != nil && stay == nil }
    public func quiet(at now: Date = .now) -> TimeInterval { now.timeIntervalSince(lastTouched) }

    public init(path: String, repository: String, branch: String?, head: String, pull: Pull? = nil, stage: Stage? = nil, stay: Stay? = nil, size: Int64? = nil) {
        self.path = path; self.repository = repository; self.branch = branch; self.head = head
        self.pull = pull; self.stage = stage; self.stay = stay; self.size = size
    }
}

/// On whose word a worktree goes. Each asks for something else before it lets go.
public enum FinishedWay: String, Sendable, Codable {
    /// The person said yes to a question about this very one.
    case asked
    /// One of several in a list the person has seen.
    case listed
    /// Nobody is asked: merged, or a project that may always go.
    case merged, always

    /// For how long nobody may have touched it. An hour where no person looks.
    public var quietTime: TimeInterval { switch self { case .asked: 0; case .listed: 120; case .always: 600; case .merged: 3600 } }

    public func allows(_ w: FinishedWork, evenOnlyHere: Bool = false, at now: Date = .now) -> Bool {
        guard w.isFinished, w.onlyHere.isEmpty || evenOnlyHere && self == .asked else { return false }
        // Judged by git alone, it may stand in a list somebody reads, and no more.
        guard w.pull != nil || self == .listed else { return false }
        // An agent that waits for the person may sit there when the person is asked, and at no other time.
        guard w.presence == .nobody || self == .asked && w.presence == .resting else { return false }
        return w.quiet(at: now) >= quietTime && (self != .merged || w.stage == .merged)
    }
    /// The moment to put the question: the agent has said its last word, or has been silent for two minutes.
    public static func mayAsk(_ w: FinishedWork, at now: Date = .now) -> Bool {
        w.isFinished && w.pull != nil && (w.presence == .resting || w.presence == .nobody && w.quiet(at: now) >= 120)
    }
}

/// Finds out which worktrees are finished. The first look is quick and only at commits; the second goes through the files of one worktree.
public struct FinishedJudge: Sendable {
    let workspace: Workspace, git: Git, github: GitHub?
    public init(_ workspace: Workspace, git: Git, github: GitHub?) { self.workspace = workspace; self.git = git; self.github = github }

    /// The worktrees of agents in one project, each with its pull request when there is one. Reads no files, only what git keeps.
    /// `known` are answers GitHub gave earlier: a merged one never changes, so it is not asked about again while the commit is the same.
    /// Without GitHub, `asks` false or no `gh`, git says what it can: what the main branch on the server holds is merged, what the server has is sent.
    public func stages(in repository: URL, known: [Pull] = [], asks: Bool = true) throws -> [FinishedWork] {
        guard FileManager.default.fileExists(atPath: repository.path + "/.git/worktrees") else { return [] }
        let listed = try git.linkedWorktrees(of: repository).filter { w in
            let url = SafetyGuard.canonical(URL(filePath: w.path))
            return WorktreeScanner.isAgentMade(url) && SafetyGuard.isInside(url, workspace.home) && FileManager.default.fileExists(atPath: w.path)
        }
        guard !listed.isEmpty else { return [] }
        let sent = Sent(repository, git: git), names = listed.map { branches(of: $0, sent, in: repository) }
        let settled = known.filter { $0.state == .merged }
        var pulls = known, missing = Set(names.indices.filter { i in !settled.contains { $0.head == listed[i].head } }.flatMap { names[$0] })
        if asks, let github, !missing.isEmpty {
            missing.subtract(settled.filter { p in listed.contains { $0.head == p.head } }.map(\.branch))
            // Most of them were never sent anywhere, and GitHub is not asked about each of those by name.
            let new = try github.pulls(of: missing, sent: sent.names.union(known.map(\.branch)), heads: Set(listed.map(\.head)), in: repository, git: git)
            pulls = known.filter { !missing.contains($0.branch) } + new
        }
        let isAlone = !asks || github == nil, trunk = isAlone ? self.trunk(of: repository) : nil
        return listed.enumerated().map { i, w in
            var out = FinishedWork(path: w.path, repository: repository.path, branch: w.branch, head: w.head)
            out.hasBegun = Self.hasBegun(w)
            (out.pull, out.stage) = stage(w, pulls.filter { names[i].contains($0.branch) || $0.head == w.head && Self.hasBegun(w) }, in: repository, asks: asks)
            if out.stage == nil, isAlone, out.hasBegun {
                if let trunk, (try? git.run(["merge-base", "--is-ancestor", w.head, trunk], in: repository)) != nil { out.stage = .merged }
                else if (try? git.count([w.head, "--not", "--remotes"], in: repository)) == 0 { out.stage = .sent }
                if out.stage != nil { out.pull = nil }
            }
            if out.stage == nil { out.stay = .noPull }
            if w.locked { out.stay = .locked }
            return out
        }
    }

    /// The main branch as the server had it at the last fetch.
    private func trunk(of repository: URL) -> String? {
        ["refs/remotes/origin/HEAD", "refs/remotes/origin/main", "refs/remotes/origin/master"].first { (try? git.run(["rev-parse", "-q", "--verify", $0], in: repository)) != nil }
    }

    /// What git remembers of the branches that were sent: those the server had at the last look, and under which name each goes there.
    private struct Sent {
        var names: Set<String>, targets: [String: String] = [:]
        init(_ repository: URL, git: Git) {
            names = Set(((try? git.run(["for-each-ref", "--format=%(refname:lstrip=3)", "refs/remotes"], in: repository)) ?? "").split(separator: "\n").map(String.init))
            for line in ((try? git.run(["config", "--get-regexp", "^branch\\..*\\.merge$"], in: repository)) ?? "").split(separator: "\n") {
                let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
                guard parts.count == 2, parts[1].hasPrefix("refs/heads/") else { continue }
                targets[String(parts[0].dropFirst(7).dropLast(6))] = String(parts[1].dropFirst(11))
            }
            names.formUnion(targets.values)
        }
    }
    /// The names its commits may have on GitHub. An agent may push under another one, or work without any.
    private func branches(of w: Git.Listed, _ sent: Sent, in repository: URL) -> Set<String> {
        var out = Set<String>()
        if let b = w.branch {
            out.insert(b)
            if let target = sent.targets[b] { out.insert(target) }
        } else {
            let there = (try? git.run(["for-each-ref", "--points-at", w.head, "--format=%(refname:lstrip=3)", "refs/remotes"], in: repository)) ?? ""
            out.formUnion(there.split(separator: "\n").map(String.init))
        }
        return out.subtracting(["HEAD", "main", "master"])
    }

    /// The best that can be said of it. A pull request that was closed says nothing: the work may go on elsewhere.
    /// What comes back carries the commit of the worktree itself, so that the same answer serves the next time.
    private func stage(_ w: Git.Listed, _ pulls: [Pull], in repository: URL, asks: Bool) -> (Pull?, FinishedWork.Stage?) {
        let new = pulls.sorted { $0.number > $1.number }
        for p in new where p.state != .closed {
            guard p.head == w.head || Self.hasBegun(w) && isPart(w.head, of: p, in: repository, asks: asks) else { continue }
            // A worktree opened only to look at somebody's pull request has not finished anything.
            if p.state == .open, !Self.hasBegun(w) { continue }
            return (Pull(number: p.number, state: p.state, head: w.head, branch: p.branch), p.state == .merged ? .merged : .sent)
        }
        return (new.first, nil)
    }
    /// One commit more than was sent, and it is unfinished. One less is as good, when the rest was added on GitHub.
    private func isPart(_ head: String, of p: Pull, in repository: URL, asks: Bool) -> Bool {
        if (try? git.run(["cat-file", "-e", p.head + "^{commit}"], in: repository)) != nil {
            return (try? git.run(["merge-base", "--is-ancestor", head, p.head], in: repository)) != nil
        }
        // The commit GitHub speaks of was never fetched.
        return asks && github?.commits(of: p.number, in: repository, git: git).contains(head) == true
    }
    /// Something was committed right here, which git notes for each worktree by itself.
    static func hasBegun(_ w: Git.Listed) -> Bool {
        guard let link = try? String(contentsOfFile: w.path + "/.git", encoding: .utf8), link.hasPrefix("gitdir: ") else { return false }
        let log = URL(filePath: link.dropFirst(8).trimmingCharacters(in: .whitespacesAndNewlines), relativeTo: URL(filePath: w.path, directoryHint: .isDirectory)).appending(path: "logs/HEAD")
        guard let text = try? String(contentsOf: log, encoding: .utf8) else { return false }
        return text.split(separator: "\n").contains { line in
            guard let what = line.split(separator: "\t", maxSplits: 1).last else { return false }
            return ["commit", "cherry-pick", "merge", "rebase", "pull", "am", "revert"].contains { what.hasPrefix($0) }
        }
    }

    /// Goes through one worktree and says whether anything in it would be lost. The stage is taken from the quick look, everything else is read anew.
    public func judge(_ work: FinishedWork) -> FinishedWork { read(work).work }

    /// The same, with what lies in it and in no commit.
    func read(_ work: FinishedWork) -> (work: FinishedWork, own: OwnFiles) {
        var own = OwnFiles()
        return (judge(work, Programs.now(), OpenFiles.recent(for: work.url), &own), own)
    }
    private func judge(_ work: FinishedWork, _ programs: Programs, _ open: OpenFiles, _ files: inout OwnFiles) -> FinishedWork {
        var w = work
        let url = work.url, repository = URL(filePath: work.repository), scanner = WorktreeScanner(workspace, git: git)
        w.onlyHere = []; w.small = 0
        func stays(_ why: FinishedWork.Stay) -> FinishedWork { w.stay = why; return w }
        let real = SafetyGuard.canonical(url).path
        guard let listed = try? git.linkedWorktrees(of: repository).first(where: { SafetyGuard.canonical(URL(filePath: $0.path)).path == real }) else { return stays(.unreadable) }
        // A commit made since the quick look has a stage of its own to earn.
        guard listed.head == work.head else { w.stage = nil; return stays(.noPull) }
        w.stay = nil
        w.lastTouched = scanner.lastActivity(url)
        if listed.locked { return stays(.locked) }
        guard w.stage != nil else { return stays(.noPull) }
        do {
            let status = try git.run(["status", "--porcelain", "-z", "--untracked-files=normal"], in: url).split(separator: "\0").count
            if status > 0 { return stays(.unsaved(status)) }
            let hidden = try editsGitWasToldToHide(url)
            if hidden > 0 { return stays(.unsaved(hidden)) }
            // Merged as this very commit, or kept by a branch, a tag or a server.
            if listed.branch == nil, w.pull?.head != listed.head {
                let lost = try git.count(["HEAD", "--not", "--branches", "--tags", "--remotes"], in: url)
                if lost > 0 { return stays(.onlyCommits(lost)) }
            }
            let own = URL(filePath: try git.run(["rev-parse", "--absolute-git-dir"], in: url).trimmingCharacters(in: .newlines))
            if WorktreeScanner.unfinished.contains(where: { FileManager.default.fileExists(atPath: own.appending(path: $0).path) }) { return stays(.unfinishedMerge) }

            // Asked often while an agent is at work, so what costs little comes first.
            w.presence = Programs.presence(programs.inside(url), isOver: LastWord.isOver(in: url, home: workspace.home), quiet: w.quiet())
            if open.workOn(url) { w.presence = .working }
            if w.presence == .working { return stays(.working) }
            let measure = try TreeWalker.measure(url)
            w.lastTouched = max(w.lastTouched, measure.newest)
            if measure.nestedRepositories.count > 80 || measure.nestedRepositories.contains(where: { !isKeptElsewhere(URL(filePath: $0)) }) { return stays(.nested) }
            files = try OwnFiles.read(url, repository: repository, git: git, nested: measure.nestedRepositories.map { URL(filePath: $0) })
            w.small = files.small.count
            w.onlyHere = files.onlyHere.map { .init(path: $0.path, size: $0.size, isFolder: $0.isFolder) }
            w.size = measure.size
            return w
        } catch { return stays(.unreadable) }
    }

    /// A package a tool fetched with git, or a submodule: nothing changed in it and every commit known to a server.
    private func isKeptElsewhere(_ folder: URL) -> Bool {
        guard let changed = try? git.run(["status", "--porcelain", "--untracked-files=normal"], in: folder), changed.isEmpty,
              (try? editsGitWasToldToHide(folder)) == 0,
              (try? git.run(["rev-parse", "-q", "--verify", "refs/stash"], in: folder)) == nil,
              let own = try? git.count(["HEAD", "--branches", "--not", "--tags", "--remotes"], in: folder) else { return false }
        return own == 0
    }

    /// Files marked `skip-worktree` or `assume-unchanged` whose contents are not those of the commit. `git status` never mentions them.
    private func editsGitWasToldToHide(_ folder: URL) throws -> Int {
        var marked: [(path: String, id: String)] = [], edits = 0
        for line in try git.run(["ls-files", "-v", "-s", "-z"], in: folder).split(separator: "\0") {
            guard let tag = line.first, tag == "S" || tag.isLowercase, let tab = line.firstIndex(of: "\t") else { continue }
            let facts = line[..<tab].split(separator: " "), path = String(line[line.index(after: tab)...])
            // One that was left out of a sparse checkout is not there at all.
            let place = folder.appending(path: path).path
            var st = stat()
            guard facts.count == 4, lstat(place, &st) == 0 else { continue }
            switch (facts[1].prefix(3), st.st_mode & S_IFMT) {
            case ("100", S_IFREG): marked.append((path, String(facts[2])))
            case ("120", S_IFLNK): if try git.run(["cat-file", "-p", String(facts[2])], in: folder) != FileManager.default.destinationOfSymbolicLink(atPath: place) { edits += 1 }
            // A submodule is a project of its own and is asked by itself.
            case ("160", S_IFDIR): break
            // Something else stands where git put it.
            default: edits += 1
            }
        }
        for start in stride(from: 0, to: marked.count, by: 200) {
            let some = marked[start..<min(start + 200, marked.count)]
            let ids = try git.run(["hash-object", "--"] + some.map(\.path), in: folder).split(separator: "\n").map(String.init)
            edits += ids.count == some.count ? zip(some, ids).count { $0.id != $1 } : some.count
        }
        return edits
    }
}
