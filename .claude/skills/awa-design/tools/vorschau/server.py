import http.server, sys, os
TYP = {b"<svg": "image/svg+xml", b"\x89PNG": "image/png"}
class H(http.server.SimpleHTTPRequestHandler):
    def guess_type(self, path):
        if "/_blob/" in path:
            head = open(path, "rb").read(4)
            for k, v in TYP.items():
                if head.startswith(k) or k in open(path, "rb").read(300): return v
            return "font/ttf"
        return super().guess_type(path)
os.chdir(sys.argv[1]); http.server.ThreadingHTTPServer(("", 8765), H).serve_forever()
