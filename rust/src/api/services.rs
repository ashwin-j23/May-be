//! Music-service access. One `MusicService` per platform and set of
//! tokens; its methods match the app's `PlatformAdapter` interface.

use std::future::Future;
use std::sync::LazyLock;

use crate::clients::apple::AppleMusic;
use crate::clients::spotify::Spotify;
use crate::clients::ytm::YouTubeMusic;
use crate::clients::CoreError as ClientError;

/// What went wrong talking to a service.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ServiceErrorKind {
    NotAuthenticated,
    RateLimited,
    Http,
    Network,
    Decode,
    Other,
}

/// Thrown to Dart as an exception.
#[derive(Debug, Clone, PartialEq)]
pub struct ServiceError {
    pub kind: ServiceErrorKind,
    /// HTTP status, for `Http`.
    pub status: Option<u16>,
    pub message: String,
}

impl std::fmt::Display for ServiceError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.message)
    }
}

impl std::error::Error for ServiceError {}

impl From<ClientError> for ServiceError {
    fn from(e: ClientError) -> Self {
        let message = e.to_string();
        let (kind, status) = match e {
            ClientError::NotAuthenticated => (ServiceErrorKind::NotAuthenticated, None),
            ClientError::RateLimited { .. } => (ServiceErrorKind::RateLimited, None),
            ClientError::Http { status, .. } => (ServiceErrorKind::Http, Some(status)),
            ClientError::Network { .. } => (ServiceErrorKind::Network, None),
            ClientError::Decode { .. } => (ServiceErrorKind::Decode, None),
            ClientError::Other { .. } => (ServiceErrorKind::Other, None),
        };
        ServiceError {
            kind,
            status,
            message,
        }
    }
}

pub use crate::core::models::{
    Album, Artist, AudioFeatures, LibrarySummary, Platform, Playlist, StreamConfig, Track,
};

/// The clients run here, so they work whichever executor calls them.
static RUNTIME: LazyLock<tokio::runtime::Runtime> = LazyLock::new(|| {
    tokio::runtime::Builder::new_multi_thread()
        .worker_threads(2)
        .enable_all()
        .thread_name("maybe-core")
        .build()
        .expect("tokio runtime")
});

async fn run<T: Send + 'static>(f: impl Future<Output = T> + Send + 'static) -> T {
    RUNTIME.spawn(f).await.expect("core task panicked")
}

/// Tokens and client details for one service. Spotify and YouTube Music use
/// `access_token`; Apple Music uses `developer_token` plus `access_token`
/// as the Music-User-Token.
#[derive(Debug, Clone, Default)]
pub struct ServiceAuth {
    pub access_token: String,
    pub developer_token: Option<String>,
    /// Spotify's App-Platform header: Android, iOS, macOS, ...
    pub app_platform: String,
    /// User-Agent for YouTube Music.
    pub user_agent: String,
}

#[flutter_rust_bridge::frb(opaque)]
pub struct MusicService {
    platform: Platform,
    auth: ServiceAuth,
    base_url: Option<String>,
}

enum Client {
    Spotify(Spotify),
    Ytm(YouTubeMusic),
    Apple(AppleMusic),
}

impl MusicService {
    #[flutter_rust_bridge::frb(sync)]
    pub fn new(platform: Platform, auth: ServiceAuth) -> Result<MusicService, ServiceError> {
        Self::with_base_url(platform, auth, None)
    }

    /// For tests and proxies: send every request to `base_url` instead.
    #[flutter_rust_bridge::frb(sync)]
    pub fn with_base_url(
        platform: Platform,
        auth: ServiceAuth,
        base_url: Option<String>,
    ) -> Result<MusicService, ServiceError> {
        if platform == Platform::Unknown {
            return Err(ClientError::Other {
                message: "No client for this platform".into(),
            }
            .into());
        }
        Ok(MusicService {
            platform,
            auth,
            base_url,
        })
    }

    #[flutter_rust_bridge::frb(sync, getter)]
    pub fn platform(&self) -> Platform {
        self.platform
    }

    fn client(&self) -> Client {
        let a = self.auth.clone();
        let b = self.base_url.as_deref();
        match self.platform {
            Platform::Spotify => Client::Spotify(match b {
                Some(b) => Spotify::with_bases(b, b, a.access_token, a.app_platform),
                None => Spotify::new(a.access_token, a.app_platform),
            }),
            Platform::YoutubeMusic => Client::Ytm(match b {
                Some(b) => YouTubeMusic::with_base(b, a.access_token, a.user_agent),
                None => YouTubeMusic::new(a.access_token, a.user_agent),
            }),
            _ => {
                let user = Some(a.access_token).filter(|t| !t.is_empty());
                let dev = a.developer_token.unwrap_or_default();
                Client::Apple(match b {
                    Some(b) => AppleMusic::with_base(b, dev, user),
                    None => AppleMusic::new(dev, user),
                })
            }
        }
    }

    pub async fn library_summary(&self) -> Result<LibrarySummary, ServiceError> {
        let c = self.client();
        run(async move {
            match c {
                Client::Spotify(s) => s.library_summary().await,
                Client::Ytm(y) => y.library_summary().await,
                Client::Apple(a) => a.library_summary().await,
            }
        })
        .await
        .map_err(Into::into)
    }

    pub async fn playlists(&self, limit: u32, offset: u32) -> Result<Vec<Playlist>, ServiceError> {
        let c = self.client();
        run(async move {
            match c {
                Client::Spotify(s) => s.playlists(limit, offset).await,
                Client::Ytm(y) => y.playlists().await,
                Client::Apple(a) => a.playlists(limit, offset).await,
            }
        })
        .await
        .map_err(Into::into)
    }

    pub async fn playlist_tracks(&self, playlist_id: String) -> Result<Vec<Track>, ServiceError> {
        let c = self.client();
        run(async move {
            match c {
                Client::Spotify(s) => s.playlist_tracks(&playlist_id).await,
                Client::Ytm(y) => y.playlist_tracks(&playlist_id).await,
                Client::Apple(a) => a.playlist_tracks(&playlist_id).await,
            }
        })
        .await
        .map_err(Into::into)
    }

    pub async fn saved_tracks(&self, limit: u32, offset: u32) -> Result<Vec<Track>, ServiceError> {
        let c = self.client();
        run(async move {
            match c {
                Client::Spotify(s) => s.saved_tracks(limit, offset).await,
                Client::Ytm(_) => Ok(vec![]),
                Client::Apple(a) => a.saved_tracks(limit, offset).await,
            }
        })
        .await
        .map_err(Into::into)
    }

    pub async fn saved_albums(&self, limit: u32, offset: u32) -> Result<Vec<Album>, ServiceError> {
        let c = self.client();
        run(async move {
            match c {
                Client::Spotify(s) => s.saved_albums(limit, offset).await,
                Client::Ytm(_) => Ok(vec![]),
                Client::Apple(a) => a.saved_albums(limit, offset).await,
            }
        })
        .await
        .map_err(Into::into)
    }

    pub async fn followed_artists(
        &self,
        limit: u32,
        offset: u32,
    ) -> Result<Vec<Artist>, ServiceError> {
        let c = self.client();
        run(async move {
            match c {
                Client::Spotify(s) => s.followed_artists(limit, offset).await,
                _ => Ok(vec![]),
            }
        })
        .await
        .map_err(Into::into)
    }

    pub async fn stream_url(&self, source_id: String) -> Result<StreamConfig, ServiceError> {
        let c = self.client();
        run(async move {
            match c {
                Client::Spotify(s) => s.stream_url(&source_id).await,
                Client::Ytm(y) => y.stream_url(&source_id).await,
                Client::Apple(a) => a.stream_url(&source_id),
            }
        })
        .await
        .map_err(Into::into)
    }

    pub async fn audio_features(&self, track_id: String) -> Option<AudioFeatures> {
        let c = self.client();
        run(async move {
            match c {
                Client::Spotify(s) => s.audio_features(&track_id).await,
                _ => None,
            }
        })
        .await
    }

    pub async fn search(
        &self,
        query: String,
        limit: u32,
        offset: u32,
    ) -> Result<Vec<Track>, ServiceError> {
        let c = self.client();
        run(async move {
            match c {
                Client::Spotify(s) => s.search(&query, limit, offset).await,
                Client::Ytm(y) => y.search(&query, limit).await,
                Client::Apple(a) => a.search(&query, limit, offset).await,
            }
        })
        .await
        .map_err(Into::into)
    }

    pub async fn search_suggestions(&self, query: String, limit: u32) -> Vec<String> {
        let c = self.client();
        run(async move {
            match c {
                Client::Spotify(s) => s.suggestions(&query, limit).await,
                Client::Ytm(y) => y.suggestions(&query, limit).await,
                Client::Apple(a) => a.suggestions(&query, limit).await,
            }
        })
        .await
    }

    pub async fn recently_played(&self) -> Result<Vec<Track>, ServiceError> {
        let c = self.client();
        run(async move {
            match c {
                Client::Spotify(s) => s.recently_played().await,
                _ => Ok(vec![]),
            }
        })
        .await
        .map_err(Into::into)
    }

    pub async fn recommendations(&self) -> Result<Vec<Track>, ServiceError> {
        let c = self.client();
        run(async move {
            match c {
                Client::Spotify(s) => s.recommendations().await,
                _ => Ok(vec![]),
            }
        })
        .await
        .map_err(Into::into)
    }
}

/// Downloads cover art and builds its palette. None when the download or
/// decode fails, so the caller falls back to the default palette.
pub async fn palette_from_url(url: String) -> Option<crate::core::models::ColorPalette> {
    run(async move {
        let resp = reqwest::get(&url).await.ok()?;
        if !resp.status().is_success() {
            return None;
        }
        let bytes = resp.bytes().await.ok()?;
        crate::core::color::palette_from_image(&bytes)
    })
    .await
}
