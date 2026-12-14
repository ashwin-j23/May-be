//! Supporter tiers and the benefits each one unlocks.

pub fn benefits_for_tier(tier: &str, active: bool) -> Vec<String> {
    if !active && tier != "free" {
        return benefits_for_tier("free", true);
    }
    let list: &[&str] = match tier {
        "patron" => &[
            "unlimited_storage",
            "custom_themes",
            "early_access",
            "developer_chat",
            "credits_name",
            "priority_support",
            "exclusive_visualizers",
        ],
        "supporter" => &[
            "fifty_gb_storage",
            "exclusive_themes",
            "beta_access",
            "supporter_badge",
            "priority_support",
        ],
        _ => &[
            "basic_streaming",
            "offline_downloads_10gb",
            "adaptive_theming",
        ],
    };
    list.iter().map(|s| s.to_string()).collect()
}

/// Patreon tier ids are not mapped yet, so every pledge counts as "supporter".
pub fn map_patreon_tier(_tier_id: Option<&str>) -> &'static str {
    "supporter"
}

pub fn map_github_tier(tier_name: Option<&str>) -> &'static str {
    match tier_name {
        None => "supporter",
        Some(n) => {
            let n = n.to_lowercase();
            if n.contains("patron") || n.contains("10") {
                "patron"
            } else {
                "supporter"
            }
        }
    }
}

pub fn tier_for_amount_cents(amount: i64) -> &'static str {
    if amount >= 1000 {
        "patron"
    } else if amount >= 300 {
        "supporter"
    } else {
        "free"
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn inactive_paid_tier_falls_back_to_free() {
        assert_eq!(
            benefits_for_tier("patron", false),
            benefits_for_tier("free", true)
        );
    }

    #[test]
    fn patron_has_visualizers() {
        assert!(benefits_for_tier("patron", true).contains(&"exclusive_visualizers".to_string()));
    }

    #[test]
    fn github_mapping() {
        assert_eq!(map_github_tier(Some("Patron")), "patron");
        assert_eq!(map_github_tier(Some("$10 a month")), "patron");
        assert_eq!(map_github_tier(Some("$3 a month")), "supporter");
        assert_eq!(map_github_tier(None), "supporter");
    }

    #[test]
    fn amount_mapping() {
        assert_eq!(tier_for_amount_cents(1000), "patron");
        assert_eq!(tier_for_amount_cents(300), "supporter");
        assert_eq!(tier_for_amount_cents(299), "free");
    }
}
