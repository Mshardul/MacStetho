"""PreToolUse: run only listed commands, and keep file tools inside the project."""
import json, os, re, shlex, sys

WRITE_TOOLS = {"Edit", "Write", "NotebookEdit"}

ALLOWED = {"swift", "swiftlint", "ls", "rg", "grep", "wc", "cat", "sed", "mkdir", "cp", "cd", "git"}
SWIFT_ALLOWED = {"build", "test", "format", "package", "--version"}
GIT_ALLOWED = {"status", "diff", "add", "ls-files", "check-ignore", "fetch", "pull",
               "log", "show", "blame", "shortlog", "describe",
               "rev-parse", "rev-list", "merge-base", "ls-tree", "cat-file"}


def refusal(command):
    if re.search(r"`|\$\(|<\(|>\(|<<", command):
        return "command substitution and here-documents are not allowed"
    lexer = shlex.shlex(command.replace("\n", " ; "), posix=True, punctuation_chars=True)
    lexer.whitespace_split = True
    try:
        tokens = list(lexer)
    except ValueError:
        return "the command could not be parsed"
    part = []
    for token in tokens + [";"]:
        if token not in (";", "&&", "||", "|", "&"):
            part.append(token)
            continue
        if part:
            if part[0] not in ALLOWED:
                return f"'{part[0]}' is not on the list"
            if part[0] == "swift" and (len(part) < 2 or part[1] not in SWIFT_ALLOWED):
                return "only swift build, test, format and package are allowed"
            if part[0] == "git" and (len(part) < 2 or part[1] not in GIT_ALLOWED):
                return "this git command is not on the list"
            if part[0] == "git" and any(word.startswith("--ou") for word in part):
                return "git --output writes a file"
            if part[0] == "git" and part[1] in ("fetch", "pull") and not all(
                    re.fullmatch(r"\w[\w./-]*", word) for word in part[2:]):
                return "git fetch and pull take only a remote and branch name"
            if part[0] == "rg" and any(word.startswith("--pre") for word in part):
                return "rg --pre runs another program"
        part = []
    return None


def path_refusal(tool, path, cwd):
    """File tools: only the project, Claude's own folders for it, and a few read-only places."""
    project = os.path.realpath(os.environ["CLAUDE_PROJECT_DIR"])
    home = os.path.expanduser("~")
    memory = f"{home}/.claude/projects/{re.sub(r'[^A-Za-z0-9]', '-', project)}"
    # Reading these is free, every change asks first: Claude's own files, and files
    # that run on your Mac outside the sandbox when you commit or push.
    ask_first = [f"{home}/.claude/CLAUDE.md", f"{home}/.claude/settings.json",
                 f"{project}/.claude", f"{project}/CLAUDE.md", f"{memory}/memory",
                 f"{project}/.githooks", f"{project}/scripts", f"{project}/.git"]
    writable = [project, f"/private/tmp/claude-{os.getuid()}", memory]
    readable = writable + ask_first + [f"{home}/.claude/plugins", "/Applications/Xcode.app/Contents/Developer"]
    full = os.path.realpath(os.path.join(cwd, os.path.expanduser(path or cwd)))
    inside = lambda roots: any(full == root or full.startswith(root + os.sep) for root in roots)
    if tool in WRITE_TOOLS and inside(ask_first):
        return "ask", "this changes Claude's own files, or a file that runs outside the sandbox"
    if not inside(writable if tool in WRITE_TOOLS else readable):
        return "deny", "that path is outside the project"
    return None


data = json.load(sys.stdin)
tool, args = data.get("tool_name", ""), data.get("tool_input", {})
if tool in ("Bash", "Monitor"):
    reason = refusal(args.get("command", ""))
    result = ("deny", reason) if reason else None
else:
    path = args.get("file_path") or args.get("notebook_path") or args.get("path")
    result = path_refusal(tool, path, data.get("cwd") or os.getcwd())
if result:
    print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse",
          "permissionDecision": result[0], "permissionDecisionReason": f"Data protection: {result[1]}."}}))
