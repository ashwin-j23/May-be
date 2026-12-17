//! Tracks whether the database schema is ready, so the server can start
//! answering `/health` before migrations finish without letting
//! database-backed requests run against an unmigrated schema.

use std::sync::atomic::{AtomicU8, Ordering};

use sqlx::migrate::MigrateError;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum DbStatus {
    /// Migrations have not finished yet; they are still being tried.
    Starting,
    /// Migrations are applied; database-backed routes may run.
    Ready,
    /// Migrations failed for a reason retrying won't fix.
    Failed,
}

impl DbStatus {
    pub fn as_str(self) -> &'static str {
        match self {
            DbStatus::Starting => "starting",
            DbStatus::Ready => "ready",
            DbStatus::Failed => "failed",
        }
    }
}

#[derive(Debug)]
pub struct DbReadiness(AtomicU8);

impl DbReadiness {
    pub fn new(status: DbStatus) -> Self {
        Self(AtomicU8::new(status as u8))
    }

    pub fn get(&self) -> DbStatus {
        match self.0.load(Ordering::Acquire) {
            0 => DbStatus::Starting,
            1 => DbStatus::Ready,
            _ => DbStatus::Failed,
        }
    }

    pub fn set(&self, status: DbStatus) {
        self.0.store(status as u8, Ordering::Release);
    }
}

/// True when a migration error is likely to go away on its own (the database
/// is unreachable, still starting, or out of connections), so it is worth
/// retrying. Errors in the migrations themselves, or a schema that no longer
/// matches them, are permanent: retrying them forever would hide the problem.
pub fn is_transient(err: &MigrateError) -> bool {
    match err {
        MigrateError::Execute(e) | MigrateError::ExecuteMigration(e, _) => is_transient_sqlx(e),
        _ => false,
    }
}

fn is_transient_sqlx(err: &sqlx::Error) -> bool {
    match err {
        sqlx::Error::Io(_)
        | sqlx::Error::Tls(_)
        | sqlx::Error::PoolTimedOut
        | sqlx::Error::PoolClosed
        | sqlx::Error::WorkerCrashed => true,
        sqlx::Error::Database(db) => db.code().is_some_and(|code| {
            // 08xxx connection exceptions, 57P03 cannot_connect_now (server
            // starting up), 53300 too_many_connections.
            code.starts_with("08") || code == "57P03" || code == "53300"
        }),
        _ => false,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn status_round_trips() {
        let r = DbReadiness::new(DbStatus::Starting);
        assert_eq!(r.get(), DbStatus::Starting);
        r.set(DbStatus::Ready);
        assert_eq!(r.get(), DbStatus::Ready);
        r.set(DbStatus::Failed);
        assert_eq!(r.get(), DbStatus::Failed);
    }

    #[test]
    fn connection_problems_are_transient() {
        let io = sqlx::Error::Io(std::io::Error::from(std::io::ErrorKind::ConnectionRefused));
        assert!(is_transient(&MigrateError::Execute(io)));
        assert!(is_transient(&MigrateError::Execute(
            sqlx::Error::PoolTimedOut
        )));
    }

    #[test]
    fn migration_problems_are_permanent() {
        assert!(!is_transient(&MigrateError::VersionMismatch(1)));
        assert!(!is_transient(&MigrateError::VersionMissing(1)));
        assert!(!is_transient(&MigrateError::Execute(
            sqlx::Error::Configuration("bad url".into())
        )));
    }
}
