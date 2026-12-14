-- High-quality photos (Deep, 15 Dec 2026: "images are the main assets").
--
-- The app now keeps the full-quality original of every photo: listing
-- photos up to 3200 px at JPEG 92, profile photos up to 2400 px at 92.
-- A sharp 3200 px photo is often 5-10 MB, so the 5 MB bucket cap is raised
-- to 15 MB. Lists still load small resized copies; the full photo opens in
-- the viewer. Types stay JPEG, PNG and WebP; HEIC is added for iPhones.
-- Nothing is deleted or moved.

update storage.buckets
   set file_size_limit = 15728640,
       allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif']
 where id in ('listing-photos', 'profile-photos', 'avatars', 'inventory-photos');
