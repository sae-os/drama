import watcher

// The OTP adapter owns sockets and file descriptors. Gleam selects the
// response and never interprets a request as a filesystem path directly.
type Request

type Lookup {
  Found(String, BitArray)
  Missing
  Forbidden
  Invalid
}

@external(erlang, "preview_otp", "listen")
fn listen(
  handler: fn(Request, String, String) -> Nil,
  watch: fn(String, #(String, String)) -> fn() -> Nil,
) -> Nil

@external(erlang, "preview_watch", "websocket")
fn websocket(request: Request) -> Nil

@external(erlang, "preview_otp", "lookup")
fn lookup(request: Request, path: String) -> Lookup

@external(erlang, "preview_otp", "respond")
fn respond(request: Request, status: Int, mime: String, body: BitArray) -> Nil

fn error(request: Request, status: Int, message: String) -> Nil {
  respond(request, status, "text/plain; charset=utf-8", <<message:utf8>>)
}

fn content_type(extension: String) -> String {
  case extension {
    ".html" -> "text/html; charset=utf-8"
    ".css" -> "text/css; charset=utf-8"
    ".js" -> "text/javascript; charset=utf-8"
    ".png" -> "image/png"
    ".jpg" | ".jpeg" -> "image/jpeg"
    ".webp" -> "image/webp"
    ".gif" -> "image/gif"
    ".svg" -> "image/svg+xml"
    ".pdf" -> "application/pdf"
    ".woff2" -> "font/woff2"
    _ -> "application/octet-stream"
  }
}

fn handle(request: Request, method: String, path: String) -> Nil {
  case method, path {
    "GET", "/_drama/reload" -> websocket(request)
    "GET", _ | "HEAD", _ ->
      case lookup(request, path) {
        Found(".js", body) if path == "/_drama/reader.js" -> {
          let client =
            "\n;(() => { const live = new WebSocket('ws://' + location.host + '/_drama/reload'); live.onmessage = () => location.reload(); })();"
          respond(request, 200, content_type(".js"), <<
            body:bits,
            client:utf8,
          >>)
        }
        Found(extension, body) ->
          respond(request, 200, content_type(extension), body)
        Missing ->
          case lookup(request, "/404.html") {
            Found(".html", body) -> respond(request, 404, content_type(".html"), body)
            _ -> error(request, 404, "Not found")
          }
        Forbidden -> error(request, 403, "Forbidden")
        Invalid -> error(request, 400, "Bad request")
      }
    _, _ -> error(request, 405, "Method not allowed")
  }
}

pub fn main() {
  listen(handle, watcher.start)
}
