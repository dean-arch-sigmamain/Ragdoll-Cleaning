// Serves src/ to Studio on localhost so scripts can be synced without copy-paste.
// GET /list -> JSON array of relative paths; GET /file?p=<path> -> file text.
const http = require("http"), fs = require("fs"), path = require("path");
const root = path.join(__dirname, "..", "src");
const walk = d => fs.readdirSync(d, { withFileTypes: true }).flatMap(e => e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)]);
http.createServer((req, res) => {
  const u = new URL(req.url, "http://x");
  if (u.pathname === "/list") return res.end(JSON.stringify(walk(root).map(f => path.relative(root, f).split(path.sep).join("/"))));
  if (u.pathname === "/file") {
    const f = path.resolve(root, u.searchParams.get("p") || "");
    if (!f.startsWith(root)) { res.statusCode = 403; return res.end(); }
    return res.end(fs.readFileSync(f, "utf8"));
  }
  res.statusCode = 404; res.end();
}).listen(34873, "127.0.0.1");
