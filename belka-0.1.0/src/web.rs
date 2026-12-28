//! Browser-facing details: embedded assets, trusted same-origin signaling and
//! an optional HTTP listener whose only job is getting users onto TLS.
use axum::{
    Router,
    extract::{OriginalUri, Request},
    http::{HeaderMap, StatusCode, Uri, header},
    response::{IntoResponse, Redirect, Response},
    routing::get,
};

pub async fn asset(
    state: axum::extract::State<crate::AppState>,
    uri: Uri,
) -> Response {
    let audio: Option<(&str, &[u8])> = match uri.path() {
        "/notif.ogg" => Some(("audio/ogg", include_bytes!("../static/notif.ogg"))),
        "/ring.ogg" => Some(("audio/ogg", include_bytes!("../static/ring.ogg"))),
        "/notif.mp3" => Some(("audio/mpeg", include_bytes!("../static/notif.mp3"))),
        "/ring.mp3" => Some(("audio/mpeg", include_bytes!("../static/ring.mp3"))),
        _ => None,
    };
    if let Some((mime, bytes)) = audio {
        return ([(header::CONTENT_TYPE, mime), (header::CACHE_CONTROL, "public, max-age=604800")], bytes).into_response();
    }
    // Раньше здесь был Box::leak: каждый запрос "/" утекал на весь процесс.
    // Отдаём обычную owned-строку: axum сам её корректно освобождает.
    if matches!(uri.path(), "/" | "/index.html") {
        let html = include_str!(concat!(env!("OUT_DIR"), "/index.html")).replace(
            "{{MESSAGE_LIMIT}}",
            &state.0.limits.read().await.message_limit.to_string(),
        );
        return ([(header::CONTENT_TYPE, "text/html; charset=utf-8")], html).into_response();
    }
    let (mime, content) = match uri.path() {
        "/style.css" => (
            "text/css; charset=utf-8",
            include_str!("../static/style.css"),
        ),
        "/mobile-media.css" => (
            "text/css; charset=utf-8",
            include_str!("../static/mobile-media.css"),
        ),
        "/app.js" => script(include_str!("../static/app.js")),
        "/i18n.js" => script(include_str!("../static/i18n.js")),
        "/webrtc.js" => script(include_str!("../static/webrtc.js")),
        "/console.js" => script(include_str!("../static/console.js")),
        "/voice-ui.js" => script(include_str!("../static/voice-ui.js")),
        "/voice-codec.js" => script(include_str!("../static/voice-codec.js")),
        "/voice-media.js" => script(include_str!("../static/voice-media.js")),
        "/sounds.js" => script(include_str!("../static/sounds.js")),
        "/fileshare.js" => script(include_str!("../static/fileshare.js")),
        // Совместный просмотр только в Clearnet-сборке; в Ygg/OpenWrt
        // (--no-default-features) файла и панели в раздаче нет вовсе.
        #[cfg(feature = "watch")]
        "/watch.js" => script(include_str!("../static/watch.js")),
        "/voice-capture.js" => script(include_str!("../static/voice-capture.js")),
        "/directory.js" => script(include_str!("../static/directory.js")),
        "/crypto.js" => script(include_str!("../static/crypto.js")),
        "/ui.js" => script(include_str!("../static/ui.js")),
        "/theme-init.js" => script(include_str!("../static/theme-init.js")),
        _ => return StatusCode::NOT_FOUND.into_response(),
    };
    // Статика меняется только при сборке — даём браузеру кэшировать её.
    // Долгий immutable не ставим: в index.html версии скриптов фиксированы
    // запросом ?v=..., но не все клиенты его обновляют.
    ([
        (header::CONTENT_TYPE, mime),
        (header::CACHE_CONTROL, "public, max-age=86400"),
        (header::VARY, "Accept-Encoding"),
    ], content).into_response()
}

fn script(content: &'static str) -> (&'static str, &'static str) {
    ("text/javascript; charset=utf-8", content)
}

// Кука сессии всегда Secure, кроме явного локального режима разработки.
// Раньше флаг был opt-in, и при пропущенной переменной сессия уходила
// открытым текстом — теперь безопасный вариант включён по умолчанию.
pub fn secure_cookies() -> bool {
    std::env::var("BELKA_SECURE_COOKIE").as_deref() != Ok("0")
}

// Cookies are credentials on WS as well as HTTP. Do not let another site
// open a socket using credentials from this site, even on a different port.
pub fn same_origin(method: &axum::http::Method, headers: &HeaderMap) -> bool {
    // Переход верхнего уровня по ссылке с другого сайта (например, кнопка
    // «Попробовать» на github.io) не несёт Origin, но имеет
    // Sec-Fetch-Site: cross-site. Разрешаем только навигацию к документу
    // GET/HEAD; API, WebSocket и подресурсы остаются под защитой Origin.
    if matches!(method, &axum::http::Method::GET | &axum::http::Method::HEAD)
        && !headers.contains_key(header::ORIGIN)
        && headers.get("sec-fetch-mode").and_then(|v| v.to_str().ok()) == Some("navigate")
        && headers.get("sec-fetch-dest").and_then(|v| v.to_str().ok()) == Some("document")
    {
        return true;
    }
    let Some(origin) = headers.get(header::ORIGIN) else {
        // Нативные клиенты не ставят Origin. Браузер тоже не ставит его на
        // обычный переход и загрузку своих же JS/CSS: у них Sec-Fetch-Site
        // равен none или same-origin. Разрешаем только их; cross-site и
        // same-site без Origin — подозрительные запросы.
        return match headers.get("sec-fetch-site").and_then(|value| value.to_str().ok()) {
            None | Some("none") | Some("same-origin") => true,
            _ => false,
        };
    };
    let origin = origin
        .to_str()
        .ok()
        .and_then(|value| value.parse::<Uri>().ok());
    let host = headers
        .get(header::HOST)
        .and_then(|value| value.to_str().ok());
    origin.is_some_and(|origin| {
        let scheme = origin.scheme_str();
        let correct_scheme =
            scheme == Some("https") || (!secure_cookies() && scheme == Some("http"));
        correct_scheme
            && origin
                .authority()
                .is_some_and(|authority| Some(authority.as_str()) == host)
    })
}

pub async fn origin_guard(request: Request, next: axum::middleware::Next) -> Response {
    if !same_origin(request.method(), request.headers()) {
        return StatusCode::FORBIDDEN.into_response();
    }
    next.run(request).await
}

// Куда вести HTTP-посетителя: только настроенный канонический адрес.
// Без конфигурации принимаем голый IP/localhost, но не произвольный Host —
// иначе заголовок Host превращает страницу в открытый редирект.
fn redirect_host(headers: &HeaderMap, public_url: Option<&str>) -> Option<String> {
    if let Some(url) = public_url {
        if let Ok(uri) = url.parse::<Uri>() {
            if let Some(host) = uri.host() {
                return Some(host.trim_matches(|c| c == '[' || c == ']').to_string());
            }
        }
        return None;
    }
    let host = headers
        .get(header::HOST)
        .and_then(|value| value.to_str().ok())
        .and_then(|value| value.parse::<axum::http::uri::Authority>().ok())?;
    let raw = host.as_str();
    if raw.contains('@') || raw.chars().any(|c| c.is_whitespace() || c == '"' || c == '<' || c == '>') {
        return None;
    }
    let host = host.host().trim_matches(|c| c == '[' || c == ']');
    if host.eq_ignore_ascii_case("localhost")
        || host.parse::<std::net::IpAddr>().is_ok()
    {
        return Some(host.to_string());
    }
    None
}

pub async fn redirect_listener(addr: &str, https_port: u16) -> std::io::Result<()> {
    let public_url = std::env::var("BELKA_PUBLIC_URL").ok();
    let router = Router::new().fallback(get(
        move |headers: HeaderMap, OriginalUri(uri): OriginalUri| async move {
            let Some(host) = redirect_host(&headers, public_url.as_deref()) else {
                return StatusCode::BAD_REQUEST.into_response();
            };
            let path = uri.path_and_query().map_or("/", |path| path.as_str());
            let safe_path = path.replace('"', "%22").replace('<', "%3C").replace('>', "%3E");
                Redirect::permanent(&format!("https://{host}:{https_port}{safe_path}"))
                .into_response()
        },
    ));
    let addr: std::net::SocketAddr = addr
        .parse()
        .map_err(|error| std::io::Error::new(std::io::ErrorKind::InvalidInput, error))?;
    let listener = if addr.is_ipv6() && addr.ip().is_unspecified() {
        use socket2::{Domain, Protocol, Socket, Type};
        let socket = Socket::new(Domain::IPV6, Type::STREAM, Some(Protocol::TCP))?;
        socket.set_only_v6(false)?;
        socket.set_reuse_address(true)?;
        socket.bind(&addr.into())?;
        socket.listen(128)?;
        socket.set_nonblocking(true)?;
        tokio::net::TcpListener::from_std(socket.into())?
    } else {
        tokio::net::TcpListener::bind(addr).await?
    };
    axum::serve(listener, router).await
}

#[cfg(test)]
mod tests {
    use super::*;
    use axum::http::Method;

    #[test]
    fn allows_top_level_cross_site_navigation() {
        let mut headers = HeaderMap::new();
        headers.insert("sec-fetch-site", "cross-site".parse().unwrap());
        headers.insert("sec-fetch-mode", "navigate".parse().unwrap());
        headers.insert("sec-fetch-dest", "document".parse().unwrap());
        assert!(same_origin(&Method::GET, &headers));
        assert!(same_origin(&Method::HEAD, &headers));
        // POST/API/subresources must not bypass the origin check.
        assert!(!same_origin(&Method::POST, &headers));
        headers.insert("sec-fetch-mode", "cors".parse().unwrap());
        assert!(!same_origin(&Method::GET, &headers));
    }

    #[test]
    fn blocks_cross_site_api_even_with_navigate_headers_and_origin() {
        let mut headers = HeaderMap::new();
        headers.insert("host", "belka.djparkour.space".parse().unwrap());
        headers.insert("origin", "https://checklist2012.github.io".parse().unwrap());
        headers.insert("sec-fetch-mode", "navigate".parse().unwrap());
        headers.insert("sec-fetch-dest", "document".parse().unwrap());
        assert!(!same_origin(&Method::GET, &headers));
        headers.insert("origin", "https://belka.djparkour.space".parse().unwrap());
        assert!(same_origin(&Method::GET, &headers));
    }
}
