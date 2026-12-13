"""PostToolUse: replace personal details in tool output before Claude reads it."""
import getpass, json, os, re, socket, sys

home = os.path.expanduser("~")
RULES = [(re.escape(home), "~")]
RULES += [(rf"\b{re.escape(word)}\b", label) for word, label in
          [(getpass.getuser(), "user"), (socket.gethostname().split(".")[0], "this-mac")] if len(word) > 2]
RULES += [
    (r"[\w.+-]+@[\w-]+(\.[\w-]+)*\.[A-Za-z]{2,}", "<email>"),
    (r"\+\d{1,3}[ -]?\d[\d -]{7,}\d", "<phone>"),
]


def mask(value):
    if isinstance(value, str):
        for pattern, label in RULES:
            value = re.sub(pattern, label, value, flags=re.IGNORECASE)
        return value
    if isinstance(value, list):
        return [mask(item) for item in value]
    if isinstance(value, dict):
        return {key: mask(item) for key, item in value.items()}
    return value


before = json.load(sys.stdin).get("tool_response")
after = mask(before)
if after != before:
    print(json.dumps({"hookSpecificOutput": {"hookEventName": "PostToolUse", "updatedToolOutput": after}}))
