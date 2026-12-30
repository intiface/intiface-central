//! Process-local repeat suppression for native Sentry exceptions.
use sentry::protocol::Event;
use std::collections::VecDeque;
use std::hash::{DefaultHasher, Hash, Hasher};
use std::sync::Mutex;
use std::time::{Duration, Instant};

const WINDOW: Duration = Duration::from_secs(300);
const GLOBAL_BUDGET: usize = 20;
const MAX_SIGNATURES: usize = 256;

#[derive(Default)]
struct Drops {
  cooldown: u64,
  global: u64,
}

#[derive(Default)]
struct Record {
  last_allowed: Option<Instant>,
  drops: Drops,
}

#[derive(Default)]
struct Limiter {
  records: VecDeque<(u64, Record)>,
  allowed: VecDeque<Instant>,
}

impl Limiter {
  fn admit(&mut self, key: u64, now: Instant) -> Option<Drops> {
    while self
      .allowed
      .front()
      .is_some_and(|t| now.duration_since(*t) >= WINDOW)
    {
      self.allowed.pop_front();
    }
    let mut record = self
      .records
      .iter()
      .position(|(k, _)| *k == key)
      .and_then(|i| self.records.remove(i))
      .map(|(_, record)| record)
      .unwrap_or_default();
    let result = if record
      .last_allowed
      .is_some_and(|t| now.duration_since(t) < WINDOW)
    {
      record.drops.cooldown = record.drops.cooldown.saturating_add(1);
      None
    } else if self.allowed.len() >= GLOBAL_BUDGET {
      record.drops.global = record.drops.global.saturating_add(1);
      None
    } else {
      self.allowed.push_back(now);
      record.last_allowed = Some(now);
      Some(std::mem::take(&mut record.drops))
    };
    if self.records.len() >= MAX_SIGNATURES {
      self.records.pop_front();
    }
    self.records.push_back((key, record));
    result
  }
}

// Ignore occurrence identifiers, but keep ordinary numbers such as bounds and error codes.
fn normalize(mut text: &str) -> String {
  let mut out = String::new();
  text = text.trim();
  while let Some(c) = text.chars().next() {
    if let Some(rest) = text.strip_prefix("0x") {
      out.push_str("0x<addr>");
      text = rest.trim_start_matches(|c: char| c.is_ascii_hexdigit());
    } else if text.get(..36).is_some_and(|s| {
      s.bytes().enumerate().all(|(i, b)| match i {
        8 | 13 | 18 | 23 => b == b'-',
        _ => b.is_ascii_hexdigit(),
      })
    }) {
      out.push_str("<uuid>");
      text = &text[36..];
    } else {
      out.push(c);
      text = &text[c.len_utf8()..];
    }
  }
  out
}

fn signature(event: &Event<'_>) -> Option<u64> {
  let exception = event.exception.last()?;
  let mechanism = exception.mechanism.as_ref().map(|m| m.ty.as_str());
  let frame = exception
    .stacktrace
    .iter()
    .flat_map(|s| s.frames.iter().rev())
    .filter_map(|f| {
      f.function
        .as_deref()
        .or(f.symbol.as_deref())
        .or(f.module.as_deref())
    })
    .find(|name| !name.contains("store_dart_post_cobject") && !name.contains("flutter_rust_bridge"))
    .or(event.culprit.as_deref());
  let mut hash = DefaultHasher::new();
  (
    mechanism,
    &exception.ty,
    exception.value.as_deref().map(normalize),
    frame.map(normalize),
  )
    .hash(&mut hash);
  Some(hash.finish())
}

fn filter(
  mut event: Event<'static>,
  limiter: &Mutex<Limiter>,
  now: impl FnOnce() -> Instant,
) -> Option<Event<'static>> {
  if event
    .tags
    .get("ManualLogSubmit")
    .is_some_and(|v| v == "true")
    || event.exception.iter().any(|e| {
      e.mechanism.as_ref().is_some_and(|m| {
        m.ty.eq_ignore_ascii_case("AppHang") || m.ty.eq_ignore_ascii_case("app_hang")
      })
    })
  {
    return Some(event);
  }
  let Some(key) = signature(&event) else {
    return Some(event);
  };
  // A panic hook must not block on a concurrent or re-entrant capture.
  let drops = limiter.try_lock().ok()?.admit(key, now())?;
  let total = drops.cooldown.saturating_add(drops.global);
  if total > 0 {
    event.tags.insert("sentry_source".into(), "rust".into());
    for (tag, count) in [
      ("sentry_suppressed_count", total),
      ("sentry_cooldown_drops", drops.cooldown),
      ("sentry_global_drops", drops.global),
      ("sentry_suppression_window_seconds", WINDOW.as_secs()),
    ] {
      event.tags.insert(tag.into(), count.to_string());
    }
    event
      .extra
      .insert("sentry_suppressed_count".into(), total.into());
  }
  event.fingerprint = vec!["{{ default }}".into(), format!("{key:016x}").into()].into();
  Some(event)
}

pub(crate) fn before_send(event: Event<'static>) -> Option<Event<'static>> {
  static LIMITER: Mutex<Limiter> = Mutex::new(Limiter {
    records: VecDeque::new(),
    allowed: VecDeque::new(),
  });
  filter(event, &LIMITER, Instant::now)
}

#[cfg(test)]
mod tests {
  use super::*;
  use sentry::protocol::{Exception, Frame, Mechanism, Stacktrace};

  fn panic_event(value: &str) -> Event<'static> {
    let mut event = Event::new();
    event.exception = vec![Exception {
      ty: "panic".into(),
      value: Some(value.into()),
      ..Default::default()
    }]
    .into();
    event
  }

  #[test]
  fn reports_drops_once_at_cooldown_boundary() {
    let limiter = Mutex::default();
    let now = Instant::now();
    let send = |t| filter(panic_event("bounds 12"), &limiter, || t);
    let first = send(now).unwrap();
    assert_eq!(first.fingerprint[0], "{{ default }}");
    assert!(send(now + WINDOW - Duration::from_nanos(1)).is_none());
    let next = send(now + WINDOW).unwrap();
    assert_eq!(first.fingerprint, next.fingerprint);
    assert_eq!(next.tags["sentry_cooldown_drops"], "1");
    assert_eq!(next.extra["sentry_suppressed_count"], 1);
    assert!(
      !send(now + WINDOW * 2)
        .unwrap()
        .tags
        .contains_key("sentry_suppressed_count")
    );
  }

  #[test]
  fn rolling_budget_and_bounded_recent_signatures() {
    let mut limiter = Limiter::default();
    let now = Instant::now();
    let later = now + Duration::from_secs(1);
    assert!(limiter.admit(0, now).is_some());
    for i in 1..GLOBAL_BUDGET {
      assert!(limiter.admit(i as u64, later).is_some());
    }
    for i in GLOBAL_BUDGET..=MAX_SIGNATURES {
      assert!(limiter.admit(i as u64, later).is_none());
    }
    assert_eq!(limiter.records.len(), MAX_SIGNATURES);
    assert!(limiter.admit(1, later).is_none());
    assert_eq!(
      limiter
        .admit(MAX_SIGNATURES as u64, now + WINDOW)
        .unwrap()
        .global,
      1
    );
    assert!(limiter.admit(0, now + WINDOW).is_none());
    assert_eq!(limiter.admit(1, later + WINDOW).unwrap().cooldown, 1);
  }

  #[test]
  fn normalizes_occurrences_not_panic_variants() {
    assert_eq!(
      normalize("é 0xabc 00000000-0000-0000-0000-000000000000"),
      "é 0x<addr> <uuid>"
    );
    assert_ne!(
      signature(&panic_event("bounds 12")),
      signature(&panic_event("bounds 13"))
    );
    let mut event = panic_event("error");
    event.exception[0].stacktrace = Some(Stacktrace {
      frames: vec![Frame {
        function: Some("flutter_rust_bridge".into()),
        ..Default::default()
      }],
      ..Default::default()
    });
    assert_eq!(signature(&event), signature(&panic_event("error")));
    event.culprit = Some("engine".into());
    assert_ne!(signature(&event), signature(&panic_event("error")));
  }

  #[test]
  fn contention_drops_only_automatic_exceptions() {
    let limiter = Mutex::default();
    let _guard = limiter.lock().unwrap();
    let send = |event| filter(event, &limiter, Instant::now);
    assert!(send(panic_event("")).is_none());
    assert!(send(Event::new()).is_some());
    let mut manual = panic_event("");
    manual.tags.insert("ManualLogSubmit".into(), "true".into());
    assert!(send(manual).is_some());
    let mut hang = panic_event("");
    hang.exception[0].mechanism = Some(Mechanism {
      ty: "app_hang".into(),
      ..Default::default()
    });
    assert!(send(hang).is_some());
  }
}
