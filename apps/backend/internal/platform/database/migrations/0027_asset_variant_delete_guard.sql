-- Foreign-key enforcement is connection-local in SQLite. Keep this trigger as
-- defense in depth for maintenance tools or legacy clients that open the
-- database without enabling PRAGMA foreign_keys.
CREATE TRIGGER assets_variant_delete_guard
BEFORE DELETE ON assets
BEGIN
    DELETE FROM asset_variants
    WHERE project_id = OLD.project_id
      AND asset_id = OLD.id;
END
