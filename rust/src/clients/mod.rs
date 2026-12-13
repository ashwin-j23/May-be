//! HTTP clients for the music services. Tokens come from the app (they stay
//! in the platform secure store on the Dart side); these clients only use
//! them for the request at hand.

pub mod apple;
pub mod http;
pub mod spotify;
pub mod ytm;

pub use http::CoreError;

#[cfg(test)]
pub(crate) mod testserver;

#[cfg(test)]
mod tests;
