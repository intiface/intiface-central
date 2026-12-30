use std::sync::{
  Arc,
  atomic::{AtomicBool, Ordering},
};

use flutter_rust_bridge::frb;
use lazy_static::lazy_static;
use log::*;
use once_cell::sync::OnceCell;
use parking_lot::Mutex;
use sentry::ClientInitGuard;

use crate::{frb_generated::StreamSink, logging::FlutterTracingWriter};

static CRASH_REPORTING: OnceCell<ClientInitGuard> = OnceCell::new();
lazy_static! {
  #[frb(ignore)]
  static ref LOGGER: Arc<Mutex<Option<FlutterTracingWriter>>> = Arc::new(Mutex::new(None));
}

pub fn setup_logging(sink: StreamSink<String>) {
  // Default log to debug, we'll filter in UI if we need it.
  unsafe {
    std::env::set_var(
      "RUST_LOG",
      "debug,h2=warn,reqwest=warn,rustls=warn,hyper=warn",
    );
  }
  // Shut down the old writer first, so its Drop doesn't clear the new sender
  // that FlutterTracingWriter::new() is about to install.
  shutdown_logging();
  *LOGGER.lock() = Some(FlutterTracingWriter::new(sink));
}

pub fn shutdown_logging() {
  *LOGGER.lock() = None;
}

static REPORTING_ALLOWED: AtomicBool = AtomicBool::new(false);

#[frb(sync)]
pub fn set_crash_reporting_consent(allowed: bool) {
  REPORTING_ALLOWED.store(allowed, Ordering::Release);
}

fn filter_event(
  event: sentry::protocol::Event<'static>,
) -> Option<sentry::protocol::Event<'static>> {
  if !REPORTING_ALLOWED.load(Ordering::Acquire) {
    return None;
  }
  crate::sentry_limiter::before_send(event)
}

pub fn crash_reporting(sentry_api_key: String) {
  if !REPORTING_ALLOWED.load(Ordering::Acquire) {
    return;
  }
  CRASH_REPORTING.get_or_init(|| {
    info!("Initializing native crash reporting.");
    sentry::init(
      sentry::ClientOptions::new()
        .dsn(&sentry_api_key)
        .maybe_release(sentry::release_name!())
        .before_send(filter_event),
    )
  });
}

#[cfg(test)]
mod tests {
  use super::*;

  #[test]
  fn native_consent_applies_to_each_event() {
    assert!(filter_event(Default::default()).is_none());
    set_crash_reporting_consent(true);
    assert!(filter_event(Default::default()).is_some());
    set_crash_reporting_consent(false);
    assert!(filter_event(Default::default()).is_none());
  }
}
