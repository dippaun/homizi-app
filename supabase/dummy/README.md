# HOMIZI demo data (data only)

Realistic Indian demo dataset for staging: 30 people (Ahmedabad 18, Bengaluru 4, Pune 4, Mumbai 4) and 25 published listings with 5-6 photos each.

- Emails: `firstname.lastname.demo@homizi.test` (see `demo_people.json`). Email is confirmed; the shared password is **not** in the repo (kept on the box at `/workspace/homizi-backups/demo-password.txt`).
- Roles: 8 owners, 3 PG owners, 3 brokers, 4 tenants looking for a flat, 12 flatmate seekers (full roommate profile, lifestyle and flatmate preferences; 2 also share a room).
- Photos: Unsplash photos (Unsplash License, free commercial use, no attribution needed). Interiors come from `assets/photos` (see docs/DEMO_MEDIA.md) plus `photos/int`; portraits are in `photos/por` (file name = Unsplash photo id). No NoBroker images.
- Everything is an idempotent upsert keyed on fixed UUIDs (uuid5), so re-running changes nothing.

## Files
- `generate_demo.py` writes `demo_data.sql`, `photo_manifest.json`, `demo_people.json`.
- `apply_demo.py OUT.sql` fills the bcrypt hash of the box password into the SQL (placeholder `__DEMO_PW_HASH__`). Run OUT.sql with psql (local) or the Supabase SQL editor/MCP (hosted). Never commit OUT.sql.
- `upload_photos.py config/staging.json` signs in as each demo user (publishable key + the user's own session, so storage RLS applies) and uploads avatars to `avatars/<uid>/avatar.jpg` and listing photos to `listing-photos/<uid>/<property>/NN.jpg`.
- `delete_old_accounts.sql` removes every non-demo account and its data in one transaction (owner-approved on 9 Dec 2026). Back up first.

Applied to staging on 10 Dec 2026 ~00:15 IST after a JSON backup of every public/auth/storage table.
