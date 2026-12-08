import http.server, socketserver, socket, os, sys
os.chdir("/data")
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
for fam, addr in ((socket.AF_INET6, "::"), (socket.AF_INET, "0.0.0.0")):
    try:
        S = type("S", (socketserver.TCPServer,), {"allow_reuse_address": True, "address_family": fam})
        S((addr, 8080), H).serve_forever()
    except Exception as e:
        print("bind fail", addr, e, file=sys.stderr, flush=True)
