//! Everything Dart calls. flutter_rust_bridge generates the Dart side from
//! the public items in this module tree.

pub mod playback;
pub mod services;
pub mod theme;

#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
}

/// Lets the app check, at start-up, that the native library it loaded is
/// the one it was built against.
#[flutter_rust_bridge::frb(sync)]
pub fn core_version() -> String {
    env!("CARGO_PKG_VERSION").to_string()
}
