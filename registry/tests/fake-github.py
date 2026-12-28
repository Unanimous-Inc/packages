#!/usr/bin/env python3
"""A stand-in GitHub API for the registry's end-to-end test.

    python3 fake-github.py <port>

Answers the four calls the registry's auth.tdm makes, from fixed tables:
tokens to logins, public organisation membership, and collaborator
permissions. Nothing else is served, so a test that needs a case to fail
sees the same 404 the real API gives for an account with no relationship.
"""
import json
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

TOKENS = {
    "tok-octocat": "octocat",
    "tok-mallory": "mallory",
    "tok-theo": "theo",
    "tok-helper": "helper",
}
ORG_MEMBERS = {("Unanimous-Inc", "theo")}
PUBLIC_MEMBERS = {("Unanimous-Inc", "theo")}
# (owner, repo, login) -> permission
COLLABORATORS = {("Unanimous-Inc", "spoke", "helper"): "write"}


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass

    def reply(self, code, body=None):
        self.send_response(code)
        if body is not None:
            data = json.dumps(body).encode()
            self.send_header("content-type", "application/json")
            self.send_header("content-length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
        else:
            self.send_header("content-length", "0")
            self.end_headers()

    def do_GET(self):
        auth = self.headers.get("authorization", "")
        token = auth[7:].strip() if auth.lower().startswith("bearer ") else ""
        login = TOKENS.get(token)
        parts = [p for p in self.path.split("?")[0].split("/") if p]

        if parts == ["user"]:
            if login:
                self.reply(200, {"login": login})
            else:
                self.reply(401, {"message": "Bad credentials"})
            return

        if len(parts) == 4 and parts[0] == "orgs" and parts[2] == "members":
            if (parts[1], parts[3]) in ORG_MEMBERS:
                self.reply(204)
            else:
                self.reply(404, {"message": "Not Found"})
            return

        if len(parts) == 4 and parts[0] == "orgs" and parts[2] == "public_members":
            if (parts[1], parts[3]) in PUBLIC_MEMBERS:
                self.reply(204)
            else:
                self.reply(404, {"message": "Not Found"})
            return

        if (len(parts) == 6 and parts[0] == "repos" and parts[3] == "collaborators"
                and parts[5] == "permission"):
            perm = COLLABORATORS.get((parts[1], parts[2], parts[4]))
            if perm:
                self.reply(200, {"permission": perm})
            else:
                self.reply(404, {"message": "Not Found"})
            return

        self.reply(404, {"message": "Not Found"})


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 0
    server = HTTPServer(("127.0.0.1", port), Handler)
    print("fake-github listening on", server.server_port, flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
