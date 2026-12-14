// Ids are generated server-side only.
/// Collision-resistant ids in the same family as Prisma's `cuid()` default.
pub fn new_id() -> String {
    cuid2::create_id()
}
