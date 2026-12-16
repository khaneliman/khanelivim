"""Minimal stdio LSP server with controllable initialization and formatting delays."""

import json
import sys
import time

reader = sys.stdin.buffer
writer = sys.stdout.buffer
capabilities = {"textDocumentSync": 1}
format_delay = 0
if "format" in sys.argv[2:]:
    capabilities.update(documentFormattingProvider=True, renameProvider=True)

while True:
    headers = {}
    while True:
        line = reader.readline()
        if not line:
            sys.exit(0)
        if line == b"\r\n":
            break
        key, value = line.decode().split(":", 1)
        headers[key.lower()] = value.strip()
    message = json.loads(reader.read(int(headers["content-length"])))
    method = message.get("method")
    if method == "exit":
        break
    if method == "initialize":
        time.sleep(float(sys.argv[1]))
    elif method == "fixture/formatDelay":
        format_delay = message["params"]["seconds"]
    if "id" in message:
        result = None
        if method == "initialize":
            result = {"capabilities": capabilities}
        elif method == "textDocument/formatting":
            time.sleep(format_delay)
            format_delay = 0
            result = [
                {
                    "range": {
                        "start": {"line": 0, "character": 0},
                        "end": {"line": 0, "character": 3},
                    },
                    "newText": "FMT",
                }
            ]
        body = json.dumps(
            {"jsonrpc": "2.0", "id": message["id"], "result": result}
        ).encode()
        writer.write(f"Content-Length: {len(body)}\r\n\r\n".encode() + body)
        writer.flush()
